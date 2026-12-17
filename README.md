# Nejma Retail BI: is this growth profitable?

A complete Business Intelligence project for **Nejma Home**, a fictional Tunisian home-goods retailer: messy raw files, a T-SQL pipeline, a star schema, tested KPIs and a Power BI report.

**The data is simulated (synthetic).** It is produced by a seeded script ([`scripts/generate_data.py`](scripts/generate_data.py)) that also plants realistic problems: duplicates, mixed date formats, decimal commas, 102 spellings of 24 governorates. The patterns below were built into the data so that the analysis has something to find.

![Web version of the dashboard](docs/images/dashboard-web.png)

*Web version of the dashboard, published on the [portfolio](https://nissafbensalem92-cloud.github.io/en/projects/nejma.html).*

## What the analysis shows

| Question | Answer |
| --- | --- |
| Did the business grow? | Net revenue rose 39.8% in 2025, from 4.08 M to 5.71 M TND, and reached 98.0% of the plan. |
| Did profit follow? | Not in Q4. Revenue rose 2.6% against Q4 2024, but gross margin fell 14.4% and the margin rate dropped from 42.6% to 35.5%. |
| Why? | From 10 November to 31 December, furniture and lighting were sold with 25 to 40% off. Against the same weeks of 2024, units rose 39%, revenue 3%, and margin fell 56%. |
| What hurts delivery? | Carrier C handles 23% of deliveries and 49% of the late ones. It is on time 67% of the time, against 93% for Carrier A. |
| What drives returns? | Furniture shipped by Carrier C comes back at 18.8%, against 4.9% with Carrier A. Most of it is damaged. |
| Does lateness cost customers? | After a late first delivery, 41.5% of customers order again within 180 days. After one on time, 53.5% do. |

**Recommendations:** cap furniture discounts at a level that protects margin; move furniture and lighting away from Carrier C first; give priority to on-time delivery of first orders.

## How it works

```text
7 CSV files -> stg (raw text) -> clean (typed, de-duplicated) -> dw (star schema) -> mart (views) -> Power BI
                                      |                              |
                                rejected rows                  14 quality tests
                                with a reason                  28 KPI values checked twice
```

| Folder | Content |
| --- | --- |
| [`data/raw`](data/raw) | The generated files, as messy as a real export |
| [`sql`](sql) | 9 scripts, run in order: database, staging, cleaning, dimensions, facts, views, tests, questions, KPI reference |
| [`powerbi`](powerbi) | Power BI project (`NejmaRetail.pbip`): 3 pages, 21 DAX measures |
| [`tests`](tests) | Local run of the pipeline and an independent recalculation of the KPIs |
| [`docs`](docs) | Data model, cleaning log, measures, KPI reconciliation, limitations |

## Run it

You need Windows, SQL Server (Express is enough), `sqlcmd` and Power BI Desktop.

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\run_all.ps1
```

The script creates the `NejmaRetail` database, loads the files, builds every layer, runs the tests and writes one log per step in `logs\`. Then open `powerbi\NejmaRetail.pbip` and select **Refresh**. If your server is not `localhost\SQLEXPRESS`, change it in *Transform data > Edit parameters*.

Without SQL Server, the same scripts can be checked on any computer:

```bash
pip install -r requirements.txt
python tests/run_local.py     # translates the T-SQL to DuckDB and runs it
python tests/reconcile.py     # recalculates the KPIs from the raw files with pandas
```

## Verification status

| Check | Result |
| --- | --- |
| Pipeline logic, T-SQL translated to DuckDB | All scripts run, 14 of 14 quality tests pass |
| KPIs, SQL against an independent pandas calculation | 28 of 28 values identical |
| T-SQL syntax, strict parser (sqlfluff) | 0 errors |
| Power BI files, Microsoft JSON schemas | 0 errors |
| Run on SQL Server 2025 Express (17 December 2026) | 14 of 14 quality tests pass, see [`docs/verification.md`](docs/verification.md) |
| Report opened in Power BI Desktop and refreshed from SQL Server (17 December 2026) | Every page viewed; cards match the SQL values (9,796,269 TND, 98.6%, 42.3%, 84.3%, 4.4%; differences of at most 0.06 TND come from decimal rounding) |

## Author

Nissaf Ben Salem, Business Computing student at ESPRIT School of Business, Tunis.
[LinkedIn](https://www.linkedin.com/in/nissaf-bensalem-450021281/) | [GitHub](https://github.com/nissafbensalem92-cloud)
