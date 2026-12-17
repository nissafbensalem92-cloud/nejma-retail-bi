"""Second opinion on the KPIs.

Recomputes every KPI from the raw CSV files with pandas, without reading a single table built by
the SQL scripts, then compares the result with sql/08_kpi_reference.sql (executed by run_local.py).

Usage: python tests/reconcile.py
"""
import sys
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).parent))
import run_local  # noqa: E402

RAW = run_local.ROOT / "data" / "raw"
GRAND_TUNIS = {"tunis", "ariana", "l'ariana", "ben arous", "manouba", "la manouba"}


def raw(name):
    return pd.read_csv(RAW / f"{name}.csv", sep=";", dtype=str, keep_default_na=False)


def dec(s):
    return pd.to_numeric(s.str.replace(",", "."))


def independent_kpis() -> pd.DataFrame:
    orders = raw("orders").drop_duplicates("order_id")
    slash = orders.order_date.str.contains("/")
    orders["date"] = pd.to_datetime(orders.order_date.where(~slash), format="%Y-%m-%d").fillna(
        pd.to_datetime(orders.order_date.where(slash), format="%d/%m/%Y"))
    key = orders.governorate.str.strip().str.replace("-", " ").str.replace("  ", " ").str.lower()
    orders["tunis_region"] = key.isin(GRAND_TUNIS)
    orders = orders[orders.status == "Completed"]

    lines = raw("order_lines").drop_duplicates(["order_id", "line_no"])
    products = raw("products")
    lines = lines.merge(products[["product_id", "unit_cost"]], on="product_id")      # drops unknown products
    lines["qty"] = lines.quantity.astype(int)
    lines = lines[lines.qty > 0].merge(orders[["order_id", "date", "tunis_region"]], on="order_id")
    lines["gross"] = lines.qty * dec(lines.unit_price)
    lines["disc"] = (lines.gross * dec(lines.discount_pct) / 100).round(3)
    lines["net"] = lines.gross - lines.disc
    lines["margin"] = lines.net - lines.qty * dec(lines.unit_cost)

    ships = raw("shipments").merge(orders[["order_id", "date", "tunis_region"]], on="order_id")
    ships = ships[ships.delivered_date != ""]
    ships["ok"] = ships.delivered_date <= ships.promised_date
    rets = raw("returns").merge(lines[["order_id", "line_no", "date", "tunis_region"]], on=["order_id", "line_no"])
    rets["q"] = rets.quantity.astype(int)

    scopes = {
        "All data": lambda d: d.date.notna(),
        "Year 2025": lambda d: d.date.dt.year == 2025,
        "Q4 2025": lambda d: (d.date.dt.year == 2025) & (d.date.dt.quarter == 4),
        "Region Grand Tunis": lambda d: d.tunis_region,
    }
    rows = []
    for name, f in scopes.items():
        s, h, r = lines[f(lines)], ships[f(ships)], rets[f(rets)]
        n = s.order_id.nunique()
        rows.append(dict(scope_name=name, net_revenue=s.net.sum(), orders=n, average_order_value=s.net.sum() / n,
                         gross_margin_pct=100 * s.margin.sum() / s.net.sum(), discount_rate_pct=100 * s.disc.sum() / s.gross.sum(),
                         on_time_rate_pct=100 * h.ok.mean(), return_rate_pct=100 * r.q.sum() / s.qty.sum()))
    return pd.DataFrame(rows).set_index("scope_name").sort_index()


def main():
    con = run_local.run(show=False)
    import sqlglot
    batch = [b for b in run_local.batches((run_local.ROOT / "sql/08_kpi_reference.sql").read_text(encoding="utf-8-sig")) if "scopes" in b][0]
    sql = con.execute(sqlglot.transpile(batch, read="tsql", write="duckdb")[0]).df().set_index("scope_name").sort_index().astype(float)
    py = independent_kpis()
    worst = 0.0
    for scope in sql.index:
        for kpi in sql.columns:
            a, b = sql.loc[scope, kpi], float(py.loc[scope, kpi])
            rel = abs(a - b) / max(abs(b), 1e-9)
            tol = 0.006 if kpi.endswith("_pct") or kpi == "average_order_value" else 0.02 + abs(b) * 1e-9
            ok = abs(a - b) <= tol
            worst = max(worst, rel)
            print(f"{scope:<20}{kpi:<22}{a:>16,.2f}{b:>16,.2f}  {'same' if ok else 'DIFFERENT'}")
            if not ok:
                sys.exit(1)
    print(f"\n{sql.size} values compared, all the same (largest relative gap {worst:.1e})")
    return con


if __name__ == "__main__":
    main()
