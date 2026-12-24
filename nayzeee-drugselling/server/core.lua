-- Shared server systems: reputation, player heat, ledger, burner SIMs, police alerts,
-- supply & demand, drug quality and live config overrides. Everything is reached through CSS.
CSS = { Offline = {}, Sat = {}, Bans = {}, Event = nil }
local RES = GetCurrentResourceName()

function CSS.now() return os.time() end
function CSS.money(n) return Config.Locale.currency .. lib.math.groupdigits(math.floor(tonumber(n) or 0)) end
local now, money = CSS.now, CSS.money

---------------------------------------------------------------------------
-- Boss Panel: blocked players, on/off switches (Config.Access) and timed events
---------------------------------------------------------------------------
local CLOSED = { street = 'The streets are dead right now.', dealers = 'Nobody is buying right now. Come back later.', launder = 'He is not washing anything right now.' }

-- a message when this player can't use that part of the drug economy, nil when he can
function CSS.closed(kind, identifier)
    if identifier and CSS.Bans[identifier] then return 'Nobody out here will deal with you.' end
    if Config.Access and Config.Access[kind] == false then return CLOSED[kind] or 'Not right now.' end
end

-- the running event's multiplier for 'street' | 'dealer' | 'xp' | 'police' (1 when nothing is running)
function CSS.boost(kind)
    local e = CSS.Event
    if not e or e.endsAt <= now() then return 1 end
    return e[kind] or 1
end

---------------------------------------------------------------------------
-- tables + migrations
---------------------------------------------------------------------------
local function hasColumn(tbl, col)
    return (tonumber(MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?', { tbl, col })) or 0) > 0
end

CSS.ready = false
CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `drug_selling_skills` (
        `id` INT NOT NULL AUTO_INCREMENT, `levelpoints` VARCHAR(50) DEFAULT NULL, `name` VARCHAR(50) DEFAULT NULL,
        `user` VARCHAR(50) DEFAULT NULL, PRIMARY KEY (`id`)) ENGINE=InnoDB]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_drug_players` (
        `identifier` VARCHAR(64) NOT NULL, `heat` FLOAT NOT NULL DEFAULT 0, `heat_at` INT NOT NULL DEFAULT 0,
        `sim` VARCHAR(16) NULL, `preset` VARCHAR(255) NULL, PRIMARY KEY (`identifier`)) ENGINE=InnoDB]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_sims` (
        `sim` VARCHAR(16) NOT NULL, `owner` VARCHAR(64) NOT NULL, `created` INT NOT NULL DEFAULT 0, `burned` TINYINT NOT NULL DEFAULT 0,
        PRIMARY KEY (`sim`), INDEX (`owner`)) ENGINE=InnoDB]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_ledger` (
        `id` INT NOT NULL AUTO_INCREMENT, `identifier` VARCHAR(64) NOT NULL, `kind` VARCHAR(16) NOT NULL, `fence` VARCHAR(32) NULL,
        `amount` INT NOT NULL DEFAULT 0, `detail` VARCHAR(255) NULL, `time` INT NOT NULL, PRIMARY KEY (`id`), INDEX (`identifier`), INDEX (`time`)) ENGINE=InnoDB]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_requests` (
        `id` INT NOT NULL AUTO_INCREMENT, `identifier` VARCHAR(64) NOT NULL, `fence` VARCHAR(32) NOT NULL, `item` VARCHAR(64) NOT NULL,
        `qty` INT NOT NULL, `done` INT NOT NULL DEFAULT 0, `mult` FLOAT NOT NULL, `expires` INT NOT NULL,
        `status` VARCHAR(12) NOT NULL DEFAULT 'open', PRIMARY KEY (`id`), INDEX (`identifier`)) ENGINE=InnoDB]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_overrides` (
        `path` VARCHAR(128) NOT NULL, `value` TEXT NOT NULL, `by` VARCHAR(64) NULL, `time` INT NOT NULL DEFAULT 0, PRIMARY KEY (`path`)) ENGINE=InnoDB]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_fence_rep` (
        `identifier` VARCHAR(64) NOT NULL, `fence` VARCHAR(32) NOT NULL, `deals` INT NOT NULL DEFAULT 0,
        PRIMARY KEY (`identifier`, `fence`)) ENGINE=InnoDB]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_fence_texts` (
        `id` INT NOT NULL AUTO_INCREMENT, `identifier` VARCHAR(64) NOT NULL, `contact` VARCHAR(32) NOT NULL,
        `from_me` TINYINT NOT NULL DEFAULT 0, `body` VARCHAR(500) NOT NULL, `time` INT NOT NULL, `seen` TINYINT NOT NULL DEFAULT 0,
        PRIMARY KEY (`id`), INDEX (`identifier`, `contact`)) ENGINE=InnoDB]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_fence_payouts` (
        `id` INT NOT NULL AUTO_INCREMENT, `identifier` VARCHAR(64) NOT NULL, `fence` VARCHAR(32) NOT NULL,
        `amount` INT NOT NULL, `account` VARCHAR(24) NOT NULL, `due` INT NOT NULL, `method` VARCHAR(12) NOT NULL DEFAULT 'wire',
        `status` VARCHAR(12) NOT NULL DEFAULT 'pending', `note` VARCHAR(255) NULL, PRIMARY KEY (`id`), INDEX (`identifier`)) ENGINE=InnoDB]])
    -- 3.0.0 used `cs_players`, which clashes with the txAdmin redesign's table of the same name: move our rows over
    if hasColumn('cs_players', 'heat') and hasColumn('cs_players', 'sim') then
        MySQL.query.await('INSERT IGNORE INTO `cs_drug_players` (identifier, heat, heat_at, sim, preset) SELECT identifier, heat, heat_at, sim, preset FROM `cs_players`')
    end
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_drug_zones` (
        `id` VARCHAR(32) NOT NULL, `label` VARCHAR(64) NOT NULL, `x` FLOAT NOT NULL, `y` FLOAT NOT NULL, `z` FLOAT NOT NULL,
        `radius` FLOAT NOT NULL DEFAULT 40, `hotspot` TINYINT NOT NULL DEFAULT 0, `owner` VARCHAR(64) NULL, `cut` FLOAT NULL,
        `balance` INT NOT NULL DEFAULT 0, PRIMARY KEY (`id`)) ENGINE=InnoDB]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_drug_fronts` (
        `id` INT NOT NULL AUTO_INCREMENT, `identifier` VARCHAR(64) NOT NULL, `fence` VARCHAR(32) NOT NULL, `item` VARCHAR(64) NOT NULL,
        `qty` INT NOT NULL, `owed` INT NOT NULL, `paid` INT NOT NULL DEFAULT 0, `created` INT NOT NULL, `due` INT NOT NULL,
        `status` VARCHAR(12) NOT NULL DEFAULT 'open', `hit_at` INT NOT NULL DEFAULT 0, PRIMARY KEY (`id`), INDEX (`identifier`)) ENGINE=InnoDB]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_drug_log` (
        `id` INT NOT NULL AUTO_INCREMENT, `by` VARCHAR(64) NULL, `action` VARCHAR(255) NOT NULL, `time` INT NOT NULL,
        PRIMARY KEY (`id`), INDEX (`time`)) ENGINE=InnoDB]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_phone_data` (`sim` VARCHAR(16) NOT NULL, `data` LONGTEXT NOT NULL, PRIMARY KEY (`sim`)) ENGINE=InnoDB]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_drug_bans` (
        `identifier` VARCHAR(64) NOT NULL, `name` VARCHAR(64) NULL, `reason` VARCHAR(160) NULL, `by` VARCHAR(64) NULL, `time` INT NOT NULL DEFAULT 0,
        PRIMARY KEY (`identifier`)) ENGINE=InnoDB]])
    for _, r in ipairs(MySQL.query.await('SELECT * FROM cs_drug_bans') or {}) do CSS.Bans[r.identifier] = { name = r.name, reason = r.reason, by = r.by, time = tonumber(r.time) or 0 } end
    if not hasColumn('cs_drug_zones', 'points') then MySQL.query.await('ALTER TABLE `cs_drug_zones` ADD COLUMN `points` LONGTEXT NULL') end
    if not hasColumn('cs_drug_players', 'bag_xp') then MySQL.query.await('ALTER TABLE `cs_drug_players` ADD COLUMN `bag_xp` INT NOT NULL DEFAULT 0') end
    if not hasColumn('cs_fence_rep', 'points') then MySQL.query.await('ALTER TABLE `cs_fence_rep` ADD COLUMN `points` INT NOT NULL DEFAULT 0') end
    if not hasColumn('cs_fence_texts', 'sim') then
        MySQL.query.await('ALTER TABLE `cs_fence_texts` ADD COLUMN `sim` VARCHAR(16) NULL, ADD INDEX (`sim`, `contact`)')
    end
    if not hasColumn('cs_fence_payouts', 'kind') then MySQL.query.await("ALTER TABLE `cs_fence_payouts` ADD COLUMN `kind` VARCHAR(16) NOT NULL DEFAULT 'sale'") end
    if not hasColumn('cs_stash_bags', 'quality') then
        MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_stash_bags` (`id` VARCHAR(16) NOT NULL, `contents` LONGTEXT NOT NULL, `skims` LONGTEXT NULL,
            `full` TINYINT NOT NULL DEFAULT 0, `location` VARCHAR(64) NOT NULL DEFAULT 'inv', `owner` VARCHAR(64) NULL, `coords` VARCHAR(96) NULL,
            `created` INT NOT NULL DEFAULT 0, PRIMARY KEY (`id`), INDEX (`location`)) ENGINE=InnoDB]])
        MySQL.query.await('ALTER TABLE `cs_stash_bags` ADD COLUMN `quality` LONGTEXT NULL')
    end
    CSS.loadOverrides()
    CSS.ready = true
end)

---------------------------------------------------------------------------
-- players: heat + active SIM (cached, written through)
---------------------------------------------------------------------------
local Players = {}

local function player(identifier)
    if not identifier then return nil end
    local p = Players[identifier]
    if p then return p end
    local row = MySQL.single.await('SELECT heat, heat_at, sim, preset, bag_xp FROM cs_drug_players WHERE identifier = ?', { identifier })
    p = { heat = row and tonumber(row.heat) or 0, at = row and tonumber(row.heat_at) or now(), sim = row and row.sim or nil,
          preset = row and row.preset and json.decode(row.preset) or nil, bagXP = row and tonumber(row.bag_xp) or 0 }
    if not row then MySQL.insert('INSERT IGNORE INTO cs_drug_players (identifier, heat, heat_at) VALUES (?, 0, ?)', { identifier, now() }) end
    Players[identifier] = p
    return p
end
CSS.player = player

function CSS.heat(identifier)
    local p = player(identifier)
    if not p then return 0 end
    local decayed = math.max(0, p.heat - (now() - p.at) / 60 * Config.Heat.decayPerMin)
    p.heat, p.at = decayed, now()
    return decayed
end

function CSS.setHeat(identifier, value)
    local p = player(identifier)
    if not p then return end
    p.heat, p.at = math.max(0, math.min(Config.Heat.max, value)), now()
    MySQL.prepare('UPDATE cs_drug_players SET heat = ?, heat_at = ? WHERE identifier = ?', { p.heat, p.at, identifier })
    local src = CSS.sourceOf(identifier)
    if src then Player(src).state:set('csHeat', math.floor(p.heat), true) end
end

function CSS.addHeat(identifier, n) CSS.setHeat(identifier, CSS.heat(identifier) + (n or 0)) end

function CSS.savePreset(identifier, preset)
    local p = player(identifier)
    if not p then return end
    p.preset = preset
    MySQL.prepare('UPDATE cs_drug_players SET preset = ? WHERE identifier = ?', { json.encode(preset), identifier })
end

---------------------------------------------------------------------------
-- levels: street (trap points, drug_selling_skills) and stash bag (dealer deals, cs_drug_players.bag_xp)
---------------------------------------------------------------------------
-- street level from trap points: index (0 = before the first level), the level row, the next row
function CSS.streetLevel(points)
    points = tonumber(points) or 0
    local idx = 0
    for i, l in ipairs(Config.levels) do if points >= l.points then idx = i else break end end
    local cur = Config.levels[idx] or { points = 0, percentmore = 0, speed = 1.0, lable = Config.StreetStartLabel or 'Lookout' }
    return idx, cur, Config.levels[idx + 1]
end

function CSS.bagLevel(identifier)
    local p = player(identifier)
    local xp = p and p.bagXP or 0
    local list = Config.BagLevels.levels
    local idx = 1
    for i, l in ipairs(list) do if xp >= l.points then idx = i else break end end
    return idx, list[idx], list[idx + 1], xp
end

function CSS.setBagXP(identifier, xp)
    local p = player(identifier)
    if not p then return end
    p.bagXP = math.max(0, math.floor(xp))
    MySQL.prepare('UPDATE cs_drug_players SET bag_xp = ? WHERE identifier = ?', { p.bagXP, identifier })
end

-- XP bar on the player's HUD: where they were, where they are now, inside the level they're in now
local function progress(points, floorP, nextP) return nextP and math.max(0, math.min(1, (points - floorP) / math.max(1, nextP - floorP))) or 1 end
function CSS.xpBar(src, kind, before, after)
    if not src or not Config.XPBar or not Config.XPBar.enabled then return end
    local idx, cur, nxt, idxB
    if kind == 'street' then
        idx, cur, nxt = CSS.streetLevel(after)
        idxB = CSS.streetLevel(before)
    else
        local list = Config.BagLevels.levels
        idx, idxB = 1, 1
        for i, l in ipairs(list) do if after >= l.points then idx = i end if before >= l.points then idxB = i end end
        cur, nxt = list[idx], list[idx + 1]
    end
    local floorP = cur.points or 0
    local up = idx > idxB
    TriggerClientEvent('cs_drugselling:client:xp', src, {
        kind = kind, label = kind == 'street' and cur.lable or cur.label, level = idx, nextLevel = nxt and (idx + 1) or nil,
        from = up and 0 or progress(before, floorP, nxt and nxt.points), to = progress(after, floorP, nxt and nxt.points),
        gained = after - before, levelUp = up,
    })
end

-- a dealer paid out: bag XP (per $1,000), with a level-up notice
function CSS.addBagXP(identifier, total)
    local p = player(identifier)
    if not p then return end
    local before, _, _, xpBefore = CSS.bagLevel(identifier)
    CSS.setBagXP(identifier, p.bagXP + math.floor((total or 0) / 1000 * Config.BagLevels.perThousand * CSS.boost('xp')))
    local after, lvl, _, xpAfter = CSS.bagLevel(identifier)
    if xpAfter > xpBefore then CSS.xpBar(CSS.sourceOf(identifier), 'bag', xpBefore, xpAfter) end
    if after > before then
        local src = CSS.sourceOf(identifier)
        if src then TriggerClientEvent('cs_drugselling:client:notify', src, 'success', ('Stash bag level up: %s. Dealers pay +%d%% and move faster.'):format(lvl.label, lvl.percentmore)) end
    end
end

-- admin log (Boss Panel > Logs)
function CSS.log(by, action)
    MySQL.insert('INSERT INTO cs_drug_log (`by`, action, time) VALUES (?, ?, ?)', { by, action:sub(1, 255), now() })
    print(('[%s] [panel] %s: %s'):format(RES, by or 'server', action))
end

function CSS.sourceOf(identifier)
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        if Bridge.Identifier(src) == identifier then return src end
    end
end

---------------------------------------------------------------------------
-- reputation
---------------------------------------------------------------------------
local Rep = {}   -- [identifier] = { [fence] = { points, deals } }

local function repOf(identifier)
    if Rep[identifier] then return Rep[identifier] end
    local t = {}
    for _, r in ipairs(MySQL.query.await('SELECT fence, deals, points FROM cs_fence_rep WHERE identifier = ?', { identifier }) or {}) do
        t[r.fence] = { points = tonumber(r.points) or 0, deals = tonumber(r.deals) or 0 }
    end
    Rep[identifier] = t
    return t
end

function CSS.rep(identifier, fence)
    local r = identifier and repOf(identifier)[fence]
    return r and r.points or 0, r and r.deals or 0
end

function CSS.tierOf(points)
    local idx = 1
    for i, t in ipairs(Config.Rep.tiers) do if points >= t.points then idx = i end end
    return idx, Config.Rep.tiers[idx]
end

function CSS.repTier(identifier, fence) return CSS.tierOf((CSS.rep(identifier, fence))) end

function CSS.addRep(identifier, fence, points, deal)
    if not identifier then return end
    local t = repOf(identifier)
    local r = t[fence] or { points = 0, deals = 0 }
    local before = CSS.tierOf(r.points)
    r.points = math.max(0, r.points + math.floor(points or 0))
    if deal then r.deals = r.deals + 1 end
    t[fence] = r
    MySQL.prepare('INSERT INTO cs_fence_rep (identifier, fence, deals, points) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE deals = VALUES(deals), points = VALUES(points)',
        { identifier, fence, r.deals, r.points })
    local after, tier = CSS.tierOf(r.points)
    if after > before then
        local src = CSS.sourceOf(identifier)
        if src and CSS.SendFenceText then
            SetTimeout(4000, function() CSS.SendFenceText(src, fence, ("You've been solid. You're %s with me now."):format(tier.name)) end)
        end
    end
end

function CSS.setRep(identifier, fence, points)
    local t = repOf(identifier)
    local r = t[fence] or { points = 0, deals = 0 }
    r.points = math.max(0, math.floor(points))
    t[fence] = r
    MySQL.prepare('INSERT INTO cs_fence_rep (identifier, fence, deals, points) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE points = VALUES(points)',
        { identifier, fence, r.deals, r.points })
end

function CSS.wipeRep(identifier)
    Rep[identifier] = {}
    MySQL.update.await('DELETE FROM cs_fence_rep WHERE identifier = ?', { identifier })
end

function CSS.repList(identifier)
    local out = {}
    for id, f in pairs(Config.Fences) do
        if f.enabled then
            local points, deals = CSS.rep(identifier, id)
            local idx, tier = CSS.tierOf(points)
            local nextTier = Config.Rep.tiers[idx + 1]
            out[#out + 1] = { id = id, label = f.label, points = points, deals = deals, tier = tier.name, tierIndex = idx,
                bonus = tier.bonus, cooldown = tier.cooldown, next = nextTier and nextTier.name or nil, nextAt = nextTier and nextTier.points or nil,
                floor = tier.points }
        end
    end
    table.sort(out, function(a, b) return a.points > b.points end)
    return out
end

---------------------------------------------------------------------------
-- ledger
---------------------------------------------------------------------------
function CSS.ledger(identifier, kind, fence, amount, detail)
    if not identifier then return end
    MySQL.insert('INSERT INTO cs_ledger (identifier, kind, fence, amount, detail, time) VALUES (?, ?, ?, ?, ?, ?)',
        { identifier, kind, fence, math.floor(amount or 0), detail and tostring(detail):sub(1, 255) or nil, now() })
end

function CSS.ledgerList(identifier, limit)
    local rows = MySQL.query.await('SELECT kind, fence, amount, detail, time FROM cs_ledger WHERE identifier = ? ORDER BY id DESC LIMIT ?',
        { identifier, limit or Config.Burner.ledgerSize }) or {}
    for _, r in ipairs(rows) do
        local f = r.fence and Config.Fences[r.fence]
        r.label = f and f.label or (r.kind == 'street' and 'Street' or r.fence)
        r.amount = tonumber(r.amount) or 0
    end
    return rows
end

---------------------------------------------------------------------------
-- burner SIMs
---------------------------------------------------------------------------
local function newSim()
    local sim
    repeat sim = ('555%07d'):format(math.random(0, 9999999)) until not MySQL.scalar.await('SELECT sim FROM cs_sims WHERE sim = ?', { sim })
    return sim
end
function CSS.simNumber(sim) return sim and ('(%s) %s-%s'):format(sim:sub(1, 3), sim:sub(4, 6), sim:sub(7, 10)) or '' end

-- the SIM new texts go to (made on demand; old texts without a SIM move onto the first one)
function CSS.activeSim(identifier)
    local p = player(identifier)
    if not p then return nil end
    if p.sim then return p.sim end
    p.sim = newSim()
    MySQL.insert.await('INSERT INTO cs_sims (sim, owner, created) VALUES (?, ?, ?)', { p.sim, identifier, now() })
    MySQL.prepare('UPDATE cs_drug_players SET sim = ? WHERE identifier = ?', { p.sim, identifier })
    MySQL.prepare('UPDATE cs_fence_texts SET sim = ? WHERE identifier = ? AND sim IS NULL', { p.sim, identifier })
    return p.sim
end

function CSS.simOwner(sim)
    local row = sim and MySQL.single.await('SELECT owner, burned FROM cs_sims WHERE sim = ?', { sim })
    if not row then return nil end
    return row.owner, row.burned == 1 or row.burned == true
end

-- destroy a SIM: the texts on it are gone, the next burner gets a fresh number
function CSS.burnSim(identifier, sim)
    MySQL.update.await('UPDATE cs_sims SET burned = 1 WHERE sim = ?', { sim })
    MySQL.update.await('DELETE FROM cs_fence_texts WHERE sim = ?', { sim })
    local p = player(identifier)
    if p and p.sim == sim then
        p.sim = nil
        MySQL.prepare('UPDATE cs_drug_players SET sim = NULL WHERE identifier = ?', { identifier })
    end
end

---------------------------------------------------------------------------
-- police alerts (rolled here; wasabi_mdt calls are made on the server, other dispatch scripts from the seller's client)
---------------------------------------------------------------------------
local function started(res) return GetResourceState(res) == 'started' end
local MDT = 'wasabi_mdt'

-- who is police: the jobs in Config.Police.jobs, plus anyone wasabi_mdt says is an officer
-- (its departments: police, sasp, lssd by default, and anything added in its config)
function CSS.isPolice(src, needDuty)
    src = tonumber(src)
    if not src then return false end
    local job = Bridge.Job(src) or ''
    local cop = false
    for _, j in ipairs(Config.Police.jobs) do if j == job then cop = true break end end
    if not cop and Config.Police.mdtOfficers ~= false and started(MDT) then
        local ok, res = pcall(function() return exports[MDT]:IsOfficer(src) end)
        cop = ok and res == true
    end
    if cop and needDuty then return Bridge.OnDuty(src) end
    return cop
end

-- on-duty police (for minCops and who gets tipped off)
function CSS.policeList()
    local out = {}
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if CSS.isPolice(id, true) then out[#out + 1] = id end
    end
    return out
end
function CSS.policeOnline() return #CSS.policeList() end

-- which dispatch the alerts go through ('auto' picks the first one running)
local AUTO = { 'wasabi_mdt', 'cd_dispatch', 'rcore_dispatch', 'ps-dispatch', 'qs-dispatch', 'core_dispatch' }
function CSS.dispatchName()
    local d = Config.Police.dispatch
    if d and d ~= 'auto' then return d end
    for _, name in ipairs(AUTO) do
        if started(name) or (name == 'cd_dispatch' and started('cd_dispatch3d')) then return name end
    end
    return 'custom'
end

-- wasabi_mdt only knows the call types in its config. Use 'drugs' when that config has it
-- (install/wasabi_mdt explains the 2-line edit), otherwise its stock 'disturbance' type.
local mdtType
local function mdtCallType()
    if mdtType then return mdtType end
    local want = Config.Police.mdt and Config.Police.mdt.type or 'drugs'
    local cfg = LoadResourceFile(MDT, 'config/shared/config.lua') or ''
    mdtType = cfg:find("'" .. want .. "'", 1, true) and want or 'disturbance'
    if mdtType ~= want then
        print(('^3[%s] wasabi_mdt has no \'%s\' call type, using \'disturbance\'. See install/wasabi_mdt.md.^0'):format(RES, want))
    end
    return mdtType
end
AddEventHandler('onResourceStart', function(res) if res == MDT then mdtType = nil end end)

-- create the MDT call on the server (civilians can't be trusted to create calls themselves)
function CSS.mdtCall(data)
    if not started(MDT) then return false end
    local M = Config.Police.mdt or {}
    local c = data.coords
    local ok, res = pcall(function()
        return exports[MDT]:CreateDispatch({
            type        = data.type or mdtCallType(),
            title       = data.title,
            description = data.description,
            location    = (data.location and data.location ~= '') and data.location or 'Reported Area',
            coords      = { x = c.x + 0.0, y = c.y + 0.0, z = c.z + 0.0 },
            priority    = math.max(1, math.min(5, math.floor(data.priority or M.priority or 2))),
            code        = data.code or Config.Police.code,
            senderName  = data.sender or M.sender or 'Anonymous Caller',
        })
    end)
    if not ok and Config.Debug then print(('[%s] wasabi_mdt CreateDispatch failed: %s'):format(RES, res)) end
    return ok and res ~= false
end

-- street names only exist on the client: ask the seller's game for it, the server keeps
-- the coords and text, so a modded client can only change the street label
local Pending, nextToken = {}, 0
local function cleanStreet(s)
    if type(s) ~= 'string' then return nil end
    s = s:gsub('[%c<>]', ''):sub(1, 64)
    return s ~= '' and s or nil
end
RegisterNetEvent('cs_drugselling:server:alertStreet', function(token, street)
    local src = source
    local p = Pending[tonumber(token) or -1]
    if not p or p.src ~= src then return end
    Pending[p.token] = nil
    p.send(cleanStreet(street))
end)
local function withStreet(src, coords, send)
    nextToken = nextToken + 1
    local p = { token = nextToken, src = src, send = send }
    Pending[p.token] = p
    TriggerClientEvent('cs_drugselling:client:alertStreet', src, p.token, coords)
    SetTimeout(1500, function()
        if Pending[p.token] then Pending[p.token] = nil; send(nil) end
    end)
end

-- chance: 0-1 already worked out by the caller. Returns true when police were called.
-- opts (optional): { priority = 1-5 }
function CSS.rollAlert(src, chance, title, message, fenceId, opts)
    chance = chance * CSS.boost('police')
    if not Config.Police.dispatch or chance <= 0 or math.random() >= chance then return false end
    local identifier = Bridge.Identifier(src)
    CSS.addHeat(identifier, Config.Heat.snitched)
    if fenceId and CSS.dealerHeat then CSS.dealerHeat(fenceId, Config.Heat.dealer.perAlert) end
    local c = GetEntityCoords(GetPlayerPed(src))
    if CSS.dispatchName() == MDT and started(MDT) then
        local priority = opts and opts.priority
        withStreet(src, c, function(street)
            CSS.mdtCall({ coords = c, title = title, description = message, location = street, priority = priority })
        end)
    else
        TriggerClientEvent('cs_drugselling:client:alert', src, { coords = c, title = title, message = message })
    end
    if Config.Debug then print(('[%s] police alert: %s (%s)'):format(RES, title, GetPlayerName(src))) end
    return true
end

---------------------------------------------------------------------------
-- supply & demand
---------------------------------------------------------------------------
local SAT = Config.Saturation
function CSS.satMult(fence, cat)
    if not SAT.enabled then return 1 end
    local p = CSS.Sat[fence] and CSS.Sat[fence][cat] or 0
    return math.max(SAT.floor, 1 - p * SAT.dropPerPoint)
end
function CSS.satAdd(fence, cat, value)
    if not SAT.enabled or value <= 0 then return end
    CSS.Sat[fence] = CSS.Sat[fence] or {}
    CSS.Sat[fence][cat] = (CSS.Sat[fence][cat] or 0) + value / 1000 * SAT.perThousand
end
CreateThread(function()
    while true do
        Wait(60000)
        for _, cats in pairs(CSS.Sat) do
            for cat, p in pairs(cats) do cats[cat] = math.max(0, p - SAT.recoverPerMin) end
        end
    end
end)

---------------------------------------------------------------------------
-- drug quality
---------------------------------------------------------------------------
function CSS.qualityTier(q)
    for _, t in ipairs(Config.Quality.tiers) do if q >= t.min then return t end end
    return Config.Quality.tiers[#Config.Quality.tiers]
end

-- quality of one item stack in a bag (narcotics only): base quality minus how much of it got skimmed
function CSS.itemQuality(bag, item)
    local c = Config.Contraband[item]
    if not c or c.category ~= 'narcotics' then return 100 end
    local base = bag.quality and bag.quality[item] or Config.Quality.default
    local qty = bag.contents[item] or 0
    local s = Config.Skim[item]
    if s and qty > 0 and (bag.skims[item] or 0) > 0 then
        base = base - Config.Quality.skimHit * math.min(1, (bag.skims[item] or 0) / (qty * s.maxPerBrick))
    end
    return math.max(0, math.floor(base))
end

---------------------------------------------------------------------------
-- live overrides (Boss Panel)
---------------------------------------------------------------------------
CSS.Defaults, CSS.Overrides = {}, {}

local function cast(v) return v end
function CSS.applyOverride(path, value)
    if CSS.Defaults[path] == nil then CSS.Defaults[path] = { CSO.get(path) } end
    if not CSO.set(path, cast(value)) then return false end
    CSS.Overrides[path] = value
    GlobalState.csOverrides = CSS.Overrides
    return true
end

function CSS.resetOverride(path)
    local d = CSS.Defaults[path]
    if d then CSO.set(path, d[1]) end
    CSS.Overrides[path] = nil
    GlobalState.csOverrides = CSS.Overrides
    MySQL.prepare('DELETE FROM cs_overrides WHERE path = ?', { path })
end

function CSS.saveOverride(path, value, by)
    if not CSS.applyOverride(path, value) then return false end
    MySQL.prepare('INSERT INTO cs_overrides (path, value, `by`, time) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE value = VALUES(value), `by` = VALUES(`by`), time = VALUES(time)',
        { path, json.encode({ v = value }), by, now() })
    return true
end

function CSS.loadOverrides()
    for _, r in ipairs(MySQL.query.await('SELECT path, value FROM cs_overrides') or {}) do
        local ok, v = pcall(json.decode, r.value)
        if ok and type(v) == 'table' and v.v ~= nil then CSS.applyOverride(r.path, v.v) end
    end
    GlobalState.csOverrides = CSS.Overrides
end
