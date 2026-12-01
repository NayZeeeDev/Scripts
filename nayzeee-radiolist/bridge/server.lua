--[[
    NAYZEEE RADIO LIST · framework bridge (server)

    One small adapter per framework. Nothing else in the resource talks to a
    framework, so if your fork differs, fix it here.

      Bridge.Name                  'qbox' | 'qb' | 'esx' | 'standalone'
      Bridge.Identifier(src)       character id (citizenid / ESX identifier / license), nil before a character loads
      Bridge.Info(src)             { first, last, job, jobLabel, grade, duty, boss, gang, gangGrade, callsign }
      Bridge.IsAdmin(src)
      Bridge.SetCallsignMeta(src, cs)
      Bridge.OnChanged(fn(src))    job / duty / gang / metadata changed
      Bridge.OnUnloaded(fn(src))   character logged out (multicharacter)
]]

Bridge = {}

local changed, unloaded = {}, {}
function Bridge.OnChanged(fn) changed[#changed + 1] = fn end
function Bridge.OnUnloaded(fn) unloaded[#unloaded + 1] = fn end
local function fireChanged(src)
    src = tonumber(src)
    if not src then return end
    for i = 1, #changed do changed[i](src) end
end
local function fireUnloaded(src)
    src = tonumber(src)
    if not src then return end
    for i = 1, #unloaded do unloaded[i](src) end
end

local function started(res)
    local s = GetResourceState(res)
    return s == 'started' or s == 'starting'
end

local function license(src)
    for _, id in ipairs(GetPlayerIdentifiers(src)) do
        if id:sub(1, 8) == 'license:' then return id end
    end
    return 'src:' .. tostring(src)
end

local function splitName(full)
    full = tostring(full or '')
    local first, last = full:match('^(%S+)%s+(.+)$')
    return first or full, last or ''
end

local function aceAdmin(src)
    for _, ace in ipairs(Config.Admin.aces or {}) do
        if IsPlayerAceAllowed(src, ace) then return true end
    end
    return false
end

local function cleanCallsign(cs)
    if type(cs) ~= 'string' or cs == '' or cs:upper() == 'NO CALLSIGN' then return nil end
    return cs
end

-- ════════════════════════════════════════════════════════════════════
local fw = Config.Framework
if fw == 'auto' then
    if started('qbx_core') then fw = 'qbox'
    elseif started('qb-core') then fw = 'qb'
    elseif started('es_extended') then fw = 'esx'
    else fw = 'standalone' end
end
Bridge.Name = fw

-- ── QBCore / Qbox share PlayerData ──────────────────────────────────
if fw == 'qb' or fw == 'qbox' then
    local QB = fw == 'qb' and exports['qb-core']:GetCoreObject() or nil

    local function getPlayer(src)
        if fw == 'qbox' then
            local ok, p = pcall(function() return exports.qbx_core:GetPlayer(src) end)
            return ok and p or nil
        end
        return QB.Functions.GetPlayer(src)
    end

    function Bridge.Identifier(src)
        local p = getPlayer(src)
        return p and p.PlayerData.citizenid or nil
    end

    function Bridge.Info(src)
        local p = getPlayer(src)
        if not p then return nil end
        local pd = p.PlayerData
        local ci, job, gang = pd.charinfo or {}, pd.job or {}, pd.gang or {}
        local grade = job.grade
        local gangGrade = gang.grade
        return {
            first = ci.firstname or '',
            last = ci.lastname or '',
            job = job.name,
            jobLabel = job.label,
            grade = type(grade) == 'table' and tonumber(grade.level) or tonumber(grade) or 0,
            duty = job.onduty == true,
            boss = job.isboss == true or (type(grade) == 'table' and grade.isboss == true),
            gang = gang.name,
            gangGrade = type(gangGrade) == 'table' and tonumber(gangGrade.level) or tonumber(gangGrade) or 0,
            callsign = Config.Callsign.useFrameworkMeta and cleanCallsign(pd.metadata and pd.metadata.callsign) or nil,
        }
    end

    function Bridge.IsAdmin(src)
        if aceAdmin(src) then return true end
        for _, g in ipairs(Config.Admin.groups or {}) do
            if fw == 'qb' then
                if QB.Functions.HasPermission(src, g) then return true end
            elseif IsPlayerAceAllowed(src, 'group.' .. g) then
                return true
            end
        end
        return false
    end

    function Bridge.SetCallsignMeta(src, cs)
        if not Config.Callsign.writeFrameworkMeta then return end
        if fw == 'qbox' then
            if pcall(function() exports.qbx_core:SetMetadata(src, 'callsign', cs or 'NO CALLSIGN') end) then return end
        end
        local p = getPlayer(src)
        if p and p.Functions and p.Functions.SetMetaData then
            p.Functions.SetMetaData('callsign', cs or 'NO CALLSIGN')
        end
    end

    -- qbx_core fires the QBCore compat events too, so one set covers both
    AddEventHandler('QBCore:Server:PlayerLoaded', function(p) fireChanged(p and p.PlayerData and p.PlayerData.source) end)
    AddEventHandler('QBCore:Server:OnJobUpdate', function(src) fireChanged(src) end)
    AddEventHandler('QBCore:Server:OnGangUpdate', function(src) fireChanged(src) end)
    AddEventHandler('QBCore:Server:SetDuty', function(src) fireChanged(src) end)
    AddEventHandler('QBCore:Server:OnPlayerUnload', function(src) fireUnloaded(src) end)
    -- fires on every PlayerData write (hunger ticks too). The core ignores
    -- players who are not on a radio channel and only sends real changes.
    AddEventHandler('QBCore:Player:SetPlayerData', function(pd) fireChanged(pd and pd.source) end)
    AddEventHandler('qbx_core:server:onSetMetaData', function(key, _, _, src)
        if key == 'callsign' then fireChanged(src) end
    end)

-- ── ESX ─────────────────────────────────────────────────────────────
elseif fw == 'esx' then
    local ESX = exports.es_extended:getSharedObject()

    function Bridge.Identifier(src)
        local x = ESX.GetPlayerFromId(src)
        return x and x.identifier or nil
    end

    function Bridge.Info(src)
        local x = ESX.GetPlayerFromId(src)
        if not x then return nil end
        local first, last = x.get and x.get('firstName'), x.get and x.get('lastName')
        if not first or first == '' then first, last = splitName(x.getName and x.getName() or GetPlayerName(src)) end
        local job = (x.getJob and x.getJob()) or x.job or {}
        local duty = true
        if job.onDuty ~= nil then duty = job.onDuty == true end
        if type(job.name) == 'string' and job.name:sub(1, 3) == 'off' then duty = false end -- off<job> duty scripts
        return {
            first = first or '',
            last = last or '',
            job = job.name,
            jobLabel = job.label,
            grade = tonumber(job.grade) or 0,
            duty = duty,
            boss = job.grade_name == 'boss',
            callsign = x.get and cleanCallsign(x.get('callsign')) or nil,
        }
    end

    function Bridge.IsAdmin(src)
        if aceAdmin(src) then return true end
        local x = ESX.GetPlayerFromId(src)
        local group = x and (x.getGroup and x.getGroup() or x.group)
        for _, g in ipairs(Config.Admin.groups or {}) do
            if g == group then return true end
        end
        return false
    end

    function Bridge.SetCallsignMeta(src, cs)
        -- ESX has no standard callsign field: the list keeps its own.
    end

    AddEventHandler('esx:playerLoaded', function(src) fireChanged(src) end)
    AddEventHandler('esx:setJob', function(src) fireChanged(src) end)
    AddEventHandler('esx:playerLogout', function(src) fireUnloaded(src) end)

-- ── Standalone ──────────────────────────────────────────────────────
else
    function Bridge.Identifier(src) return license(src) end

    function Bridge.Info(src)
        local first, last = splitName(GetPlayerName(src))
        return { first = first, last = last, grade = 0, duty = true }
    end

    function Bridge.IsAdmin(src) return aceAdmin(src) end
    function Bridge.SetCallsignMeta() end
end

-- ── inventory: does the player carry one of these items? ───────────
-- ox_inventory, qs-inventory, then the framework's own inventory.
function Bridge.HasItem(src, items)
    if type(items) ~= 'table' or #items == 0 then return true end
    for _, item in ipairs(items) do
        if started('ox_inventory') then
            local ok, n = pcall(function() return exports.ox_inventory:Search(src, 'count', item) end)
            if ok and (tonumber(n) or 0) > 0 then return true end
        elseif started('qs-inventory') then
            local ok, n = pcall(function() return exports['qs-inventory']:GetItemTotalAmount(src, item) end)
            if ok and (tonumber(n) or 0) > 0 then return true end
        elseif fw == 'qb' or fw == 'qbox' then
            local ok, has = pcall(function()
                local p = fw == 'qbox' and exports.qbx_core:GetPlayer(src) or exports['qb-core']:GetCoreObject().Functions.GetPlayer(src)
                return p and p.Functions.GetItemByName(item) ~= nil
            end)
            if ok and has then return true end
        elseif fw == 'esx' then
            local ok, n = pcall(function()
                local x = exports.es_extended:getSharedObject().GetPlayerFromId(src)
                local it = x and x.getInventoryItem(item)
                return it and (it.count or it.amount) or 0
            end)
            if ok and (tonumber(n) or 0) > 0 then return true end
        else
            return true -- standalone: nothing to check
        end
    end
    return false
end

print(('^5[nayzeee-radiolist]^7 framework: ^2%s^7'):format(fw))
