--[[
    ═══════════════════════════════════════════════════════════════════════════
    NAYZEEE TATTOO - Bridge (server)
    ═══════════════════════════════════════════════════════════════════════════

    OPEN FILE (escrow_ignore). The only place the server talks to a framework,
    society account or inventory. Fix an adapter here if your fork differs.

    FRAMEWORK
      Bridge.GetIdentifier(src)     citizenid (QB/QBX) | identifier (ESX) | license
      Bridge.GetName(src)
      Bridge.GetJob(src)            { name, label, grade, onDuty }
      Bridge.GetGender(src)         'm' | 'f' | nil   (from character data, fallback ped model)
      Bridge.GetMoney(src, account) Bridge.RemoveMoney(src, account, amount, reason) → bool
      Bridge.AddMoney(src, account, amount, reason)
      Bridge.AddSocietyMoney(society, amount) → bool

    INVENTORY (ox_inventory)
      Bridge.Inv.Count(src, item)
      Bridge.Inv.Remove(src, item, count, metadata?, slot?) → bool
      Bridge.Inv.Add(src, item, count, metadata?) → bool
      Bridge.Inv.Slot(src, slot)    → { name, count, metadata, slot } | nil
      Bridge.Inv.Find(src, item)    → array of slots

    STATE BAG
      Player(src).state.nztJob = { name, grade, onDuty } (replicated so the
      client can gate target options; the server always re-checks live data)
    ═══════════════════════════════════════════════════════════════════════════
]]

local FW = Bridge.Framework

-- ═══════════════════════════════════════════════════════════════════════════
-- PLAYER
-- ═══════════════════════════════════════════════════════════════════════════

local function qbPlayer(src)
    if FW == 'qbx' then
        local ok, p = pcall(function() return exports.qbx_core:GetPlayer(src) end)
        if ok and p then return p end
    end
    local core = Bridge.Core()
    return core and core.Functions.GetPlayer(src) or nil
end

local function esxPlayer(src)
    local core = Bridge.Core()
    return core and core.GetPlayerFromId(src) or nil
end

local function license(src)
    for _, id in ipairs(GetPlayerIdentifiers(src)) do
        if id:sub(1, 8) == 'license:' then return id end
    end
    return nil
end

function Bridge.GetIdentifier(src)
    if FW == 'qb' or FW == 'qbx' then
        local p = qbPlayer(src)
        return p and p.PlayerData.citizenid or nil
    elseif FW == 'esx' then
        local x = esxPlayer(src)
        return x and (x.identifier or (x.getIdentifier and x.getIdentifier())) or nil
    end
    return license(src)
end

function Bridge.GetName(src)
    if FW == 'qb' or FW == 'qbx' then
        local p = qbPlayer(src)
        local ci = p and p.PlayerData.charinfo
        if ci then return ('%s %s'):format(ci.firstname or '', ci.lastname or '') end
    elseif FW == 'esx' then
        local x = esxPlayer(src)
        if x and x.getName then return x.getName() end
    end
    return GetPlayerName(src) or ('Player %s'):format(src)
end

function Bridge.GetJob(src)
    if FW == 'qb' or FW == 'qbx' then
        local p = qbPlayer(src)
        local j = p and p.PlayerData.job
        if not j then return nil end
        local grade = type(j.grade) == 'table' and (j.grade.level or j.grade.grade) or j.grade
        return { name = j.name, label = j.label, grade = tonumber(grade) or 0, onDuty = j.onduty ~= false }
    elseif FW == 'esx' then
        local x = esxPlayer(src)
        local j = x and ((x.getJob and x.getJob()) or x.job)
        if not j then return nil end
        return { name = j.name, label = j.label, grade = tonumber(j.grade) or 0, onDuty = j.onDuty ~= false }
    end
    return { name = 'standalone', grade = 99, onDuty = true }
end

function Bridge.GetGender(src)
    if FW == 'qb' or FW == 'qbx' then
        local p = qbPlayer(src)
        local g = p and p.PlayerData.charinfo and p.PlayerData.charinfo.gender
        if g ~= nil then return (g == 1 or g == '1') and 'f' or 'm' end
    elseif FW == 'esx' then
        local x = esxPlayer(src)
        local s = x and x.get and x.get('sex')
        if s then return (s == 'f' or s == 'F' or s == 1) and 'f' or 'm' end
    end
    return nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- MONEY
-- ═══════════════════════════════════════════════════════════════════════════

local ESX_ACCOUNT = { cash = 'money', bank = 'bank' }

function Bridge.GetMoney(src, account)
    if FW == 'qb' or FW == 'qbx' then
        local p = qbPlayer(src)
        return p and (p.PlayerData.money[account] or 0) or 0
    elseif FW == 'esx' then
        local x = esxPlayer(src)
        local acc = x and x.getAccount(ESX_ACCOUNT[account] or account)
        return acc and acc.money or 0
    end
    return math.huge -- standalone: free
end

function Bridge.RemoveMoney(src, account, amount, reason)
    if amount <= 0 then return true end
    if FW == 'qb' or FW == 'qbx' then
        local p = qbPlayer(src)
        return p and p.Functions.RemoveMoney(account, amount, reason) == true or false
    elseif FW == 'esx' then
        local x = esxPlayer(src)
        if not x then return false end
        local acc = ESX_ACCOUNT[account] or account
        local balance = x.getAccount(acc)
        if not balance or (balance.money or 0) < amount then return false end
        x.removeAccountMoney(acc, amount, reason)
        return true
    end
    return true
end

function Bridge.AddMoney(src, account, amount, reason)
    if amount <= 0 then return end
    if FW == 'qb' or FW == 'qbx' then
        local p = qbPlayer(src)
        if p then p.Functions.AddMoney(account, amount, reason) end
    elseif FW == 'esx' then
        local x = esxPlayer(src)
        if x then x.addAccountMoney(ESX_ACCOUNT[account] or account, amount, reason) end
    end
end

-- Society / business account. Tries the common banking resources in order.
function Bridge.AddSocietyMoney(society, amount)
    if amount <= 0 or not society then return true end
    if FW == 'esx' then
        local done = false
        TriggerEvent('esx_addonaccount:getSharedAccount', 'society_' .. society, function(acc)
            if acc then acc.addMoney(amount) done = true end
        end)
        return done
    end
    local tries = {
        { 'Renewed-Banking', function() return exports['Renewed-Banking']:addAccountMoney(society, amount) end },
        { 'qb-banking', function() return exports['qb-banking']:AddMoney(society, amount, 'Tattoo session') end },
        { 'qb-management', function() return exports['qb-management']:AddMoney(society, amount) end },
        { 'okokBanking', function() return exports['okokBanking']:AddMoney(society, amount) end },
    }
    for _, t in ipairs(tries) do
        if Bridge.Started(t[1]) then
            local ok, res = pcall(t[2])
            if ok and res ~= false then return true end
        end
    end
    NZT.Warn(('no banking resource took $%d for society "%s" - edit Bridge.AddSocietyMoney'):format(amount, society))
    return false
end

-- ═══════════════════════════════════════════════════════════════════════════
-- INVENTORY (ox_inventory)
-- ═══════════════════════════════════════════════════════════════════════════

Bridge.Inv = {}
local ox = exports.ox_inventory

function Bridge.Inv.Count(src, item)
    return ox:GetItemCount(src, item) or 0
end

function Bridge.Inv.Remove(src, item, count, metadata, slot)
    return ox:RemoveItem(src, item, count or 1, metadata, slot) == true
end

function Bridge.Inv.Add(src, item, count, metadata)
    if not ox:CanCarryItem(src, item, count or 1, metadata) then return false end
    local ok = ox:AddItem(src, item, count or 1, metadata)
    return ok == true or (type(ok) == 'table')
end

function Bridge.Inv.Slot(src, slot)
    return ox:GetSlot(src, slot)
end

function Bridge.Inv.Find(src, item)
    return ox:Search(src, 'slots', item) or {}
end

-- ═══════════════════════════════════════════════════════════════════════════
-- JOB STATE BAG (client-side gating only)
-- ═══════════════════════════════════════════════════════════════════════════

function Bridge.SyncJob(src)
    local j = Bridge.GetJob(src)
    Player(src).state:set('nztJob', j and { name = j.name, grade = j.grade, onDuty = j.onDuty } or false, true)
end

if FW == 'qb' or FW == 'qbx' then
    AddEventHandler('QBCore:Server:PlayerLoaded', function(p) Bridge.SyncJob(p.PlayerData.source) end)
    AddEventHandler('QBCore:Server:OnJobUpdate', function(src) SetTimeout(0, function() Bridge.SyncJob(src) end) end)
    AddEventHandler('QBCore:Server:SetDuty', function(src) SetTimeout(0, function() Bridge.SyncJob(src) end) end)
elseif FW == 'esx' then
    AddEventHandler('esx:playerLoaded', function(src) Bridge.SyncJob(src) end)
    AddEventHandler('esx:setJob', function(src) SetTimeout(0, function() Bridge.SyncJob(src) end) end)
end

CreateThread(function()
    Wait(1000)
    for _, id in ipairs(GetPlayers()) do Bridge.SyncJob(tonumber(id)) end
end)

-- refresh on request (e.g. after a duty toggle the framework did not announce)
RegisterNetEvent(NZT.Event('bridge:syncJob'), function() Bridge.SyncJob(source) end)
