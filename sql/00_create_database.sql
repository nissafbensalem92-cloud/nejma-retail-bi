/* 00 - Database and schemas
   Run every script in order through scripts/run_all.ps1, or one by one in SSMS.
   The collation is set explicitly so that text comparison behaves the same on every server. */
USE master;
GO
IF DB_ID(N'NejmaRetail') IS NULL
    CREATE DATABASE NejmaRetail COLLATE Latin1_General_100_CI_AS;
GO
USE NejmaRetail;
GO
IF SCHEMA_ID(N'stg')   IS NULL EXEC (N'CREATE SCHEMA stg');    -- raw text, exactly as received
GO
IF SCHEMA_ID(N'clean') IS NULL EXEC (N'CREATE SCHEMA clean');  -- typed, de-duplicated, standardised
GO
IF SCHEMA_ID(N'dw')    IS NULL EXEC (N'CREATE SCHEMA dw');     -- star schema
GO
IF SCHEMA_ID(N'mart')  IS NULL EXEC (N'CREATE SCHEMA mart');   -- analysis views
GO
