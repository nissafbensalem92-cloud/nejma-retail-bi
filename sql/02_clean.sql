/* 02 - Cleaning
   Rules applied here:
     - exact repeats of the same business key are removed (ROW_NUMBER)
     - order dates arrive as yyyy-mm-dd or dd/mm/yyyy; both become DATE
     - decimals arrive with a point or a comma; both become DECIMAL
     - 24 governorates arrive in many spellings; one alias table maps them
     - lines that cannot be trusted go to clean.rejected_order_lines with a reason
   Nothing disappears silently: step 06 checks that kept + duplicate + rejected = received. */
USE NejmaRetail;
GO
DROP TABLE IF EXISTS clean.governorate_alias;
CREATE TABLE clean.governorate_alias (
    alias_key   NVARCHAR(60) NOT NULL PRIMARY KEY,   -- upper case, hyphens and double spaces removed
    governorate NVARCHAR(60) NOT NULL,
    region      NVARCHAR(60) NOT NULL
);
GO
INSERT INTO clean.governorate_alias (alias_key, governorate, region)
VALUES
    (N'TUNIS',       N'Tunis',       N'Grand Tunis'),
    (N'ARIANA',      N'Ariana',      N'Grand Tunis'),
    (N'L''ARIANA',   N'Ariana',      N'Grand Tunis'),
    (N'BEN AROUS',   N'Ben Arous',   N'Grand Tunis'),
    (N'MANOUBA',     N'Manouba',     N'Grand Tunis'),
    (N'LA MANOUBA',  N'Manouba',     N'Grand Tunis'),
    (N'NABEUL',      N'Nabeul',      N'North East'),
    (N'ZAGHOUAN',    N'Zaghouan',    N'North East'),
    (N'BIZERTE',     N'Bizerte',     N'North East'),
    (N'BÉJA',        N'Béja',        N'North West'),
    (N'BEJA',        N'Béja',        N'North West'),
    (N'JENDOUBA',    N'Jendouba',    N'North West'),
    (N'LE KEF',      N'Le Kef',      N'North West'),
    (N'EL KEF',      N'Le Kef',      N'North West'),
    (N'KEF',         N'Le Kef',      N'North West'),
    (N'SILIANA',     N'Siliana',     N'North West'),
    (N'SOUSSE',      N'Sousse',      N'Centre East'),
    (N'MONASTIR',    N'Monastir',    N'Centre East'),
    (N'MAHDIA',      N'Mahdia',      N'Centre East'),
    (N'SFAX',        N'Sfax',        N'Centre East'),
    (N'KAIROUAN',    N'Kairouan',    N'Centre West'),
    (N'KASSERINE',   N'Kasserine',   N'Centre West'),
    (N'SIDI BOUZID', N'Sidi Bouzid', N'Centre West'),
    (N'GABÈS',       N'Gabès',       N'South East'),
    (N'GABES',       N'Gabès',       N'South East'),
    (N'MÉDENINE',    N'Médenine',    N'South East'),
    (N'MEDENINE',    N'Médenine',    N'South East'),
    (N'TATAOUINE',   N'Tataouine',   N'South East'),
    (N'GAFSA',       N'Gafsa',       N'South West'),
    (N'TOZEUR',      N'Tozeur',      N'South West'),
    (N'KÉBILI',      N'Kébili',      N'South West'),
    (N'KEBILI',      N'Kébili',      N'South West');
GO
DROP TABLE IF EXISTS clean.customers;
WITH ranked AS (
    SELECT
        s.*,
        ROW_NUMBER() OVER (PARTITION BY s.customer_id ORDER BY s.signup_date) AS rn
    FROM stg.customers AS s
)
SELECT
    TRY_CONVERT(INT, r.customer_id)                                                    AS customer_id,
    TRY_CONVERT(DATE, r.signup_date, 23)                                               AS signup_date,
    g.governorate,
    CASE UPPER(r.customer_type) WHEN N'BUSINESS' THEN N'Business' ELSE N'Individual' END AS customer_type,
    CASE WHEN UPPER(r.email_opt_in) IN (N'Y', N'1', N'YES') THEN 1 ELSE 0 END          AS email_opt_in
INTO clean.customers
FROM ranked AS r
LEFT JOIN clean.governorate_alias AS g
    ON g.alias_key = UPPER(REPLACE(REPLACE(LTRIM(RTRIM(r.governorate)), N'-', N' '), N'  ', N' '))
WHERE r.rn = 1;
GO
DROP TABLE IF EXISTS clean.products;
SELECT
    TRY_CONVERT(INT, product_id)            AS product_id,
    product_name,
    category,
    subcategory,
    TRY_CONVERT(DECIMAL(12, 3), unit_cost)  AS unit_cost,
    TRY_CONVERT(DECIMAL(12, 3), list_price) AS list_price
INTO clean.products
FROM stg.products;
GO
DROP TABLE IF EXISTS clean.orders;
WITH ranked AS (
    SELECT
        s.*,
        ROW_NUMBER() OVER (PARTITION BY s.order_id ORDER BY s.order_date) AS rn
    FROM stg.orders AS s
)
SELECT
    TRY_CONVERT(INT, r.order_id)    AS order_id,
    TRY_CONVERT(INT, r.customer_id) AS customer_id,
    CASE
        WHEN SUBSTRING(r.order_date, 3, 1) = N'/' THEN TRY_CONVERT(DATE, r.order_date, 103)
        ELSE TRY_CONVERT(DATE, r.order_date, 23)
    END                             AS order_date,
    CASE UPPER(REPLACE(r.channel, N' ', N''))
        WHEN N'WEBSITE'     THEN N'Website'
        WHEN N'MOBILEAPP'   THEN N'Mobile app'
        WHEN N'APP'         THEN N'Mobile app'
        WHEN N'STORE'       THEN N'Store'
        WHEN N'MARKETPLACE' THEN N'Marketplace'
    END                             AS channel,
    r.payment_method,
    g.governorate,
    r.status
INTO clean.orders
FROM ranked AS r
LEFT JOIN clean.governorate_alias AS g
    ON g.alias_key = UPPER(REPLACE(REPLACE(LTRIM(RTRIM(r.governorate)), N'-', N' '), N'  ', N' '))
WHERE r.rn = 1;
GO
/* Order lines: type everything once, then split into accepted and rejected rows. */
DROP TABLE IF EXISTS clean.order_lines_typed;
WITH ranked AS (
    SELECT
        s.*,
        ROW_NUMBER() OVER (PARTITION BY s.order_id, s.line_no ORDER BY s.product_id) AS rn
    FROM stg.order_lines AS s
)
SELECT
    TRY_CONVERT(INT, r.order_id)                                        AS order_id,
    TRY_CONVERT(INT, r.line_no)                                         AS line_no,
    TRY_CONVERT(INT, r.product_id)                                      AS product_id,
    TRY_CONVERT(INT, r.quantity)                                        AS quantity,
    TRY_CONVERT(DECIMAL(12, 3), REPLACE(r.unit_price, N',', N'.'))      AS unit_price,
    TRY_CONVERT(DECIMAL(5, 2), REPLACE(r.discount_pct, N',', N'.'))     AS discount_pct
INTO clean.order_lines_typed
FROM ranked AS r
WHERE r.rn = 1;
GO
DROP TABLE IF EXISTS clean.rejected_order_lines;
SELECT
    l.order_id,
    l.line_no,
    l.product_id,
    l.quantity,
    CASE
        WHEN o.order_id IS NULL THEN N'Unknown order'
        WHEN p.product_id IS NULL THEN N'Unknown product'
        WHEN l.quantity IS NULL OR l.quantity <= 0 THEN N'Quantity is zero or negative'
        ELSE N'Price or discount is not valid'
    END AS reject_reason
INTO clean.rejected_order_lines
FROM clean.order_lines_typed AS l
LEFT JOIN clean.orders AS o ON o.order_id = l.order_id
LEFT JOIN clean.products AS p ON p.product_id = l.product_id
WHERE o.order_id IS NULL
   OR p.product_id IS NULL
   OR l.quantity IS NULL OR l.quantity <= 0
   OR l.unit_price IS NULL OR l.unit_price <= 0
   OR l.discount_pct IS NULL OR l.discount_pct < 0 OR l.discount_pct > 100;
GO
DROP TABLE IF EXISTS clean.order_lines;
SELECT l.order_id, l.line_no, l.product_id, l.quantity, l.unit_price, l.discount_pct
INTO clean.order_lines
FROM clean.order_lines_typed AS l
WHERE NOT EXISTS (
    SELECT 1
    FROM clean.rejected_order_lines AS r
    WHERE r.order_id = l.order_id AND r.line_no = l.line_no
);
GO
DROP TABLE IF EXISTS clean.shipments;
SELECT
    TRY_CONVERT(INT, order_id)                                        AS order_id,
    carrier,
    TRY_CONVERT(DATE, shipped_date, 23)                               AS shipped_date,
    TRY_CONVERT(DATE, promised_date, 23)                              AS promised_date,
    TRY_CONVERT(DATE, NULLIF(delivered_date, N''), 23)                AS delivered_date,   -- empty = not confirmed
    TRY_CONVERT(DECIMAL(12, 3), REPLACE(shipping_cost, N',', N'.'))   AS shipping_cost
INTO clean.shipments
FROM stg.shipments;
GO
DROP TABLE IF EXISTS clean.returns;
SELECT
    TRY_CONVERT(INT, return_id)          AS return_id,
    TRY_CONVERT(INT, order_id)           AS order_id,
    TRY_CONVERT(INT, line_no)            AS line_no,
    TRY_CONVERT(DATE, return_date, 23)   AS return_date,
    TRY_CONVERT(INT, quantity)           AS quantity,
    reason
INTO clean.returns
FROM stg.returns;
GO
DROP TABLE IF EXISTS clean.targets;
SELECT
    TRY_CONVERT(DATE, month_start, 23)           AS month_start,
    category,
    TRY_CONVERT(DECIMAL(14, 3), revenue_target)  AS revenue_target
INTO clean.targets
FROM stg.targets;
GO
