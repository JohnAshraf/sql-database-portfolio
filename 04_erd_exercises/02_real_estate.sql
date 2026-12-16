-- =====================================================================
-- ERD Problem 2 - Real-estate firm
-- Business rules enforced IN the schema:
--   * employee belongs to exactly one office            (NOT NULL FK)
--   * each office has exactly one manager, who must work IN THAT office
--       -> composite FK (manager_id, office_number) -> employee(employee_id, office_number)
--   * property is listed with exactly one office; office may list none
--   * property <-> owner is M:N with percent_owned (stored on the link table)
-- Circular dependency (office <-> employee) is solved with ALTER TABLE.
-- NOTE: "percent_owned sums to 100 per property" can't be a CHECK; use the audit query R3.
-- =====================================================================
DROP DATABASE IF EXISTS real_estate;
CREATE DATABASE real_estate CHARACTER SET utf8mb4;
USE real_estate;

CREATE TABLE sales_office (
    office_number INT PRIMARY KEY,
    location      VARCHAR(100) NOT NULL,
    state         CHAR(2)      NOT NULL,
    manager_id    INT          NULL UNIQUE             -- one office per manager
);

CREATE TABLE employee (
    employee_id   INT PRIMARY KEY,
    employee_name VARCHAR(100) NOT NULL,
    office_number INT          NOT NULL,
    UNIQUE KEY uq_emp_office (employee_id, office_number),   -- target of the composite FK
    CONSTRAINT fk_emp_office FOREIGN KEY (office_number) REFERENCES sales_office (office_number)
        ON UPDATE CASCADE
);

ALTER TABLE sales_office
    ADD CONSTRAINT fk_office_manager
    FOREIGN KEY (manager_id, office_number) REFERENCES employee (employee_id, office_number);

CREATE TABLE property (
    property_id   INT PRIMARY KEY,
    address       VARCHAR(150) NOT NULL,
    city          VARCHAR(60)  NOT NULL,
    state         CHAR(2)      NOT NULL,
    zip_code      VARCHAR(10)  NOT NULL,
    office_number INT          NOT NULL,
    CONSTRAINT fk_prop_office FOREIGN KEY (office_number) REFERENCES sales_office (office_number)
        ON UPDATE CASCADE,
    INDEX idx_prop_office (office_number)
);

CREATE TABLE owner (
    owner_id   INT PRIMARY KEY,
    owner_name VARCHAR(100) NOT NULL
);

CREATE TABLE property_ownership (
    property_id   INT,
    owner_id      INT,
    percent_owned DECIMAL(5,2) NOT NULL,
    PRIMARY KEY (property_id, owner_id),
    CONSTRAINT ck_pct CHECK (percent_owned > 0 AND percent_owned <= 100),
    FOREIGN KEY (property_id) REFERENCES property (property_id) ON DELETE CASCADE,
    FOREIGN KEY (owner_id)    REFERENCES owner (owner_id)       ON DELETE CASCADE
);

-- ---- sample data (insert order: offices -> employees -> assign managers) ----
INSERT INTO sales_office (office_number,location,state) VALUES (1,'Downtown Houston','TX'),(2,'Lakeside San Diego','CA'),(3,'Austin North','TX');
INSERT INTO employee VALUES (1,'Mona Adel',1),(2,'Karim Samir',1),(3,'Lena Fox',2),(4,'Omar Hady',3);
UPDATE sales_office SET manager_id = 1 WHERE office_number = 1;
UPDATE sales_office SET manager_id = 3 WHERE office_number = 2;
UPDATE sales_office SET manager_id = 4 WHERE office_number = 3;
INSERT INTO property VALUES
 (1,'12 Oak St','Houston','TX','77002',1),
 (2,'9 Pine Ave','Austin','TX','78701',1),
 (3,'55 Bay Rd','San Diego','CA','92101',2),
 (4,'7 Lake View','San Diego','CA','92102',2);
INSERT INTO owner VALUES (1,'Hassan Ali'),(2,'Sara Nabil'),(3,'Dina Raouf');
INSERT INTO property_ownership VALUES (1,1,60),(1,2,40),(2,3,100),(3,1,50),(3,3,30);   -- property 3 only 80% assigned; 4 has no owner

-- Proof of the manager rule: manager 2 works in office 1, so this MUST fail
-- UPDATE sales_office SET manager_id = 2 WHERE office_number = 2;   -- ERROR 1452

-- ---- analysis ----
-- R1. Offices, their manager, staff and listings (office with no listings still shows)
SELECT o.office_number, o.location, m.employee_name AS manager,
       COUNT(DISTINCT e.employee_id) AS staff, COUNT(DISTINCT p.property_id) AS listings
FROM sales_office o
JOIN employee m ON m.employee_id = o.manager_id
LEFT JOIN employee e ON e.office_number = o.office_number
LEFT JOIN property p ON p.office_number = o.office_number
GROUP BY o.office_number, o.location, m.employee_name;

-- R2. Owners holding more than one property, with their average stake
SELECT w.owner_name, COUNT(*) AS properties, ROUND(AVG(po.percent_owned),1) AS avg_stake_pct
FROM property_ownership po JOIN owner w ON w.owner_id = po.owner_id
GROUP BY w.owner_id, w.owner_name HAVING COUNT(*) > 1;

-- R3. AUDIT: ownership that does not add up to 100% (or has no owner at all)
SELECT p.property_id, p.address, COALESCE(SUM(po.percent_owned),0) AS assigned_pct
FROM property p LEFT JOIN property_ownership po ON po.property_id = p.property_id
GROUP BY p.property_id, p.address
HAVING assigned_pct <> 100;

-- R4. Listings per state
SELECT state, COUNT(*) AS listings FROM property GROUP BY state ORDER BY listings DESC;
