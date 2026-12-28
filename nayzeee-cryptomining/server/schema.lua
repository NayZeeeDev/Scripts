--[[
    nayzeee-cryptomining - database set-up. Creates every table on the first start, adds what later
    versions need, and moves the data of the earlier `nz_grid` resource over once.
    The old tables are only read. They stay as a backup until you delete them yourself.
]]

Schema = { prefix = 'nayzeee_cryptomining_', migrated = nil }

local T = Schema.prefix
local ENGINE = ') ENGINE=InnoDB DEFAULT CHARSET=utf8mb4'
local function key(t) return ('CONSTRAINT `%s%s_facility` FOREIGN KEY (`facility_id`) REFERENCES `%sfacilities` (`id`) ON DELETE CASCADE'):format(T, t, T) end

-- order matters: facilities first, everything else points at them
Schema.Tables = {
    { 'facilities', [[
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `label` VARCHAR(60) NOT NULL,
  `shell` VARCHAR(30) NOT NULL,
  `price` INT UNSIGNED NOT NULL DEFAULT 0,
  `tier` TINYINT UNSIGNED NOT NULL DEFAULT 1,
  `max_tier` TINYINT UNSIGNED NOT NULL DEFAULT 5,
  `entrance` VARCHAR(160) NOT NULL,
  `job` VARCHAR(50) DEFAULT NULL,
  `gang` VARCHAR(50) DEFAULT NULL,
  `owner` VARCHAR(80) DEFAULT NULL,
  `owner_name` VARCHAR(80) DEFAULT NULL,
  `levels` VARCHAR(255) NOT NULL,
  `pool` VARCHAR(30) NOT NULL DEFAULT 'harbor',
  `autopay` TINYINT(1) NOT NULL DEFAULT 0,
  `bill` DECIMAL(12,2) NOT NULL DEFAULT 0,
  `kwh` DECIMAL(14,3) NOT NULL DEFAULT 0,
  `bill_next` INT UNSIGNED NOT NULL DEFAULT 0,
  `disconnected` TINYINT(1) NOT NULL DEFAULT 0,
  `tripped` TINYINT(1) NOT NULL DEFAULT 0,
  `temp` DECIMAL(5,2) NOT NULL DEFAULT 21,
  `state` TEXT DEFAULT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `owner` (`owner`)]] },
    { 'crew', [[
  `facility_id` INT UNSIGNED NOT NULL,
  `identifier` VARCHAR(80) NOT NULL,
  `name` VARCHAR(80) NOT NULL,
  `perms` VARCHAR(255) NOT NULL,
  `accepted` TINYINT(1) NOT NULL DEFAULT 0,
  PRIMARY KEY (`facility_id`, `identifier`),
  ]] .. key('crew') },
    -- every physical part. state: storage | inventory | placed | installed | listed
    { 'components', [[
  `serial` VARCHAR(24) NOT NULL,
  `facility_id` INT UNSIGNED DEFAULT NULL,
  `item` VARCHAR(50) NOT NULL,
  `cond` DECIMAL(6,3) NOT NULL DEFAULT 100,
  `state` VARCHAR(12) NOT NULL DEFAULT 'storage',
  `holder` VARCHAR(80) DEFAULT NULL,
  `equip_id` VARCHAR(24) DEFAULT NULL,
  `slot` VARCHAR(12) DEFAULT NULL,
  `data` VARCHAR(500) DEFAULT NULL,
  PRIMARY KEY (`serial`),
  KEY `facility_id` (`facility_id`),
  KEY `holder` (`holder`),
  ]] .. key('components') },
    -- placed equipment. The id is the serial of the placed component; `rig` holds its settings
    { 'equipment', [[
  `id` VARCHAR(24) NOT NULL,
  `facility_id` INT UNSIGNED NOT NULL,
  `item` VARCHAR(50) NOT NULL,
  `x` DECIMAL(8,3) NOT NULL,
  `y` DECIMAL(8,3) NOT NULL,
  `z` DECIMAL(8,3) NOT NULL,
  `h` DECIMAL(6,2) NOT NULL,
  `parent` VARCHAR(24) DEFAULT NULL,
  `rig` TEXT DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `facility_id` (`facility_id`),
  ]] .. key('equipment') },
    { 'orders', [[
  `id` VARCHAR(24) NOT NULL,
  `facility_id` INT UNSIGNED NOT NULL,
  `items` TEXT NOT NULL,
  `total` INT UNSIGNED NOT NULL,
  `buyer` VARCHAR(80) NOT NULL,
  `ordered_at` INT UNSIGNED NOT NULL,
  `ready_at` INT UNSIGNED NOT NULL,
  `mode` VARCHAR(10) NOT NULL DEFAULT 'delivery',
  PRIMARY KEY (`id`),
  KEY `facility_id` (`facility_id`),
  ]] .. key('orders') },
    { 'wallets', [[
  `facility_id` INT UNSIGNED NOT NULL,
  `coin` VARCHAR(8) NOT NULL,
  `balance` DECIMAL(20,6) NOT NULL DEFAULT 0,
  PRIMARY KEY (`facility_id`, `coin`),
  ]] .. key('wallets') },
    { 'prices', [[
  `coin` VARCHAR(8) NOT NULL,
  `price` DECIMAL(14,4) NOT NULL,
  `history` TEXT NOT NULL,
  `updated_at` INT UNSIGNED NOT NULL,
  PRIMARY KEY (`coin`)]] },
    -- sales, purchases and bills, for your own checks
    { 'ledger', [[
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `facility_id` INT UNSIGNED NOT NULL,
  `identifier` VARCHAR(80) DEFAULT NULL,
  `kind` VARCHAR(20) NOT NULL,
  `amount` INT NOT NULL,
  `note` VARCHAR(120) DEFAULT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `facility_id` (`facility_id`)]] },
    -- coin orders, marketplace listings, rented slots, contracts, blueprints, access cards
    { 'records', [[
  `kind` VARCHAR(16) NOT NULL,
  `id` VARCHAR(24) NOT NULL,
  `facility_id` INT UNSIGNED NOT NULL,
  `data` TEXT NOT NULL,
  PRIMARY KEY (`kind`, `id`),
  KEY `facility_id` (`facility_id`),
  ]] .. key('records') },
    { 'logs', [[
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `facility_id` INT UNSIGNED NOT NULL,
  `at` INT UNSIGNED NOT NULL,
  `who` VARCHAR(80) NOT NULL,
  `kind` VARCHAR(16) NOT NULL,
  `text` VARCHAR(160) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `facility_at` (`facility_id`, `at`),
  ]] .. key('logs') },
    { 'meta', [[
  `k` VARCHAR(60) NOT NULL,
  `v` MEDIUMTEXT NOT NULL,
  PRIMARY KEY (`k`)]] },
}

--- CREATE statements, also used to write sql/install.sql
function Schema.Create()
    local out = {}
    for i, t in ipairs(Schema.Tables) do out[i] = ('CREATE TABLE IF NOT EXISTS `%s%s` (%s\n%s'):format(T, t[1], t[2], ENGINE) end
    return out
end

local function columns(name)
    local out, n = {}, 0
    for _, r in ipairs(DB.Query('SELECT COLUMN_NAME AS c FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?', { name })) do out[r.c] = true n = n + 1 end
    return n > 0 and out or nil
end

local function count(name) return tonumber((DB.Query(('SELECT COUNT(*) AS n FROM `%s`'):format(name))[1] or {}).n) or 0 end

function DB.Meta(k) local r = DB.Query('SELECT v FROM nayzeee_cryptomining_meta WHERE k = ?', { k })[1] return r and r.v or nil end
function DB.SetMeta(k, v) DB.Write('INSERT INTO nayzeee_cryptomining_meta (k, v) VALUES (?, ?) ON DUPLICATE KEY UPDATE v = VALUES(v)', { k, v }) end
function DB.DeleteMeta(k) DB.Write('DELETE FROM nayzeee_cryptomining_meta WHERE k = ?', { k }) end

-- names the earlier versions used, newest first
local OLD = { 'nayzeee_cryptominig_', 'nz_grid_', 'nz-grid_', 'nzgrid_', 'nz-grid-' }
local COPY = { 'facilities', 'crew', 'components', 'equipment', 'orders', 'wallets', 'prices', 'ledger', 'records', 'logs' }

--- Copies everything in one transaction: either all of it arrives or nothing changes.
local function migrate()
    if DB.Meta('migrated') then return end
    local old, empty
    for _, p in ipairs(OLD) do
        if columns(p .. 'facilities') then
            if count(p .. 'facilities') > 0 then old = p break end
            empty = p
        end
    end
    if not old then if empty then DB.SetMeta('migrated', 'nothing to move from ' .. empty) end return end
    if count(T .. 'facilities') > 0 then
        print(('^3[nayzeee-cryptomining]^0 tables %s* exist, but this version already has facilities. Nothing was copied.'):format(old))
        DB.SetMeta('migrated', 'skipped')
        return
    end
    local queries, want = {}, {}
    for _, t in ipairs(COPY) do
        local from, to = columns(old .. t), columns(T .. t)
        if from then
            local list = {}
            for c in pairs(from) do if to[c] then list[#list + 1] = '`' .. c .. '`' end end
            table.sort(list)
            local cols = table.concat(list, ', ')
            queries[#queries + 1] = { query = ('INSERT IGNORE INTO `%s%s` (%s) SELECT %s FROM `%s%s`'):format(T, t, cols, cols, old, t), values = {} }
            want[#want + 1] = t
        end
    end
    -- economy panel, halvings and difficulty
    if columns(old .. 'meta') then queries[#queries + 1] = { query = ("INSERT IGNORE INTO `%smeta` (k, v) SELECT k, v FROM `%smeta` WHERE k <> 'migrated'"):format(T, old), values = {} } end
    -- a facility that was already running keeps its lights and power on
    queries[#queries + 1] = { query = ('UPDATE `%sfacilities` SET state = ? WHERE state IS NULL'):format(T), values = { '{"started":true}' } }
    if not MySQL.transaction.await(queries) then error('moving the old tables failed. They were not changed. Check the console for the database error') end
    local lines = {}
    for _, t in ipairs(want) do
        local a, b = count(old .. t), count(T .. t)
        lines[#lines + 1] = ('%s %d'):format(t, b)
        if b < a then print(('^3[nayzeee-cryptomining]^0 %s: %d of %d rows were moved, the rest belonged to deleted facilities'):format(t, b, a)) end
    end
    Schema.migrated = old
    DB.SetMeta('migrated', old .. ' at ' .. os.date('!%Y-%m-%d %H:%M'))
    print(('^2[nayzeee-cryptomining]^0 moved your saved data from %s* (%s). The old tables were kept as a backup.'):format(old, table.concat(lines, ', ')))
end

--- Runs before anything is loaded
function Schema.Install()
    for _, sql in ipairs(Schema.Create()) do MySQL.query.await(sql) end
    migrate()
end
