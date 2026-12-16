# SQL & Database Design Portfolio

Relational database projects built in **MySQL**, covering the full path from requirements to ER design,
DDL with constraints, sample data, analytical SQL, and performance/integrity checks.

| # | Project | Focus | Highlights |
|---|---------|-------|------------|
| 1 | [BikeStore](#1-bikestore--sales--inventory) | Retail sales & inventory | 9 tables, views, trigger, stored procedure, window-function analytics |
| 2 | [Company](#2-company--employees-departments-projects) | Classic EMPLOYEE/DEPARTMENT/PROJECT | Recursive FK, circular dependency, 1NF fix, recursive CTE org chart |
| 3 | [Parks & Recreation](#3-parks--recreation--nti-mysql-task) | SQL fundamentals (NTI task) | `ALTER` keys, filtering, `GROUP BY`, string functions, joins |
| 4 | [ERD exercises](#4-erd-exercises--four-requirements-to-schema-problems) | Requirements → schema | Musicana, Real-estate, Hospital, Airline |

---

## Repository layout

```
.
├── 01_bikestore/            schema.sql · load_data.sql · programmability.sql · analysis.sql · business_questions.sql · data/*.csv
├── 02_company/              schema.sql (incl. sample data) · analysis.sql
├── 03_parks_recreation/     parks_and_recreation.sql
├── 04_erd_exercises/        01_musicana.sql · 02_real_estate.sql · 03_hospital.sql · 04_airline.sql
├── docs/images/             ER diagrams + query-result snapshots
├── tools/                   make_erd.py · make_snapshot.py   (regenerate the images)
└── PROJECT_README_TEMPLATE.md
```

## Quick start

```bash
# MySQL 8+ (tested on MariaDB 10.11; uses CHECK constraints, CTEs and window functions)
cd 01_bikestore                                        # load_data.sql uses paths relative to this folder
mysql -u root -p < schema.sql
mysql --local-infile=1 -u root -p < load_data.sql      # loads data/*.csv (full dataset) and prints row counts + orphan checks
mysql -u root -p < programmability.sql                 # run AFTER data is loaded (see note below)
mysql -u root -p -t < analysis.sql
mysql -u root -p -t < business_questions.sql
```

Every script is **re-runnable**: it starts with `DROP DATABASE IF EXISTS … CREATE DATABASE …`.

---

## 1. BikeStore — sales & inventory

![BikeStore ERD](docs/images/erd_bikestore.png)

**Business problem.** A multi-store bicycle retailer needs to understand revenue, product mix, staff performance,
fulfilment speed, and stock levels.

**Design decisions**
- `sales_` / `production_` prefixes separate the sales domain (blue) from the catalogue/inventory domain (green).
- `sales_order_items.list_price` stores the price **at time of sale**, so later price changes never rewrite history.
- `sales_staffs.manager_id` is a self-reference forming the management hierarchy (NULL = top).
- `ON DELETE RESTRICT` on orders → customers/staff/stores so sales history can never be erased by a stray delete;
  `CASCADE` only for true child rows (order items, stock rows).
- `CHECK` constraints: status 1–4, discount 0–1, quantity > 0, stock ≥ 0, required date ≥ order date.
- Views `v_order_lines` and `v_order_totals` calculate revenue once (`list_price × quantity × (1 − discount)`),
  so every analysis query stays short.

**Programmability** (`programmability.sql`)
- `trg_item_reduce_stock` — inserting an order line automatically reduces that store's stock; the `CHECK (quantity >= 0)`
  rejects overselling. *Created after the data load on purpose*, otherwise importing historical orders would subtract stock again.
- `sp_customer_orders(customer_id)` — a customer's orders with status text and totals.

```text
stock before (Trek 820, Santa Cruz): 27
INSERT order for 2 units    →  25   (rolled back afterwards)
INSERT order for 999 units  → ERROR 4025: CONSTRAINT ck_stock_qty failed   (stock stays 27)
```

**Data.** Full BikeStore dataset in `data/*.csv`: 3 stores, 1,445 customers, 1,615 orders, 4,722 order lines, 321 products.
`load_data.sql` converts the text `NULL` to real NULLs, loads all nine tables, and verifies row counts and referential integrity (0 orphans).

**Revenue definition.** Revenue counts **completed orders only** (`order_status = 4`). All 125 pending/processing orders are from April 2018
(an open pipeline worth $817,921), and counting them as sales would show a false +125% jump.

![Monthly revenue](docs/images/bikestore_monthly_revenue.png)

**Analysis** (`analysis.sql`, 15 queries) and **the 24 assignment questions** (`business_questions.sql`, corrected queries).

| Revenue per store | Open pipeline |
|---|---|
| ![](docs/images/bikestore_revenue_by_store.png) | ![](docs/images/bikestore_open_pipeline.png) |

| Category share (`SUM() OVER ()`) | Staff ranked within store (`RANK() OVER PARTITION`) |
|---|---|
| ![](docs/images/bikestore_category_share.png) | ![](docs/images/bikestore_staff_leaderboard.png) |

![](docs/images/bikestore_rejection_rate.png)

**Findings**
- **$6.66M** completed revenue over 27 months; **Baldwin Bikes (NY) earns 70.6%** of it.
- **Mountain bikes: 37.3% of revenue; road bikes 19.9%** from only 449 units. Cruisers sell the most units (1,865) but bring 13% of revenue.
- **Rowlett rejects 10.9% of orders** versus 1.3% at Baldwin.
- **26% to 37% of orders ship after the required date**, although the average is only 2 days from order to shipment.
- **Every order line is discounted** (5% to 20%); lines above 10% gave away $371,791.
- **Every customer has exactly one completed order**: no repeat buyers, so retention analysis is not meaningful here.
- 13% to 15% of each store's products are at 3 units or fewer; 25 product-store combinations are at zero.

Other queries: top customers (`DENSE_RANK`), best product per category (`ROW_NUMBER`), stock-outs, days-to-ship and late-shipment rate,
discount-band impact, recursive management chain, and an `EXPLAIN` before/after index demo.

---

## 2. Company — employees, departments, projects

![Company ERD](docs/images/erd_company.png)

**Design decisions**
- **1NF fix:** the original `department.locations VARCHAR(100)` held several values in one cell → moved to `dept_locations (dnum, location)`.
- **Circular dependency:** an employee belongs to a department *and* a department has a manager who is an employee.
  Solved by creating both tables, then adding `fk_dept_mgr` with `ALTER TABLE`, and loading data in the order
  departments → employees → supervisors → managers.
- `dependent` is a weak entity (composite PK `essn + dependent_name`, cascade delete); `works_on` is the M:N link with `hours`.
- A trigger blocks self-supervision (MySQL does not allow a `CHECK` on a column that has `ON DELETE/UPDATE` actions).

| Department payroll | Org chart (recursive CTE) |
|---|---|
| ![](docs/images/company_dept_payroll.png) | ![](docs/images/company_org_chart.png) |

![](docs/images/company_non_supervisors.png)

**Analysis** (`analysis.sql`, 20 queries): joins, aggregates, `HAVING`, `NOT EXISTS` anti-joins, window functions
(above-department-average salary, dense rank), recursive hierarchy, manager tenure, cross-department work,
gender pay by department, `GROUP_CONCAT`, and a data-quality check on weekly hours.

---

## 3. Parks & Recreation — NTI MySQL task

![Parks ERD](docs/images/erd_parks.png)

Follows the assignment step by step: create DB → create tables → `ALTER TABLE … MODIFY` to set primary keys and
`AUTO_INCREMENT` → insert → `WHERE` filters (`>`, `>=`, `!=`, date) → `LIKE 'a%'` → `GROUP BY` → `ORDER BY … LIMIT 4`
→ string/numeric functions (`UPPER`, `LOWER`, `LEFT`, `RIGHT`, `LOCATE`, `CONCAT`, `ROUND`, `LENGTH`, `SUBSTR`, …).

**Observation from step 9.** `GROUP BY occupation` returns "Office Manager" once even though two people hold it —
grouping collapses identical values; adding `COUNT(*)` reveals the hidden duplicates.

**Bonus analysis** joins the three tables. It surfaced a real data-quality issue: **Ron Swanson (id 2) exists in
`employee_salary` but not in `employee_demographics`**, which is why joins use `LEFT JOIN` where completeness matters.

![](docs/images/parks_dept_payroll.png)

---

## 4. ERD exercises — four requirements-to-schema problems

Each file contains the DDL, sample data and analysis queries. Business rules are enforced **in the schema**, not just drawn.

### 4.1 Musicana Records
![](docs/images/erd_musicana.png)
Rules: a song belongs to exactly one album; an album has exactly one producer (a musician); `plays` and `performs` are M:N.

![](docs/images/musicana_albums.png)

### 4.2 Real-estate firm
![](docs/images/erd_real_estate.png)
Rules: each office has exactly one manager **who must work in that office** — enforced with a composite foreign key
`(manager_id, office_number) → employee(employee_id, office_number)`. Ownership percentage lives on the M:N link table;
an audit query flags properties whose stakes don't total 100%.

![](docs/images/real_estate_audit.png)

### 4.3 General Hospital
![](docs/images/erd_hospital.png)
Rules: one leading consultant per patient plus an M:N "also examined by"; each ward has one supervising nurse who serves
in that ward (same composite-FK pattern); drugs have several brand names (`drug_brand`); every administration records
patient, nurse, drug, dose and timestamp. A safety audit compares given dose with recommended dose.

![](docs/images/hospital_dose_audit.png)

### 4.4 Airline companies
![](docs/images/erd_airline.png)
Rules: aircraft ↔ route is M:N with attributes → table `flight`; travel time is **derived** (view, not a column);
multi-valued attributes (phones, qualifications) get their own tables; crew is not stored as employees and is 1:1 with an aircraft.

![](docs/images/airline_route_revenue.png)

---

## Skills demonstrated

- **Modelling:** ER → relational mapping, 1:1 / 1:N / M:N, weak entities, recursive and circular relationships, normalization to 3NF
- **DDL:** PK/FK, composite keys, `CHECK`, `UNIQUE`, `ON DELETE/UPDATE` strategy, indexes on foreign keys, views
- **DML & analytics:** multi-table joins, `LEFT JOIN` / anti-joins, aggregation with `HAVING`, CTEs, recursive CTEs, window functions (`LAG`, `RANK`, `DENSE_RANK`, `ROW_NUMBER`, running totals)
- **Programmability:** stored procedures, triggers, transactions
- **Quality:** audit queries for integrity rules, data-quality checks, `EXPLAIN` for index impact

## Regenerating the images

```bash
python3 tools/make_erd.py bike_store docs/images/erd_bikestore.png "BikeStore"
python3 tools/make_snapshot.py bike_store "SELECT * FROM v_order_totals;" docs/images/my_snapshot.png "Order totals"
```
Requires Graphviz (`dot`), Pillow, and a local MySQL/MariaDB server.
For ERDs of your own, MySQL Workbench → *Database → Reverse Engineer* then *File → Export → PNG* at high resolution.

## Portfolio PDF

[`docs/SQL_Database_Portfolio.pdf`](docs/SQL_Database_Portfolio.pdf) is a 26-page shareable summary of all the SQL work.
The companion repository [python-data-analysis-portfolio](https://github.com/JohnAshraf/python-data-analysis-portfolio) covers the Python work.

## Data and attribution

`01_bikestore/data/*.csv` is the public BikeStores sample database used for learning (the same data as the SQL Server Tutorial sample). The other schemas use the small sample data in their scripts.

## License

Code and write-ups: MIT (see `LICENSE`). Third-party datasets keep their own licenses.
