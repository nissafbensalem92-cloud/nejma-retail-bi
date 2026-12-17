# Data cleaning log

| Problem in the raw files | Count | What the pipeline does |
| --- | ---: | --- |
| Repeated order lines | 192 | Keeps one row per order and line number |
| Repeated orders | 150 | Keeps one row per order number |
| Repeated customers | 108 | Keeps one row per customer number |
| Order dates written dd/mm/yyyy | 2,258 of 19,003 | Detects the slash and reads day first |
| Prices with a decimal comma | 3,849 | Replaces the comma before conversion |
| Spellings of the 24 governorates in the orders | 102 | One alias table maps them all |
| Quantity zero or negative | 77 | Rejected, with the reason |
| Product that does not exist | 33 | Rejected, with the reason |
| Delivery without a confirmed date | 71 | Kept, but left out of the on-time rate |

Check: 38,709 lines received = 38,407 kept + 110 rejected + 192 duplicates.

Rejected lines are not deleted. They are in `clean.rejected_order_lines`, so the business can correct them at the source.
