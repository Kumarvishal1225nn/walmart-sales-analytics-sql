-- =====================================================================
-- 02_data_quality.sql - profiling checks run right after loading.
-- Each block returns ONE value. Marker line format: two dashes, space, @@, check name.
-- =====================================================================

-- @@ A1 weekly rows
SELECT COUNT(*) FROM weekly_sales;
-- @@ A2 stores / departments / weeks
SELECT COUNT(DISTINCT store_id) || ' stores, ' || COUNT(DISTINCT dept_id) || ' depts, ' || COUNT(DISTINCT week_date) || ' weeks' FROM weekly_sales;
-- @@ A3 date range
SELECT MIN(week_date) || ' to ' || MAX(week_date) FROM weekly_sales;
-- @@ A4 duplicate store-dept-week keys
SELECT COUNT(*) - (SELECT COUNT(*) FROM (SELECT DISTINCT store_id, dept_id, week_date FROM weekly_sales)) FROM weekly_sales;
-- @@ A5 negative weekly sales rows (returns exceed sales)
SELECT COUNT(*) || ' rows, total $' || ROUND(SUM(weekly_sales), 0) FROM weekly_sales WHERE weekly_sales < 0;
-- @@ A6 zero-sales rows
SELECT COUNT(*) FROM weekly_sales WHERE weekly_sales = 0;
-- @@ A7 orphan store ids in weekly_sales
SELECT COUNT(*) FROM weekly_sales w LEFT JOIN stores s USING (store_id) WHERE s.store_id IS NULL;
-- @@ A8 store-dept series with fewer than 143 of 143 weeks (sparse departments)
SELECT COUNT(*) FROM (SELECT store_id, dept_id, COUNT(*) n FROM weekly_sales GROUP BY 1,2 HAVING n < 143);
-- @@ A9 holiday flag mismatch between weekly_sales and holidays table
SELECT COUNT(*) FROM (SELECT DISTINCT week_date, is_holiday FROM weekly_sales) w
LEFT JOIN holidays h USING (week_date) WHERE (w.is_holiday = 1) <> (h.week_date IS NOT NULL);
-- @@ A10 markdown missing % (all weeks)
SELECT ROUND(100.0 * SUM(CASE WHEN markdown1 IS NULL THEN 1 ELSE 0 END) / COUNT(*), 1) FROM store_features;
-- @@ A11 first week with markdown data
SELECT MIN(week_date) FROM store_features WHERE markdown1 IS NOT NULL;
-- @@ A12 store_features weeks beyond the sales data (no sales to match)
SELECT COUNT(*) FROM store_features WHERE week_date > (SELECT MAX(week_date) FROM weekly_sales);
-- @@ B1 transaction rows
SELECT COUNT(*) FROM transactions;
-- @@ B2 duplicate invoice ids
SELECT COUNT(*) - COUNT(DISTINCT invoice_id) FROM transactions;
-- @@ B3 null cells (any column)
SELECT SUM((branch IS NULL)+(product_line IS NULL)+(total IS NULL)+(txn_date IS NULL)+(rating IS NULL)) FROM transactions;
-- @@ B4 total <> (unit_price*quantity)*1.05  (rows off by > 1 cent)
SELECT COUNT(*) FROM transactions WHERE ABS(total - unit_price*quantity*1.05) > 0.01;
-- @@ B5 cogs <> unit_price*quantity
SELECT COUNT(*) FROM transactions WHERE ABS(cogs - unit_price*quantity) > 0.01;
-- @@ B6 gross_income equals tax_5pct (rows)
SELECT COUNT(*) FROM transactions WHERE ABS(gross_income - tax_5pct) < 0.0001;
-- @@ B7 distinct gross_margin_pct values
SELECT COUNT(DISTINCT ROUND(gross_margin_pct, 6)) || ' (value ' || ROUND(MAX(gross_margin_pct), 4) || ')' FROM transactions;
-- @@ B8 date range
SELECT MIN(txn_date) || ' to ' || MAX(txn_date) FROM transactions;
-- @@ B9 branches / cities
SELECT GROUP_CONCAT(DISTINCT branch || '=' || city) FROM transactions;
