# Verification

## Done without SQL Server (17 December 2026)

- Every script was parsed as T-SQL, translated to DuckDB and executed in order. The 14 quality tests pass.
- The KPIs were recalculated from the raw files with pandas: 28 of 28 values are identical.
- The scripts were parsed with the strict T-SQL grammar of sqlfluff: 0 errors.
- The Power BI report files were validated against the JSON schemas published by Microsoft: 0 errors. Every field used in a visual or a measure exists in the model.

## Still to confirm on Windows

- **Run on SQL Server:** `scripts/run_all.ps1` writes the result in `logs/run_summary.log`.
- **Refresh in Power BI Desktop:** compare the cards with [kpi_reconciliation.md](kpi_reconciliation.md).

DuckDB and SQL Server agree on the logic used here, but a translated run is not a run on SQL Server.

## Run on 17 December 2026, on the owner's computer

- **SQL Server 2025 Express:** the scripts ran in order and 14 of 14 quality tests passed.
- **Power BI Desktop:** the report was opened, refreshed from SQL Server, and every page was viewed. The cards match the SQL values (headline value: 9,796,269).
- **Not tested in Power BI:** behaviour of blank values in every slicer combination.
