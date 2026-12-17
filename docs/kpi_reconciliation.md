# KPI reconciliation

The same KPI must give the same number everywhere. SQL values come from `sql/08_kpi_reference.sql`. The pandas values are recalculated from the raw files by `tests/reconcile.py`, which reads none of the tables built in SQL.

| Scope | KPI | SQL | pandas | Power BI |
| --- | --- | ---: | ---: | ---: |
| All data | Net revenue (TND) | 9,796,269.10 | 9,796,269.09 | |
| All data | Orders | 18,177 | 18,177 | |
| All data | Average order value (TND) | 538.94 | 538.94 | |
| All data | Gross margin | 42.28% | 42.28% | |
| All data | Discount rate | 5.02% | 5.02% | |
| All data | On-time rate | 84.28% | 84.28% | |
| All data | Return rate | 4.44% | 4.44% | |
| Year 2025 | Net revenue (TND) | 5,711,292.15 | 5,711,292.15 | |
| Year 2025 | Gross margin | 42.19% | 42.19% | |
| Q4 2025 | Net revenue (TND) | 1,424,229.75 | 1,424,229.75 | |
| Q4 2025 | Gross margin | 35.50% | 35.50% | |
| Grand Tunis | Net revenue (TND) | 3,625,987.26 | 3,625,987.26 | |
| Grand Tunis | On-time rate | 86.09% | 86.09% | |

**Power BI column:** to be filled in Power BI Desktop after the first refresh. On the *Overview* page, read the cards with no filter, then with Year = 2025, then with Region = Grand Tunis. A gap larger than rounding means that a filter or a definition differs.
