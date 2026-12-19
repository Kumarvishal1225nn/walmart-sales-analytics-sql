"""
Step 2 - Execute every KPI query in sql/03 and sql/04 and save each result to outputs/<name>.csv
Run:  python src/02_run_analysis.py
"""
import sqlite3
import time
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "outputs"
con = sqlite3.connect(ROOT / "data" / "walmart.db")
log = []
for f in ["03_track_a_store_performance.sql", "04_track_b_transactions.sql"]:
    for block in (ROOT / "sql" / f).read_text().split("-- @@ ")[1:]:
        name, sql = block.split("\n", 1)
        t0 = time.time()
        df = pd.read_sql(sql, con)
        df.to_csv(OUT / f"{name.strip()}.csv", index=False)
        log.append({"query": name.strip(), "rows": len(df), "seconds": round(time.time() - t0, 2)})
        print(f"\n--- {name.strip()}  ({len(df)} rows)")
        print(df.head(12).to_string(index=False))
pd.DataFrame(log).to_csv(OUT / "_query_log.csv", index=False)
con.close()
