# Running the queries on MySQL 8 / SQL Server

| SQLite (this repo) | MySQL 8 | SQL Server |
|---|---|---|
| `strftime('%Y', d)` | `YEAR(d)` / `DATE_FORMAT(d,'%Y')` | `YEAR(d)` / `FORMAT(d,'yyyy')` |
| `strftime('%m', d)` | `MONTH(d)` | `MONTH(d)` |
| `strftime('%Y-%m', d)` | `DATE_FORMAT(d,'%Y-%m')` | `FORMAT(d,'yyyy-MM')` |
| `CAST(x AS INT)` | `CAST(x AS SIGNED)` | `CAST(x AS INT)` |
| `a \|\| b` (concat) | `CONCAT(a,b)` | `a + b` / `CONCAT(a,b)` |
| `GROUP_CONCAT(x)` | `GROUP_CONCAT(x)` | `STRING_AGG(x, ',')` |
| `LIMIT 10` | `LIMIT 10` | `TOP 10` / `OFFSET .. FETCH` |
| dates stored as ISO TEXT | `DATE` column | `DATE` column |

Window functions (`RANK`, `NTILE`, `LAG`, `SUM() OVER`, `ROWS BETWEEN ...`) and CTEs work unchanged in MySQL 8+ and SQL Server.
