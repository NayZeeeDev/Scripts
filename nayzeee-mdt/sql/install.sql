-- NAYZEEE MDT. The resource creates these tables by itself on start.
-- Run this file only if your database user may not create tables. Running it again is safe.

CREATE TABLE IF NOT EXISTS nzm_staff (
    id VARCHAR(80) NOT NULL PRIMARY KEY, name VARCHAR(80), job VARCHAR(40), grade INT DEFAULT 0, grade_label VARCHAR(60),
    callsign VARCHAR(12), photo VARCHAR(255), on_duty TINYINT DEFAULT 1, status VARCHAR(16) DEFAULT 'available', minutes INT DEFAULT 0, seen INT DEFAULT 0, certs TEXT,
    KEY job (job)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_citizens (
    id VARCHAR(80) NOT NULL PRIMARY KEY, photo VARCHAR(255), notes TEXT, tags TEXT, wanted TINYINT DEFAULT 0,
    blood VARCHAR(4), allergies VARCHAR(255), med_notes TEXT, updated INT DEFAULT 0) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_vehicles (
    plate VARCHAR(12) NOT NULL PRIMARY KEY, notes TEXT, tags TEXT, photo VARCHAR(255), stolen TINYINT DEFAULT 0, updated INT DEFAULT 0) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_calls (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, service VARCHAR(8) NOT NULL, status VARCHAR(8) NOT NULL DEFAULT 'active', data TEXT, created INT NOT NULL, closed INT,
    KEY status (status), KEY created (created)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_reports (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, type VARCHAR(24), title VARCHAR(120), body MEDIUMTEXT, location VARCHAR(120), status VARCHAR(8) DEFAULT 'open',
    author VARCHAR(80), author_id VARCHAR(80), job VARCHAR(40), officers TEXT, citizens TEXT, vehicles TEXT, tags TEXT, linked TEXT, photos TEXT,
    created INT, updated INT, KEY status (status), KEY created (created)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_convictions (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, identifier VARCHAR(80) NOT NULL, name VARCHAR(80), kind VARCHAR(8), charges TEXT, fine INT DEFAULT 0, jail INT DEFAULT 0,
    note VARCHAR(255), payment VARCHAR(10), jailed TINYINT DEFAULT 0, report_id INT, officer VARCHAR(80), officer_id VARCHAR(80), created INT,
    KEY identifier (identifier), KEY report_id (report_id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_warrants (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, identifier VARCHAR(80) NOT NULL, name VARCHAR(80), title VARCHAR(120), body TEXT, charges TEXT, flags TEXT, photos TEXT,
    report_id INT, status VARCHAR(10) DEFAULT 'active', officer VARCHAR(80), officer_id VARCHAR(80), created INT, expires INT DEFAULT 0, closed_by VARCHAR(80),
    KEY identifier (identifier), KEY status (status)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_bolos (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, kind VARCHAR(8) DEFAULT 'vehicle', plate VARCHAR(12), identifier VARCHAR(80), name VARCHAR(80), title VARCHAR(120), body TEXT,
    tags TEXT, photos TEXT, report_id INT, status VARCHAR(10) DEFAULT 'active', officer VARCHAR(80), officer_id VARCHAR(80), created INT, expires INT DEFAULT 0,
    KEY plate (plate), KEY status (status)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_evidence (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, report_id INT, label VARCHAR(120), item VARCHAR(60), type VARCHAR(24), body TEXT, locker VARCHAR(40), photos TEXT, custody TEXT,
    status VARCHAR(10) DEFAULT 'stored', officer VARCHAR(80), officer_id VARCHAR(80), created INT, KEY report_id (report_id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_plates (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, plate VARCHAR(12), model VARCHAR(40), source VARCHAR(40), speed INT DEFAULT 0, street VARCHAR(80), x FLOAT, y FLOAT,
    hit VARCHAR(120), officer VARCHAR(80), created INT, KEY plate (plate), KEY created (created)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_cameras (
    id VARCHAR(12) NOT NULL PRIMARY KEY, label VARCHAR(80), area VARCHAR(40), x FLOAT, y FLOAT, z FLOAT, rx FLOAT, ry FLOAT, rz FLOAT, above FLOAT,
    jobs TEXT, grade INT DEFAULT 0, enabled TINYINT DEFAULT 1) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_photos (
    id VARCHAR(20) NOT NULL PRIMARY KEY, data MEDIUMTEXT NOT NULL, service VARCHAR(8), author VARCHAR(80), author_id VARCHAR(80), street VARCHAR(80), created INT,
    KEY author_id (author_id), KEY created (created)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_chat (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, service VARCHAR(8) NOT NULL, author VARCHAR(80), author_id VARCHAR(80), kind VARCHAR(10) DEFAULT 'text', body TEXT, data TEXT, created INT,
    channel VARCHAR(16) NOT NULL DEFAULT 'main', KEY service (service, id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_care (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, identifier VARCHAR(80) NOT NULL, name VARCHAR(80), title VARCHAR(120), narrative MEDIUMTEXT, vitals TEXT, treatment TEXT,
    disposition VARCHAR(40), location VARCHAR(120), photos TEXT, status VARCHAR(8) DEFAULT 'draft', author VARCHAR(80), author_id VARCHAR(80),
    signed_by VARCHAR(80), signed_at INT, created INT, updated INT, injuries TEXT, vlog TEXT, KEY identifier (identifier), KEY status (status)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_addenda (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, care_id INT NOT NULL, author VARCHAR(80), author_id VARCHAR(80), body TEXT, created INT, KEY care_id (care_id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_beds (
    hospital VARCHAR(24) NOT NULL, bed INT NOT NULL, status VARCHAR(10) DEFAULT 'available', identifier VARCHAR(80), name VARCHAR(80), medic VARCHAR(80), updated INT,
    PRIMARY KEY (hospital, bed)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_queue (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, hospital VARCHAR(24) NOT NULL, kind VARCHAR(8) DEFAULT 'waiting', number INT DEFAULT 0, name VARCHAR(80), identifier VARCHAR(80), note VARCHAR(120),
    status VARCHAR(8) DEFAULT 'waiting', eta INT DEFAULT 0, created INT, KEY hospital (hospital, status)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_xray (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, identifier VARCHAR(80) NOT NULL, name VARCHAR(80), region VARCHAR(24), side VARCHAR(8), view VARCHAR(8), finding VARCHAR(32), severity INT DEFAULT 0,
    note TEXT, status VARCHAR(10) DEFAULT 'issued', care_id INT, medic VARCHAR(80), medic_id VARCHAR(80), reviewed_by VARCHAR(80), created INT, KEY identifier (identifier)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_protocols (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, title VARCHAR(120), body MEDIUMTEXT, author VARCHAR(80), updated INT) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_log (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, service VARCHAR(8), author VARCHAR(80), author_id VARCHAR(80), action VARCHAR(40), subject VARCHAR(160), target VARCHAR(80), created INT,
    KEY service (service, id), KEY target (target)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_shifts (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, staff_id VARCHAR(80) NOT NULL, service VARCHAR(8), started INT, ended INT, KEY staff_id (staff_id, ended)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_staff_notes (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, staff_id VARCHAR(80) NOT NULL, kind VARCHAR(16), text TEXT, author VARCHAR(80), author_id VARCHAR(80), created INT, KEY staff_id (staff_id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_stops (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, plate VARCHAR(12), model VARCHAR(40), reason VARCHAR(80), outcome VARCHAR(24), note TEXT, street VARCHAR(80), x FLOAT, y FLOAT,
    officer VARCHAR(80), officer_id VARCHAR(80), identifier VARCHAR(80), name VARCHAR(80), started INT, ended INT, KEY plate (plate), KEY officer_id (officer_id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_pursuits (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, plate VARCHAR(12), model VARCHAR(40), reason VARCHAR(120), outcome VARCHAR(40), note TEXT, lead_name VARCHAR(80), units TEXT,
    top_speed INT DEFAULT 0, distance INT DEFAULT 0, seconds INT DEFAULT 0, trail MEDIUMTEXT, started INT, ended INT, KEY started (started)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_impounds (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, plate VARCHAR(12) NOT NULL, model VARCHAR(40), owner_id VARCHAR(80), owner VARCHAR(80), reason VARCHAR(160), lot VARCHAR(40), fee INT DEFAULT 0,
    hold_until INT DEFAULT 0, status VARCHAR(10) DEFAULT 'held', officer VARCHAR(80), officer_id VARCHAR(80), created INT, released_by VARCHAR(80), released INT, by_script VARCHAR(40), KEY plate (plate, status)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_weapons (
    serial VARCHAR(32) NOT NULL PRIMARY KEY, label VARCHAR(60), model VARCHAR(60), identifier VARCHAR(80), name VARCHAR(80), status VARCHAR(12) DEFAULT 'registered', note TEXT, author VARCHAR(80),
    created INT, updated INT, KEY identifier (identifier), KEY status (status, updated)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_weapon_log (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, serial VARCHAR(32) NOT NULL, kind VARCHAR(12), text VARCHAR(160), author VARCHAR(80), created INT, KEY serial (serial, id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_cases (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, title VARCHAR(120), summary TEXT, status VARCHAR(8) DEFAULT 'open', lead_name VARCHAR(80), lead_id VARCHAR(80), board MEDIUMTEXT, rev INT DEFAULT 0,
    created INT, updated INT, KEY status (status, updated)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_bulletins (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, service VARCHAR(8), title VARCHAR(120), body TEXT, kind VARCHAR(10), author VARCHAR(80), author_id VARCHAR(80), created INT, expires INT DEFAULT 0, KEY service (service, id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_reads (
    bulletin_id INT NOT NULL, staff_id VARCHAR(80) NOT NULL, name VARCHAR(80), at INT, PRIMARY KEY (bulletin_id, staff_id)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_incidents (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, title VARCHAR(120), x FLOAT, y FLOAT, street VARCHAR(80), status VARCHAR(8) DEFAULT 'open', author VARCHAR(80), created INT, closed INT) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS nzm_triage (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, incident INT NOT NULL, tag INT, colour VARCHAR(8), name VARCHAR(80), identifier VARCHAR(80), note VARCHAR(200), place VARCHAR(80), hospital VARCHAR(80),
    status VARCHAR(8) DEFAULT 'scene', medic VARCHAR(80), created INT, updated INT, KEY incident (incident)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
