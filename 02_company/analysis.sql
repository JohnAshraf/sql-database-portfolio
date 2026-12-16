-- =====================================================================
-- Company | analysis.sql   (MySQL 8+ / MariaDB 10.5+)
-- Salary is treated as an ANNUAL figure.
-- =====================================================================
USE company_erd;

-- Q1. Employee first name, last name, salary and department number
SELECT fname, lname, salary, dno FROM employee ORDER BY dno, salary DESC;

-- Q2. Projects, their location and the responsible department
SELECT p.pname, p.plocation, d.dnum, d.dname
FROM   project p JOIN department d ON d.dnum = p.dnum
ORDER BY d.dnum, p.pname;

-- Q3. Annual commission = 10% of annual salary
--     (first draft used salary*1.1, which is salary PLUS 10%)
SELECT CONCAT(fname,' ',lname) AS full_name,
       salary,
       ROUND(salary * 0.10, 2) AS `ANNUAL COMM`
FROM   employee
ORDER BY `ANNUAL COMM` DESC;

-- Q4. Female employees: names and salaries
SELECT ssn, CONCAT(fname,' ',lname) AS full_name, salary FROM employee WHERE sex = 'F';

-- Q5. Departments managed by a given manager (SSN is CHAR -> compare as a string!)
SELECT dnum, dname, mgr_ssn FROM department WHERE mgr_ssn = '999887777';

-- Q6. Projects controlled by department 1
SELECT pnumber, pname, plocation, dnum FROM project WHERE dnum = 1;

-- Q7. Employees working on more than one project
SELECT CONCAT(e.fname,' ',e.lname) AS full_name, COUNT(*) AS projects
FROM   employee e JOIN works_on w ON w.essn = e.ssn
GROUP BY e.ssn, e.fname, e.lname
HAVING COUNT(*) > 1
ORDER BY projects DESC, full_name;

-- Q8. Total hours per employee
SELECT CONCAT(e.fname,' ',e.lname) AS full_name, SUM(w.hours) AS total_hours
FROM   employee e JOIN works_on w ON w.essn = e.ssn
GROUP BY e.ssn, e.fname, e.lname
ORDER BY total_hours DESC, full_name;

-- Q9. Employees with at least one dependent (and how many)
SELECT CONCAT(e.fname,' ',e.lname) AS full_name, COUNT(*) AS dependents
FROM   employee e JOIN dependent d ON d.essn = e.ssn
GROUP BY e.ssn, e.fname, e.lname
ORDER BY dependents DESC, full_name;

-- Q10. Employees who do NOT supervise anyone
--      (first draft tested super_ssn IS NULL, which finds people with no boss)
SELECT CONCAT(e.fname,' ',e.lname) AS full_name
FROM   employee e
WHERE  NOT EXISTS (SELECT 1 FROM employee s WHERE s.super_ssn = e.ssn)
ORDER BY full_name;

-- Q11. Every project with head-count and total hours (LEFT JOIN keeps empty projects)
SELECT p.pnumber, p.pname, COUNT(w.essn) AS employees, COALESCE(SUM(w.hours),0) AS total_hours
FROM   project p LEFT JOIN works_on w ON w.pno = p.pnumber
GROUP BY p.pnumber, p.pname
ORDER BY employees DESC, p.pnumber;

-- ---------------------------- Advanced ----------------------------

-- Q12. Department payroll summary
SELECT d.dname,
       COUNT(e.ssn)                AS headcount,
       ROUND(AVG(e.salary), 2)     AS avg_salary,
       MIN(e.salary)               AS min_salary,
       MAX(e.salary)               AS max_salary,
       SUM(e.salary)               AS payroll
FROM   department d LEFT JOIN employee e ON e.dno = d.dnum
GROUP BY d.dnum, d.dname
ORDER BY payroll DESC;

-- Q13. Employees earning above their department average (window function)
SELECT dname, full_name, salary, dept_avg
FROM (
    SELECT d.dname, CONCAT(e.fname,' ',e.lname) AS full_name, e.salary,
           ROUND(AVG(e.salary) OVER (PARTITION BY e.dno), 2) AS dept_avg
    FROM   employee e JOIN department d ON d.dnum = e.dno
) t
WHERE salary > dept_avg
ORDER BY dname, salary DESC;

-- Q14. Salary rank inside each department
SELECT d.dname, CONCAT(e.fname,' ',e.lname) AS full_name, e.salary,
       DENSE_RANK() OVER (PARTITION BY e.dno ORDER BY e.salary DESC) AS salary_rank
FROM   employee e JOIN department d ON d.dnum = e.dno
ORDER BY d.dname, salary_rank, full_name;

-- Q15. Org chart (recursive CTE): who reports to whom, at what level
WITH RECURSIVE org AS (
    SELECT ssn, CONCAT(fname,' ',lname) AS emp, super_ssn, 0 AS level,
           CAST(CONCAT(fname,' ',lname) AS CHAR(500)) AS chain
    FROM   employee WHERE super_ssn IS NULL
    UNION ALL
    SELECT e.ssn, CONCAT(e.fname,' ',e.lname), e.super_ssn, o.level + 1,
           CONCAT(o.chain,' > ',e.fname,' ',e.lname)
    FROM   employee e JOIN org o ON e.super_ssn = o.ssn
)
SELECT level, emp, chain FROM org ORDER BY chain;

-- Q16. Department managers and tenure
SELECT d.dname, CONCAT(e.fname,' ',e.lname) AS manager, d.mgr_start_date,
       TIMESTAMPDIFF(YEAR, d.mgr_start_date, CURDATE()) AS years_as_manager
FROM   department d JOIN employee e ON e.ssn = d.mgr_ssn
ORDER BY years_as_manager DESC;

-- Q17. Cross-department work: employees on projects owned by another department
SELECT CONCAT(e.fname,' ',e.lname) AS full_name, ed.dname AS home_dept,
       p.pname, pd.dname AS project_dept, w.hours
FROM   works_on w
JOIN   employee   e  ON e.ssn = w.essn
JOIN   department ed ON ed.dnum = e.dno
JOIN   project    p  ON p.pnumber = w.pno
JOIN   department pd ON pd.dnum = p.dnum
WHERE  e.dno <> p.dnum
ORDER BY full_name, p.pname;

-- Q18. Average salary by gender per department
SELECT d.dname,
       ROUND(AVG(CASE WHEN e.sex='F' THEN e.salary END), 2) AS avg_female,
       ROUND(AVG(CASE WHEN e.sex='M' THEN e.salary END), 2) AS avg_male
FROM   department d JOIN employee e ON e.dno = d.dnum
GROUP BY d.dnum, d.dname;

-- Q19. Departments with all their locations in one cell
SELECT d.dname, GROUP_CONCAT(l.location ORDER BY l.location SEPARATOR ', ') AS locations
FROM   department d JOIN dept_locations l ON l.dnum = d.dnum
GROUP BY d.dnum, d.dname;

-- Q20. Data-quality check: employees whose weekly hours do not add up to 40
SELECT CONCAT(e.fname,' ',e.lname) AS full_name, SUM(w.hours) AS total_hours
FROM   employee e JOIN works_on w ON w.essn = e.ssn
GROUP BY e.ssn, e.fname, e.lname
HAVING SUM(w.hours) <> 40;
