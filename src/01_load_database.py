"""
Step 1 - Load raw CSVs into the SQLite database (data/walmart.db) and run data-quality checks.
Run:  python src/01_load_database.py
"""
import sqlite3
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
RAW, OUT = ROOT / "raw", ROOT / "outputs"
OUT.mkdir(exist_ok=True)
DB = ROOT / "data" / "walmart.db"
DB.parent.mkdir(exist_ok=True)
if DB.exists():
    DB.unlink()
con = sqlite3.connect(DB)
con.executescript((ROOT / "sql" / "01_schema.sql").read_text())

# ---- stores.csv uses old Mac line endings (\r only) -> normalise
txt = (RAW / "stores.csv").read_bytes().replace(b"\r\n", b"\n").replace(b"\r", b"\n").decode()
stores = pd.read_csv(pd.io.common.StringIO(txt)).rename(columns={"Store": "store_id", "Type": "store_type", "Size": "size_sqft"})
stores.to_sql("stores", con, if_exists="append", index=False)

ws = pd.read_csv(RAW / "train.csv").rename(columns={"Store": "store_id", "Dept": "dept_id", "Date": "week_date",
                                                     "Weekly_Sales": "weekly_sales", "IsHoliday": "is_holiday"})
ws["is_holiday"] = ws.is_holiday.astype(int)
ws.to_sql("weekly_sales", con, if_exists="append", index=False, chunksize=50000)

ft = pd.read_csv(RAW / "features.csv")
ft.columns = ["store_id", "week_date", "temperature_f", "fuel_price", "markdown1", "markdown2", "markdown3",
              "markdown4", "markdown5", "cpi", "unemployment", "is_holiday"]
ft["is_holiday"] = ft.is_holiday.astype(int)
ft.to_sql("store_features", con, if_exists="append", index=False)

hol = {"2010-02-12": "Super Bowl", "2011-02-11": "Super Bowl", "2012-02-10": "Super Bowl",
       "2010-09-10": "Labor Day", "2011-09-09": "Labor Day", "2012-09-07": "Labor Day",
       "2010-11-26": "Thanksgiving", "2011-11-25": "Thanksgiving",
       "2010-12-31": "Christmas", "2011-12-30": "Christmas"}
pd.DataFrame(hol.items(), columns=["week_date", "holiday_name"]).to_sql("holidays", con, if_exists="append", index=False)

tx = pd.read_csv(RAW / "supermarket.csv")
tx.columns = ["invoice_id", "branch", "city", "customer_type", "gender", "product_line", "unit_price", "quantity",
              "tax_5pct", "total", "txn_date", "txn_time", "payment", "cogs", "gross_margin_pct", "gross_income", "rating"]
d = pd.to_datetime(tx.txn_date)
tx["month_name"] = d.dt.strftime("%B")
tx["day_name"] = d.dt.day_name()
hr = pd.to_datetime(tx.txn_time, format="%H:%M:%S").dt.hour
tx["time_of_day"] = pd.cut(hr, [0, 12, 16, 24], right=False, labels=["Morning", "Afternoon", "Evening"]).astype(str)
tx.to_sql("transactions", con, if_exists="append", index=False)
con.commit()

# ---- data-quality checks (SQL)
blocks = (ROOT / "sql" / "02_data_quality.sql").read_text().split("-- @@ ")[1:]
res = []
for b in blocks:
    name, sql = b.split("\n", 1)
    val = con.execute(sql).fetchone()[0]
    res.append({"check": name.strip(), "result": val})
dq = pd.DataFrame(res)
dq.to_csv(OUT / "data_quality.csv", index=False)
print(dq.to_string(index=False))
for t in ["stores", "weekly_sales", "store_features", "holidays", "transactions"]:
    print(f"{t:<15}{con.execute(f'SELECT COUNT(*) FROM {t}').fetchone()[0]:>9,}")
con.close()
