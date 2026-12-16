-- =====================================================================
-- BikeStore | load_data.sql  - loads the full dataset from data/*.csv
--   run AFTER schema.sql, from the 01_bikestore folder:
--   mysql --local-infile=1 -u root -p < load_data.sql
--   (MySQL 8: also start the server with local_infile=ON, or use MySQL Workbench's Table Data Import Wizard)
-- The CSVs spell missing values as the text NULL, so each nullable column goes through NULLIF.
-- Foreign-key checks are switched off during the load (staff rows reference their managers) and verified afterwards.
-- =====================================================================
USE bike_store;
SET FOREIGN_KEY_CHECKS = 0;

LOAD DATA LOCAL INFILE 'data/stores.csv' INTO TABLE sales_stores
  FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\r\n' IGNORE 1 LINES
  (store_id, store_name, @phone, @email, @street, @city, @state, @zip)
  SET phone = NULLIF(@phone,'NULL'), email = NULLIF(@email,'NULL'), street = NULLIF(@street,'NULL'),
      city = NULLIF(@city,'NULL'), state = NULLIF(@state,'NULL'), zip_code = NULLIF(@zip,'NULL');

LOAD DATA LOCAL INFILE 'data/brands.csv' INTO TABLE production_brands
  FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\r\n' IGNORE 1 LINES;

LOAD DATA LOCAL INFILE 'data/categories.csv' INTO TABLE production_categories
  FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\r\n' IGNORE 1 LINES;

LOAD DATA LOCAL INFILE 'data/customers.csv' INTO TABLE sales_customers
  FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\r\n' IGNORE 1 LINES
  (customer_id, first_name, last_name, @phone, email, @street, @city, @state, @zip)
  SET phone = NULLIF(@phone,'NULL'), street = TRIM(NULLIF(@street,'NULL')), city = NULLIF(@city,'NULL'),
      state = NULLIF(@state,'NULL'), zip_code = NULLIF(@zip,'NULL');

LOAD DATA LOCAL INFILE 'data/staffs.csv' INTO TABLE sales_staffs
  FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\r\n' IGNORE 1 LINES
  (staff_id, first_name, last_name, email, @phone, active, store_id, @mgr)
  SET phone = NULLIF(@phone,'NULL'), manager_id = NULLIF(@mgr,'NULL');

LOAD DATA LOCAL INFILE 'data/products.csv' INTO TABLE production_products
  FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\r\n' IGNORE 1 LINES;

LOAD DATA LOCAL INFILE 'data/stocks.csv' INTO TABLE production_stocks
  FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\r\n' IGNORE 1 LINES;

LOAD DATA LOCAL INFILE 'data/orders.csv' INTO TABLE sales_orders
  FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\r\n' IGNORE 1 LINES
  (order_id, customer_id, order_status, order_date, required_date, @shipped, store_id, staff_id)
  SET shipped_date = NULLIF(@shipped,'NULL');

LOAD DATA LOCAL INFILE 'data/order_items.csv' INTO TABLE sales_order_items
  FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\r\n' IGNORE 1 LINES;

SET FOREIGN_KEY_CHECKS = 1;

-- Row counts and orphan checks (every result below should be 0 orphans)
SELECT 'sales_stores' AS tbl, COUNT(*) AS `rows` FROM sales_stores UNION ALL SELECT 'production_brands', COUNT(*) FROM production_brands
UNION ALL SELECT 'production_categories', COUNT(*) FROM production_categories UNION ALL SELECT 'sales_customers', COUNT(*) FROM sales_customers
UNION ALL SELECT 'sales_staffs', COUNT(*) FROM sales_staffs UNION ALL SELECT 'production_products', COUNT(*) FROM production_products
UNION ALL SELECT 'production_stocks', COUNT(*) FROM production_stocks UNION ALL SELECT 'sales_orders', COUNT(*) FROM sales_orders
UNION ALL SELECT 'sales_order_items', COUNT(*) FROM sales_order_items;

SELECT 'orders -> customers' AS check_name, COUNT(*) AS orphans FROM sales_orders o LEFT JOIN sales_customers c ON c.customer_id = o.customer_id WHERE c.customer_id IS NULL
UNION ALL SELECT 'orders -> staff',   COUNT(*) FROM sales_orders o LEFT JOIN sales_staffs s ON s.staff_id = o.staff_id WHERE s.staff_id IS NULL
UNION ALL SELECT 'items -> orders',   COUNT(*) FROM sales_order_items i LEFT JOIN sales_orders o ON o.order_id = i.order_id WHERE o.order_id IS NULL
UNION ALL SELECT 'items -> products', COUNT(*) FROM sales_order_items i LEFT JOIN production_products p ON p.product_id = i.product_id WHERE p.product_id IS NULL
UNION ALL SELECT 'staff -> manager',  COUNT(*) FROM sales_staffs s LEFT JOIN sales_staffs m ON m.staff_id = s.manager_id WHERE s.manager_id IS NOT NULL AND m.staff_id IS NULL
UNION ALL SELECT 'stocks -> products',COUNT(*) FROM production_stocks k LEFT JOIN production_products p ON p.product_id = k.product_id WHERE p.product_id IS NULL;
