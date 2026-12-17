/* 05 - Analysis views
   Techniques: window frames, LAG, running totals, Pareto classes, NTILE, cohorts. */
USE NejmaRetail;
GO
/* Revenue, margin, year-on-year change, year-to-date, 3-month average and target attainment by month. */
CREATE OR ALTER VIEW mart.v_monthly_performance AS
WITH sales AS (
    SELECT
        d.month_start, d.year_no, d.month_no, d.month_index,
        COUNT(DISTINCT s.order_id) AS orders,
        SUM(s.quantity)            AS units,
        SUM(s.gross_amount)        AS gross_revenue,
        SUM(s.discount_amount)     AS discounts,
        SUM(s.net_amount)          AS net_revenue,
        SUM(s.margin_amount)       AS gross_margin
    FROM dw.fact_sales AS s
    INNER JOIN dw.dim_date AS d ON d.date_key = s.date_key
    GROUP BY d.month_start, d.year_no, d.month_no, d.month_index
),
targets AS (
    SELECT d.month_start, SUM(t.revenue_target) AS revenue_target
    FROM dw.fact_target AS t
    INNER JOIN dw.dim_date AS d ON d.date_key = t.date_key
    GROUP BY d.month_start
)
SELECT
    s.month_start,
    s.year_no,
    s.month_no,
    s.orders,
    s.units,
    s.net_revenue,
    s.gross_margin,
    s.gross_margin / NULLIF(s.net_revenue, 0)                                        AS margin_pct,
    s.discounts / NULLIF(s.gross_revenue, 0)                                         AS discount_rate,
    s.net_revenue / NULLIF(s.orders, 0)                                              AS average_order_value,
    LAG(s.net_revenue, 12) OVER (ORDER BY s.month_index)                             AS net_revenue_last_year,
    s.net_revenue / NULLIF(LAG(s.net_revenue, 12) OVER (ORDER BY s.month_index), 0) - 1 AS revenue_yoy,
    SUM(s.net_revenue) OVER (PARTITION BY s.year_no ORDER BY s.month_no
                             ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)       AS net_revenue_ytd,
    AVG(s.net_revenue) OVER (ORDER BY s.month_index
                             ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)               AS net_revenue_3m_avg,
    t.revenue_target,
    s.net_revenue / NULLIF(t.revenue_target, 0)                                      AS target_attainment
FROM sales AS s
LEFT JOIN targets AS t ON t.month_start = s.month_start;
GO
/* Pareto classes: A = products that make the first 80% of revenue, B = next 15%, C = the rest. */
CREATE OR ALTER VIEW mart.v_product_abc AS
WITH product_sales AS (
    SELECT
        p.product_key, p.product_name, p.category,
        SUM(s.net_amount)    AS net_revenue,
        SUM(s.margin_amount) AS gross_margin
    FROM dw.fact_sales AS s
    INNER JOIN dw.dim_product AS p ON p.product_key = s.product_key
    GROUP BY p.product_key, p.product_name, p.category
),
running AS (
    SELECT
        product_key, product_name, category, net_revenue, gross_margin,
        SUM(net_revenue) OVER (ORDER BY net_revenue DESC, product_key
                               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_revenue,
        SUM(net_revenue) OVER ()                                                 AS total_revenue,
        ROW_NUMBER() OVER (ORDER BY net_revenue DESC, product_key)               AS revenue_rank
    FROM product_sales
)
SELECT
    product_key, product_name, category, revenue_rank, net_revenue, gross_margin,
    gross_margin / NULLIF(net_revenue, 0)  AS margin_pct,
    running_revenue / total_revenue        AS cumulative_share,
    CASE
        WHEN (running_revenue - net_revenue) / total_revenue < 0.80 THEN N'A'
        WHEN (running_revenue - net_revenue) / total_revenue < 0.95 THEN N'B'
        ELSE N'C'
    END                                    AS abc_class
FROM running;
GO
/* Recency, frequency and monetary scores at 31 December 2025. 5 is the best score. */
CREATE OR ALTER VIEW mart.v_customer_rfm AS
WITH base AS (
    SELECT
        s.customer_key,
        DATEDIFF(DAY, MAX(d.full_date), CAST('2025-12-31' AS DATE)) AS recency_days,
        COUNT(DISTINCT s.order_id)                                  AS frequency,
        SUM(s.net_amount)                                           AS monetary
    FROM dw.fact_sales AS s
    INNER JOIN dw.dim_date AS d ON d.date_key = s.date_key
    GROUP BY s.customer_key
),
scored AS (
    SELECT
        customer_key, recency_days, frequency, monetary,
        NTILE(5) OVER (ORDER BY recency_days DESC, customer_key)        AS r_score,
        CASE
            WHEN frequency = 1 THEN 1
            WHEN frequency = 2 THEN 2
            WHEN frequency = 3 THEN 3
            WHEN frequency <= 5 THEN 4
            ELSE 5
        END                                                             AS f_score,
        NTILE(5) OVER (ORDER BY monetary, customer_key)                 AS m_score
    FROM base
)
SELECT
    customer_key, recency_days, frequency, monetary, r_score, f_score, m_score,
    CASE
        WHEN r_score >= 4 AND f_score >= 4 THEN N'Champions'
        WHEN r_score >= 3 AND f_score >= 3 THEN N'Loyal'
        WHEN r_score >= 4 THEN N'Recent'
        WHEN f_score >= 3 THEN N'At risk'
        WHEN r_score <= 2 THEN N'Lost'
        ELSE N'Needs attention'
    END AS segment
FROM scored;
GO
/* Share of each first-order cohort that orders again, by number of months since the first order. */
CREATE OR ALTER VIEW mart.v_cohort_retention AS
WITH activity AS (
    SELECT DISTINCT
        c.customer_key,
        c.cohort_month,
        d.month_index - (YEAR(c.cohort_month) * 12 + MONTH(c.cohort_month)) AS months_since_first
    FROM dw.fact_order AS o
    INNER JOIN dw.dim_customer AS c ON c.customer_key = o.customer_key
    INNER JOIN dw.dim_date AS d ON d.date_key = o.date_key
    WHERE o.is_completed = 1
),
cohort_size AS (
    SELECT cohort_month, COUNT(*) AS customers
    FROM dw.dim_customer
    WHERE cohort_month IS NOT NULL
    GROUP BY cohort_month
)
SELECT
    a.cohort_month,
    a.months_since_first,
    z.customers                                                  AS cohort_customers,
    COUNT(DISTINCT a.customer_key)                               AS active_customers,
    CAST(COUNT(DISTINCT a.customer_key) AS DECIMAL(12, 4)) / z.customers AS retention_rate
FROM activity AS a
INNER JOIN cohort_size AS z ON z.cohort_month = a.cohort_month
GROUP BY a.cohort_month, a.months_since_first, z.customers;
GO
/* Delivery quality by carrier and region. Orders without a confirmed delivery date are left out of the rate. */
CREATE OR ALTER VIEW mart.v_delivery_performance AS
SELECT
    ca.carrier,
    g.region,
    COUNT(*)                                                          AS deliveries,
    SUM(o.is_on_time)                                                 AS on_time,
    CAST(SUM(o.is_on_time) AS DECIMAL(12, 4)) / COUNT(*)              AS on_time_rate,
    AVG(CASE WHEN o.days_late > 0 THEN CAST(o.days_late AS DECIMAL(12, 4)) END) AS avg_days_late_when_late,
    AVG(o.shipping_cost)                                              AS avg_shipping_cost
FROM dw.fact_order AS o
INNER JOIN dw.dim_carrier AS ca ON ca.carrier_key = o.carrier_key
INNER JOIN dw.dim_geography AS g ON g.geography_key = o.geography_key
WHERE o.is_completed = 1 AND o.is_on_time IS NOT NULL
GROUP BY ca.carrier, g.region;
GO
/* Does a late first delivery cost the second order?
   Only customers whose first order is at least 180 days old are counted, so everyone had the same time to return. */
CREATE OR ALTER VIEW mart.v_first_delivery_effect AS
WITH first_orders AS (
    SELECT o.customer_key, d.full_date AS first_date, o.is_on_time
    FROM dw.fact_order AS o
    INNER JOIN dw.dim_date AS d ON d.date_key = o.date_key
    WHERE o.order_sequence = 1
      AND o.is_on_time IS NOT NULL
      AND d.full_date <= DATEADD(DAY, -180, CAST('2025-12-31' AS DATE))
),
second_orders AS (
    SELECT o.customer_key, d.full_date AS second_date
    FROM dw.fact_order AS o
    INNER JOIN dw.dim_date AS d ON d.date_key = o.date_key
    WHERE o.order_sequence = 2
)
SELECT
    CASE WHEN f.is_on_time = 1 THEN N'First delivery on time' ELSE N'First delivery late' END AS first_delivery,
    COUNT(*) AS customers,
    SUM(CASE WHEN DATEDIFF(DAY, f.first_date, s.second_date) <= 180 THEN 1 ELSE 0 END) AS came_back_180d,
    CAST(SUM(CASE WHEN DATEDIFF(DAY, f.first_date, s.second_date) <= 180 THEN 1 ELSE 0 END) AS DECIMAL(12, 4))
        / COUNT(*) AS repeat_rate_180d
FROM first_orders AS f
LEFT JOIN second_orders AS s ON s.customer_key = f.customer_key
GROUP BY CASE WHEN f.is_on_time = 1 THEN N'First delivery on time' ELSE N'First delivery late' END;
GO
/* Return rate in units, by carrier and category. */
CREATE OR ALTER VIEW mart.v_return_rate AS
WITH sold AS (
    SELECT carrier_key, product_key, SUM(quantity) AS units_sold
    FROM dw.fact_sales
    GROUP BY carrier_key, product_key
),
returned AS (
    SELECT
        carrier_key, product_key,
        SUM(quantity)                                              AS units_returned,
        SUM(CASE WHEN reason = N'Damaged' THEN quantity ELSE 0 END) AS units_damaged,
        SUM(refund_amount)                                         AS refunds
    FROM dw.fact_return
    GROUP BY carrier_key, product_key
)
SELECT
    ca.carrier,
    p.category,
    SUM(s.units_sold)                                                             AS units_sold,
    COALESCE(SUM(r.units_returned), 0)                                            AS units_returned,
    COALESCE(SUM(r.units_damaged), 0)                                             AS units_damaged,
    COALESCE(SUM(r.refunds), 0)                                                   AS refunds,
    CAST(COALESCE(SUM(r.units_returned), 0) AS DECIMAL(12, 4)) / SUM(s.units_sold) AS return_rate
FROM sold AS s
INNER JOIN dw.dim_carrier AS ca ON ca.carrier_key = s.carrier_key
INNER JOIN dw.dim_product AS p ON p.product_key = s.product_key
LEFT JOIN returned AS r ON r.carrier_key = s.carrier_key AND r.product_key = s.product_key
GROUP BY ca.carrier, p.category;
GO
