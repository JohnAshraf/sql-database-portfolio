-- =====================================================================
-- Company (EMPLOYEE / DEPARTMENT / PROJECT) | schema.sql
-- Improvements vs. first draft:
--   * department.locations (multi-valued, violates 1NF) -> dept_locations table
--   * CHECK constraints (sex, salary, hours) + trigger blocking self-supervision
--     (MySQL forbids CHECKs on columns that have ON DELETE/UPDATE actions)
--   * explicit ON DELETE rules + FK indexes
--   * circular EMPLOYEE <-> DEPARTMENT dependency solved by adding the
--     manager FK with ALTER TABLE after both tables exist
-- =====================================================================
DROP DATABASE IF EXISTS company_erd;
CREATE DATABASE company_erd CHARACTER SET utf8mb4;
USE company_erd;

CREATE TABLE department (
    dnum           INT PRIMARY KEY,
    dname          VARCHAR(50) NOT NULL UNIQUE,
    mgr_ssn        CHAR(9)     NULL,            -- FK added below (circular dependency)
    mgr_start_date DATE        NULL
) ENGINE=InnoDB;

CREATE TABLE dept_locations (                   -- 1NF fix: one row per location
    dnum     INT          NOT NULL,
    location VARCHAR(50)  NOT NULL,
    PRIMARY KEY (dnum, location),
    CONSTRAINT fk_loc_dept FOREIGN KEY (dnum) REFERENCES department (dnum)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE employee (
    ssn       CHAR(9) PRIMARY KEY,
    fname     VARCHAR(50)   NOT NULL,
    lname     VARCHAR(50)   NOT NULL,
    address   VARCHAR(100),
    bdate     DATE,
    sex       CHAR(1),
    salary    DECIMAL(10,2),
    super_ssn CHAR(9)       NULL,               -- recursive 1:N (supervisor)
    dno       INT           NULL,
    CONSTRAINT ck_emp_sex    CHECK (sex IN ('M','F')),
    CONSTRAINT ck_emp_salary CHECK (salary IS NULL OR salary >= 0),
    CONSTRAINT fk_emp_dept  FOREIGN KEY (dno)       REFERENCES department (dnum)
        ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT fk_emp_super FOREIGN KEY (super_ssn) REFERENCES employee (ssn)
        ON DELETE SET NULL ON UPDATE CASCADE,
    INDEX idx_emp_dno (dno),
    INDEX idx_emp_super (super_ssn)
) ENGINE=InnoDB;

ALTER TABLE department
    ADD CONSTRAINT fk_dept_mgr FOREIGN KEY (mgr_ssn) REFERENCES employee (ssn)
        ON DELETE SET NULL ON UPDATE CASCADE;

CREATE TABLE project (
    pnumber   INT PRIMARY KEY,
    pname     VARCHAR(50) NOT NULL UNIQUE,
    plocation VARCHAR(50),
    dnum      INT         NOT NULL,             -- every project is controlled by a department
    CONSTRAINT fk_proj_dept FOREIGN KEY (dnum) REFERENCES department (dnum)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    INDEX idx_proj_dnum (dnum)
) ENGINE=InnoDB;

CREATE TABLE works_on (                          -- M:N employee <-> project
    essn  CHAR(9),
    pno   INT,
    hours DECIMAL(5,2) NOT NULL DEFAULT 0,
    PRIMARY KEY (essn, pno),
    CONSTRAINT ck_hours CHECK (hours >= 0 AND hours <= 168),
    CONSTRAINT fk_wo_emp  FOREIGN KEY (essn) REFERENCES employee (ssn)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_wo_proj FOREIGN KEY (pno)  REFERENCES project (pnumber)
        ON DELETE CASCADE ON UPDATE CASCADE,
    INDEX idx_wo_pno (pno)
) ENGINE=InnoDB;

CREATE TABLE dependent (                         -- weak entity (owner: employee)
    essn           CHAR(9),
    dependent_name VARCHAR(50),
    sex            CHAR(1),
    bdate          DATE,
    relationship   VARCHAR(25),
    PRIMARY KEY (essn, dependent_name),
    CONSTRAINT ck_dep_sex CHECK (sex IN ('M','F')),
    CONSTRAINT fk_dep_emp FOREIGN KEY (essn) REFERENCES employee (ssn)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- =====================================================================
-- Sample data (insert order resolves the circular dependency:
-- departments -> employees -> supervisors -> managers)
-- =====================================================================
START TRANSACTION;

INSERT INTO department (dnum, dname) VALUES (1,'Research'),(2,'Administration'),(3,'Headquarters');

INSERT INTO dept_locations VALUES
 (1,'Houston'),(1,'Bellaire'),(1,'Sugarland'),(2,'Dallas'),(3,'New York');

INSERT INTO employee (ssn,fname,lname,address,bdate,sex,salary,dno) VALUES
 ('123456789','John','Smith','Houston','1965-01-09','M',30000,1),
 ('333445555','Franklin','Wong','Houston','1955-12-08','M',40000,1),
 ('999887777','Alicia','Zelaya','Dallas','1968-01-19','F',25000,2),
 ('987654321','Jennifer','Wallace','New York','1941-06-20','F',43000,3),
 ('666884444','Ramesh','Narayan','Houston','1962-09-15','M',38000,1),
 ('453453453','Joyce','English','Houston','1972-07-31','F',25000,1),
 ('987987987','Ahmad','Jabbar','Dallas','1969-03-29','M',25000,2);

UPDATE employee SET super_ssn='333445555' WHERE ssn IN ('123456789','666884444','453453453');
UPDATE employee SET super_ssn='987654321' WHERE ssn IN ('333445555','999887777');
UPDATE employee SET super_ssn='999887777' WHERE ssn = '987987987';

UPDATE department SET mgr_ssn='333445555', mgr_start_date='1988-05-22' WHERE dnum=1;
UPDATE department SET mgr_ssn='999887777', mgr_start_date='2001-06-19' WHERE dnum=2;
UPDATE department SET mgr_ssn='987654321', mgr_start_date='1995-01-01' WHERE dnum=3;

INSERT INTO project VALUES
 (1,'ProductX','Bellaire',1),(2,'ProductY','Sugarland',1),(3,'ProductZ','Houston',1),
 (10,'Computerization','Stafford',3),(20,'Reorganization','Houston',3),(30,'Newbenefits','Stafford',2);

INSERT INTO works_on VALUES
 ('123456789',1,32.5),('123456789',2,7.5),('666884444',3,40.0),
 ('453453453',1,20.0),('453453453',2,20.0),
 ('333445555',2,10.0),('333445555',3,10.0),('333445555',10,10.0),('333445555',20,10.0),
 ('999887777',30,30.0),('999887777',10,10.0),
 ('987987987',10,35.0),('987987987',30,5.0),
 ('987654321',30,20.0),('987654321',20,15.0);

INSERT INTO dependent VALUES
 ('333445555','Alice','F','1986-04-05','Daughter'),
 ('333445555','Theodore','M','1983-10-25','Son'),
 ('333445555','Joy','F','1958-05-03','Spouse'),
 ('987654321','Abner','M','1942-02-28','Spouse'),
 ('123456789','Michael','M','1988-01-04','Son'),
 ('123456789','Alice','F','1988-12-30','Daughter'),
 ('123456789','Elizabeth','F','1967-05-05','Spouse');

COMMIT;

-- Nobody can supervise themselves (CHECK is not allowed on a FK column with referential actions)
DROP TRIGGER IF EXISTS trg_emp_no_self_super;
DELIMITER //
CREATE TRIGGER trg_emp_no_self_super BEFORE UPDATE ON employee
FOR EACH ROW
BEGIN
    IF NEW.super_ssn IS NOT NULL AND NEW.super_ssn = NEW.ssn THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'An employee cannot supervise themselves';
    END IF;
END //
DELIMITER ;

-- Handy "show everything" procedure (replaces the invalid CREATE VIEW over several SELECTs)
DROP PROCEDURE IF EXISTS ShowAllTables;
DELIMITER //
CREATE PROCEDURE ShowAllTables()
BEGIN
    SELECT * FROM department;
    SELECT * FROM dept_locations;
    SELECT * FROM employee;
    SELECT * FROM project;
    SELECT * FROM works_on;
    SELECT * FROM dependent;
END //
DELIMITER ;
