-- =====================================================================
-- ERD Problem 4 - Airline companies
-- Design decisions
--   * multi-valued attributes -> own tables (airline_phone, employee_qualification)
--   * birthday (day, month, year) -> one DATE column; day/month/year are derivable
--   * aircraft <-> route is M:N, with its own attributes -> table `flight`
--     (surrogate flight_id, because the same aircraft can fly the same route many times)
--   * travel time is DERIVED from departure/arrival -> view, not a column
--   * crew is NOT stored as employees: fixed 4 roles on a crew row; crew <-> aircraft is 1:1
--   * "transaction" is awkward as a table name -> financial_transaction
-- =====================================================================
DROP DATABASE IF EXISTS airline_db;
CREATE DATABASE airline_db CHARACTER SET utf8mb4;
USE airline_db;

CREATE TABLE airline (
    airline_id     INT PRIMARY KEY,
    name           VARCHAR(100) NOT NULL UNIQUE,
    address        VARCHAR(200),
    contact_person VARCHAR(100)
);

CREATE TABLE airline_phone (
    airline_id INT,
    phone      VARCHAR(25),
    PRIMARY KEY (airline_id, phone),
    FOREIGN KEY (airline_id) REFERENCES airline (airline_id) ON DELETE CASCADE
);

CREATE TABLE employee (
    employee_id INT PRIMARY KEY,
    airline_id  INT          NOT NULL,
    name        VARCHAR(100) NOT NULL,
    address     VARCHAR(200),
    birth_date  DATE,
    gender      CHAR(1),
    position    VARCHAR(60),
    CONSTRAINT ck_air_gender CHECK (gender IN ('M','F')),
    FOREIGN KEY (airline_id) REFERENCES airline (airline_id),
    INDEX idx_emp_airline (airline_id)
);

CREATE TABLE employee_qualification (
    employee_id   INT,
    qualification VARCHAR(100),
    PRIMARY KEY (employee_id, qualification),
    FOREIGN KEY (employee_id) REFERENCES employee (employee_id) ON DELETE CASCADE
);

CREATE TABLE aircraft (
    aircraft_id INT PRIMARY KEY,
    airline_id  INT         NOT NULL,                  -- each aircraft is owned by one airline
    model       VARCHAR(50) NOT NULL,
    capacity    INT         NOT NULL,
    CONSTRAINT ck_capacity CHECK (capacity > 0),
    FOREIGN KEY (airline_id) REFERENCES airline (airline_id),
    INDEX idx_air_airline (airline_id)
);

CREATE TABLE route (
    route_id       INT PRIMARY KEY,
    origin         VARCHAR(60) NOT NULL,
    destination    VARCHAR(60) NOT NULL,
    distance_km    INT         NOT NULL,
    classification ENUM('DOMESTIC','INTERNATIONAL') NOT NULL,
    CONSTRAINT ck_route_dist CHECK (distance_km > 0),
    CONSTRAINT ck_route_diff CHECK (origin <> destination)
);

CREATE TABLE flight (                                   -- the aircraft <-> route relationship
    flight_id           INT AUTO_INCREMENT PRIMARY KEY,
    aircraft_id         INT           NOT NULL,
    route_id            INT           NOT NULL,
    departure_datetime  DATETIME      NOT NULL,
    arrival_datetime    DATETIME      NOT NULL,
    num_passengers      INT           NOT NULL,
    price_per_passenger DECIMAL(10,2) NOT NULL,
    CONSTRAINT ck_flight_time CHECK (arrival_datetime > departure_datetime),
    CONSTRAINT ck_flight_pax  CHECK (num_passengers >= 0),
    CONSTRAINT ck_flight_price CHECK (price_per_passenger >= 0),
    FOREIGN KEY (aircraft_id) REFERENCES aircraft (aircraft_id),
    FOREIGN KEY (route_id)    REFERENCES route (route_id),
    UNIQUE KEY uq_flight (aircraft_id, departure_datetime),   -- an aircraft can't depart twice at once
    INDEX idx_flight_route (route_id)
);

CREATE TABLE crew (                                     -- one crew per aircraft, not employees
    crew_id             INT AUTO_INCREMENT PRIMARY KEY,
    aircraft_id         INT          NOT NULL UNIQUE,
    major_pilot         VARCHAR(100) NOT NULL,
    assistant_pilot     VARCHAR(100) NOT NULL,
    hostess_1           VARCHAR(100) NOT NULL,
    hostess_2           VARCHAR(100) NOT NULL,
    FOREIGN KEY (aircraft_id) REFERENCES aircraft (aircraft_id) ON DELETE CASCADE
);

CREATE TABLE financial_transaction (
    transaction_id   INT AUTO_INCREMENT PRIMARY KEY,
    airline_id       INT NOT NULL,
    transaction_date DATE NOT NULL,
    description      VARCHAR(200),
    amount           DECIMAL(12,2) NOT NULL,
    direction        ENUM('BUY','SELL') NOT NULL,       -- BUY = money paid, SELL = money received
    CONSTRAINT ck_amount CHECK (amount > 0),
    FOREIGN KEY (airline_id) REFERENCES airline (airline_id),
    INDEX idx_tx_airline_date (airline_id, transaction_date)
);

CREATE OR REPLACE VIEW v_flight_summary AS
SELECT f.flight_id, a.airline_id, f.aircraft_id, a.model, f.route_id,
       CONCAT(r.origin,' -> ',r.destination) AS route, r.classification,
       f.departure_datetime, f.arrival_datetime,
       TIMESTAMPDIFF(MINUTE, f.departure_datetime, f.arrival_datetime) AS travel_minutes,   -- derived
       f.num_passengers, a.capacity,
       ROUND(100 * f.num_passengers / a.capacity, 1) AS load_factor_pct,
       f.num_passengers * f.price_per_passenger      AS ticket_revenue
FROM flight f
JOIN aircraft a ON a.aircraft_id = f.aircraft_id
JOIN route    r ON r.route_id    = f.route_id;

-- ---- sample data ----
INSERT INTO airline VALUES (1,'SkyBridge Airways','1 Aviation Rd, Cairo','Hala Mostafa'),(2,'AeroNile','7 Airport Blvd, Alexandria','Tamer Fawzy');
INSERT INTO airline_phone VALUES (1,'0225550001'),(1,'0225550002'),(2,'0335550003');
INSERT INTO employee VALUES
 (1,1,'Hala Mostafa','Cairo','1984-03-12','F','Operations Manager'),
 (2,1,'Ziad Anwar','Giza','1990-07-30','M','Ground Engineer'),
 (3,2,'Tamer Fawzy','Alexandria','1979-11-02','M','Commercial Director');
INSERT INTO employee_qualification VALUES (1,'MBA'),(2,'EASA Part-66 B1'),(2,'Avionics Diploma'),(3,'IATA Dangerous Goods');
INSERT INTO aircraft VALUES (1,1,'A320',180),(2,1,'B737-800',160),(3,2,'A321',200);
INSERT INTO route VALUES (1,'Cairo','Dubai',2400,'INTERNATIONAL'),(2,'Cairo','Alexandria',200,'DOMESTIC'),(3,'Alexandria','Athens',1000,'INTERNATIONAL');
INSERT INTO flight (aircraft_id,route_id,departure_datetime,arrival_datetime,num_passengers,price_per_passenger) VALUES
 (1,1,'2025-03-01 08:00','2025-03-01 12:30',165,220.00),
 (1,2,'2025-03-02 07:00','2025-03-02 07:50',120, 35.00),
 (2,1,'2025-03-01 22:00','2025-03-02 02:20',140,210.00),
 (3,3,'2025-03-03 09:00','2025-03-03 11:10',190,150.00),
 (3,2,'2025-03-04 18:00','2025-03-04 18:55', 95, 30.00),
 (2,2,'2025-03-05 06:30','2025-03-05 07:20',150, 35.00);
INSERT INTO crew (aircraft_id,major_pilot,assistant_pilot,hostess_1,hostess_2) VALUES
 (1,'Capt. Adel Zaki','F/O Rami Hosny','Nada Ali','Rana Fathy'),
 (2,'Capt. Hany Wagdy','F/O Karim Lotfy','Salwa Amin','Mariam Said'),
 (3,'Capt. Walid Sabry','F/O Omnia Hegazy','Heba Magdy','Dalia Nour');
INSERT INTO financial_transaction (airline_id,transaction_date,description,amount,direction) VALUES
 (1,'2025-03-01','Ticket sales - flight batch 1',36300.00,'SELL'),
 (1,'2025-03-03','Engine maintenance A320',18000.00,'BUY'),
 (1,'2025-03-05','Ticket sales - domestic',9450.00,'SELL'),
 (2,'2025-03-03','Ticket sales - Athens',28500.00,'SELL'),
 (2,'2025-03-04','Fuel purchase',21000.00,'BUY');

-- ---- analysis ----
-- F1. Every flight with derived travel time, load factor and revenue
SELECT flight_id, route, classification, model, travel_minutes, num_passengers, capacity, load_factor_pct, ticket_revenue
FROM v_flight_summary ORDER BY departure_datetime;

-- F2. Revenue and average load factor per route
SELECT route, COUNT(*) AS flights, SUM(num_passengers) AS passengers,
       SUM(ticket_revenue) AS revenue, ROUND(AVG(load_factor_pct),1) AS avg_load_pct
FROM v_flight_summary GROUP BY route_id, route ORDER BY revenue DESC;

-- F3. Aircraft utilisation per airline: flights flown and hours in the air
SELECT al.name AS airline, ac.aircraft_id, ac.model, COUNT(f.flight_id) AS flights,
       ROUND(COALESCE(SUM(f.travel_minutes),0)/60, 1) AS flight_hours
FROM aircraft ac
JOIN airline al ON al.airline_id = ac.airline_id
LEFT JOIN v_flight_summary f ON f.aircraft_id = ac.aircraft_id
GROUP BY al.name, ac.aircraft_id, ac.model ORDER BY flight_hours DESC;

-- F4. Net cash position per airline (money received minus money paid)
SELECT al.name AS airline,
       SUM(CASE WHEN t.direction='SELL' THEN t.amount ELSE 0 END) AS received,
       SUM(CASE WHEN t.direction='BUY'  THEN t.amount ELSE 0 END) AS paid,
       SUM(CASE WHEN t.direction='SELL' THEN t.amount ELSE -t.amount END) AS net
FROM airline al LEFT JOIN financial_transaction t ON t.airline_id = al.airline_id
GROUP BY al.airline_id, al.name;

-- F5. Crew roster by aircraft
SELECT ac.aircraft_id, ac.model, c.major_pilot, c.assistant_pilot, CONCAT(c.hostess_1,' & ',c.hostess_2) AS hostesses
FROM crew c JOIN aircraft ac ON ac.aircraft_id = c.aircraft_id ORDER BY ac.aircraft_id;

-- F6. Domestic vs international split
SELECT classification, COUNT(*) AS flights, SUM(ticket_revenue) AS revenue,
       ROUND(100*SUM(ticket_revenue)/SUM(SUM(ticket_revenue)) OVER (),1) AS revenue_share_pct
FROM v_flight_summary GROUP BY classification;

-- F7. Employees with their airline, age and qualifications
SELECT e.name, al.name AS airline, e.position, TIMESTAMPDIFF(YEAR, e.birth_date, CURDATE()) AS age,
       GROUP_CONCAT(q.qualification SEPARATOR '; ') AS qualifications
FROM employee e JOIN airline al ON al.airline_id = e.airline_id
LEFT JOIN employee_qualification q ON q.employee_id = e.employee_id
GROUP BY e.employee_id, e.name, al.name, e.position, e.birth_date;
