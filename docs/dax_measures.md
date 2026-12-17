# DAX measures

All measures live in the `_Measures` table of the semantic model. Expected values: [kpi_reconciliation.md](kpi_reconciliation.md).

## Revenue and margin

**Net Revenue**: Sales after discount, in TND. Cancelled orders are not in the fact table.

```dax
Net Revenue = SUM ( fact_sales[net_amount] )
```

**Gross Margin**: Net revenue minus product cost.

```dax
Gross Margin = SUM ( fact_sales[margin_amount] )
```

**Gross Margin %**: Share of net revenue left after product cost.

```dax
Gross Margin % = DIVIDE ( [Gross Margin], [Net Revenue] )
```

**Orders**: Completed orders with at least one valid line.

```dax
Orders = DISTINCTCOUNT ( fact_sales[order_id] )
```

**Units Sold**: Units on completed orders.

```dax
Units Sold = SUM ( fact_sales[quantity] )
```

**Average Order Value**: Net revenue per completed order.

```dax
Average Order Value = DIVIDE ( [Net Revenue], [Orders] )
```

**Discount Rate**: Discounts given, as a share of sales at full price.

```dax
Discount Rate = DIVIDE ( SUM ( fact_sales[discount_amount] ), SUM ( fact_sales[gross_amount] ) )
```

## Comparison and target

**Net Revenue LY**: Net revenue of the same period one year earlier.

```dax
Net Revenue LY = CALCULATE ( [Net Revenue], SAMEPERIODLASTYEAR ( dim_date[full_date] ) )
```

**Revenue YoY %**: Change against the same period last year. Blank when last year has no data, and blank on a total over several years, where the comparison means nothing.

```dax
Revenue YoY % =
VAR LastYear = [Net Revenue LY]
RETURN
    IF (
        HASONEVALUE ( dim_date[year_no] ) && NOT ISBLANK ( LastYear ),
        DIVIDE ( [Net Revenue] - LastYear, LastYear )
    )
```

**Gross Margin % LY**: Margin rate of the same period one year earlier.

```dax
Gross Margin % LY = CALCULATE ( [Gross Margin %], SAMEPERIODLASTYEAR ( dim_date[full_date] ) )
```

**Margin Change (pts)**: Change of the margin rate in percentage points. Blank on a total over several years.

```dax
Margin Change (pts) =
VAR LastYear = [Gross Margin % LY]
RETURN
    IF (
        HASONEVALUE ( dim_date[year_no] ) && NOT ISBLANK ( LastYear ),
        ( [Gross Margin %] - LastYear ) * 100
    )
```

**Net Revenue YTD**: Running total since 1 January.

```dax
Net Revenue YTD = TOTALYTD ( [Net Revenue], dim_date[full_date] )
```

**Revenue Target**: Monthly plan per category. TREATAS passes the category filter, because targets have no product.

```dax
Revenue Target =
CALCULATE (
    SUM ( fact_target[revenue_target] ),
    TREATAS ( VALUES ( dim_product[category] ), fact_target[category] )
)
```

**Target Attainment**: Net revenue divided by the plan. Blank under a region, channel or carrier filter: the plan exists only by month and category.

```dax
Target Attainment =
IF (
    NOT ( ISCROSSFILTERED ( dim_geography ) || ISCROSSFILTERED ( dim_channel ) || ISCROSSFILTERED ( dim_carrier ) ),
    DIVIDE ( [Net Revenue], [Revenue Target] )
)
```

## Delivery and returns

**On-Time Rate**: Share of confirmed deliveries that arrived on or before the promised day. COUNT ignores blanks.

```dax
On-Time Rate = DIVIDE ( SUM ( fact_order[is_on_time] ), COUNT ( fact_order[is_on_time] ) )
```

**Late Deliveries**: Confirmed deliveries that arrived after the promised day.

```dax
Late Deliveries = COUNT ( fact_order[is_on_time] ) - SUM ( fact_order[is_on_time] )
```

**Units Returned**: Units sent back, dated by the original order.

```dax
Units Returned = SUM ( fact_return[quantity] )
```

**Return Rate**: Units returned divided by units sold.

```dax
Return Rate = DIVIDE ( [Units Returned], [Units Sold] )
```

**Refunds**: Value refunded to customers.

```dax
Refunds = SUM ( fact_return[refund_amount] )
```

## Customers

**Customers**: Customers with at least one completed order.

```dax
Customers = DISTINCTCOUNT ( fact_sales[customer_key] )
```

**Repeat Customer Rate**: Share of customers with two or more orders in the period shown.

```dax
Repeat Customer Rate =
VAR Buyers =
    ADDCOLUMNS ( VALUES ( fact_sales[customer_key] ), "@Orders", [Orders] )
RETURN
    DIVIDE ( COUNTROWS ( FILTER ( Buyers, [@Orders] >= 2 ) ), COUNTROWS ( Buyers ) )
```
