/* 03 - Dimensions of the star schema */
USE NejmaRetail;
GO
DROP TABLE IF EXISTS dw.fact_return;
DROP TABLE IF EXISTS dw.fact_sales;
DROP TABLE IF EXISTS dw.fact_order;
DROP TABLE IF EXISTS dw.fact_target;
DROP TABLE IF EXISTS dw.dim_date;
DROP TABLE IF EXISTS dw.dim_customer;
DROP TABLE IF EXISTS dw.dim_product;
DROP TABLE IF EXISTS dw.dim_geography;
DROP TABLE IF EXISTS dw.dim_channel;
DROP TABLE IF EXISTS dw.dim_carrier;
GO
CREATE TABLE dw.dim_date (
    date_key     INT          NOT NULL PRIMARY KEY,   -- yyyymmdd
    full_date    DATE         NOT NULL UNIQUE,
    year_no      INT          NOT NULL,
    quarter_no   INT          NOT NULL,
    month_no     INT          NOT NULL,
    month_name   NVARCHAR(20) NOT NULL,
    month_start  DATE         NOT NULL,
    month_index  INT          NOT NULL,               -- year * 12 + month: simple month arithmetic
    day_no       INT          NOT NULL,
    weekday_no   INT          NOT NULL,               -- 1 = Monday, independent of SET DATEFIRST
    is_weekend   INT          NOT NULL,
    period_tag   NVARCHAR(30) NOT NULL                -- Ramadan, Q4 2025 campaign, Regular
);
GO
WITH digits AS (
    SELECT d FROM (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) AS v (d)
),
numbers AS (
    SELECT a.d + 10 * b.d + 100 * c.d AS n
    FROM digits AS a
    CROSS JOIN digits AS b
    CROSS JOIN digits AS c
),
calendar AS (
    SELECT DATEADD(DAY, n, CAST('2024-01-01' AS DATE)) AS full_date
    FROM numbers
    WHERE n < 731                                     -- 366 days in 2024 + 365 in 2025
)
INSERT INTO dw.dim_date
    (date_key, full_date, year_no, quarter_no, month_no, month_name, month_start, month_index,
     day_no, weekday_no, is_weekend, period_tag)
SELECT
    YEAR(full_date) * 10000 + MONTH(full_date) * 100 + DAY(full_date),
    full_date,
    YEAR(full_date),
    DATEPART(QUARTER, full_date),
    MONTH(full_date),
    CASE MONTH(full_date)
        WHEN 1 THEN N'January' WHEN 2 THEN N'February' WHEN 3 THEN N'March' WHEN 4 THEN N'April'
        WHEN 5 THEN N'May' WHEN 6 THEN N'June' WHEN 7 THEN N'July' WHEN 8 THEN N'August'
        WHEN 9 THEN N'September' WHEN 10 THEN N'October' WHEN 11 THEN N'November' ELSE N'December'
    END,
    DATEFROMPARTS(YEAR(full_date), MONTH(full_date), 1),
    YEAR(full_date) * 12 + MONTH(full_date),
    DAY(full_date),
    DATEDIFF(DAY, CAST('2024-01-01' AS DATE), full_date) % 7 + 1,   -- 1 January 2024 was a Monday
    CASE WHEN DATEDIFF(DAY, CAST('2024-01-01' AS DATE), full_date) % 7 >= 5 THEN 1 ELSE 0 END,
    CASE
        WHEN full_date BETWEEN CAST('2024-03-11' AS DATE) AND CAST('2024-04-09' AS DATE) THEN N'Ramadan'
        WHEN full_date BETWEEN CAST('2025-03-01' AS DATE) AND CAST('2025-03-29' AS DATE) THEN N'Ramadan'
        WHEN full_date BETWEEN CAST('2025-11-10' AS DATE) AND CAST('2025-12-31' AS DATE) THEN N'Q4 2025 campaign'
        ELSE N'Regular'
    END
FROM calendar;
GO
CREATE TABLE dw.dim_geography (
    geography_key INT          NOT NULL PRIMARY KEY,
    governorate   NVARCHAR(60) NOT NULL,
    region        NVARCHAR(60) NOT NULL
);
GO
INSERT INTO dw.dim_geography (geography_key, governorate, region)
SELECT ROW_NUMBER() OVER (ORDER BY g.region, g.governorate), g.governorate, g.region
FROM (SELECT DISTINCT governorate, region FROM clean.governorate_alias) AS g;
GO
CREATE TABLE dw.dim_channel (
    channel_key INT          NOT NULL PRIMARY KEY,
    channel     NVARCHAR(50) NOT NULL
);
GO
INSERT INTO dw.dim_channel (channel_key, channel)
VALUES (1, N'Website'), (2, N'Mobile app'), (3, N'Store'), (4, N'Marketplace');
GO
CREATE TABLE dw.dim_carrier (
    carrier_key INT          NOT NULL PRIMARY KEY,
    carrier     NVARCHAR(50) NOT NULL
);
GO
INSERT INTO dw.dim_carrier (carrier_key, carrier)
VALUES (0, N'No delivery'), (1, N'Carrier A'), (2, N'Carrier B'), (3, N'Carrier C');
GO
CREATE TABLE dw.dim_product (
    product_key  INT            NOT NULL PRIMARY KEY,
    product_id   INT            NOT NULL UNIQUE,
    product_name NVARCHAR(200)  NOT NULL,
    category     NVARCHAR(100)  NOT NULL,
    subcategory  NVARCHAR(100)  NOT NULL,
    unit_cost    DECIMAL(12, 3) NOT NULL,
    list_price   DECIMAL(12, 3) NOT NULL
);
GO
INSERT INTO dw.dim_product (product_key, product_id, product_name, category, subcategory, unit_cost, list_price)
SELECT ROW_NUMBER() OVER (ORDER BY product_id), product_id, product_name, category, subcategory, unit_cost, list_price
FROM clean.products;
GO
CREATE TABLE dw.dim_customer (
    customer_key     INT          NOT NULL PRIMARY KEY,
    customer_id      INT          NOT NULL UNIQUE,
    customer_type    NVARCHAR(50) NOT NULL,
    home_governorate NVARCHAR(60) NOT NULL,
    signup_date      DATE         NOT NULL,
    email_opt_in     INT          NOT NULL,
    cohort_month     DATE         NULL                -- month of the first completed order
);
GO
WITH first_order AS (
    SELECT customer_id, MIN(order_date) AS first_order_date
    FROM clean.orders
    WHERE status = N'Completed'
    GROUP BY customer_id
)
INSERT INTO dw.dim_customer
    (customer_key, customer_id, customer_type, home_governorate, signup_date, email_opt_in, cohort_month)
SELECT
    ROW_NUMBER() OVER (ORDER BY c.customer_id),
    c.customer_id,
    c.customer_type,
    c.governorate,
    c.signup_date,
    c.email_opt_in,
    DATEFROMPARTS(YEAR(f.first_order_date), MONTH(f.first_order_date), 1)
FROM clean.customers AS c
LEFT JOIN first_order AS f ON f.customer_id = c.customer_id;
GO
