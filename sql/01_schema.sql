-- =====================================================================
-- 01_schema.sql  -  Walmart Sales Analytics database (SQLite; MySQL notes inline)
-- Track A: Walmart store x department WEEKLY sales, 45 US stores, Feb-2010 .. Oct-2012
-- Track B: supermarket point-of-sale TRANSACTIONS, 3 branches, Jan .. Mar 2019
-- =====================================================================

DROP TABLE IF EXISTS weekly_sales;
DROP TABLE IF EXISTS store_features;
DROP TABLE IF EXISTS stores;
DROP TABLE IF EXISTS holidays;
DROP TABLE IF EXISTS transactions;

-- ---------- Track A ---------------------------------------------------
CREATE TABLE stores (
    store_id    INTEGER PRIMARY KEY,
    store_type  TEXT    NOT NULL CHECK (store_type IN ('A','B','C')),   -- A = largest format
    size_sqft   INTEGER NOT NULL CHECK (size_sqft > 0)
);

CREATE TABLE weekly_sales (                  -- grain: store x department x week
    store_id     INTEGER NOT NULL REFERENCES stores(store_id),
    dept_id      INTEGER NOT NULL,
    week_date    TEXT    NOT NULL,           -- Friday that ends the sales week (ISO yyyy-mm-dd)
    weekly_sales REAL    NOT NULL,           -- USD; can be negative (returns > sales)
    is_holiday   INTEGER NOT NULL CHECK (is_holiday IN (0,1)),
    PRIMARY KEY (store_id, dept_id, week_date)
);
CREATE INDEX ix_ws_date ON weekly_sales(week_date);
CREATE INDEX ix_ws_dept ON weekly_sales(dept_id);

CREATE TABLE store_features (                -- grain: store x week (regional context)
    store_id     INTEGER NOT NULL REFERENCES stores(store_id),
    week_date    TEXT    NOT NULL,
    temperature_f REAL, fuel_price REAL,
    markdown1 REAL, markdown2 REAL, markdown3 REAL, markdown4 REAL, markdown5 REAL,   -- promo markdowns, from Nov-2011
    cpi REAL, unemployment REAL,
    is_holiday   INTEGER NOT NULL,
    PRIMARY KEY (store_id, week_date)
);

CREATE TABLE holidays (                      -- the 4 holiday events Walmart flags
    week_date    TEXT PRIMARY KEY,
    holiday_name TEXT NOT NULL
);

-- ---------- Track B ---------------------------------------------------
CREATE TABLE transactions (                  -- grain: one invoice (one product line per invoice)
    invoice_id     TEXT PRIMARY KEY,
    branch         TEXT NOT NULL,
    city           TEXT NOT NULL,
    customer_type  TEXT NOT NULL,            -- Member / Normal
    gender         TEXT NOT NULL,
    product_line   TEXT NOT NULL,
    unit_price     REAL NOT NULL CHECK (unit_price > 0),
    quantity       INTEGER NOT NULL CHECK (quantity > 0),
    tax_5pct       REAL NOT NULL,
    total          REAL NOT NULL,            -- gross sales incl. 5 % tax
    txn_date       TEXT NOT NULL,
    txn_time       TEXT NOT NULL,
    payment        TEXT NOT NULL,
    cogs           REAL NOT NULL,            -- = unit_price * quantity (net sales before tax)
    gross_margin_pct REAL,
    gross_income   REAL NOT NULL,            -- = tax amount in this dataset (see data notes)
    rating         REAL CHECK (rating BETWEEN 1 AND 10),
    -- derived columns added at load (MySQL: generated columns or UPDATE ... SET)
    month_name     TEXT, day_name TEXT, time_of_day TEXT
);
