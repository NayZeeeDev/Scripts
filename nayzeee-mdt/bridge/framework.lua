-- ESX / QBCore / Qbox (server). Everything framework specific is in this file.
Bridge = {}

local fw = Config.Framework
if fw == 'auto' then
    fw = Started('qbx_core') and 'qbox' or Started('qb-core') and 'qbcore' or Started('es_extended') and 'esx' or 'none'
end
Bridge.Name = fw
if fw == 'none' then
    print('^1[nayzeee-mdt] No framework found. Start es_extended, qb-core or qbx_core before nayzeee-mdt.^7')
end

local isESX, isQBX = fw == 'esx', fw == 'qbox'
local ESX = isESX and exports['es_extended']:getSharedObject() or nil
local QB = (fw == 'qbcore' or (isQBX and Started('qb-core'))) and exports['qb-core']:GetCoreObject() or nil

local function dec(raw)
    if type(raw) == 'table' then return raw end
    if type(raw) ~= 'string' or raw == '' then return {} end
    local ok, v = pcall(json.decode, raw)
    return ok and type(v) == 'table' and v or {}
end

-- text for a LIKE search: % and _ typed by a player are plain characters
local function like(q)
    return '%' .. tostring(q):gsub('([\\%%_])', '\\%1') .. '%'
end
Bridge.Like = like

local function sexLabel(v)
    if v == 'm' or v == 'M' or v == 0 or v == '0' then return 'Male' end
    if v == 'f' or v == 'F' or v == 1 or v == '1' then return 'Female' end
    return v and tostring(v) or nil
end

-- ═══════════════════════════════════════════════════════════
--  ONLINE PLAYERS
-- ═══════════════════════════════════════════════════════════
local function qbPlayer(src)
    if isQBX then return exports.qbx_core:GetPlayer(src) end
    return QB and QB.Functions.GetPlayer(src)
end

-- { src, id, name, job, grade, gradeLabel, boss, duty = true|false|nil (nil = framework has no duty) }
function Bridge.Player(src)
    src = tonumber(src)
    if not src or src <= 0 then return nil end
    if isESX then
        local p = ESX.GetPlayerFromId(src)
        if not p or not p.job then return nil end
        return {
            src = src, id = p.identifier, name = p.getName and p.getName() or p.name or GetPlayerName(src),
            job = p.job.name, grade = tonumber(p.job.grade) or 0,
            gradeLabel = p.job.grade_label or p.job.grade_name or '', boss = p.job.grade_name == 'boss'
        }
    end
    local p = qbPlayer(src)
    local d = p and p.PlayerData
    if not d or not d.job then return nil end
    local c, g = d.charinfo or {}, d.job.grade or {}
    return {
        src = src, id = d.citizenid, name = Trim((c.firstname or '') .. ' ' .. (c.lastname or '')),
        job = d.job.name, grade = tonumber(type(g) == 'table' and g.level or g) or 0,
        gradeLabel = type(g) == 'table' and g.name or '', boss = d.job.isboss == true, duty = d.job.onduty == true
    }
end

function Bridge.SourceOf(id)
    if not id then return nil end
    if isESX then
        local p = ESX.GetPlayerFromIdentifier(id)
        return p and p.source or nil
    end
    local p
    if isQBX then p = exports.qbx_core:GetPlayerByCitizenId(id) elseif QB then p = QB.Functions.GetPlayerByCitizenId(id) end
    return p and p.PlayerData.source or nil
end

-- QBCore and Qbox keep duty themselves; ESX has none, so the MDT keeps its own
function Bridge.SetDuty(src, on)
    if isESX then return end
    if isQBX then
        pcall(function() exports.qbx_core:SetJobDuty(src, on) end)
    else
        local p = qbPlayer(src)
        if p then p.Functions.SetJobDuty(on) end
    end
end

function Bridge.OnLoaded(fn)
    if isESX then
        AddEventHandler('esx:playerLoaded', function(src) fn(tonumber(src)) end)
    else
        AddEventHandler('QBCore:Server:PlayerLoaded', function(p) if p and p.PlayerData then fn(p.PlayerData.source) end end)
    end
end

function Bridge.OnJob(fn)
    if isESX then
        AddEventHandler('esx:setJob', function(src) fn(tonumber(src)) end)
    else
        AddEventHandler('QBCore:Server:OnJobUpdate', function(src) fn(tonumber(src)) end)
        AddEventHandler('QBCore:Server:SetDuty', function(src) fn(tonumber(src)) end)
    end
end

function Bridge.OnUnloaded(fn)
    AddEventHandler('playerDropped', function() fn(source) end)
    if isESX then
        AddEventHandler('esx:playerLogout', function(src) fn(tonumber(src)) end)
    else
        AddEventHandler('QBCore:Server:OnPlayerUnload', function(src) fn(tonumber(src)) end)
    end
end

function Bridge.TakeBank(src, amount, reason)
    if isESX then
        local p = ESX.GetPlayerFromId(src)
        local acc = p and p.getAccount('bank')
        if not acc or acc.money < amount then return false end
        p.removeAccountMoney('bank', amount, reason)
        return true
    end
    local p = qbPlayer(src)
    if not p or (tonumber(p.PlayerData.money.bank) or 0) < amount then return false end
    return p.Functions.RemoveMoney('bank', amount, reason) == true
end

function Bridge.GiveItem(src, item, count)
    if Started('ox_inventory') then
        local ok, done = pcall(function()
            return exports.ox_inventory:CanCarryItem(src, item, count) and exports.ox_inventory:AddItem(src, item, count)
        end)
        return ok and done == true
    end
    if isESX then
        local p = ESX.GetPlayerFromId(src)
        if not p or (p.canCarryItem and not p.canCarryItem(item, count)) then return false end
        local ok = pcall(p.addInventoryItem, item, count)
        return ok
    end
    if Started('qb-inventory') then
        local ok, done = pcall(function() return exports['qb-inventory']:AddItem(src, item, count, false, false, 'nayzeee-mdt') end)
        if ok then return done == true end
    end
    local p = qbPlayer(src)
    return p and p.Functions.AddItem and p.Functions.AddItem(item, count) == true or false
end

-- metadata of an online character, {} on ESX
function Bridge.Metadata(src)
    if isESX then return {} end
    local p = qbPlayer(src)
    return p and p.PlayerData.metadata or {}
end

-- what the framework thinks a player carries
function Bridge.Items(src)
    if isESX then
        local p = ESX.GetPlayerFromId(src)
        return p and p.getInventory and p.getInventory() or {}
    end
    local p = qbPlayer(src)
    return p and p.PlayerData.items or {}
end

-- every item QBCore knows, {} on ESX
function Bridge.ItemList() return QB and QB.Shared and QB.Shared.Items or {} end

function Bridge.UsableItem(name, fn)
    if isESX then ESX.RegisterUsableItem(name, function(src) fn(src) end)
    elseif isQBX then exports.qbx_core:CreateUseableItem(name, function(src) fn(src) end)
    elseif QB then QB.Functions.CreateUseableItem(name, function(src) fn(src) end) end
end

-- ═══════════════════════════════════════════════════════════
--  CITIZENS   { id, name, dob, sex, phone, job, nationality }
-- ═══════════════════════════════════════════════════════════
local function fromUser(u)
    return {
        id = u.identifier, name = Trim((u.firstname or '') .. ' ' .. (u.lastname or '')), dob = u.dateofbirth and tostring(u.dateofbirth) or nil,
        sex = sexLabel(u.sex), phone = u.phone_number and tostring(u.phone_number) or u.phone and tostring(u.phone) or nil,
        jobName = u.job, height = u.height, nationality = u.nationality
    }
end

local function fromQB(r)
    local c, j = dec(r.charinfo), dec(r.job)
    return {
        id = r.citizenid, name = Trim((c.firstname or '') .. ' ' .. (c.lastname or '')), dob = c.birthdate, sex = sexLabel(c.gender),
        phone = c.phone and tostring(c.phone) or nil, jobName = j.label or j.name, nationality = c.nationality
    }
end

-- LOWER(): text taken out of JSON compares case sensitive in MySQL
function Bridge.SearchPeople(q, limit)
    limit = limit or 20
    local out = {}
    if isESX then
        for _, u in ipairs(MySQL.query.await([[SELECT * FROM users WHERE firstname IS NOT NULL AND firstname <> ''
            AND (CONCAT(firstname, ' ', lastname) LIKE ? OR identifier = ?) ORDER BY firstname LIMIT ?]], { like(q), q, limit }) or {}) do
            out[#out + 1] = fromUser(u)
        end
    else
        for _, r in ipairs(MySQL.query.await([[SELECT citizenid, charinfo, job FROM players WHERE citizenid = ?
            OR LOWER(CONCAT(JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.firstname')), ' ', JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.lastname')))) LIKE LOWER(?)
            OR JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.phone')) = ? LIMIT ?]], { q, like(q), q, limit }) or {}) do
            out[#out + 1] = fromQB(r)
        end
    end
    return out
end

function Bridge.Person(id)
    if type(id) ~= 'string' or id == '' then return nil end
    if isESX then
        local u = MySQL.single.await('SELECT * FROM users WHERE identifier = ?', { id })
        return u and fromUser(u) or nil
    end
    local r = MySQL.single.await('SELECT citizenid, charinfo, job FROM players WHERE citizenid = ?', { id })
    return r and fromQB(r) or nil
end

-- ═══════════════════════════════════════════════════════════
--  VEHICLES   { plate, ownerId, ownerName, model (hash or spawn name) }
-- ═══════════════════════════════════════════════════════════
local ESX_VEH = [[SELECT v.plate, v.owner, v.vehicle, u.firstname, u.lastname FROM owned_vehicles v
    LEFT JOIN users u ON u.identifier = v.owner WHERE ]]
local QB_VEH = [[SELECT v.plate, v.citizenid, v.vehicle, p.charinfo FROM player_vehicles v
    LEFT JOIN players p ON p.citizenid = v.citizenid WHERE ]]

local function vehicles(where, params, limit)
    local out = {}
    for _, r in ipairs(MySQL.query.await((isESX and ESX_VEH or QB_VEH) .. where .. ' LIMIT ' .. (limit or 30), params) or {}) do
        local owner, name, model
        if isESX then
            owner, model = r.owner, dec(r.vehicle).model
            name = Trim((r.firstname or '') .. ' ' .. (r.lastname or ''))
        else
            local c = dec(r.charinfo)
            owner, model = r.citizenid, r.vehicle
            name = Trim((c.firstname or '') .. ' ' .. (c.lastname or ''))
        end
        out[#out + 1] = { plate = Trim(r.plate):upper(), ownerId = owner, ownerName = name ~= '' and name or nil, model = model }
    end
    return out
end

function Bridge.SearchVehicles(q, limit)
    if isESX then
        return vehicles("(v.plate LIKE ? OR CONCAT(u.firstname, ' ', u.lastname) LIKE ?)", { like(q), like(q) }, limit)
    end
    return vehicles([[(v.plate LIKE ? OR v.vehicle LIKE ? OR LOWER(CONCAT(JSON_UNQUOTE(JSON_EXTRACT(p.charinfo, '$.firstname')), ' ',
        JSON_UNQUOTE(JSON_EXTRACT(p.charinfo, '$.lastname')))) LIKE LOWER(?))]], { like(q), like(q), like(q) }, limit)
end

function Bridge.VehicleByPlate(plate) return vehicles('TRIM(v.plate) = ?', { Trim(plate) }, 1)[1] end
function Bridge.VehiclesOf(id) return vehicles(isESX and 'v.owner = ?' or 'v.citizenid = ?', { id }, 40) end
function Bridge.VehicleCount()
    return MySQL.scalar.await('SELECT COUNT(*) FROM ' .. (isESX and 'owned_vehicles' or 'player_vehicles')) or 0
end

-- ═══════════════════════════════════════════════════════════
--  LICENCES
-- ═══════════════════════════════════════════════════════════
function Bridge.Licences(id)
    local out = {}
    if isESX then
        local ok, rows = pcall(MySQL.query.await, 'SELECT type FROM user_licenses WHERE owner = ?', { id })
        if not ok then return nil end
        local held = {}
        for _, r in ipairs(rows or {}) do held[r.type] = true end
        for _, l in ipairs(Config.Police.licences) do out[#out + 1] = { id = l.id, label = l.label, held = held[l.esx] == true } end
        return out
    end
    local src = Bridge.SourceOf(id)
    local meta
    if src then meta = qbPlayer(src).PlayerData.metadata
    else meta = dec(MySQL.scalar.await('SELECT metadata FROM players WHERE citizenid = ?', { id })) end
    local held = meta and meta.licences or {}
    for _, l in ipairs(Config.Police.licences) do out[#out + 1] = { id = l.id, label = l.label, held = held[l.qb] == true } end
    return out
end

function Bridge.SetLicence(id, licence, on)
    local def
    for _, l in ipairs(Config.Police.licences) do if l.id == licence then def = l end end
    if not def then return false end
    if isESX then
        MySQL.query.await('DELETE FROM user_licenses WHERE owner = ? AND type = ?', { id, def.esx })
        if on then MySQL.insert.await('INSERT INTO user_licenses (type, owner) VALUES (?, ?)', { def.esx, id }) end
        return true
    end
    local src = Bridge.SourceOf(id)
    if src then
        local p = qbPlayer(src)
        local held = p.PlayerData.metadata.licences or {}
        held[def.qb] = on
        p.Functions.SetMetaData('licences', held)
        return true
    end
    local meta = dec(MySQL.scalar.await('SELECT metadata FROM players WHERE citizenid = ?', { id }))
    meta.licences = meta.licences or {}
    meta.licences[def.qb] = on
    return (MySQL.update.await('UPDATE players SET metadata = ? WHERE citizenid = ?', { json.encode(meta), id }) or 0) > 0
end
