# Walmart Sales Analytics (SQL)

**Question:** what drives store performance, and where should the business focus its branches and product mix?
All analysis is in **SQL**: CTEs, window functions (`RANK`, `NTILE`, `LAG`, running sums, rolling averages),
conditional aggregation and pivots. Python only loads the data and draws the charts.

## Data (both public, real)
| Track | Dataset | Rows | Grain | Period |
|---|---|---|---|---|
| A | Walmart Recruiting - Store Sales Forecasting (Kaggle): `train.csv`, `stores.csv`, `features.csv` | 421,570 | store × department × week, 45 stores, 81 depts | Feb-2010 to Oct-2012 |
| B | "Walmart Sales Data" / Supermarket sales (Kaggle) | 1,000 | invoice: 3 branches, 6 product lines | Jan to Mar 2019 |

## Files
```
sql/01_schema.sql                      tables, keys, checks
sql/02_data_quality.sql                21 profiling checks
sql/03_track_a_store_performance.sql   16 KPI queries: YoY, seasonality, holiday lift, store league, growth, Pareto, ...
sql/04_track_b_transactions.sql        13 KPI queries: branch, product line, month, mix index, time of day, ...
src/                                   loader, query runner, charts, report builders
outputs/                               one CSV per query
report/Walmart_Sales_Trend_Report.pdf  trend report with 8 KPI-based recommendations
```

## Key findings
* Sales are seasonal: December index 122 (100 = average week). The week before Christmas sells +70% vs a normal week and Thanksgiving +43%.
  The data's "Christmas" flag marks the quiet week **after** Christmas.
* Comparable growth (Feb-Oct, 2012 vs 2011) is +2.5%. 8 of 45 stores are shrinking; store 14 lost about $7.3 mn over 39 weeks.
* Small Type C stores sell about $606/sq ft a year vs $404 for large Type A stores.
* 29 of 81 departments make 80% of sales. Dept 92 is the growth engine; depts 72 and 5 (holiday-driven) are shrinking.
* Branch mix index: each branch over-indexes on one product line that another branch is weak in, which suggests what to copy between branches.
* Data-quality catch: in the supermarket data, "gross income" equals the 5% tax on every row, so it can't be used as margin.

## Run
```bash
pip install pandas matplotlib reportlab
python run_all.py
```
The SQL is written for SQLite (portable, no server). See `sql/MYSQL_NOTES.md` for the few changes MySQL / SQL Server need.
