-- =====================================================================
-- BikeStore | programmability.sql  (run AFTER loading data)
-- Trigger is created last on purpose: if it existed during a bulk import
-- of historical orders it would wrongly subtract stock for old sales.
-- =====================================================================
USE bike_store;
DROP PROCEDURE IF EXISTS sp_customer_orders;
DROP TRIGGER   IF EXISTS trg_item_reduce_stock;

DELIMITER //

-- 1) Everything a customer bought, with status text and totals
CREATE PROCEDURE sp_customer_orders(IN p_customer_id INT)
BEGIN
    SELECT  c.customer_id,
            CONCAT(c.first_name, ' ', c.last_name) AS customer,
            t.order_id, t.order_date,
            CASE t.order_status WHEN 1 THEN 'Pending' WHEN 2 THEN 'Processing'
                                WHEN 3 THEN 'Rejected' WHEN 4 THEN 'Completed' END AS status,
            t.units, t.order_total
    FROM    sales_customers c
    JOIN    v_order_totals  t ON t.customer_id = c.customer_id
    WHERE   c.customer_id = p_customer_id
    ORDER BY t.order_date;
END //

-- 2) Keep inventory in sync when a new order line is added.
--    The CHECK (quantity >= 0) on production_stocks blocks overselling.
CREATE TRIGGER trg_item_reduce_stock
AFTER INSERT ON sales_order_items
FOR EACH ROW
BEGIN
    UPDATE production_stocks
    SET    quantity = quantity - NEW.quantity
    WHERE  product_id = NEW.product_id
      AND  store_id   = (SELECT store_id FROM sales_orders WHERE order_id = NEW.order_id);
END //

DELIMITER ;
