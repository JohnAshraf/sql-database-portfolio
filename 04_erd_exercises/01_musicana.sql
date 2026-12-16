-- =====================================================================
-- ERD Problem 1 - Musicana Records            (MySQL 8+ / MariaDB 10.5+)
-- Assumptions
--   * A song belongs to exactly ONE album (album_id is a NOT NULL FK in song)
--   * An album has exactly ONE producer, who is a musician
--   * plays      = M:N musician <-> instrument
--   * performs   = M:N musician <-> song
-- =====================================================================
DROP DATABASE IF EXISTS musicana;
CREATE DATABASE musicana CHARACTER SET utf8mb4;
USE musicana;

CREATE TABLE musician (
    musician_id INT AUTO_INCREMENT PRIMARY KEY,
    name        VARCHAR(100) NOT NULL,
    street      VARCHAR(100),
    city        VARCHAR(60),
    phone       VARCHAR(25)
);

CREATE TABLE instrument (
    instrument_name VARCHAR(50) PRIMARY KEY,           -- unique name
    musical_key     VARCHAR(10) NOT NULL               -- e.g. C, B-flat, E-flat
);

CREATE TABLE album (
    album_id       INT AUTO_INCREMENT PRIMARY KEY,
    title          VARCHAR(150) NOT NULL UNIQUE,
    copyright_date DATE         NOT NULL,
    producer_id    INT          NOT NULL,              -- exactly one producer
    CONSTRAINT fk_album_producer FOREIGN KEY (producer_id) REFERENCES musician (musician_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE song (
    song_id  INT AUTO_INCREMENT PRIMARY KEY,
    title    VARCHAR(150) NOT NULL UNIQUE,
    author   VARCHAR(100) NOT NULL,
    album_id INT          NOT NULL,                    -- a song appears on only one album
    CONSTRAINT fk_song_album FOREIGN KEY (album_id) REFERENCES album (album_id)
        ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE plays (
    musician_id     INT,
    instrument_name VARCHAR(50),
    PRIMARY KEY (musician_id, instrument_name),
    FOREIGN KEY (musician_id)     REFERENCES musician (musician_id)     ON DELETE CASCADE,
    FOREIGN KEY (instrument_name) REFERENCES instrument (instrument_name) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE performs (
    musician_id INT,
    song_id     INT,
    PRIMARY KEY (musician_id, song_id),
    FOREIGN KEY (musician_id) REFERENCES musician (musician_id) ON DELETE CASCADE,
    FOREIGN KEY (song_id)     REFERENCES song (song_id)         ON DELETE CASCADE,
    INDEX idx_perf_song (song_id)
);

-- ---- sample data ----
INSERT INTO musician (name,street,city,phone) VALUES
 ('Ava Stone','12 Nile St','Alexandria','0100000001'),
 ('Ben Ortiz','5 Corniche Rd','Cairo','0100000002'),
 ('Cleo Park','88 Garden Ave','Giza','0100000003');
INSERT INTO instrument VALUES ('Guitar','E'),('Saxophone','B-flat'),('Piano','C');
INSERT INTO album (title,copyright_date,producer_id) VALUES
 ('Night Drive','2022-03-01',1),('Blue Hour','2023-09-15',1),('Sunrise Sessions','2024-05-20',2);
INSERT INTO song (title,author,album_id) VALUES
 ('Neon Roads','Ava Stone',1),('Last Exit','Ben Ortiz',1),
 ('Midnight Blue','Cleo Park',2),('Golden Light','Ava Stone',3);
INSERT INTO plays VALUES (1,'Guitar'),(1,'Piano'),(2,'Saxophone'),(2,'Guitar'),(3,'Piano');
INSERT INTO performs VALUES (1,1),(2,1),(2,2),(3,2),(1,3),(3,3),(2,4),(1,4);

-- ---- analysis ----
-- M1. Musicians and every instrument they play
SELECT m.name, GROUP_CONCAT(p.instrument_name ORDER BY p.instrument_name SEPARATOR ', ') AS instruments
FROM musician m LEFT JOIN plays p ON p.musician_id = m.musician_id
GROUP BY m.musician_id, m.name;

-- M2. Albums with producer, track count and number of different performers
SELECT a.title, pr.name AS producer, a.copyright_date,
       COUNT(DISTINCT s.song_id)      AS tracks,
       COUNT(DISTINCT pf.musician_id) AS distinct_performers
FROM album a
JOIN musician pr ON pr.musician_id = a.producer_id
LEFT JOIN song s       ON s.album_id = a.album_id
LEFT JOIN performs pf  ON pf.song_id = s.song_id
GROUP BY a.album_id, a.title, pr.name, a.copyright_date
ORDER BY a.copyright_date;

-- M3. Producers and how many albums they produced
SELECT m.name AS producer, COUNT(*) AS albums_produced
FROM album a JOIN musician m ON m.musician_id = a.producer_id
GROUP BY m.musician_id, m.name ORDER BY albums_produced DESC;

-- M4. Musicians who perform songs on MORE THAN ONE album
SELECT m.name, COUNT(DISTINCT s.album_id) AS albums_played_on
FROM performs pf
JOIN musician m ON m.musician_id = pf.musician_id
JOIN song s     ON s.song_id = pf.song_id
GROUP BY m.musician_id, m.name
HAVING COUNT(DISTINCT s.album_id) > 1;

-- M5. Instruments nobody plays
SELECT i.instrument_name FROM instrument i
WHERE NOT EXISTS (SELECT 1 FROM plays p WHERE p.instrument_name = i.instrument_name);
