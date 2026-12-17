/* 07 - Questions the management team would ask, answered in SQL */
USE NejmaRetail;
GO
-- Q1. How did 2025 compare with 2024?
SELECT
    d.year_no,
    COUNT(DISTINCT s.order_id)                                  AS orders,
    SUM(s.net_amount)                                           AS net_revenue,
    SUM(s.margin_amount)                                        AS gross_margin,
    SUM(s.margin_amount) / SUM(s.net_amount)                    AS margin_pct,
    SUM(s.net_amount) / COUNT(DISTINCT s.order_id)              AS average_order_value
FROM dw.fact_sales AS s
INNER JOIN dw.dim_date AS d ON d.date_key = s.date_key
GROUP BY d.year_no
ORDER BY d.year_no;
GO
-- Q2. Q4 grew in revenue. Did it grow in profit?
SELECT
    d.year_no,
    d.quarter_no,
    SUM(s.net_amount)                             AS net_revenue,
    SUM(s.margin_amount)                          AS gross_margin,
    SUM(s.margin_amount) / SUM(s.net_amount)      AS margin_pct,
    SUM(s.discount_amount) / SUM(s.gross_amount)  AS discount_rate
FROM dw.fact_sales AS s
INNER JOIN dw.dim_date AS d ON d.date_key = s.date_key
GROUP BY d.year_no, d.quarter_no
ORDER BY d.year_no, d.quarter_no;
GO
-- Q3. Which categories carried the campaign discount?
SELECT
    p.category,
    SUM(CASE WHEN d.period_tag = N'Q4 2025 campaign' THEN s.margin_amount END)
        / SUM(CASE WHEN d.period_tag = N'Q4 2025 campaign' THEN s.net_amount END) AS margin_pct_campaign,
    SUM(CASE WHEN d.period_tag <> N'Q4 2025 campaign' AND d.year_no = 2025 THEN s.margin_amount END)
        / SUM(CASE WHEN d.period_tag <> N'Q4 2025 campaign' AND d.year_no = 2025 THEN s.net_amount END) AS margin_pct_rest_of_2025
FROM dw.fact_sales AS s
INNER JOIN dw.dim_date AS d ON d.date_key = s.date_key
INNER JOIN dw.dim_product AS p ON p.product_key = s.product_key
GROUP BY p.category
ORDER BY margin_pct_campaign;
GO
-- Q3b. Same weeks, one year apart: what did the discount do to furniture and lighting?
SELECT
    d.year_no,
    SUM(s.quantity)         AS units,
    SUM(s.discount_amount)  AS discounts,
    SUM(s.net_amount)       AS net_revenue,
    SUM(s.margin_amount)    AS gross_margin
FROM dw.fact_sales AS s
INNER JOIN dw.dim_date AS d ON d.date_key = s.date_key
INNER JOIN dw.dim_product AS p ON p.product_key = s.product_key
WHERE p.category IN (N'Furniture', N'Lighting')
  AND d.month_no * 100 + d.day_no BETWEEN 1110 AND 1231
GROUP BY d.year_no
ORDER BY d.year_no;
GO
-- Q4. Which carrier is late, and where?
SELECT carrier, region, deliveries, on_time_rate, avg_days_late_when_late
FROM mart.v_delivery_performance
ORDER BY on_time_rate;
GO
-- Q5. What does a late first delivery cost?
SELECT first_delivery, customers, came_back_180d, repeat_rate_180d
FROM mart.v_first_delivery_effect
ORDER BY first_delivery;
GO
-- Q6. Where do returns come from?
SELECT carrier, category, units_sold, units_returned, units_damaged, return_rate, refunds
FROM mart.v_return_rate
WHERE units_sold >= 200
ORDER BY return_rate DESC;
GO
-- Q7. Which customers should the team call first?
SELECT
    segment,
    COUNT(*)           AS customers,
    SUM(monetary)      AS net_revenue,
    CAST(AVG(CAST(recency_days AS DECIMAL(10, 2))) AS DECIMAL(10, 1)) AS avg_recency_days
FROM mart.v_customer_rfm
GROUP BY segment
ORDER BY net_revenue DESC;
GO
