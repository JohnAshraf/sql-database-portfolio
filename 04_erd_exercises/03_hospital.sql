-- =====================================================================
-- ERD Problem 3 - General Hospital
-- Rules enforced in the schema
--   * patient -> exactly one ward and exactly one LEADING consultant
--   * patient <-> consultant "examines" is a separate M:N (extra consultants)
--   * ward has exactly one supervising nurse; a nurse supervises at most one ward
--     and must SERVE in that ward (composite FK, same trick as real-estate)
--   * every drug administration records nurse, patient, drug, dosage, date+time
--   * drug has >1 brand names -> separate multi-valued table drug_brand
-- =====================================================================
DROP DATABASE IF EXISTS hospital;
CREATE DATABASE hospital CHARACTER SET utf8mb4;
USE hospital;

CREATE TABLE ward (
    ward_id             INT PRIMARY KEY,
    name                VARCHAR(80) NOT NULL UNIQUE,
    supervisor_nurse_id INT NULL UNIQUE               -- a nurse supervises only one ward
);

CREATE TABLE nurse (
    nurse_id INT PRIMARY KEY,                          -- "nurse number"
    name     VARCHAR(100) NOT NULL,
    address  VARCHAR(200),
    ward_id  INT NOT NULL,                             -- each nurse serves in one ward
    UNIQUE KEY uq_nurse_ward (nurse_id, ward_id),
    CONSTRAINT fk_nurse_ward FOREIGN KEY (ward_id) REFERENCES ward (ward_id) ON UPDATE CASCADE
);

ALTER TABLE ward
    ADD CONSTRAINT fk_ward_supervisor
    FOREIGN KEY (supervisor_nurse_id, ward_id) REFERENCES nurse (nurse_id, ward_id);

CREATE TABLE consultant (
    consultant_id INT PRIMARY KEY,
    name          VARCHAR(100) NOT NULL
);

CREATE TABLE patient (
    patient_id            INT PRIMARY KEY,
    name                  VARCHAR(100) NOT NULL,
    date_of_birth         DATE NOT NULL,
    ward_id               INT  NOT NULL,
    leading_consultant_id INT  NOT NULL,
    CONSTRAINT fk_pat_ward FOREIGN KEY (ward_id) REFERENCES ward (ward_id),
    CONSTRAINT fk_pat_lead FOREIGN KEY (leading_consultant_id) REFERENCES consultant (consultant_id),
    INDEX idx_pat_ward (ward_id), INDEX idx_pat_lead (leading_consultant_id)
);

CREATE TABLE patient_examination (                     -- additional consultants who examine a patient
    patient_id    INT,
    consultant_id INT,
    PRIMARY KEY (patient_id, consultant_id),
    FOREIGN KEY (patient_id)    REFERENCES patient (patient_id)       ON DELETE CASCADE,
    FOREIGN KEY (consultant_id) REFERENCES consultant (consultant_id) ON DELETE CASCADE
);

CREATE TABLE drug (
    drug_code          VARCHAR(20) PRIMARY KEY,
    recommended_dosage VARCHAR(50) NOT NULL
);

CREATE TABLE drug_brand (
    drug_code  VARCHAR(20),
    brand_name VARCHAR(80),
    PRIMARY KEY (drug_code, brand_name),
    FOREIGN KEY (drug_code) REFERENCES drug (drug_code) ON DELETE CASCADE
);

CREATE TABLE drug_administration (
    administration_id INT AUTO_INCREMENT PRIMARY KEY,
    patient_id        INT          NOT NULL,
    nurse_id          INT          NOT NULL,
    drug_code         VARCHAR(20)  NOT NULL,
    dosage            VARCHAR(50)  NOT NULL,           -- dose actually given
    administered_at   DATETIME     NOT NULL,
    FOREIGN KEY (patient_id) REFERENCES patient (patient_id),
    FOREIGN KEY (nurse_id)   REFERENCES nurse (nurse_id),
    FOREIGN KEY (drug_code)  REFERENCES drug (drug_code),
    INDEX idx_adm_patient_time (patient_id, administered_at)
);

-- ---- sample data ----
INSERT INTO ward (ward_id,name) VALUES (1,'Cardiology'),(2,'Pediatrics');
INSERT INTO nurse VALUES (1,'Nora Hassan','4 Port Said St',1),(2,'Hana Gamal','21 Smouha Rd',2),(3,'Sami Wael','9 Sporting St',1);
UPDATE ward SET supervisor_nurse_id = 1 WHERE ward_id = 1;
UPDATE ward SET supervisor_nurse_id = 2 WHERE ward_id = 2;
INSERT INTO consultant VALUES (1,'Dr. Yasmin Fouad'),(2,'Dr. Tarek Nasr'),(3,'Dr. Mai Lotfy');
INSERT INTO patient VALUES
 (1,'Omar Khaled','1962-04-10',1,1),(2,'Lina Said','2016-08-02',2,2),
 (3,'Adam Reda','1975-11-23',1,1),(4,'Salma Ehab','2019-01-15',2,3);
INSERT INTO patient_examination VALUES (1,2),(2,1),(2,3),(3,3);
INSERT INTO drug VALUES ('D100','500 mg'),('D200','10 mg'),('D300','250 mg');
INSERT INTO drug_brand VALUES ('D100','Paramol'),('D100','Cetal'),('D200','Cardiol'),('D300','Amoxil'),('D300','Moxipen');
INSERT INTO drug_administration (patient_id,nurse_id,drug_code,dosage,administered_at) VALUES
 (1,1,'D200','10 mg','2025-02-01 08:00:00'),(1,3,'D100','500 mg','2025-02-01 20:00:00'),
 (2,2,'D300','125 mg','2025-02-02 09:30:00'),(2,2,'D300','125 mg','2025-02-02 21:30:00'),
 (3,1,'D200','20 mg','2025-02-03 08:15:00'),(4,2,'D100','250 mg','2025-02-03 10:00:00');

-- ---- analysis ----
-- H1. Ward overview: supervisor, nurses, patients
SELECT w.name AS ward, s.name AS supervising_nurse,
       COUNT(DISTINCT n.nurse_id) AS nurses, COUNT(DISTINCT p.patient_id) AS patients
FROM ward w
JOIN nurse s ON s.nurse_id = w.supervisor_nurse_id
LEFT JOIN nurse n   ON n.ward_id = w.ward_id
LEFT JOIN patient p ON p.ward_id = w.ward_id
GROUP BY w.ward_id, w.name, s.name;

-- H2. Each patient's care team: leading consultant + other examiners
SELECT p.name AS patient, lc.name AS leading_consultant,
       COALESCE(GROUP_CONCAT(ec.name ORDER BY ec.name SEPARATOR ', '),'-') AS also_examined_by
FROM patient p
JOIN consultant lc ON lc.consultant_id = p.leading_consultant_id
LEFT JOIN patient_examination pe ON pe.patient_id = p.patient_id
LEFT JOIN consultant ec ON ec.consultant_id = pe.consultant_id
GROUP BY p.patient_id, p.name, lc.name;

-- H3. Medication history (with brand names) in time order
SELECT p.name AS patient, a.administered_at, d.drug_code,
       GROUP_CONCAT(DISTINCT b.brand_name ORDER BY b.brand_name SEPARATOR '/') AS brands,
       a.dosage, n.name AS given_by
FROM drug_administration a
JOIN patient p ON p.patient_id = a.patient_id
JOIN nurse   n ON n.nurse_id   = a.nurse_id
JOIN drug    d ON d.drug_code  = a.drug_code
LEFT JOIN drug_brand b ON b.drug_code = d.drug_code
GROUP BY a.administration_id, p.name, a.administered_at, d.drug_code, a.dosage, n.name
ORDER BY p.name, a.administered_at;

-- H4. SAFETY AUDIT: doses that differ from the recommended dosage
SELECT p.name AS patient, a.drug_code, d.recommended_dosage, a.dosage AS given, a.administered_at
FROM drug_administration a
JOIN drug d    ON d.drug_code = a.drug_code
JOIN patient p ON p.patient_id = a.patient_id
WHERE a.dosage <> d.recommended_dosage
ORDER BY a.administered_at;

-- H5. Nurse workload (administrations given)
SELECT n.name AS nurse, w.name AS ward, COUNT(a.administration_id) AS administrations
FROM nurse n JOIN ward w ON w.ward_id = n.ward_id
LEFT JOIN drug_administration a ON a.nurse_id = n.nurse_id
GROUP BY n.nurse_id, n.name, w.name ORDER BY administrations DESC;

-- H6. Consultant caseload: patients led vs. examined
SELECT c.name,
       (SELECT COUNT(*) FROM patient p WHERE p.leading_consultant_id = c.consultant_id)  AS patients_led,
       (SELECT COUNT(*) FROM patient_examination e WHERE e.consultant_id = c.consultant_id) AS patients_examined
FROM consultant c ORDER BY patients_led DESC;
