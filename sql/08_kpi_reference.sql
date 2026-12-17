/* 08 - Reference values for the Power BI measures
   Each DAX measure must return the same value under the same filter (see docs/kpi_reconciliation.md). */
USE NejmaRetail;
GO
WITH scopes AS (
    SELECT N'All data' AS scope_name, 20240101 AS date_from, 20251231 AS date_to, N'%' AS region
    UNION ALL SELECT N'Year 2025', 20250101, 20251231, N'%'
    UNION ALL SELECT N'Q4 2025', 20251001, 20251231, N'%'
    UNION ALL SELECT N'Region Grand Tunis', 20240101, 20251231, N'Grand Tunis'
),
sales AS (
    SELECT
        x.scope_name,
        SUM(s.net_amount)          AS net_revenue,
        SUM(s.margin_amount)       AS gross_margin,
        SUM(s.discount_amount)     AS discounts,
        SUM(s.gross_amount)        AS gross_revenue,
        SUM(s.quantity)            AS units,
        COUNT(DISTINCT s.order_id) AS orders
    FROM scopes AS x
    INNER JOIN dw.fact_sales AS s ON s.date_key BETWEEN x.date_from AND x.date_to
    INNER JOIN dw.dim_geography AS g ON g.geography_key = s.geography_key AND g.region LIKE x.region
    GROUP BY x.scope_name
),
delivery AS (
    SELECT
        x.scope_name,
        CAST(SUM(o.is_on_time) AS DECIMAL(12, 4)) / COUNT(o.is_on_time) AS on_time_rate
    FROM scopes AS x
    INNER JOIN dw.fact_order AS o ON o.date_key BETWEEN x.date_from AND x.date_to AND o.is_completed = 1
    INNER JOIN dw.dim_geography AS g ON g.geography_key = o.geography_key AND g.region LIKE x.region
    GROUP BY x.scope_name
),
returned AS (
    SELECT x.scope_name, SUM(r.quantity) AS units_returned
    FROM scopes AS x
    INNER JOIN dw.fact_return AS r ON r.date_key BETWEEN x.date_from AND x.date_to
    INNER JOIN dw.dim_geography AS g ON g.geography_key = r.geography_key AND g.region LIKE x.region
    GROUP BY x.scope_name
)
SELECT
    s.scope_name,
    CAST(s.net_revenue AS DECIMAL(14, 2))                              AS net_revenue,
    s.orders,
    CAST(s.net_revenue / s.orders AS DECIMAL(14, 2))                   AS average_order_value,
    CAST(100.0 * s.gross_margin / s.net_revenue AS DECIMAL(7, 2))      AS gross_margin_pct,
    CAST(100.0 * s.discounts / s.gross_revenue AS DECIMAL(7, 2))       AS discount_rate_pct,
    CAST(100.0 * d.on_time_rate AS DECIMAL(7, 2))                      AS on_time_rate_pct,
    CAST(100.0 * r.units_returned / s.units AS DECIMAL(7, 2))          AS return_rate_pct
FROM sales AS s
INNER JOIN delivery AS d ON d.scope_name = s.scope_name
INNER JOIN returned AS r ON r.scope_name = s.scope_name
ORDER BY s.scope_name;
GO
SELECT
    d.year_no,
    CAST(SUM(t.revenue_target) AS DECIMAL(14, 2)) AS revenue_target
FROM dw.fact_target AS t
INNER JOIN dw.dim_date AS d ON d.date_key = t.date_key
GROUP BY d.year_no
ORDER BY d.year_no;
GO
