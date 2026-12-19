-- =====================================================================
-- 04_track_b_transactions.sql
-- Branch / product-line / month KPIs from 1,000 point-of-sale invoices (Jan-Mar 2019).
-- Revenue = total (incl. 5 % tax); net sales = cogs (= unit_price * quantity) in this dataset.
-- =====================================================================

-- @@ B01_overview
SELECT COUNT(*) AS invoices, SUM(quantity) AS units, ROUND(SUM(total), 2) AS revenue,
       ROUND(AVG(total), 2) AS avg_basket, ROUND(AVG(quantity), 2) AS avg_units_per_invoice,
       ROUND(AVG(rating), 2) AS avg_rating
FROM transactions;

-- @@ B02_branch_kpis
SELECT branch, city, COUNT(*) AS invoices, SUM(quantity) AS units, ROUND(SUM(total), 0) AS revenue,
       ROUND(100.0 * SUM(total) / SUM(SUM(total)) OVER (), 1) AS revenue_share_pct,
       ROUND(AVG(total), 2) AS avg_basket, ROUND(AVG(rating), 2) AS avg_rating,
       RANK() OVER (ORDER BY SUM(total) DESC) AS revenue_rank
FROM transactions GROUP BY branch, city ORDER BY revenue_rank;

-- @@ B03_product_line_kpis
WITH pl AS (
  SELECT product_line, COUNT(*) AS invoices, SUM(quantity) AS units, SUM(total) AS revenue,
         AVG(unit_price) AS avg_price, AVG(rating) AS avg_rating
  FROM transactions GROUP BY product_line
)
SELECT product_line, invoices, units, ROUND(revenue, 0) AS revenue,
       ROUND(100.0 * revenue / SUM(revenue) OVER (), 1) AS share_pct,
       ROUND(avg_price, 2) AS avg_unit_price, ROUND(avg_rating, 2) AS avg_rating,
       CASE WHEN revenue >= AVG(revenue) OVER () THEN 'Above average' ELSE 'Below average' END AS vs_avg,
       RANK() OVER (ORDER BY revenue DESC) AS revenue_rank
FROM pl ORDER BY revenue_rank;

-- @@ B04_month_branch
-- Monthly revenue per branch with month-on-month change (LAG over a partition)
WITH mb AS (
  SELECT branch, strftime('%m', txn_date) AS m, month_name, SUM(total) AS revenue, COUNT(*) AS invoices
  FROM transactions GROUP BY branch, m
)
SELECT branch, month_name, invoices, ROUND(revenue, 0) AS revenue,
       ROUND(100.0 * (revenue / LAG(revenue) OVER (PARTITION BY branch ORDER BY m) - 1), 1) AS mom_pct
FROM mb ORDER BY branch, m;

-- @@ B05_month_total
SELECT month_name, COUNT(*) AS invoices, ROUND(SUM(total), 0) AS revenue, ROUND(AVG(total), 2) AS avg_basket,
       COUNT(DISTINCT txn_date) AS trading_days, ROUND(SUM(total) / COUNT(DISTINCT txn_date), 0) AS revenue_per_day
FROM transactions GROUP BY strftime('%m', txn_date) ORDER BY strftime('%m', txn_date);

-- @@ B06_branch_mix_index
-- Product-mix index: a branch's share of revenue in a line / the chain's share in that line (x100).
-- > 110 = the branch over-indexes (relative strength), < 90 = under-indexes (opportunity).
WITH bp AS (SELECT branch, product_line, SUM(total) AS rev FROM transactions GROUP BY branch, product_line),
     b AS (SELECT branch, SUM(rev) AS brev FROM bp GROUP BY branch),
     p AS (SELECT product_line, SUM(rev) AS prev FROM bp GROUP BY product_line),
     t AS (SELECT SUM(rev) AS trev FROM bp)
SELECT bp.branch, bp.product_line, ROUND(bp.rev, 0) AS revenue,
       ROUND(100.0 * bp.rev / b.brev, 1) AS share_in_branch_pct,
       ROUND(100.0 * (bp.rev / b.brev) / (p.prev / t.trev), 0) AS mix_index
FROM bp JOIN b USING (branch) JOIN p USING (product_line) CROSS JOIN t
ORDER BY bp.branch, mix_index DESC;

-- @@ B07_product_line_month
SELECT product_line,
       ROUND(SUM(CASE WHEN month_name='January'  THEN total END), 0) AS jan,
       ROUND(SUM(CASE WHEN month_name='February' THEN total END), 0) AS feb,
       ROUND(SUM(CASE WHEN month_name='March'    THEN total END), 0) AS mar,
       ROUND(100.0 * (SUM(CASE WHEN month_name='March' THEN total END) / SUM(CASE WHEN month_name='January' THEN total END) - 1), 1) AS mar_vs_jan_pct
FROM transactions GROUP BY product_line ORDER BY mar_vs_jan_pct;

-- @@ B08_time_of_day_weekday
SELECT day_name, time_of_day, COUNT(*) AS invoices, ROUND(SUM(total), 0) AS revenue
FROM transactions GROUP BY day_name, time_of_day
ORDER BY CASE day_name WHEN 'Monday' THEN 1 WHEN 'Tuesday' THEN 2 WHEN 'Wednesday' THEN 3 WHEN 'Thursday' THEN 4
              WHEN 'Friday' THEN 5 WHEN 'Saturday' THEN 6 ELSE 7 END,
         CASE time_of_day WHEN 'Morning' THEN 1 WHEN 'Afternoon' THEN 2 ELSE 3 END;

-- @@ B09_weekday_revenue
SELECT day_name, COUNT(*) AS invoices, ROUND(SUM(total), 0) AS revenue, ROUND(AVG(total), 2) AS avg_basket,
       RANK() OVER (ORDER BY SUM(total) DESC) AS rnk
FROM transactions GROUP BY day_name ORDER BY rnk;

-- @@ B10_customer_segments
SELECT customer_type, gender, COUNT(*) AS invoices, ROUND(SUM(total), 0) AS revenue,
       ROUND(AVG(total), 2) AS avg_basket, ROUND(AVG(rating), 2) AS avg_rating
FROM transactions GROUP BY customer_type, gender ORDER BY revenue DESC;

-- @@ B11_top_line_by_gender
-- Most-bought product line (by revenue) for each gender: window + filter pattern
WITH g AS (SELECT gender, product_line, SUM(total) AS rev,
                  ROW_NUMBER() OVER (PARTITION BY gender ORDER BY SUM(total) DESC) AS rn
           FROM transactions GROUP BY gender, product_line)
SELECT gender, product_line, ROUND(rev, 0) AS revenue, rn AS rank_within_gender FROM g WHERE rn <= 2 ORDER BY gender, rn;

-- @@ B12_payment_mix
SELECT branch, payment, COUNT(*) AS invoices,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY branch), 1) AS pct_of_branch_invoices
FROM transactions GROUP BY branch, payment ORDER BY branch, invoices DESC;

-- @@ B13_low_rating_share
SELECT product_line, COUNT(*) AS invoices, ROUND(AVG(rating), 2) AS avg_rating,
       ROUND(100.0 * SUM(CASE WHEN rating < 6 THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_rated_below_6
FROM transactions GROUP BY product_line ORDER BY pct_rated_below_6 DESC;
