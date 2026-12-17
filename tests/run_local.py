"""Run the T-SQL scripts without SQL Server.

Each script is parsed as T-SQL by sqlglot, translated to DuckDB and executed in order.
This checks the logic of the pipeline on any machine. It is not a substitute for a run on
SQL Server itself: use scripts/run_all.ps1 for that.

Usage: python tests/run_local.py      (pip install duckdb sqlglot pandas)
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

import duckdb
import sqlglot

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = ["01_staging", "02_clean", "03_dimensions", "04_facts", "05_mart_views", "06_quality_tests", "07_business_questions", "08_kpi_reference"]
SKIP = re.compile(r"^\s*(USE\b|IF\b|CREATE INDEX\b)", re.I)


def batches(sql: str):
    for part in re.split(r"^\s*GO\s*$", sql, flags=re.M | re.I):
        text = re.sub(r"/\*.*?\*/", "", part, flags=re.S)
        text = re.sub(r"--[^\n]*", "", text).strip()
        if text:
            yield text


def run(db: str = ":memory:", show: bool = True):
    con = duckdb.connect(db)
    for schema in ("stg", "clean", "dw", "mart"):
        con.execute(f"CREATE SCHEMA IF NOT EXISTS {schema}")
    count, answers = 0, []
    for name in SCRIPTS:
        if name == "02_clean":                       # same job as scripts/load_raw.ps1
            for table in ("customers", "products", "orders", "order_lines", "shipments", "returns", "targets"):
                path = (ROOT / "data" / "raw" / f"{table}.csv").as_posix()
                con.execute(f"INSERT INTO stg.{table} SELECT * FROM read_csv('{path}', delim=';', header=true, all_varchar=true)")
                con.execute(f"UPDATE stg.{table} SET " + ", ".join(
                    f"{c[0]} = COALESCE({c[0]}, '')" for c in con.execute(f"DESCRIBE stg.{table}").fetchall()))
        for batch in batches((ROOT / "sql" / f"{name}.sql").read_text(encoding="utf-8-sig")):
            if SKIP.match(batch):
                continue
            for stmt in sqlglot.parse(batch, read="tsql", error_level=sqlglot.ErrorLevel.RAISE):
                if stmt is None:
                    continue
                target = stmt.sql(dialect="duckdb")
                if isinstance(stmt, sqlglot.exp.Create) and stmt.kind == "TABLE":
                    target = target.replace(" NULLS FIRST", "")   # sort hint that DuckDB refuses in a key
                try:
                    result = con.execute(target)
                except Exception as exc:
                    print(f"\n{name}: {exc}\n--- translated SQL ---\n{target[:1500]}")
                    sys.exit(1)
                count += 1
                if isinstance(stmt, (sqlglot.exp.Select,)) and name.startswith(("06", "07", "08")):
                    answers.append((name, result.df()))
    if show:
        print(f"{count} statements executed")
        for name, df in answers:
            print(f"\n[{name}]")
            print(df.to_string(index=False))
    failed = con.execute("SELECT COUNT(*) FROM mart.quality_test_result WHERE broken_rows > 0").fetchone()[0]
    if failed:
        print(f"\n{failed} quality test(s) failed")
        sys.exit(1)
    return con


if __name__ == "__main__":
    run()
