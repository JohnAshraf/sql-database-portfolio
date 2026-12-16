-- =====================================================================
-- BikeStore | business_questions.sql  - the 24 assignment questions, answered on the full dataset
-- Rules used: units/revenue count COMPLETED orders (order_status = 4); see analysis.sql for why.
-- Changes vs. the first draft are marked [fixed].
-- =====================================================================
USE bike_store;

-- Q1. Which bike is most expensive? (and what could explain the price)
SELECT p.product_name, br.brand_name, c.category_name, p.model_year, p.list_price
FROM production_products p JOIN production_brands br ON br.brand_id = p.brand_id JOIN production_categories c ON c.category_id = p.category_id
ORDER BY p.list_price DESC LIMIT 3;

-- Q2. How many customers? Do rejected-order people count?
SELECT (SELECT COUNT(*) FROM sales_customers) AS registered_customers,
       (SELECT COUNT(DISTINCT customer_id) FROM sales_orders WHERE order_status = 4) AS customers_with_completed_order,
       (SELECT COUNT(DISTINCT customer_id) FROM sales_orders WHERE order_status = 3
          AND customer_id NOT IN (SELECT customer_id FROM sales_orders WHERE order_status = 4)) AS only_rejected_customers;

-- Q3. How many stores?
SELECT COUNT(*) AS stores FROM sales_stores;

-- Q4. Total price per order (five largest shown; the full list is the view v_order_totals)
SELECT order_id, units, order_total FROM v_order_totals ORDER BY order_total DESC LIMIT 5;

-- Q5. Revenue per store [fixed: first draft grouped by staff and order]
SELECT st.store_name, ROUND(SUM(l.line_revenue), 2) AS revenue
FROM v_order_lines l JOIN sales_stores st ON st.store_id = l.store_id WHERE l.order_status = 4 GROUP BY st.store_id, st.store_name ORDER BY revenue DESC;

-- Q6. Which category is most sold (units)? And which single bike?
SELECT c.category_name, SUM(l.quantity) AS units FROM v_order_lines l JOIN production_products p ON p.product_id = l.product_id
JOIN production_categories c ON c.category_id = p.category_id WHERE l.order_status = 4 GROUP BY c.category_id, c.category_name ORDER BY units DESC LIMIT 3;
SELECT p.product_name, SUM(l.quantity) AS units FROM v_order_lines l JOIN production_products p ON p.product_id = l.product_id
WHERE l.order_status = 4 GROUP BY p.product_id, p.product_name ORDER BY units DESC LIMIT 3;

-- Q7. Which category had the most rejected orders? (distinct orders, not lines)
SELECT c.category_name, COUNT(DISTINCT o.order_id) AS rejected_orders
FROM sales_orders o JOIN sales_order_items oi ON oi.order_id = o.order_id JOIN production_products p ON p.product_id = oi.product_id
JOIN production_categories c ON c.category_id = p.category_id WHERE o.order_status = 3 GROUP BY c.category_id, c.category_name ORDER BY rejected_orders DESC LIMIT 3;

-- Q8. Least sold bike (among bikes that sold at least once), and bikes that never sold
SELECT p.product_name, SUM(l.quantity) AS units FROM v_order_lines l JOIN production_products p ON p.product_id = l.product_id
WHERE l.order_status = 4 GROUP BY p.product_id, p.product_name ORDER BY units ASC, p.product_name LIMIT 3;
SELECT COUNT(*) AS products_never_sold FROM production_products p
WHERE NOT EXISTS (SELECT 1 FROM v_order_lines l WHERE l.product_id = p.product_id AND l.order_status = 4);

-- Q9. Full name of customer 259
SELECT CONCAT(first_name, ' ', last_name) AS full_name FROM sales_customers WHERE customer_id = 259;

-- Q10. What did customer 259 buy, when, and the order status?
SELECT o.order_id, o.order_date, o.order_status, p.product_name, oi.quantity, ROUND(oi.list_price * oi.quantity * (1 - oi.discount), 2) AS line_total
FROM sales_orders o JOIN sales_order_items oi ON oi.order_id = o.order_id JOIN production_products p ON p.product_id = oi.product_id WHERE o.customer_id = 259;

-- Q11. Which staff member and store handled customer 259's order?
SELECT o.order_id, st.store_name, CONCAT(sf.first_name, ' ', sf.last_name) AS staff_member
FROM sales_orders o JOIN sales_stores st ON st.store_id = o.store_id JOIN sales_staffs sf ON sf.staff_id = o.staff_id WHERE o.customer_id = 259;

-- Q12. How many staff, and who is the lead? [fixed: also shows active staff]
SELECT COUNT(*) AS staff, SUM(active) AS active_staff, MAX(CASE WHEN manager_id IS NULL THEN CONCAT(first_name, ' ', last_name) END) AS top_of_hierarchy FROM sales_staffs;

-- Q13. Most liked brand (units sold)
SELECT b.brand_name, SUM(l.quantity) AS units FROM v_order_lines l JOIN production_products p ON p.product_id = l.product_id
JOIN production_brands b ON b.brand_id = p.brand_id WHERE l.order_status = 4 GROUP BY b.brand_id, b.brand_name ORDER BY units DESC LIMIT 3;

-- Q14. How many categories, and which sells least?
SELECT (SELECT COUNT(*) FROM production_categories) AS categories;
SELECT c.category_name, SUM(l.quantity) AS units FROM v_order_lines l JOIN production_products p ON p.product_id = l.product_id
JOIN production_categories c ON c.category_id = p.category_id WHERE l.order_status = 4 GROUP BY c.category_id, c.category_name ORDER BY units ASC LIMIT 2;

-- Q15. Which store holds the most stock of the most-liked brand? [fixed: brand is looked up, not typed in]
WITH top_brand AS (
    SELECT p.brand_id FROM v_order_lines l JOIN production_products p ON p.product_id = l.product_id
    WHERE l.order_status = 4 GROUP BY p.brand_id ORDER BY SUM(l.quantity) DESC LIMIT 1)
SELECT b.brand_name, st.store_name, SUM(sk.quantity) AS units_in_stock
FROM production_stocks sk JOIN production_products p ON p.product_id = sk.product_id JOIN top_brand t ON t.brand_id = p.brand_id
JOIN production_brands b ON b.brand_id = p.brand_id JOIN sales_stores st ON st.store_id = sk.store_id GROUP BY b.brand_name, st.store_id, st.store_name ORDER BY units_in_stock DESC;

-- Q16. Which state does best in sales? (revenue, completed orders)
SELECT st.state, ROUND(SUM(l.line_revenue), 2) AS revenue, COUNT(DISTINCT l.order_id) AS orders
FROM v_order_lines l JOIN sales_stores st ON st.store_id = l.store_id WHERE l.order_status = 4 GROUP BY st.state ORDER BY revenue DESC;

-- Q17. Discounted price of product 259 [fixed: price x (1 - discount); the first draft multiplied price by the discount]
SELECT oi.product_id, oi.list_price, oi.discount, ROUND(oi.list_price * (1 - oi.discount), 2) AS discounted_price, COUNT(*) AS order_lines
FROM sales_order_items oi WHERE oi.product_id = 259 GROUP BY oi.product_id, oi.list_price, oi.discount;

-- Q18. Details of product 44
SELECT p.product_name, p.model_year, p.list_price, c.category_name, b.brand_name,
       (SELECT SUM(quantity) FROM production_stocks WHERE product_id = p.product_id) AS total_units_in_stock
FROM production_products p JOIN production_categories c ON c.category_id = p.category_id JOIN production_brands b ON b.brand_id = p.brand_id WHERE p.product_id = 44;

-- Q19. Zip code(s) of stores in CA
SELECT store_name, zip_code FROM sales_stores WHERE state = 'CA';

-- Q20. How many states does BikeStore operate in? [fixed: COUNT(DISTINCT), not COUNT(rows)]
SELECT COUNT(DISTINCT state) AS states FROM sales_stores;

-- Q21. Children bikes sold in the last 8 months [fixed: "last 8 months" is measured from the latest completed sale, not hard-coded dates]
SELECT MAX(order_date) AS latest_completed_sale, DATE_SUB(MAX(order_date), INTERVAL 8 MONTH) AS window_start FROM sales_orders WHERE order_status = 4;
SELECT SUM(l.quantity) AS children_bikes_sold
FROM v_order_lines l JOIN production_products p ON p.product_id = l.product_id JOIN production_categories c ON c.category_id = p.category_id
WHERE l.order_status = 4 AND c.category_name = 'Children Bicycles'
  AND l.order_date > (SELECT DATE_SUB(MAX(order_date), INTERVAL 8 MONTH) FROM sales_orders WHERE order_status = 4);

-- Q22. Shipped date of the order(s) from customer 523
SELECT order_id, order_date, required_date, shipped_date, order_status FROM sales_orders WHERE customer_id = 523;

-- Q23. How many orders are still pending?
SELECT COUNT(*) AS pending_orders FROM sales_orders WHERE order_status = 1;

-- Q24. Category and brand of "Electra White Water 3i - 2018"
SELECT p.product_name, b.brand_name, c.category_name FROM production_products p JOIN production_brands b ON b.brand_id = p.brand_id
JOIN production_categories c ON c.category_id = p.category_id WHERE p.product_name LIKE 'Electra White Water 3i%';
