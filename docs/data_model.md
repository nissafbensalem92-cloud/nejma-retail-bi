# Data model

A star schema: facts hold events and amounts, dimensions hold the words used to filter them.

```mermaid
erDiagram
    dim_date      ||--o{ fact_sales  : date_key
    dim_product   ||--o{ fact_sales  : product_key
    dim_customer  ||--o{ fact_sales  : customer_key
    dim_geography ||--o{ fact_sales  : geography_key
    dim_channel   ||--o{ fact_sales  : channel_key
    dim_carrier   ||--o{ fact_sales  : carrier_key
    dim_date      ||--o{ fact_order  : date_key
    dim_customer  ||--o{ fact_order  : customer_key
    dim_carrier   ||--o{ fact_order  : carrier_key
    dim_date      ||--o{ fact_return : date_key
    dim_product   ||--o{ fact_return : product_key
    dim_date      ||--o{ fact_target : date_key
```

| Table | One row is | Rows |
| --- | --- | ---: |
| `dw.fact_sales` | one accepted line of a completed order | 37,094 |
| `dw.fact_order` | one order, completed or cancelled, with its delivery | 18,853 |
| `dw.fact_return` | one return | 2,002 |
| `dw.fact_target` | one month and category of the plan | 144 |
| `dw.dim_customer` | one customer | 9,000 |
| `dw.dim_product` | one product | 120 |
| `dw.dim_date` | one day, 2024 and 2025 | 731 |
| `dw.dim_geography` | one governorate and its region | 24 |

## Choices worth explaining

- **Two facts for sales.** Delivery belongs to the order, price belongs to the line. Mixing both in one table would repeat the shipping cost on every line.
- **The carrier is also on the sales lines.** Without it, a return rate by carrier would have no denominator.
- **Returns use the date of the original order.** A return rate then compares units sold and units returned from the same orders. The real return date is kept in `return_date`.
- **Cancelled orders stay in `fact_order` but never reach `fact_sales`.** Revenue needs no filter, and the cancellation rate is still available.
- **Targets have no product key.** They exist per category, so the DAX measure passes the filter with `TREATAS`.
