/* 06 - Data quality tests
   Each test returns the number of rows that break a rule. Any number above 0 stops the run. */
USE NejmaRetail;
GO
DROP TABLE IF EXISTS mart.quality_test_result;
CREATE TABLE mart.quality_test_result (
    test_name   NVARCHAR(200) NOT NULL PRIMARY KEY,
    broken_rows INT           NOT NULL
);
GO
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'Order lines: received = kept + rejected + duplicates',
       ABS((SELECT COUNT(*) FROM stg.order_lines)
           - (SELECT COUNT(*) FROM clean.order_lines)
           - (SELECT COUNT(*) FROM clean.rejected_order_lines)
           - (SELECT COUNT(*) - COUNT(DISTINCT CONCAT(order_id, N'-', line_no)) FROM stg.order_lines));
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'Orders: every distinct order id received is in fact_order',
       ABS((SELECT COUNT(DISTINCT order_id) FROM stg.orders) - (SELECT COUNT(*) FROM dw.fact_order));
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'Customers: every distinct customer id received is in dim_customer',
       ABS((SELECT COUNT(DISTINCT customer_id) FROM stg.customers) - (SELECT COUNT(*) FROM dw.dim_customer));
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'Orders: every date, channel and governorate was understood', COUNT(*)
FROM clean.orders
WHERE order_date IS NULL OR channel IS NULL OR governorate IS NULL;
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'Customers: every governorate was understood', COUNT(*)
FROM clean.customers
WHERE governorate IS NULL OR signup_date IS NULL;
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'Calendar: 731 days without a gap', ABS(731 - COUNT(*)) + ABS(730 - DATEDIFF(DAY, MIN(full_date), MAX(full_date)))
FROM dw.dim_date;
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'Sales: net = gross - discount and margin = net - cost', COUNT(*)
FROM dw.fact_sales
WHERE net_amount <> gross_amount - discount_amount OR margin_amount <> net_amount - cost_amount;
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'Sales: quantities are positive and discounts are between 0 and 100', COUNT(*)
FROM dw.fact_sales
WHERE quantity <= 0 OR discount_pct < 0 OR discount_pct > 100;
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'Sales: no line belongs to a cancelled order', COUNT(*)
FROM dw.fact_sales AS s
INNER JOIN dw.fact_order AS o ON o.order_id = s.order_id
WHERE o.is_completed = 0;
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'Returns: never more units than were sold', COUNT(*)
FROM dw.fact_return AS r
INNER JOIN dw.fact_sales AS s ON s.order_id = r.order_id AND s.line_no = r.line_no
WHERE r.quantity > s.quantity OR r.refund_amount > s.net_amount;
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'Returns: the ones left out all point to rejected lines',
       ABS((SELECT COUNT(*) FROM clean.returns) - (SELECT COUNT(*) FROM dw.fact_return)
           - (SELECT COUNT(*)
              FROM clean.returns AS r
              INNER JOIN clean.rejected_order_lines AS x ON x.order_id = r.order_id AND x.line_no = r.line_no));
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'Orders: each customer has exactly one first order', COUNT(*)
FROM (
    SELECT customer_key
    FROM dw.fact_order
    WHERE order_sequence = 1
    GROUP BY customer_key
    HAVING COUNT(*) > 1
) AS x;
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'Monthly view: total equals the fact table',
       CAST(ABS((SELECT SUM(net_revenue) FROM mart.v_monthly_performance) - (SELECT SUM(net_amount) FROM dw.fact_sales)) AS INT);
INSERT INTO mart.quality_test_result (test_name, broken_rows)
SELECT N'RFM view: every buyer gets exactly one segment',
       ABS((SELECT COUNT(*) FROM mart.v_customer_rfm) - (SELECT COUNT(DISTINCT customer_key) FROM dw.fact_sales));
GO
SELECT test_name, broken_rows, CASE WHEN broken_rows = 0 THEN N'passed' ELSE N'FAILED' END AS result
FROM mart.quality_test_result
ORDER BY broken_rows DESC, test_name;
GO
IF EXISTS (SELECT 1 FROM mart.quality_test_result WHERE broken_rows > 0)
    THROW 50001, N'At least one data quality test failed. See mart.quality_test_result.', 1;
GO
