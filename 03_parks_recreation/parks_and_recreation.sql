-- =====================================================================
-- Parks_and_Recreation | NTI MySQL Task 1
-- Steps follow the assignment sheet; a "Bonus" section adds analysis.
-- =====================================================================

-- 1) Create the database      2) Use it
DROP DATABASE IF EXISTS Parks_and_Recreation;
CREATE DATABASE Parks_and_Recreation CHARACTER SET utf8mb4;
USE Parks_and_Recreation;

-- 3) Create the tables
CREATE TABLE employee_demographics (
    employee_id INT          NOT NULL,
    first_name  VARCHAR(50),
    last_name   VARCHAR(50),
    age         INT,
    gender      VARCHAR(10),
    birth_date  DATE
);

CREATE TABLE employee_salary (
    employee_id INT          NOT NULL,
    first_name  VARCHAR(50),
    last_name   VARCHAR(50),
    occupation  VARCHAR(100),
    salary      INT,
    dept_id     INT          NULL      -- NULL allowed: Andy has no department
);

CREATE TABLE parks_departments (
    department_id   INT NOT NULL,
    department_name VARCHAR(50) NOT NULL
);

-- ...then "modify" the keys, exactly as the task asks
ALTER TABLE employee_demographics
    MODIFY employee_id INT NOT NULL,
    ADD PRIMARY KEY (employee_id);

ALTER TABLE employee_salary
    ADD PRIMARY KEY (employee_id);                       -- same key, so the two tables join 1:1

ALTER TABLE parks_departments
    MODIFY department_id INT NOT NULL AUTO_INCREMENT,
    ADD PRIMARY KEY (department_id);

-- 4) Insert rows
INSERT INTO parks_departments (department_name) VALUES
 ('Parks and Recreation'),('Animal Control'),('Public Works'),
 ('Healthcare'),('Library'),('Finance');                -- ids 1..6 via AUTO_INCREMENT

INSERT INTO employee_demographics VALUES
 (1,'Leslie','Knope',44,'Female','1979-09-25'),
 (3,'Tom','Haverford',36,'Male','1987-03-04'),
 (4,'April','Ludgate',29,'Female','1994-03-27'),
 (5,'Jerry','Gergich',61,'Male','1962-08-28'),
 (6,'Donna','Meagle',46,'Female','1977-07-30'),
 (7,'Ann','Perkins',35,'Female','1988-12-01'),
 (8,'Chris','Traeger',43,'Male','1980-11-11'),
 (9,'Ben','Wyatt',38,'Male','1985-07-26'),
 (10,'Andy','Dwyer',34,'Male','1989-03-25'),
 (11,'Mark','Brendanawicz',40,'Male','1983-06-14'),
 (12,'Craig','Middlebrooks',37,'Male','1986-07-27');

INSERT INTO employee_salary VALUES
 (1,'Leslie','Knope','Deputy Director of Parks and Recreation',75000,1),
 (2,'Ron','Swanson','Director of Parks and Recreation',70000,1),
 (3,'Tom','Haverford','Entrepreneur',50000,1),
 (4,'April','Ludgate','Assistant to the Director of Parks and Recreation',25000,1),
 (5,'Jerry','Gergich','Office Manager',50000,1),
 (6,'Donna','Meagle','Office Manager',60000,1),
 (7,'Ann','Perkins','Nurse',55000,4),
 (8,'Chris','Traeger','City Manager',90000,3),
 (9,'Ben','Wyatt','State Auditor',70000,6),
 (10,'Andy','Dwyer','Shoe Shiner and Musician',20000,NULL),
 (11,'Mark','Brendanawicz','City Planner',57000,3),
 (12,'Craig','Middlebrooks','Parks Director',65000,1);

-- Referential integrity once all parent rows exist
ALTER TABLE employee_salary
    ADD CONSTRAINT fk_salary_dept FOREIGN KEY (dept_id) REFERENCES parks_departments (department_id);

-- 5) Show the 3 tables
SELECT * FROM employee_demographics;
SELECT * FROM employee_salary;
SELECT * FROM parks_departments;

-- 6) WHERE filters
SELECT * FROM employee_salary        WHERE salary > 50000;      -- strictly more than 50k (Tom, Jerry excluded)
SELECT * FROM employee_salary        WHERE salary >= 50000;     -- now Tom and Jerry (exactly 50k) appear too
SELECT * FROM employee_demographics  WHERE gender != 'Female';
SELECT * FROM employee_demographics  WHERE birth_date > '1985-01-01';

-- 7) First character of first_name is 'a'  (LIKE is case-insensitive here -> April, Ann, Andy)
SELECT * FROM employee_demographics WHERE first_name LIKE 'a%';

-- 8) GROUP BY gender
SELECT gender FROM employee_demographics GROUP BY gender;
SELECT gender, COUNT(*) AS employees, ROUND(AVG(age),1) AS avg_age
FROM employee_demographics GROUP BY gender;

-- 9) GROUP BY occupation
--    NOTICE: "Office Manager" appears ONCE although Jerry and Donna both hold it.
--    GROUP BY collapses identical values into one row; add COUNT(*) to see the hidden duplicates.
SELECT occupation FROM employee_salary GROUP BY occupation;
SELECT occupation, COUNT(*) AS people, AVG(salary) AS avg_salary
FROM employee_salary GROUP BY occupation HAVING COUNT(*) > 1;

-- 10) ORDER BY first_name ascending, first 4 records
SELECT * FROM employee_demographics ORDER BY first_name ASC LIMIT 4;

-- 11) String / numeric functions
SELECT first_name,
       UPPER(first_name)                         AS upper_name,
       LOWER(last_name)                          AS lower_last,
       LEFT(first_name, 3)                       AS first_3,
       RIGHT(last_name, 3)                       AS last_3,
       LOCATE('e', first_name)                   AS pos_of_e,
       CONCAT(first_name, ' ', last_name)        AS full_name,
       LENGTH(first_name)                        AS name_length,
       SUBSTR(first_name, 2, 3)                  AS chars_2_to_4,
       ROUND(age / 7, 2)                         AS age_div_7,
       REPLACE(last_name, 'a', '*')              AS masked_a,
       TRIM(CONCAT('  ', first_name, '  '))      AS trimmed
FROM employee_demographics;

-- ---------------------------------------------------------------------
-- Bonus: joins & analysis across the three tables
-- ---------------------------------------------------------------------
-- B1. Everyone with their department (LEFT JOIN keeps Andy, who has no dept)
SELECT s.employee_id, CONCAT(s.first_name,' ',s.last_name) AS employee,
       s.occupation, s.salary, COALESCE(d.department_name,'(unassigned)') AS department
FROM   employee_salary s
LEFT JOIN parks_departments d ON d.department_id = s.dept_id
ORDER BY s.salary DESC;

-- B2. Payroll per department, INCLUDING departments with nobody in them
SELECT d.department_name, COUNT(s.employee_id) AS headcount,
       COALESCE(SUM(s.salary),0) AS payroll, ROUND(AVG(s.salary)) AS avg_salary
FROM   parks_departments d
LEFT JOIN employee_salary s ON s.dept_id = d.department_id
GROUP BY d.department_id, d.department_name
ORDER BY payroll DESC;

-- B3. Employees in the salary table missing from demographics (data-quality check)
SELECT s.employee_id, s.first_name, s.last_name
FROM   employee_salary s
LEFT JOIN employee_demographics e ON e.employee_id = s.employee_id
WHERE  e.employee_id IS NULL;

-- B4. Pay vs. gender (inner join - only people present in both tables)
SELECT e.gender, COUNT(*) AS employees, ROUND(AVG(s.salary)) AS avg_salary
FROM   employee_demographics e
JOIN   employee_salary s ON s.employee_id = e.employee_id
GROUP BY e.gender;

-- B5. Salary rank inside each department
SELECT d.department_name, s.first_name, s.salary,
       RANK() OVER (PARTITION BY s.dept_id ORDER BY s.salary DESC) AS rank_in_dept
FROM   employee_salary s JOIN parks_departments d ON d.department_id = s.dept_id
ORDER BY d.department_name, rank_in_dept;
