/* 04 - Facts
   fact_order   one row per order (completed and cancelled), with its delivery
   fact_sales   one row per accepted line of a completed order
   fact_return  one row per return, dated by the original order so that return rates compare like with like
   fact_target  one row per month and category */
USE NejmaRetail;
GO
CREATE TABLE dw.fact_order (
    order_id       INT            NOT NULL PRIMARY KEY,
    date_key       INT            NOT NULL REFERENCES dw.dim_date (date_key),
    customer_key   INT            NOT NULL REFERENCES dw.dim_customer (customer_key),
    geography_key  INT            NOT NULL REFERENCES dw.dim_geography (geography_key),
    channel_key    INT            NOT NULL REFERENCES dw.dim_channel (channel_key),
    carrier_key    INT            NOT NULL REFERENCES dw.dim_carrier (carrier_key),
    payment_method NVARCHAR(50)   NOT NULL,
    is_completed   INT            NOT NULL,
    order_sequence INT            NULL,               -- 1 = first completed order of the customer
    promised_date  DATE           NULL,
    delivered_date DATE           NULL,
    days_late      INT            NULL,               -- negative = early; NULL = no confirmed delivery
    is_on_time     INT            NULL,
    shipping_cost  DECIMAL(12, 3) NULL
);
GO
INSERT INTO dw.fact_order
    (order_id, date_key, customer_key, geography_key, channel_key, carrier_key, payment_method,
     is_completed, order_sequence, promised_date, delivered_date, days_late, is_on_time, shipping_cost)
SELECT
    o.order_id,
    YEAR(o.order_date) * 10000 + MONTH(o.order_date) * 100 + DAY(o.order_date),
    c.customer_key,
    g.geography_key,
    ch.channel_key,
    COALESCE(ca.carrier_key, 0),
    o.payment_method,
    CASE WHEN o.status = N'Completed' THEN 1 ELSE 0 END,
    CASE
        WHEN o.status = N'Completed'
        THEN ROW_NUMBER() OVER (PARTITION BY o.customer_id, o.status ORDER BY o.order_date, o.order_id)
    END,
    s.promised_date,
    s.delivered_date,
    DATEDIFF(DAY, s.promised_date, s.delivered_date),
    CASE
        WHEN s.delivered_date IS NULL THEN NULL
        WHEN s.delivered_date <= s.promised_date THEN 1
        ELSE 0
    END,
    s.shipping_cost
FROM clean.orders AS o
INNER JOIN dw.dim_customer AS c ON c.customer_id = o.customer_id
INNER JOIN dw.dim_geography AS g ON g.governorate = o.governorate
INNER JOIN dw.dim_channel AS ch ON ch.channel = o.channel
LEFT JOIN clean.shipments AS s ON s.order_id = o.order_id
LEFT JOIN dw.dim_carrier AS ca ON ca.carrier = s.carrier;
GO
CREATE TABLE dw.fact_sales (
    order_id        INT            NOT NULL REFERENCES dw.fact_order (order_id),
    line_no         INT            NOT NULL,
    date_key        INT            NOT NULL REFERENCES dw.dim_date (date_key),
    customer_key    INT            NOT NULL REFERENCES dw.dim_customer (customer_key),
    product_key     INT            NOT NULL REFERENCES dw.dim_product (product_key),
    geography_key   INT            NOT NULL REFERENCES dw.dim_geography (geography_key),
    channel_key     INT            NOT NULL REFERENCES dw.dim_channel (channel_key),
    carrier_key     INT            NOT NULL REFERENCES dw.dim_carrier (carrier_key),
    quantity        INT            NOT NULL,
    unit_price      DECIMAL(12, 3) NOT NULL,
    discount_pct    DECIMAL(5, 2)  NOT NULL,
    gross_amount    DECIMAL(14, 3) NOT NULL,          -- quantity * unit price
    discount_amount DECIMAL(14, 3) NOT NULL,
    net_amount      DECIMAL(14, 3) NOT NULL,          -- gross - discount
    cost_amount     DECIMAL(14, 3) NOT NULL,
    margin_amount   DECIMAL(14, 3) NOT NULL,          -- net - cost
    PRIMARY KEY (order_id, line_no)
);
GO
WITH priced AS (
    SELECT
        l.order_id,
        l.line_no,
        o.date_key,
        o.customer_key,
        p.product_key,
        o.geography_key,
        o.channel_key,
        o.carrier_key,
        l.quantity,
        l.unit_price,
        l.discount_pct,
        CAST(l.quantity * l.unit_price AS DECIMAL(14, 3))                                AS gross_amount,
        CAST(ROUND(l.quantity * l.unit_price * l.discount_pct / 100.0, 3) AS DECIMAL(14, 3)) AS discount_amount,
        CAST(l.quantity * p.unit_cost AS DECIMAL(14, 3))                                 AS cost_amount
    FROM clean.order_lines AS l
    INNER JOIN dw.fact_order AS o ON o.order_id = l.order_id AND o.is_completed = 1
    INNER JOIN dw.dim_product AS p ON p.product_id = l.product_id
)
INSERT INTO dw.fact_sales
    (order_id, line_no, date_key, customer_key, product_key, geography_key, channel_key, carrier_key,
     quantity, unit_price, discount_pct, gross_amount, discount_amount, net_amount, cost_amount, margin_amount)
SELECT
    order_id, line_no, date_key, customer_key, product_key, geography_key, channel_key, carrier_key,
    quantity, unit_price, discount_pct, gross_amount, discount_amount,
    gross_amount - discount_amount,
    cost_amount,
    gross_amount - discount_amount - cost_amount
FROM priced;
GO
CREATE TABLE dw.fact_return (
    return_id     INT            NOT NULL PRIMARY KEY,
    order_id      INT            NOT NULL,
    line_no       INT            NOT NULL,
    date_key      INT            NOT NULL REFERENCES dw.dim_date (date_key),   -- date of the original order
    return_date   DATE           NOT NULL,
    product_key   INT            NOT NULL REFERENCES dw.dim_product (product_key),
    customer_key  INT            NOT NULL REFERENCES dw.dim_customer (customer_key),
    geography_key INT            NOT NULL REFERENCES dw.dim_geography (geography_key),
    channel_key   INT            NOT NULL REFERENCES dw.dim_channel (channel_key),
    carrier_key   INT            NOT NULL REFERENCES dw.dim_carrier (carrier_key),
    reason        NVARCHAR(100)  NOT NULL,
    quantity      INT            NOT NULL,
    refund_amount DECIMAL(14, 3) NOT NULL,
    FOREIGN KEY (order_id, line_no) REFERENCES dw.fact_sales (order_id, line_no)
);
GO
INSERT INTO dw.fact_return
    (return_id, order_id, line_no, date_key, return_date, product_key, customer_key, geography_key,
     channel_key, carrier_key, reason, quantity, refund_amount)
SELECT
    r.return_id, r.order_id, r.line_no, s.date_key, r.return_date, s.product_key, s.customer_key, s.geography_key,
    s.channel_key, s.carrier_key, r.reason, r.quantity,
    CAST(ROUND(s.net_amount * r.quantity / s.quantity, 3) AS DECIMAL(14, 3))
FROM clean.returns AS r
INNER JOIN dw.fact_sales AS s ON s.order_id = r.order_id AND s.line_no = r.line_no
WHERE r.quantity BETWEEN 1 AND s.quantity;
GO
CREATE TABLE dw.fact_target (
    date_key       INT            NOT NULL REFERENCES dw.dim_date (date_key),   -- first day of the month
    category       NVARCHAR(100)  NOT NULL,
    revenue_target DECIMAL(14, 3) NOT NULL,
    PRIMARY KEY (date_key, category)
);
GO
INSERT INTO dw.fact_target (date_key, category, revenue_target)
SELECT YEAR(month_start) * 10000 + MONTH(month_start) * 100 + 1, category, revenue_target
FROM clean.targets;
GO
CREATE INDEX ix_sales_date     ON dw.fact_sales (date_key) INCLUDE (net_amount, margin_amount);
CREATE INDEX ix_sales_product  ON dw.fact_sales (product_key) INCLUDE (net_amount, quantity);
CREATE INDEX ix_order_customer ON dw.fact_order (customer_key, order_sequence) INCLUDE (date_key, is_on_time);
GO
