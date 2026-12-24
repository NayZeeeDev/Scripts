-- Framework + inventory bridge. Everything that touches money, items or jobs goes through here.
Bridge = {}

local ox = exports.ox_inventory
local ESX, QBCore

if Config.Framework == 'esx' then
    ESX = exports['es_extended']:getSharedObject()
elseif Config.Framework == 'qb' then
    QBCore = exports['qb-core']:GetCoreObject()
end

local qbAccount = { money = 'cash', bank = 'bank', black_money = 'black_money' }

function Bridge.GetPlayer(src)
    if ESX then return ESX.GetPlayerFromId(src) end
    return QBCore.Functions.GetPlayer(src)
end

function Bridge.Identifier(src)
    local p = Bridge.GetPlayer(src)
    if not p then return nil end
    if ESX then return p.identifier end
    return p.PlayerData.citizenid
end

function Bridge.Name(src)
    local p = Bridge.GetPlayer(src)
    if not p then return GetPlayerName(src) or 'Unknown' end
    if ESX then
        local f, l = p.get('firstName'), p.get('lastName')
        if f and l then return f .. ' ' .. l end
        return p.getName and p.getName() or GetPlayerName(src)
    end
    local c = p.PlayerData.charinfo
    return (c and (c.firstname .. ' ' .. c.lastname)) or GetPlayerName(src)
end

function Bridge.Job(src)
    local p = Bridge.GetPlayer(src)
    if not p then return nil end
    if ESX then return p.job and p.job.name end
    return p.PlayerData.job and p.PlayerData.job.name
end

-- on duty? (ESX 1.12.4+ has job.onDuty, QB has job.onduty; missing means on duty)
function Bridge.OnDuty(src)
    local p = Bridge.GetPlayer(src)
    if not p then return false end
    local job = ESX and p.job or (p.PlayerData and p.PlayerData.job)
    if not job then return false end
    if job.onDuty == false or job.onduty == false then return false end
    return true
end

-- QB has no dirty money account: it is the ox_inventory item 'black_money' there
local function qbItemMoney(account) return QBCore and account == 'black_money' end

function Bridge.AddMoney(src, account, amount, reason)
    amount = math.floor(amount)
    if amount <= 0 then return true end
    local p = Bridge.GetPlayer(src)
    if not p then return false end
    if ESX then
        p.addAccountMoney(account, amount, reason)
    elseif qbItemMoney(account) then
        return ox:AddItem(src, 'black_money', amount) and true or false
    else
        p.Functions.AddMoney(qbAccount[account] or account, amount, reason)
    end
    return true
end

function Bridge.GetMoney(src, account)
    local p = Bridge.GetPlayer(src)
    if not p then return 0 end
    if ESX then
        local a = p.getAccount(account)
        return a and math.floor(a.money or 0) or 0
    elseif qbItemMoney(account) then
        return ox:Search(src, 'count', 'black_money') or 0
    end
    return math.floor(p.PlayerData.money[qbAccount[account] or account] or 0)
end

function Bridge.RemoveMoney(src, account, amount, reason)
    amount = math.floor(amount)
    if amount <= 0 then return true end
    if Bridge.GetMoney(src, account) < amount then return false end
    local p = Bridge.GetPlayer(src)
    if ESX then
        p.removeAccountMoney(account, amount, reason)
        return true
    elseif qbItemMoney(account) then
        return ox:RemoveItem(src, 'black_money', amount) and true or false
    end
    return p.Functions.RemoveMoney(qbAccount[account] or account, amount, reason) and true or false
end

-- the crew a player belongs to for turf: name + grade (Config.Territory.group)
function Bridge.Group(src)
    local g = Config.Territory and Config.Territory.group or 'job'
    if type(g) == 'function' then
        local ok, name, grade = pcall(g, src)
        return ok and name or nil, ok and tonumber(grade) or 0
    end
    if g == 'op-crime' then
        local org = Bridge.OpOrg(src)
        return org and tostring(org.id) or nil, 0
    end
    local p = Bridge.GetPlayer(src)
    if not p then return nil, 0 end
    if ESX then
        local j = g == 'job2' and p.job2 or p.job
        return j and j.name, j and tonumber(j.grade) or 0
    end
    local j = g == 'gang' and p.PlayerData.gang or p.PlayerData.job
    if not j or j.name == 'none' then return nil, 0 end
    return j.name, j.grade and tonumber(j.grade.level) or 0
end

-- every job / gang name the framework knows (Boss Panel owner list)
---------------------------------------------------------------------------
-- OP Gangs (op-crime) - documented exports only (docs.otherplanet.dev/scripts/op-gangs/exports/server-side)
---------------------------------------------------------------------------
local function opRes() return Config.Territory and Config.Territory.opCrime and Config.Territory.opCrime.resource or 'op-crime' end
function Bridge.OpRunning() return GetResourceState(opRes()) == 'started' end
local function op(name, ...)
    if not Bridge.OpRunning() then return nil end
    local ok, a = pcall(function(...) return exports[opRes()][name](exports[opRes()], ...) end, ...)
    if ok then return a end
    if Config.Debug then print(('[nayzeee-drugselling] op-crime %s failed: %s'):format(name, tostring(a))) end
end
Bridge.Op = op

-- the player's OP organisation: { id = orgIndex, rank = name } or nil
function Bridge.OpOrg(src)
    local identifier = Bridge.Identifier(src)
    if not identifier then return nil end
    local r = op('getPlayerOrganisation', identifier)
    if type(r) ~= 'table' or not r.orgIndex then return nil end
    return { id = r.orgIndex, rank = r.player and r.player.rank or nil }
end

local opLabels, opAt = {}, 0
function Bridge.OpOrgLabel(id)
    if os.time() - opAt > 60 then
        opLabels, opAt = {}, os.time()
        for _, o in ipairs(op('getOrganisationsList') or {}) do opLabels[tostring(o.identifier)] = o.label end
    end
    return opLabels[tostring(id)] or ('Gang ' .. tostring(id))
end

local groupCache, groupAt = nil, 0
function Bridge.GroupList()
    if groupCache and os.time() - groupAt < 60 then return groupCache end
    local out = {}
    local g = Config.Territory and Config.Territory.group or 'job'
    if g == 'op-crime' then
        for _, o in ipairs(op('getOrganisationsList') or {}) do out[#out + 1] = { name = tostring(o.identifier), label = o.label } end
    elseif ESX and ESX.GetJobs then
        for name, j in pairs(ESX.GetJobs() or {}) do out[#out + 1] = { name = name, label = j.label or name } end
    elseif QBCore then
        local list = g == 'gang' and QBCore.Shared.Gangs or QBCore.Shared.Jobs
        for name, j in pairs(list or {}) do if name ~= 'none' and name ~= 'unemployed' then out[#out + 1] = { name = name, label = j.label or name } end end
    end
    table.sort(out, function(a, b) return a.label < b.label end)
    groupCache, groupAt = out, os.time()
    return out
end

-- every item ox_inventory knows (Boss Panel item picker)
function Bridge.AllItems()
    local out = {}
    for name, it in pairs(ox:Items() or {}) do
        local img = it.client and it.client.image
        out[#out + 1] = { name = name, label = it.label or name, image = img }
    end
    table.sort(out, function(a, b) return a.label < b.label end)
    return out
end

-- items (ox_inventory)
function Bridge.Count(src, item)
    return ox:Search(src, 'count', item) or 0
end

function Bridge.CanCarry(src, item, amount, metadata)
    return ox:CanCarryItem(src, item, amount, metadata)
end

function Bridge.AddItem(src, item, amount, metadata)
    local ok = ox:AddItem(src, item, amount, metadata)
    return ok and true or false
end

function Bridge.RemoveItem(src, item, amount, metadata, slot)
    return ox:RemoveItem(src, item, amount, metadata, slot) and true or false
end

-- every stash bag slot the player holds: { {slot=, bagId=}, ... }
function Bridge.BagSlots(src)
    local out = {}
    local slots = ox:Search(src, 'slots', Config.Bags.item)
    if slots then
        for _, s in pairs(slots) do
            for _ = 1, (s.count or 1) do
                out[#out + 1] = { slot = s.slot, bagId = s.metadata and s.metadata.bagId }
            end
        end
    end
    return out
end

-- every slot of an item: { {slot, count, metadata}, ... }
function Bridge.Slots(src, item)
    local out = {}
    for _, s in pairs(ox:Search(src, 'slots', item) or {}) do out[#out + 1] = s end
    return out
end

-- average quality of an item in a player's pockets (robbery scripts may set metadata.quality)
function Bridge.ItemQuality(src, item)
    local total, n = 0, 0
    for _, s in ipairs(Bridge.Slots(src, item)) do
        local q = s.metadata and tonumber(s.metadata.quality) or Config.Quality.default
        total, n = total + q * (s.count or 1), n + (s.count or 1)
    end
    return n > 0 and total / n or Config.Quality.default
end

-- Boss Panel access: ACE permission or a staff group
function Bridge.IsAdmin(src)
    if IsPlayerAceAllowed(src, Config.Admin.ace) then return true end
    local p = Bridge.GetPlayer(src)
    if not p then return false end
    if ESX then return Config.Admin.groups[p.getGroup and p.getGroup() or ''] == true end
    for group in pairs(Config.Admin.groups) do
        if QBCore.Functions.HasPermission(src, group) then return true end
    end
    return false
end
