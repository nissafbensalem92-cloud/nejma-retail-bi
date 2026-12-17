/* 01 - Staging tables
   Every column is text. Loading never fails on a bad value: bad values are found and
   counted in step 02 instead of being lost here. */
USE NejmaRetail;
GO
DROP TABLE IF EXISTS stg.customers;
DROP TABLE IF EXISTS stg.products;
DROP TABLE IF EXISTS stg.orders;
DROP TABLE IF EXISTS stg.order_lines;
DROP TABLE IF EXISTS stg.shipments;
DROP TABLE IF EXISTS stg.returns;
DROP TABLE IF EXISTS stg.targets;
GO
CREATE TABLE stg.customers (
    customer_id NVARCHAR(50), signup_date NVARCHAR(50), governorate NVARCHAR(100),
    customer_type NVARCHAR(50), email_opt_in NVARCHAR(20)
);
CREATE TABLE stg.products (
    product_id NVARCHAR(50), product_name NVARCHAR(200), category NVARCHAR(100),
    subcategory NVARCHAR(100), unit_cost NVARCHAR(50), list_price NVARCHAR(50)
);
CREATE TABLE stg.orders (
    order_id NVARCHAR(50), customer_id NVARCHAR(50), order_date NVARCHAR(50), channel NVARCHAR(50),
    payment_method NVARCHAR(50), governorate NVARCHAR(100), status NVARCHAR(50)
);
CREATE TABLE stg.order_lines (
    order_id NVARCHAR(50), line_no NVARCHAR(50), product_id NVARCHAR(50),
    quantity NVARCHAR(50), unit_price NVARCHAR(50), discount_pct NVARCHAR(50)
);
CREATE TABLE stg.shipments (
    order_id NVARCHAR(50), carrier NVARCHAR(50), shipped_date NVARCHAR(50), promised_date NVARCHAR(50),
    delivered_date NVARCHAR(50), shipping_cost NVARCHAR(50)
);
CREATE TABLE stg.returns (
    return_id NVARCHAR(50), order_id NVARCHAR(50), line_no NVARCHAR(50), return_date NVARCHAR(50),
    quantity NVARCHAR(50), reason NVARCHAR(100)
);
CREATE TABLE stg.targets (
    month_start NVARCHAR(50), category NVARCHAR(100), revenue_target NVARCHAR(50)
);
GO
/* The files are loaded by scripts/load_raw.ps1 (SqlBulkCopy).
   BULK INSERT is avoided on purpose: it makes the SQL Server service read the files, and the
   service account has no access to a personal folder such as the Desktop. */
