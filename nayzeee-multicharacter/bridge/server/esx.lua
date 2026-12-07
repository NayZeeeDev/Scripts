if not NAYZEEE_LOCK_OK then return end
if NZ.Framework ~= 'esx' then return end

--[[
    ESX Legacy bridge.
    es_extended must run in multicharacter mode. In es_extended/config.lua (or shared config) set:
        Config.Multichar = true
    Characters are stored as users.identifier = "char<slot>:<license>".
]]

local ESX
local PREFIX = 'char'          -- must match es_extended's multichar prefix
local jobsCache

CreateThread(function()
    while GetResourceState('es_extended') ~= 'started' do Wait(100) end
    ESX = exports.es_extended:getSharedObject()
end)

function Bridge.Ready() return ESX ~= nil end

local function jobs()
    if not jobsCache or not next(jobsCache) then
        jobsCache = (ESX.GetJobs and ESX.GetJobs()) or ESX.Jobs or {}
    end
    return jobsCache
end

-- Refresh job labels if jobs are edited at runtime
AddEventHandler('esx:jobsRefreshed', function() jobsCache = nil end)

function Bridge.Owner(src)
    if ESX and ESX.GetIdentifier then
        local id = ESX.GetIdentifier(src)
        if id then return id end
    end
    local lic = GetPlayerIdentifierByType(src, 'license')
    return lic and lic:gsub('^license:', '') or nil
end

-- Owner key typed by an admin -> the form this framework stores (ESX: bare license hex)
function Bridge.NormOwner(key)
    return (key:gsub('^license2?:', ''))
end

local function slotOf(identifier)
    return tonumber(identifier:match('^' .. PREFIX .. '(%d+):'))
end

-- users.accounts is a map { money = n, bank = n } on ESX Legacy; some forks store [{ name = 'bank', money = n }]
local function accGet(acc, key)
    if type(acc) ~= 'table' then return 0 end
    if type(acc[1]) == 'table' then
        for _, a in ipairs(acc) do if a.name == key then return tonumber(a.money) or 0 end end
        return 0
    end
    return tonumber(acc[key]) or 0
end

local function accSet(acc, key, value)
    if type(acc[1]) == 'table' then
        for _, a in ipairs(acc) do if a.name == key then a.money = value return end end
        acc[#acc + 1] = { name = key, money = value }
        return
    end
    acc[key] = value
end

local function normalise(row)
    local accounts = NZ.Decode(row.accounts) or {}
    local jobName = row.job or 'unemployed'
    local grade = tonumber(row.job_grade) or 0
    local j = ESX and jobs()[jobName]
    local jobLabel, gradeLabel = jobName, tostring(grade)
    if j then
        jobLabel = j.label or jobName
        local g = j.grades and (j.grades[tostring(grade)] or j.grades[grade])
        gradeLabel = g and g.label or gradeLabel
    end
    local skin = NZ.Decode(row.skin)
    local gender = (row.sex == 'f' or row.sex == 'F' or row.sex == 1 or row.sex == '1') and 'f' or 'm'
    return {
        id          = row.identifier,
        slot        = slotOf(row.identifier),
        owner       = row.identifier:match('^' .. PREFIX .. '%d+:(.+)$'),
        firstname   = row.firstname or '',
        lastname    = row.lastname or '',
        dob         = Bridge.ISO(row.dateofbirth, Config.Registration.dob.storage),
        gender      = gender,
        height      = tonumber(row.height),
        nationality = row.nationality,
        job         = { name = jobName, label = jobLabel, grade = grade, gradeLabel = gradeLabel },
        cash        = accGet(accounts, 'money'),
        bank        = accGet(accounts, 'bank'),
        phone       = row.phone_number or row.phone,
        position    = NZ.Vec(NZ.Decode(row.position)),
        skin        = skin,
        model       = Bridge.SkinModel(skin, gender),
        raw         = row,
    }
end

function Bridge.Fetch(_, owner)
    local rows = MySQL.query.await('SELECT * FROM `users` WHERE `identifier` LIKE ?', { PREFIX .. '%:' .. Bridge.LikeEscape(owner) }) or {}
    local list = {}
    for i = 1, #rows do
        local c = normalise(rows[i])
        if c.slot then list[#list + 1] = c end
    end
    return list
end

function Bridge.FetchByIds(ids)
    if #ids == 0 then return {} end
    local rows = MySQL.query.await(('SELECT * FROM `users` WHERE `identifier` IN (%s)'):format(Bridge.Marks(#ids)), ids) or {}
    local list = {}
    for i = 1, #rows do list[#list + 1] = normalise(rows[i]) end
    return list
end

-- Every character of an owner key (admin panel: offline license lookup)
function Bridge.FetchByOwner(owner)
    if type(owner) ~= 'string' or owner == '' then return {} end
    return Bridge.Fetch(nil, owner)
end

-- Squad / admin search. exact = identifier / stateid match, otherwise full-name LIKE. limit = max rows (default 25)
function Bridge.Search(query, exact, limit)
    limit = math.max(1, math.min(math.floor(tonumber(limit) or 25), 100))
    local rows
    if exact then
        rows = {}
        if Config.Squad.searchBy.citizenid then
            rows = MySQL.query.await('SELECT identifier, firstname, lastname FROM `users` WHERE `identifier` = ? LIMIT 1', { query }) or {}
        end
        if #rows == 0 and Config.Squad.searchBy.stateid and Bridge.TableExists('users', 'stateid') then
            rows = MySQL.query.await('SELECT identifier, firstname, lastname FROM `users` WHERE `stateid` = ? LIMIT 1', { query }) or {}
        end
    else
        rows = MySQL.query.await([[SELECT identifier, firstname, lastname FROM `users`
            WHERE `identifier` LIKE ? AND CONCAT(firstname, ' ', lastname) LIKE ? LIMIT ]] .. limit,
            { PREFIX .. '%:%', '%' .. Bridge.LikeEscape(query) .. '%' }) or {}
    end
    local out = {}
    for i = 1, #rows do
        if slotOf(rows[i].identifier) then
            out[#out + 1] = { id = rows[i].identifier, firstname = rows[i].firstname or '', lastname = rows[i].lastname or '' }
        end
    end
    return out
end

local function waitPlayer(src, ms)
    local deadline = GetGameTimer() + (ms or 8000)
    while not ESX.GetPlayerFromId(src) and GetGameTimer() < deadline do Wait(50) end
    return ESX.GetPlayerFromId(src) ~= nil
end

function Bridge.Load(src, char)
    local x = ESX.GetPlayerFromId(src)
    if x then return x.identifier == char.id end          -- already loaded: only OK if it's this character
    TriggerEvent('esx:onPlayerJoined', src, PREFIX .. char.slot)
    return waitPlayer(src)
end

function Bridge.Create(src, slot, data)
    if ESX.GetPlayerFromId(src) then return false end      -- a character is still loaded: onPlayerJoined would do nothing
    local owner = Bridge.Owner(src)
    TriggerEvent('esx:onPlayerJoined', src, PREFIX .. slot, {
        firstname   = data.firstname,
        lastname    = data.lastname,
        dateofbirth = Bridge.FormatDate(data.dobY, data.dobM, data.dobD, Config.Registration.dob.storage),
        sex         = data.gender,
        height      = data.height or Config.Registration.height.default,
    })
    if not waitPlayer(src) then return false end
    return true, PREFIX .. slot .. ':' .. owner
end

function Bridge.Delete(_, charId)
    local queries = {}
    for _, t in ipairs(ServerConfig.DeleteTables.esx or {}) do
        if Bridge.TableExists(t.table, t.column) then
            queries[#queries + 1] = { query = ('DELETE FROM `%s` WHERE `%s` = ?'):format(t.table, t.column), values = { charId } }
        end
    end
    return MySQL.transaction.await(queries) == true
end

-- ── Archive (restore deleted characters, CONTRACT §19) ──────────────────────
-- ESX keys everything by the identifier `char<slot>:<owner>`, so an archived character is moved to
-- `del<time><slot>:<owner>` in every ServerConfig.DeleteTables table: its slot is free again and nothing
-- reads it until it's restored (or purged with Bridge.Delete).
local function moveIdentifier(from, to)
    local queries = {}
    for _, t in ipairs(ServerConfig.DeleteTables.esx or {}) do
        if Bridge.TableExists(t.table, t.column) then
            queries[#queries + 1] = { query = ('UPDATE `%s` SET `%s` = ? WHERE `%s` = ?'):format(t.table, t.column, t.column), values = { to, from } }
        end
    end
    return MySQL.transaction.await(queries) == true
end

-- -> archivedId | nil
function Bridge.Archive(charId, owner, slot)
    local id = ('del%d%d:%s'):format(os.time(), tonumber(slot) or 0, owner or (charId:match(':(.+)$') or ''))
    if #id > 60 then id = id:sub(1, 60) end
    if MySQL.scalar.await('SELECT 1 FROM `users` WHERE `identifier` = ? LIMIT 1', { id }) then return nil end
    return moveIdentifier(charId, id) and id or nil
end

-- archive row -> new charId | nil, msgKey
function Bridge.Unarchive(row, slot)
    local id = ('%s%d:%s'):format(PREFIX, slot, row.owner)
    if MySQL.scalar.await('SELECT 1 FROM `users` WHERE `identifier` = ? LIMIT 1', { id }) then return nil, 'a_slot_taken' end
    if not MySQL.scalar.await('SELECT 1 FROM `users` WHERE `identifier` = ? LIMIT 1', { row.charid }) then return nil, 'not_found' end
    return moveIdentifier(row.charid, id) and id or nil, 't_error'
end

function Bridge.Logout(src)
    local p = promise.new()
    TriggerEvent('esx:playerLogout', src, function() p:resolve(true) end)
    SetTimeout(4000, function() if p.state == 0 then p:resolve(true) end end)
    return Citizen.Await(p)
end

function Bridge.IsLoaded(src)
    return ESX ~= nil and ESX.GetPlayerFromId(src) ~= nil
end

function Bridge.ActiveId(src)
    local x = ESX.GetPlayerFromId(src)
    return x and x.identifier
end

function Bridge.ActiveJob(src)
    local x = ESX.GetPlayerFromId(src)
    if not x then return nil, 0 end
    return x.job.name, tonumber(x.job.grade) or 0
end

-- exceptId: identifier to ignore (rename keeps its own name check out)
function Bridge.NameTaken(first, last, exceptId)
    if exceptId then
        return MySQL.scalar.await('SELECT 1 FROM `users` WHERE LOWER(firstname) = LOWER(?) AND LOWER(lastname) = LOWER(?) AND `identifier` <> ? LIMIT 1', { first, last, exceptId }) ~= nil
    end
    return MySQL.scalar.await('SELECT 1 FROM `users` WHERE LOWER(firstname) = LOWER(?) AND LOWER(lastname) = LOWER(?) LIMIT 1', { first, last }) ~= nil
end

-- Rename an OFFLINE character (CONTRACT §16). charge = { account = 'cash'|'bank', amount } | nil:
-- taken from users.accounts JSON ('cash' = ESX 'money') in the same UPDATE, guarded against concurrent changes.
-- Returns true, or false + 'missing' | 'funds' | 'race'
function Bridge.Rename(charId, first, last, charge)
    local row = MySQL.single.await('SELECT `accounts` FROM `users` WHERE `identifier` = ?', { charId })
    if not row then return false, 'missing' end
    if charge and (tonumber(charge.amount) or 0) > 0 then
        local acc = NZ.Decode(row.accounts)
        local key = charge.account == 'cash' and 'money' or 'bank'
        if type(acc) ~= 'table' then return false, 'funds' end
        local have = accGet(acc, key)
        if have < charge.amount then return false, 'funds' end
        accSet(acc, key, have - charge.amount)
        local n = MySQL.update.await('UPDATE `users` SET `firstname` = ?, `lastname` = ?, `accounts` = ? WHERE `identifier` = ? AND `accounts` = ?',
            { first, last, json.encode(acc), charId, row.accounts })
        if n ~= 1 then return false, 'race' end
        return true
    end
    MySQL.update.await('UPDATE `users` SET `firstname` = ?, `lastname` = ? WHERE `identifier` = ?', { first, last, charId })
    return true
end

function Bridge.AddMoney(src, account, amount)
    local x = ESX.GetPlayerFromId(src)
    if not x or amount <= 0 then return end
    x.addAccountMoney(account == 'cash' and 'money' or account, amount, 'starter')
end

function Bridge.FrameworkAddItem(src, name, count)
    local x = ESX.GetPlayerFromId(src)
    if not x then return false end
    x.addInventoryItem(name, count)
    return true
end

function Bridge.FrameworkStarter() end

function Bridge.Position(charId)
    local pos = MySQL.scalar.await('SELECT `position` FROM `users` WHERE `identifier` = ?', { charId })
    return NZ.Vec(NZ.Decode(pos))
end

-- ── Weapons (ESX default loadout) ─────────────────────────────────────────
function Bridge.FrameworkWeaponLabel(name)
    if not ESX or not ESX.GetWeaponLabel then return nil end
    local ok, label = pcall(ESX.GetWeaponLabel, name)
    return ok and label or nil
end

-- 'flashlight' on WEAPON_PISTOL -> component hash
function Bridge.ESXComponentHash(weapon, component)
    if not ESX or not ESX.GetWeaponComponent then return nil end
    local ok, c = pcall(ESX.GetWeaponComponent, weapon, component)
    return ok and type(c) == 'table' and c.hash or nil
end

-- ESX multichar flag, read by the install doctor
function Bridge.MulticharEnabled()
    if not ESX then return nil end
    local cfg = ESX.GetConfig and ESX.GetConfig()
    if type(cfg) ~= 'table' then return nil end
    return cfg.Multichar == true
end
