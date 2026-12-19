-- =====================================================================
-- 03_track_a_store_performance.sql
-- What drives store performance? 421,570 store x department x week records.
-- Comparable periods: data runs Feb-2010 .. Oct-2012, so year-on-year growth uses
-- the SAME Feb-Oct window each year, and AVERAGE weekly sales (not totals).
-- Marker line (two dashes, space, @@, name) separates queries for the runner.
-- =====================================================================

-- @@ A01_overview
SELECT COUNT(*)                                   AS records,
       COUNT(DISTINCT store_id)                   AS stores,
       COUNT(DISTINCT dept_id)                    AS departments,
       COUNT(DISTINCT week_date)                  AS weeks,
       ROUND(SUM(weekly_sales) / 1e9, 3)          AS total_sales_bn_usd,
       ROUND(SUM(weekly_sales) / COUNT(DISTINCT week_date) / 1e6, 2) AS avg_weekly_chain_sales_mn
FROM weekly_sales;

-- @@ A02_yoy_comparable
-- Average weekly chain sales, Feb-Oct of each year, with year-on-year change (LAG)
WITH wk AS (
  SELECT week_date, SUM(weekly_sales) AS chain_sales
  FROM weekly_sales
  WHERE CAST(strftime('%m', week_date) AS INT) BETWEEN 2 AND 10
  GROUP BY week_date
), yr AS (
  SELECT strftime('%Y', week_date) AS yr, COUNT(*) AS weeks, AVG(chain_sales) AS avg_weekly
  FROM wk GROUP BY yr
)
SELECT yr, weeks, ROUND(avg_weekly / 1e6, 3) AS avg_weekly_mn,
       ROUND(100.0 * (avg_weekly / LAG(avg_weekly) OVER (ORDER BY yr) - 1), 2) AS yoy_pct
FROM yr ORDER BY yr;

-- @@ A03_monthly_trend
SELECT strftime('%Y-%m', week_date) AS year_month,
       COUNT(DISTINCT week_date)    AS weeks,
       ROUND(SUM(weekly_sales) / 1e6, 2) AS sales_mn,
       ROUND(SUM(weekly_sales) / COUNT(DISTINCT week_date) / 1e6, 2) AS avg_weekly_mn
FROM weekly_sales GROUP BY year_month ORDER BY year_month;

-- @@ A04_seasonality_index
-- Index = average weekly chain sales in the calendar month / overall average weekly sales (100 = normal)
WITH wk AS (SELECT week_date, SUM(weekly_sales) AS s FROM weekly_sales GROUP BY week_date),
     base AS (SELECT AVG(s) AS avg_s FROM wk)
SELECT CAST(strftime('%m', week_date) AS INT) AS month_no,
       CASE strftime('%m', week_date) WHEN '01' THEN 'Jan' WHEN '02' THEN 'Feb' WHEN '03' THEN 'Mar' WHEN '04' THEN 'Apr'
            WHEN '05' THEN 'May' WHEN '06' THEN 'Jun' WHEN '07' THEN 'Jul' WHEN '08' THEN 'Aug' WHEN '09' THEN 'Sep'
            WHEN '10' THEN 'Oct' WHEN '11' THEN 'Nov' ELSE 'Dec' END AS month,
       COUNT(*) AS weeks_in_sample,
       ROUND(AVG(s) / 1e6, 2) AS avg_weekly_mn,
       ROUND(100.0 * AVG(s) / (SELECT avg_s FROM base), 1) AS seasonality_index
FROM wk GROUP BY month_no ORDER BY month_no;

-- @@ A05_top_weeks
SELECT w.week_date, ROUND(SUM(w.weekly_sales) / 1e6, 2) AS chain_sales_mn,
       COALESCE(h.holiday_name, CASE WHEN strftime('%m-%d', w.week_date) BETWEEN '12-18' AND '12-24'
                                     THEN 'Week before Christmas (not flagged)' END, '') AS event,
       RANK() OVER (ORDER BY SUM(w.weekly_sales) DESC) AS rnk
FROM weekly_sales w LEFT JOIN holidays h USING (week_date)
GROUP BY w.week_date ORDER BY rnk LIMIT 10;

-- @@ A06_holiday_lift
-- Average weekly chain sales during each event vs the average NON-holiday week
WITH wk AS (
  SELECT w.week_date, SUM(w.weekly_sales) AS s,
         COALESCE(h.holiday_name,
                  CASE WHEN strftime('%m-%d', w.week_date) BETWEEN '12-18' AND '12-24' THEN 'Pre-Christmas week*' END,
                  'Normal week') AS event
  FROM weekly_sales w LEFT JOIN holidays h USING (week_date) GROUP BY w.week_date
), normal AS (SELECT AVG(s) AS base FROM wk WHERE event = 'Normal week')
SELECT event, COUNT(*) AS weeks, ROUND(AVG(s) / 1e6, 2) AS avg_weekly_mn,
       ROUND(100.0 * (AVG(s) / (SELECT base FROM normal) - 1), 1) AS lift_vs_normal_pct
FROM wk GROUP BY event ORDER BY lift_vs_normal_pct DESC;

-- @@ A07_store_league
-- Store ranking: total sales, sales per square foot (space productivity), quartile
WITH st AS (
  SELECT s.store_id, s.store_type, s.size_sqft, SUM(w.weekly_sales) AS sales,
         SUM(w.weekly_sales) / COUNT(DISTINCT w.week_date) AS avg_weekly
  FROM weekly_sales w JOIN stores s USING (store_id) GROUP BY s.store_id
)
SELECT store_id, store_type, size_sqft,
       ROUND(sales / 1e6, 1)                                   AS sales_mn,
       ROUND(100.0 * sales / SUM(sales) OVER (), 2)            AS share_pct,
       ROUND(avg_weekly * 52 / size_sqft, 0)                   AS annual_sales_per_sqft,
       RANK() OVER (ORDER BY sales DESC)                       AS rank_sales,
       RANK() OVER (ORDER BY avg_weekly / size_sqft DESC)      AS rank_per_sqft,
       NTILE(4) OVER (ORDER BY sales DESC)                     AS sales_quartile
FROM st ORDER BY rank_sales;

-- @@ A08_store_growth
-- Comparable Feb-Oct average weekly sales, 2012 vs 2011, per store
WITH sw AS (
  SELECT store_id, strftime('%Y', week_date) AS yr, week_date, SUM(weekly_sales) AS s
  FROM weekly_sales
  WHERE CAST(strftime('%m', week_date) AS INT) BETWEEN 2 AND 10 AND strftime('%Y', week_date) IN ('2011','2012')
  GROUP BY store_id, week_date
), y AS (
  SELECT store_id,
         AVG(CASE WHEN yr='2011' THEN s END) AS avg_2011,
         AVG(CASE WHEN yr='2012' THEN s END) AS avg_2012
  FROM sw GROUP BY store_id
)
SELECT y.store_id, s.store_type, ROUND(avg_2011/1e3,1) AS avg_weekly_2011_k, ROUND(avg_2012/1e3,1) AS avg_weekly_2012_k,
       ROUND(100.0 * (avg_2012/avg_2011 - 1), 1) AS growth_pct,
       RANK() OVER (ORDER BY avg_2012/avg_2011 DESC) AS growth_rank
FROM y JOIN stores s USING (store_id) ORDER BY growth_pct DESC;

-- @@ A09_store_type
-- Per-store figures first (CTE), then aggregate - avoids double counting store size
WITH st AS (
  SELECT s.store_id, s.store_type, s.size_sqft, SUM(w.weekly_sales) AS sales,
         SUM(w.weekly_sales) / COUNT(DISTINCT w.week_date) AS avg_weekly
  FROM weekly_sales w JOIN stores s USING (store_id) GROUP BY s.store_id
)
SELECT store_type, COUNT(*) AS stores, ROUND(AVG(size_sqft)) AS avg_size_sqft,
       ROUND(SUM(sales) / 1e6, 0) AS sales_mn,
       ROUND(100.0 * SUM(sales) / (SELECT SUM(sales) FROM st), 1) AS share_pct,
       ROUND(AVG(avg_weekly) / 1e3, 1) AS avg_weekly_per_store_k,
       ROUND(SUM(avg_weekly) * 52 / SUM(size_sqft), 0) AS annual_sales_per_sqft
FROM st GROUP BY store_type ORDER BY store_type;

-- @@ A10_dept_pareto
-- Department contribution and cumulative share (80/20 check)
WITH d AS (SELECT dept_id, SUM(weekly_sales) AS sales, COUNT(DISTINCT store_id) AS stores_carrying
           FROM weekly_sales GROUP BY dept_id)
SELECT dept_id, stores_carrying, ROUND(sales / 1e6, 1) AS sales_mn,
       ROUND(100.0 * sales / SUM(sales) OVER (), 2) AS share_pct,
       ROUND(100.0 * SUM(sales) OVER (ORDER BY sales DESC ROWS UNBOUNDED PRECEDING) / SUM(sales) OVER (), 1) AS cumulative_pct,
       ROW_NUMBER() OVER (ORDER BY sales DESC) AS rnk
FROM d ORDER BY sales DESC;

-- @@ A11_dept_growth
-- Departments: comparable Feb-Oct growth 2012 vs 2011 (depts with >= $20 mn sales in the window)
WITH dw AS (
  SELECT dept_id, strftime('%Y', week_date) AS yr, SUM(weekly_sales) AS s, COUNT(DISTINCT week_date) AS wks
  FROM weekly_sales
  WHERE CAST(strftime('%m', week_date) AS INT) BETWEEN 2 AND 10 AND strftime('%Y', week_date) IN ('2011','2012')
  GROUP BY dept_id, yr
), p AS (
  SELECT dept_id,
         SUM(CASE WHEN yr='2011' THEN s/wks END) AS wk_2011,
         SUM(CASE WHEN yr='2012' THEN s/wks END) AS wk_2012,
         SUM(CASE WHEN yr='2012' THEN s END)     AS sales_2012
  FROM dw GROUP BY dept_id
)
SELECT dept_id, ROUND(sales_2012/1e6, 1) AS sales_2012_window_mn,
       ROUND(wk_2011/1e3, 1) AS avg_weekly_2011_k, ROUND(wk_2012/1e3, 1) AS avg_weekly_2012_k,
       ROUND(100.0 * (wk_2012/wk_2011 - 1), 1) AS growth_pct,
       ROUND((wk_2012 - wk_2011) * 39 / 1e6, 2) AS impact_mn_per_39wk,
       CASE WHEN wk_2012 < wk_2011 * 0.95 THEN 'Declining'
            WHEN wk_2012 > wk_2011 * 1.05 THEN 'Growing' ELSE 'Stable' END AS status
FROM p WHERE sales_2012 >= 20e6 ORDER BY growth_pct;

-- @@ A12_dept_holiday_dependence
-- Nov-Dec average weekly sales relative to Feb-Oct average weekly sales (2010-2011)
WITH m AS (
  SELECT dept_id,
         SUM(CASE WHEN strftime('%m', week_date) IN ('11','12') THEN weekly_sales END)
           / COUNT(DISTINCT CASE WHEN strftime('%m', week_date) IN ('11','12') THEN week_date END) AS nov_dec,
         SUM(CASE WHEN CAST(strftime('%m', week_date) AS INT) BETWEEN 2 AND 10 THEN weekly_sales END)
           / COUNT(DISTINCT CASE WHEN CAST(strftime('%m', week_date) AS INT) BETWEEN 2 AND 10 THEN week_date END) AS rest,
         SUM(weekly_sales) AS total
  FROM weekly_sales WHERE week_date < '2012-01-01' GROUP BY dept_id
)
SELECT dept_id, ROUND(total/1e6, 1) AS sales_2010_11_mn, ROUND(nov_dec/1e3, 1) AS nov_dec_weekly_k,
       ROUND(rest/1e3, 1) AS feb_oct_weekly_k, ROUND(nov_dec / rest, 2) AS holiday_ratio
FROM m WHERE total >= 50e6 ORDER BY holiday_ratio DESC;

-- @@ A13_negative_sales_depts
SELECT dept_id, COUNT(*) AS negative_weeks, ROUND(SUM(weekly_sales), 0) AS negative_total_usd,
       COUNT(DISTINCT store_id) AS stores_affected
FROM weekly_sales WHERE weekly_sales < 0 GROUP BY dept_id ORDER BY negative_weeks DESC LIMIT 10;

-- @@ A14_chain_weekly_rolling
-- Chain weekly sales with 4-week rolling mean, week-on-week change and same-week-last-year comparison
WITH wk AS (SELECT week_date, SUM(weekly_sales) AS s FROM weekly_sales GROUP BY week_date)
SELECT week_date, ROUND(s/1e6, 3) AS sales_mn,
       ROUND(AVG(s) OVER (ORDER BY week_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW)/1e6, 3) AS rolling_4wk_mn,
       ROUND(100.0 * (s / LAG(s) OVER (ORDER BY week_date) - 1), 1) AS wow_pct,
       ROUND(100.0 * (s / LAG(s, 52) OVER (ORDER BY week_date) - 1), 1) AS vs_52wk_ago_pct
FROM wk ORDER BY week_date;

-- @@ A15_markdown_effect
-- Weeks with promotional markdown data (from Nov-2011), non-holiday weeks only:
-- store-week sales when total markdown is above vs below that store's own median.
-- Correlational only - markdowns are planned for weeks that are expected to sell anyway.
WITH sw AS (
  SELECT w.store_id, w.week_date, SUM(w.weekly_sales) AS s,
         COALESCE(f.markdown1,0)+COALESCE(f.markdown2,0)+COALESCE(f.markdown3,0)+COALESCE(f.markdown4,0)+COALESCE(f.markdown5,0) AS md
  FROM weekly_sales w JOIN store_features f USING (store_id, week_date)
  WHERE w.week_date >= '2011-11-11' AND w.is_holiday = 0
  GROUP BY w.store_id, w.week_date
), ranked AS (
  SELECT *, NTILE(2) OVER (PARTITION BY store_id ORDER BY md) AS half FROM sw
)
SELECT CASE half WHEN 1 THEN 'Lower-markdown weeks' ELSE 'Higher-markdown weeks' END AS grp,
       COUNT(*) AS store_weeks, ROUND(AVG(md)) AS avg_markdown_usd, ROUND(AVG(s)) AS avg_store_weekly_sales_usd
FROM ranked GROUP BY half ORDER BY half;

-- @@ A16_external_factors
-- Average store-week sales by unemployment band (non-holiday weeks)
WITH sw AS (
  SELECT w.store_id, w.week_date, SUM(w.weekly_sales) AS s, f.unemployment, f.fuel_price, f.temperature_f
  FROM weekly_sales w JOIN store_features f USING (store_id, week_date)
  WHERE w.is_holiday = 0 GROUP BY w.store_id, w.week_date
)
SELECT CASE WHEN unemployment < 6 THEN 'a) < 6 %' WHEN unemployment < 8 THEN 'b) 6-8 %'
            WHEN unemployment < 10 THEN 'c) 8-10 %' ELSE 'd) >= 10 %' END AS unemployment_band,
       COUNT(*) AS store_weeks, COUNT(DISTINCT store_id) AS stores, ROUND(AVG(s)) AS avg_store_weekly_sales
FROM sw WHERE unemployment IS NOT NULL GROUP BY 1 ORDER BY 1;
