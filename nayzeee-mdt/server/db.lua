-- Tables are created on start. sql/install.sql holds the same statements for people who prefer to run them by hand.
local T = {
[[CREATE TABLE IF NOT EXISTS nzm_staff (
    id VARCHAR(80) NOT NULL PRIMARY KEY, name VARCHAR(80), job VARCHAR(40), grade INT DEFAULT 0, grade_label VARCHAR(60),
    callsign VARCHAR(12), photo VARCHAR(255), on_duty TINYINT DEFAULT 1, status VARCHAR(16) DEFAULT 'available', minutes INT DEFAULT 0, seen INT DEFAULT 0,
    KEY job (job))]],
[[CREATE TABLE IF NOT EXISTS nzm_citizens (
    id VARCHAR(80) NOT NULL PRIMARY KEY, photo VARCHAR(255), notes TEXT, tags TEXT, wanted TINYINT DEFAULT 0,
    blood VARCHAR(4), allergies VARCHAR(255), med_notes TEXT, updated INT DEFAULT 0)]],
[[CREATE TABLE IF NOT EXISTS nzm_vehicles (
    plate VARCHAR(12) NOT NULL PRIMARY KEY, notes TEXT, tags TEXT, photo VARCHAR(255), stolen TINYINT DEFAULT 0, updated INT DEFAULT 0)]],
[[CREATE TABLE IF NOT EXISTS nzm_calls (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, service VARCHAR(8) NOT NULL, status VARCHAR(8) NOT NULL DEFAULT 'active', data TEXT, created INT NOT NULL, closed INT,
    KEY status (status), KEY created (created))]],
[[CREATE TABLE IF NOT EXISTS nzm_reports (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, type VARCHAR(24), title VARCHAR(120), body MEDIUMTEXT, location VARCHAR(120), status VARCHAR(8) DEFAULT 'open',
    author VARCHAR(80), author_id VARCHAR(80), job VARCHAR(40), officers TEXT, citizens TEXT, vehicles TEXT, tags TEXT, linked TEXT, photos TEXT,
    created INT, updated INT, KEY status (status), KEY created (created))]],
[[CREATE TABLE IF NOT EXISTS nzm_convictions (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, identifier VARCHAR(80) NOT NULL, name VARCHAR(80), kind VARCHAR(8), charges TEXT, fine INT DEFAULT 0, jail INT DEFAULT 0,
    note VARCHAR(255), payment VARCHAR(10), jailed TINYINT DEFAULT 0, report_id INT, officer VARCHAR(80), officer_id VARCHAR(80), created INT,
    KEY identifier (identifier), KEY report_id (report_id))]],
[[CREATE TABLE IF NOT EXISTS nzm_warrants (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, identifier VARCHAR(80) NOT NULL, name VARCHAR(80), title VARCHAR(120), body TEXT, charges TEXT, flags TEXT, photos TEXT,
    report_id INT, status VARCHAR(10) DEFAULT 'active', officer VARCHAR(80), officer_id VARCHAR(80), created INT, expires INT DEFAULT 0, closed_by VARCHAR(80),
    KEY identifier (identifier), KEY status (status))]],
[[CREATE TABLE IF NOT EXISTS nzm_bolos (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, kind VARCHAR(8) DEFAULT 'vehicle', plate VARCHAR(12), identifier VARCHAR(80), name VARCHAR(80), title VARCHAR(120), body TEXT,
    tags TEXT, photos TEXT, report_id INT, status VARCHAR(10) DEFAULT 'active', officer VARCHAR(80), officer_id VARCHAR(80), created INT, expires INT DEFAULT 0,
    KEY plate (plate), KEY status (status))]],
[[CREATE TABLE IF NOT EXISTS nzm_evidence (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, report_id INT, label VARCHAR(120), type VARCHAR(24), body TEXT, locker VARCHAR(40), photos TEXT, custody TEXT,
    status VARCHAR(10) DEFAULT 'stored', officer VARCHAR(80), officer_id VARCHAR(80), created INT, KEY report_id (report_id))]],
[[CREATE TABLE IF NOT EXISTS nzm_plates (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, plate VARCHAR(12), model VARCHAR(40), source VARCHAR(40), speed INT DEFAULT 0, street VARCHAR(80), x FLOAT, y FLOAT,
    hit VARCHAR(120), officer VARCHAR(80), created INT, KEY plate (plate), KEY created (created))]],
[[CREATE TABLE IF NOT EXISTS nzm_cameras (
    id VARCHAR(12) NOT NULL PRIMARY KEY, label VARCHAR(80), area VARCHAR(40), x FLOAT, y FLOAT, z FLOAT, rx FLOAT, ry FLOAT, rz FLOAT, above FLOAT,
    jobs TEXT, grade INT DEFAULT 0, enabled TINYINT DEFAULT 1)]],
[[CREATE TABLE IF NOT EXISTS nzm_photos (
    id VARCHAR(20) NOT NULL PRIMARY KEY, data MEDIUMTEXT NOT NULL, service VARCHAR(8), author VARCHAR(80), author_id VARCHAR(80), street VARCHAR(80), created INT,
    KEY author_id (author_id), KEY created (created))]],
[[CREATE TABLE IF NOT EXISTS nzm_chat (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, service VARCHAR(8) NOT NULL, author VARCHAR(80), author_id VARCHAR(80), kind VARCHAR(10) DEFAULT 'text', body TEXT, data TEXT, created INT,
    channel VARCHAR(16) NOT NULL DEFAULT 'main', KEY service (service, id))]],
[[CREATE TABLE IF NOT EXISTS nzm_care (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, identifier VARCHAR(80) NOT NULL, name VARCHAR(80), title VARCHAR(120), narrative MEDIUMTEXT, vitals TEXT, treatment TEXT,
    disposition VARCHAR(40), location VARCHAR(120), photos TEXT, status VARCHAR(8) DEFAULT 'draft', author VARCHAR(80), author_id VARCHAR(80),
    signed_by VARCHAR(80), signed_at INT, created INT, updated INT, KEY identifier (identifier), KEY status (status))]],
[[CREATE TABLE IF NOT EXISTS nzm_addenda (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, care_id INT NOT NULL, author VARCHAR(80), author_id VARCHAR(80), body TEXT, created INT, KEY care_id (care_id))]],
[[CREATE TABLE IF NOT EXISTS nzm_beds (
    hospital VARCHAR(24) NOT NULL, bed INT NOT NULL, status VARCHAR(10) DEFAULT 'available', identifier VARCHAR(80), name VARCHAR(80), medic VARCHAR(80), updated INT,
    PRIMARY KEY (hospital, bed))]],
[[CREATE TABLE IF NOT EXISTS nzm_queue (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, hospital VARCHAR(24) NOT NULL, kind VARCHAR(8) DEFAULT 'waiting', number INT DEFAULT 0, name VARCHAR(80), identifier VARCHAR(80), note VARCHAR(120),
    status VARCHAR(8) DEFAULT 'waiting', eta INT DEFAULT 0, created INT, KEY hospital (hospital, status))]],
[[CREATE TABLE IF NOT EXISTS nzm_xray (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, identifier VARCHAR(80) NOT NULL, name VARCHAR(80), region VARCHAR(24), side VARCHAR(8), view VARCHAR(8), finding VARCHAR(32), severity INT DEFAULT 0,
    note TEXT, status VARCHAR(10) DEFAULT 'issued', care_id INT, medic VARCHAR(80), medic_id VARCHAR(80), reviewed_by VARCHAR(80), created INT, KEY identifier (identifier))]],
[[CREATE TABLE IF NOT EXISTS nzm_protocols (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, title VARCHAR(120), body MEDIUMTEXT, author VARCHAR(80), updated INT)]],
[[CREATE TABLE IF NOT EXISTS nzm_log (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, service VARCHAR(8), author VARCHAR(80), author_id VARCHAR(80), action VARCHAR(40), subject VARCHAR(160), target VARCHAR(80), created INT,
    KEY service (service, id), KEY target (target))]]
}

DB = { ready = false }

CreateThread(function()
    while GetResourceState('oxmysql') ~= 'started' do Wait(200) end
    for _, sql in ipairs(T) do
        local ok, err = pcall(MySQL.query.await, sql .. ' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4')
        if not ok then print('^1[nayzeee-mdt] Could not create a table, run sql/install.sql yourself: ' .. tostring(err) .. '^7') end
    end
    -- columns added after a table was first made
    if (MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = "nzm_chat" AND COLUMN_NAME = "channel"') or 0) == 0 then
        local ok, err = pcall(MySQL.query.await, "ALTER TABLE nzm_chat ADD COLUMN channel VARCHAR(16) NOT NULL DEFAULT 'main'")
        if not ok then print('^1[nayzeee-mdt] Could not add nzm_chat.channel: ' .. tostring(err) .. '^7') end
    end
    if (MySQL.scalar.await('SELECT COUNT(*) FROM nzm_protocols') or 0) == 0 then
        for _, p in ipairs(Config.EMS.protocols or {}) do
            MySQL.insert.await('INSERT INTO nzm_protocols (title, body, author, updated) VALUES (?, ?, ?, ?)', { p[1], p[2], 'Department', os.time() })
        end
    end
    local now, day = os.time(), 86400
    if Config.ALPR.keepDays > 0 then MySQL.update('DELETE FROM nzm_plates WHERE created < ?', { now - Config.ALPR.keepDays * day }) end
    if Config.Photos.keepDays > 0 then MySQL.update('DELETE FROM nzm_photos WHERE created < ?', { now - Config.Photos.keepDays * day }) end
    DB.ready = true
    Debug('database ready')
end)
