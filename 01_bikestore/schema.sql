-- =====================================================================
-- BikeStore | schema.sql
-- Engine: MySQL 8+ / MariaDB 10.5+
-- Fixes vs. first draft:
--   * Tables created in dependency order (brands/categories BEFORE products)
--   * CHECK constraints, sensible ON DELETE rules, indexes on every FK
--   * Reporting views so analysis queries stay readable
-- =====================================================================
DROP DATABASE IF EXISTS bike_store;
CREATE DATABASE bike_store CHARACTER SET utf8mb4;
USE bike_store;

-- ---------- Reference / lookup tables ----------
CREATE TABLE sales_stores (
    store_id    INT PRIMARY KEY,
    store_name  VARCHAR(255) NOT NULL,
    phone       VARCHAR(25),
    email       VARCHAR(255),
    street      VARCHAR(255),
    city        VARCHAR(255),
    state       VARCHAR(10),
    zip_code    VARCHAR(5)
) ENGINE=InnoDB;

CREATE TABLE production_brands (
    brand_id    INT PRIMARY KEY,
    brand_name  VARCHAR(255) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE production_categories (
    category_id   INT PRIMARY KEY,
    category_name VARCHAR(255) NOT NULL
) ENGINE=InnoDB;

-- ---------- People ----------
CREATE TABLE sales_staffs (
    staff_id    INT PRIMARY KEY,
    first_name  VARCHAR(50)  NOT NULL,
    last_name   VARCHAR(50)  NOT NULL,
    email       VARCHAR(255) NOT NULL UNIQUE,
    phone       VARCHAR(25),
    active      TINYINT      NOT NULL DEFAULT 1,
    store_id    INT          NOT NULL,
    manager_id  INT          NULL,               -- NULL = top of the hierarchy
    CONSTRAINT ck_staff_active CHECK (active IN (0,1)),
    CONSTRAINT fk_staff_store   FOREIGN KEY (store_id)   REFERENCES sales_stores (store_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_staff_manager FOREIGN KEY (manager_id) REFERENCES sales_staffs (staff_id)
        ON DELETE SET NULL ON UPDATE CASCADE,
    INDEX idx_staff_store (store_id),
    INDEX idx_staff_manager (manager_id)
) ENGINE=InnoDB;

CREATE TABLE sales_customers (
    customer_id INT PRIMARY KEY,
    first_name  VARCHAR(255) NOT NULL,
    last_name   VARCHAR(255) NOT NULL,
    phone       VARCHAR(25),
    email       VARCHAR(255) NOT NULL,
    street      VARCHAR(255),
    city        VARCHAR(50),
    state       VARCHAR(25),
    zip_code    VARCHAR(5),
    INDEX idx_customer_name (last_name, first_name)
) ENGINE=InnoDB;

-- ---------- Catalogue ----------
CREATE TABLE production_products (
    product_id   INT PRIMARY KEY,
    product_name VARCHAR(255)  NOT NULL,
    brand_id     INT           NOT NULL,
    category_id  INT           NOT NULL,
    model_year   SMALLINT      NOT NULL,
    list_price   DECIMAL(10,2) NOT NULL,
    CONSTRAINT ck_product_price CHECK (list_price >= 0),
    CONSTRAINT fk_product_brand    FOREIGN KEY (brand_id)    REFERENCES production_brands (brand_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_product_category FOREIGN KEY (category_id) REFERENCES production_categories (category_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    INDEX idx_product_brand (brand_id),
    INDEX idx_product_category (category_id)
) ENGINE=InnoDB;

CREATE TABLE production_stocks (
    store_id   INT,
    product_id INT,
    quantity   INT NOT NULL DEFAULT 0,
    PRIMARY KEY (store_id, product_id),
    CONSTRAINT ck_stock_qty CHECK (quantity >= 0),
    CONSTRAINT fk_stock_store   FOREIGN KEY (store_id)   REFERENCES sales_stores (store_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_stock_product FOREIGN KEY (product_id) REFERENCES production_products (product_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ---------- Sales ----------
CREATE TABLE sales_orders (
    order_id      INT PRIMARY KEY,
    customer_id   INT      NOT NULL,
    order_status  TINYINT  NOT NULL,   -- 1 Pending | 2 Processing | 3 Rejected | 4 Completed
    order_date    DATE     NOT NULL,
    required_date DATE     NOT NULL,
    shipped_date  DATE     NULL,       -- NULL until shipped (always NULL for rejected orders)
    store_id      INT      NOT NULL,
    staff_id      INT      NOT NULL,
    CONSTRAINT ck_order_status CHECK (order_status BETWEEN 1 AND 4),
    CONSTRAINT ck_order_dates  CHECK (required_date >= order_date),
    -- RESTRICT: deleting a customer/staff/store must never silently erase sales history
    CONSTRAINT fk_order_customer FOREIGN KEY (customer_id) REFERENCES sales_customers (customer_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_order_store    FOREIGN KEY (store_id)    REFERENCES sales_stores (store_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_order_staff    FOREIGN KEY (staff_id)    REFERENCES sales_staffs (staff_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    INDEX idx_order_customer (customer_id),
    INDEX idx_order_store (store_id),
    INDEX idx_order_staff (staff_id),
    INDEX idx_order_date (order_date)
) ENGINE=InnoDB;

CREATE TABLE sales_order_items (
    order_id   INT,
    item_id    INT,
    product_id INT           NOT NULL,
    quantity   INT           NOT NULL,
    list_price DECIMAL(10,2) NOT NULL,   -- price AT TIME OF SALE (may differ from today's list price)
    discount   DECIMAL(4,2)  NOT NULL DEFAULT 0,
    PRIMARY KEY (order_id, item_id),
    CONSTRAINT ck_item_qty      CHECK (quantity > 0),
    CONSTRAINT ck_item_discount CHECK (discount >= 0 AND discount <= 1),
    CONSTRAINT fk_item_order   FOREIGN KEY (order_id)   REFERENCES sales_orders (order_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_item_product FOREIGN KEY (product_id) REFERENCES production_products (product_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    INDEX idx_item_product (product_id)
) ENGINE=InnoDB;

-- ---------- Reporting views ----------
-- One row per order line, with revenue already calculated.
CREATE OR REPLACE VIEW v_order_lines AS
SELECT  o.order_id, oi.item_id, o.order_date, o.required_date, o.shipped_date,
        o.order_status, o.customer_id, o.store_id, o.staff_id,
        oi.product_id, oi.quantity,
        ROUND(oi.list_price * oi.quantity * (1 - oi.discount), 2) AS line_revenue
FROM    sales_orders o
JOIN    sales_order_items oi ON oi.order_id = o.order_id;

-- One row per order.
CREATE OR REPLACE VIEW v_order_totals AS
SELECT  order_id, customer_id, store_id, staff_id, order_status, order_date,
        SUM(quantity)     AS units,
        SUM(line_revenue) AS order_total
FROM    v_order_lines
GROUP BY order_id, customer_id, store_id, staff_id, order_status, order_date;
