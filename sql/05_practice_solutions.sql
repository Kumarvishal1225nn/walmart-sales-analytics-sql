-- =====================================================================
-- 05_practice_solutions.sql - interview-style SQL exercises on this database, with solutions.
-- Each block is run by the interview-guide builder to prove it works.
-- =====================================================================

-- @@ P01 Top 3 stores by total sales within each store type
WITH st AS (SELECT s.store_type, w.store_id, SUM(w.weekly_sales) AS sales
            FROM weekly_sales w JOIN stores s USING (store_id) GROUP BY s.store_type, w.store_id)
SELECT store_type, store_id, ROUND(sales/1e6, 1) AS sales_mn
FROM (SELECT *, DENSE_RANK() OVER (PARTITION BY store_type ORDER BY sales DESC) AS rk FROM st)
WHERE rk <= 3 ORDER BY store_type, rk;

-- @@ P02 Second-highest selling department (no LIMIT/OFFSET)
WITH d AS (SELECT dept_id, SUM(weekly_sales) AS sales FROM weekly_sales GROUP BY dept_id)
SELECT dept_id, ROUND(sales/1e6, 1) AS sales_mn FROM d
WHERE sales = (SELECT MAX(sales) FROM d WHERE sales < (SELECT MAX(sales) FROM d));

-- @@ P03 Stores whose total sales are above the average store
SELECT store_id, ROUND(SUM(weekly_sales)/1e6, 1) AS sales_mn FROM weekly_sales GROUP BY store_id
HAVING SUM(weekly_sales) > (SELECT AVG(t) FROM (SELECT SUM(weekly_sales) AS t FROM weekly_sales GROUP BY store_id))
ORDER BY sales_mn DESC;

-- @@ P04 Departments NOT carried by every store (anti-join idea)
SELECT dept_id, COUNT(DISTINCT store_id) AS stores_carrying
FROM weekly_sales GROUP BY dept_id HAVING COUNT(DISTINCT store_id) < (SELECT COUNT(*) FROM stores)
ORDER BY stores_carrying LIMIT 10;

-- @@ P05 Each store's best week and its sales (ROW_NUMBER, top-1 per group)
WITH sw AS (SELECT store_id, week_date, SUM(weekly_sales) AS s FROM weekly_sales GROUP BY store_id, week_date),
     r  AS (SELECT *, ROW_NUMBER() OVER (PARTITION BY store_id ORDER BY s DESC) AS rn FROM sw)
SELECT week_date, COUNT(*) AS stores_with_best_week_here FROM r WHERE rn = 1 GROUP BY week_date ORDER BY 2 DESC LIMIT 5;

-- @@ P06 Running (cumulative) 2011 sales for store 1, by month
WITH m AS (SELECT strftime('%m', week_date) AS m, SUM(weekly_sales) AS s FROM weekly_sales
           WHERE store_id = 1 AND week_date BETWEEN '2011-01-01' AND '2011-12-31' GROUP BY m)
SELECT m, ROUND(s/1e6, 2) AS month_mn, ROUND(SUM(s) OVER (ORDER BY m)/1e6, 2) AS ytd_mn FROM m ORDER BY m;

-- @@ P07 Pivot: revenue per branch by payment method (conditional aggregation)
SELECT branch,
       ROUND(SUM(CASE WHEN payment='Cash' THEN total ELSE 0 END)) AS cash,
       ROUND(SUM(CASE WHEN payment='Credit card' THEN total ELSE 0 END)) AS credit_card,
       ROUND(SUM(CASE WHEN payment='Ewallet' THEN total ELSE 0 END)) AS ewallet
FROM transactions GROUP BY branch ORDER BY branch;

-- @@ P08 Product lines whose average rating is below the overall average
SELECT product_line, ROUND(AVG(rating), 2) AS avg_rating FROM transactions GROUP BY product_line
HAVING AVG(rating) < (SELECT AVG(rating) FROM transactions) ORDER BY avg_rating;

-- @@ P09 Day-over-day revenue change, branch A (LAG) - first 5 days
WITH d AS (SELECT txn_date, SUM(total) AS rev FROM transactions WHERE branch='A' GROUP BY txn_date)
SELECT txn_date, ROUND(rev) AS revenue, ROUND(rev - LAG(rev) OVER (ORDER BY txn_date)) AS change_vs_prev_day
FROM d ORDER BY txn_date LIMIT 5;

-- @@ P10 Share of each product line within each branch (window over a partition)
SELECT branch, product_line, ROUND(100.0 * SUM(total) / SUM(SUM(total)) OVER (PARTITION BY branch), 1) AS pct_of_branch
FROM transactions GROUP BY branch, product_line ORDER BY branch, pct_of_branch DESC LIMIT 6;

-- @@ P11 Weeks where chain sales were more than 20 % above the 4-week rolling average
WITH wk AS (SELECT week_date, SUM(weekly_sales) AS s FROM weekly_sales GROUP BY week_date),
     r AS (SELECT week_date, s, AVG(s) OVER (ORDER BY week_date ROWS BETWEEN 4 PRECEDING AND 1 PRECEDING) AS prev4 FROM wk)
SELECT week_date, ROUND(s/1e6, 1) AS sales_mn, ROUND(100.0 * (s/prev4 - 1), 1) AS pct_above_prev4
FROM r WHERE s > 1.2 * prev4 ORDER BY week_date;

-- @@ P12 Data-quality: find store-dept series with gaps (missing weeks)
SELECT store_id, dept_id, COUNT(*) AS weeks_present, 143 - COUNT(*) AS weeks_missing
FROM weekly_sales GROUP BY store_id, dept_id HAVING COUNT(*) < 143 ORDER BY weeks_missing DESC LIMIT 5;
