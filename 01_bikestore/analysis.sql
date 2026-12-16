-- =====================================================================
-- BikeStore | analysis.sql
-- Revenue = list_price * quantity * (1 - discount)  (see view v_order_lines)
-- REVENUE COUNTS COMPLETED ORDERS ONLY (order_status = 4). In this dataset every pending/processing order is from
-- April 2018 (open pipeline, not yet sales), and rejected orders (status 3) never become revenue.
-- Requires MySQL 8+ / MariaDB 10.5+ (window functions, CTEs).
-- =====================================================================
USE bike_store;

-- ---------------------------------------------------------------------
-- A1. Revenue, units and average order value per STORE
--     (the first draft grouped by staff+order; this is the store view)
-- ---------------------------------------------------------------------
SELECT  st.store_name, st.state,
        COUNT(DISTINCT l.order_id)                                   AS orders,
        SUM(l.quantity)                                              AS units_sold,
        ROUND(SUM(l.line_revenue), 2)                                AS revenue,
        ROUND(SUM(l.line_revenue) / COUNT(DISTINCT l.order_id), 2)   AS avg_order_value
FROM    v_order_lines l
JOIN    sales_stores  st ON st.store_id = l.store_id
WHERE   l.order_status = 4
GROUP BY st.store_id, st.store_name, st.state
ORDER BY revenue DESC;

-- ---------------------------------------------------------------------
-- A2. Monthly revenue with month-over-month growth and running total
-- ---------------------------------------------------------------------
WITH monthly AS (
    SELECT DATE_FORMAT(order_date, '%Y-%m') AS ym,
           SUM(line_revenue)                AS revenue
    FROM   v_order_lines
    WHERE  order_status = 4
    GROUP BY DATE_FORMAT(order_date, '%Y-%m')
)
SELECT  ym,
        ROUND(revenue, 2) AS revenue,
        ROUND(100 * (revenue - LAG(revenue) OVER (ORDER BY ym))
                  / LAG(revenue) OVER (ORDER BY ym), 1) AS mom_growth_pct,
        ROUND(SUM(revenue) OVER (ORDER BY ym), 2)       AS running_total
FROM    monthly
ORDER BY ym;

-- ---------------------------------------------------------------------
-- A2b. Open pipeline: value of orders that are not yet sales (pending / processing)
--      Counting these as revenue would show a false +125% spike in April 2018.
-- ---------------------------------------------------------------------
SELECT  DATE_FORMAT(order_date, '%Y-%m')                       AS ym,
        CASE order_status WHEN 1 THEN 'Pending' ELSE 'Processing' END AS status,
        COUNT(DISTINCT order_id)                                AS orders,
        ROUND(SUM(line_revenue), 2)                             AS open_order_value
FROM    v_order_lines
WHERE   order_status IN (1, 2)
GROUP BY DATE_FORMAT(order_date, '%Y-%m'), order_status
ORDER BY ym, order_status;

-- ---------------------------------------------------------------------
-- A3. Top customers by lifetime value (ties share a rank)
-- ---------------------------------------------------------------------
WITH cust AS (
    SELECT customer_id,
           COUNT(DISTINCT order_id) AS orders,
           SUM(line_revenue)        AS lifetime_value
    FROM   v_order_lines
    WHERE  order_status = 4
    GROUP BY customer_id
)
SELECT  DENSE_RANK() OVER (ORDER BY lifetime_value DESC) AS rnk,
        CONCAT(c.first_name, ' ', c.last_name)           AS customer,
        c.state, cu.orders, ROUND(cu.lifetime_value, 2)  AS lifetime_value
FROM    cust cu
JOIN    sales_customers c ON c.customer_id = cu.customer_id
ORDER BY rnk, customer
LIMIT 10;

-- ---------------------------------------------------------------------
-- A4. Category performance and share of total revenue
-- ---------------------------------------------------------------------
SELECT  c.category_name,
        SUM(l.quantity)                                              AS units_sold,
        ROUND(SUM(l.line_revenue), 2)                                AS revenue,
        ROUND(100 * SUM(l.line_revenue) / SUM(SUM(l.line_revenue)) OVER (), 1) AS revenue_share_pct
FROM    v_order_lines l
JOIN    production_products   p ON p.product_id  = l.product_id
JOIN    production_categories c ON c.category_id = p.category_id
WHERE   l.order_status = 4
GROUP BY c.category_id, c.category_name
ORDER BY revenue DESC;

-- ---------------------------------------------------------------------
-- A5. Best-selling product inside each category (units, then revenue)
-- ---------------------------------------------------------------------
WITH prod AS (
    SELECT p.category_id, p.product_id, p.product_name,
           SUM(l.quantity) AS units, SUM(l.line_revenue) AS revenue
    FROM   v_order_lines l
    JOIN   production_products p ON p.product_id = l.product_id
    WHERE  l.order_status = 4
    GROUP BY p.category_id, p.product_id, p.product_name
), ranked AS (
    SELECT prod.*,
           ROW_NUMBER() OVER (PARTITION BY category_id ORDER BY units DESC, revenue DESC) AS rn
    FROM   prod
)
SELECT  c.category_name, r.product_name, r.units, ROUND(r.revenue, 2) AS revenue
FROM    ranked r
JOIN    production_categories c ON c.category_id = r.category_id
WHERE   r.rn = 1
ORDER BY r.units DESC;

-- ---------------------------------------------------------------------
-- A6. Staff leaderboard, ranked within their own store
-- ---------------------------------------------------------------------
SELECT  st.store_name,
        CONCAT(sf.first_name, ' ', sf.last_name)                     AS staff_member,
        COUNT(DISTINCT l.order_id)                                   AS orders,
        ROUND(SUM(l.line_revenue), 2)                                AS revenue,
        RANK() OVER (PARTITION BY l.store_id ORDER BY SUM(l.line_revenue) DESC) AS rank_in_store
FROM    v_order_lines l
JOIN    sales_staffs sf ON sf.staff_id = l.staff_id
JOIN    sales_stores st ON st.store_id = l.store_id
WHERE   l.order_status = 4
GROUP BY l.store_id, st.store_name, sf.staff_id, sf.first_name, sf.last_name
ORDER BY st.store_name, rank_in_store;

-- ---------------------------------------------------------------------
-- A7. Stock-outs per store, and the highest-priced products that are out of stock
-- ---------------------------------------------------------------------
SELECT  st.store_name,
        COUNT(*)                                 AS skus_stocked,
        SUM(s.quantity = 0)                      AS out_of_stock,
        SUM(s.quantity BETWEEN 1 AND 3)          AS low_stock_1_to_3,
        ROUND(100 * SUM(s.quantity <= 3) / COUNT(*), 1) AS pct_at_or_below_3
FROM    production_stocks s
JOIN    sales_stores st ON st.store_id = s.store_id
GROUP BY st.store_id, st.store_name
ORDER BY pct_at_or_below_3 DESC;

SELECT  st.store_name, p.product_name, p.list_price
FROM    production_stocks s
JOIN    sales_stores st       ON st.store_id   = s.store_id
JOIN    production_products p ON p.product_id  = s.product_id
WHERE   s.quantity = 0
ORDER BY p.list_price DESC, st.store_name
LIMIT 12;

-- ---------------------------------------------------------------------
-- A8. Fulfilment: average days to ship and late-shipment rate per store
-- ---------------------------------------------------------------------
SELECT  st.store_name,
        COUNT(*)                                              AS shipped_orders,
        ROUND(AVG(DATEDIFF(o.shipped_date, o.order_date)), 1) AS avg_days_to_ship,
        SUM(o.shipped_date > o.required_date)                 AS late_orders,
        ROUND(100 * SUM(o.shipped_date > o.required_date) / COUNT(*), 1) AS late_pct
FROM    sales_orders o
JOIN    sales_stores st ON st.store_id = o.store_id
WHERE   o.shipped_date IS NOT NULL
GROUP BY st.store_id, st.store_name
ORDER BY late_pct DESC;

-- ---------------------------------------------------------------------
-- A9. Order pipeline and rejection rate per store
-- ---------------------------------------------------------------------
SELECT  st.store_name,
        COUNT(*)                          AS total_orders,
        SUM(o.order_status = 1)           AS pending,
        SUM(o.order_status = 2)           AS processing,
        SUM(o.order_status = 3)           AS rejected,
        SUM(o.order_status = 4)           AS completed,
        ROUND(100 * SUM(o.order_status = 3) / COUNT(*), 1) AS rejection_rate_pct
FROM    sales_orders o
JOIN    sales_stores st ON st.store_id = o.store_id
GROUP BY st.store_id, st.store_name
ORDER BY rejection_rate_pct DESC;

-- ---------------------------------------------------------------------
-- A10. Customer segments by order history
--      A "buyer" has at least one COMPLETED order. Answers: "should rejected-order people count as customers?"
--      -> No: customers whose only orders were rejected (or are still open) have not bought anything.
-- ---------------------------------------------------------------------
WITH per_customer AS (
    SELECT c.customer_id,
           COUNT(o.order_id)          AS all_orders,
           SUM(o.order_status = 4)    AS completed,
           SUM(o.order_status IN (1,2)) AS open_orders
    FROM   sales_customers c
    LEFT JOIN sales_orders o ON o.customer_id = c.customer_id
    GROUP BY c.customer_id
)
SELECT  CASE WHEN all_orders = 0 THEN 'Never ordered'
             WHEN completed = 0 AND open_orders > 0 THEN 'Only open orders (not yet bought)'
             WHEN completed = 0 THEN 'Only rejected orders'
             WHEN completed = 1 THEN 'One-time buyer'
             ELSE 'Repeat buyer' END AS segment,
        COUNT(*) AS customers,
        ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_customers
FROM    per_customer
GROUP BY segment
ORDER BY customers DESC;

-- ---------------------------------------------------------------------
-- A11. Do discounts pay off? Units and revenue by discount band
-- ---------------------------------------------------------------------
SELECT  CASE WHEN oi.discount = 0    THEN '0% (full price)'
             WHEN oi.discount <= .10 THEN '1-10%'
             ELSE '>10%' END                       AS discount_band,
        COUNT(*)                                   AS order_lines,
        SUM(oi.quantity)                           AS units,
        ROUND(SUM(oi.list_price * oi.quantity * (1 - oi.discount)), 2) AS revenue,
        ROUND(SUM(oi.list_price * oi.quantity * oi.discount), 2)       AS discount_given
FROM    sales_order_items oi
JOIN    sales_orders o ON o.order_id = oi.order_id AND o.order_status = 4
GROUP BY discount_band
ORDER BY MIN(oi.discount);

-- ---------------------------------------------------------------------
-- A12. Management hierarchy (recursive CTE)
-- ---------------------------------------------------------------------
WITH RECURSIVE org AS (
    SELECT staff_id, CONCAT(first_name,' ',last_name) AS staff_name, manager_id,
           0 AS depth, CAST(CONCAT(first_name,' ',last_name) AS CHAR(500)) AS chain
    FROM   sales_staffs WHERE manager_id IS NULL
    UNION ALL
    SELECT s.staff_id, CONCAT(s.first_name,' ',s.last_name), s.manager_id,
           o.depth + 1, CONCAT(o.chain, ' > ', s.first_name, ' ', s.last_name)
    FROM   sales_staffs s JOIN org o ON s.manager_id = o.staff_id
)
SELECT depth, staff_name, chain FROM org ORDER BY chain;

-- ---------------------------------------------------------------------
-- A13. Customers who registered but never ordered
-- ---------------------------------------------------------------------
SELECT  c.customer_id, CONCAT(c.first_name,' ',c.last_name) AS customer, c.email
FROM    sales_customers c
WHERE   NOT EXISTS (SELECT 1 FROM sales_orders o WHERE o.customer_id = c.customer_id);

-- ---------------------------------------------------------------------
-- A14. Performance demo: EXPLAIN before/after an index
--      (idx_order_date exists in schema.sql; drop it to see the "before")
-- ---------------------------------------------------------------------
-- ALTER TABLE sales_orders DROP INDEX idx_order_date;
-- EXPLAIN SELECT COUNT(*) FROM sales_orders WHERE order_date BETWEEN '2018-01-01' AND '2018-03-31';
-- ALTER TABLE sales_orders ADD INDEX idx_order_date (order_date);
-- EXPLAIN SELECT COUNT(*) FROM sales_orders WHERE order_date BETWEEN '2018-01-01' AND '2018-03-31';
