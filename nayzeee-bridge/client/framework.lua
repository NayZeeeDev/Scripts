-- ESX, QBCore and Qbox: the player's own character (client)
local ESX, QBX, core
local data, loaded, lastJob, who = {}, false, nil, nil      -- who = the identifier that was reported as loaded
Core.OnFramework(function() ESX, QBX, core = Core.ESX, Core.QBX, nil end)

local function framework()
    if core or QBX or Core.Framework == 'none' or Core.Alone then return core end
    local ok, obj = Core.Try('framework object', function()
        if ESX then return exports.es_extended:getSharedObject() end
        return exports['qb-core']:GetCoreObject()
    end)
    core = ok and obj or nil
    return core
end

local function fetch()
    if Core.Framework == 'none' or Core.Alone then return {} end
    local ok, d = Core.Try('player data', function()
        if ESX then return framework().GetPlayerData() end
        if QBX then return exports.qbx_core:GetPlayerData() end
        return framework().Functions.GetPlayerData()
    end)
    return ok and d or {}
end

local function shape()
    if not loaded then return nil end
    if Core.Alone then return { source = GetPlayerServerId(PlayerId()), name = GetPlayerName(PlayerId()) } end
    local c = data.charinfo or {}
    if ESX then c = { firstname = data.firstName, lastname = data.lastName } end
    return {
        source = GetPlayerServerId(PlayerId()), identifier = data.citizenid or data.identifier,
        name = Core.Trim((c.firstname or '') .. ' ' .. (c.lastname or '')), firstname = c.firstname, lastname = c.lastname,
        job = Core.Job(data.job), gang = Core.Job(data.gang)
    }
end

Core.Expose('IsLoaded', function() return loaded end)
Core.Expose('GetPlayer', shape)
Core.Expose('GetIdentifier', function() return loaded and (data.citizenid or data.identifier) or nil end)
Core.Expose('GetJob', function() return loaded and Core.Job(data.job) or nil end)
Core.Expose('GetGang', function() return loaded and Core.Job(data.gang) or nil end)
Core.Expose('HasJob', function(jobs, onDuty)
    local job = loaded and Core.Job(data.job)
    return job and Core.JobMatches(job, jobs) and (not onDuty or job.onDuty) or false
end)

-- QBCore and Qbox: hunger, isdead, ishandcuffed and so on. nil on ESX, where the server has it.
Core.Expose('GetMetadata', function(key)
    if not loaded or ESX then return nil end
    return (fetch().metadata or {})[key]
end)

-- For showing or hiding things only. The server has to check again before it takes an item.
Core.Expose('GetItemCount', function(item)
    local name = Core.Pick('inventory')
    if Core.Alone and name == 'framework' then return 0 end
    local ok, n = Core.Try((name or 'framework') .. ' item count', function()
        if name == 'ox_inventory' then return exports.ox_inventory:Search('count', item) end
        if name == 'tgiann-inventory' then return exports['tgiann-inventory']:GetItemCount(item) end
        if name == 'origen_inventory' then return exports.origen_inventory:Search('count', item) end
        if name == 'core_inventory' then return exports.core_inventory:getItemCount(item) end
        local list
        if name == 'qs-inventory' or name == 'qs-inventory-pro' then list = exports[name]:getUserInventory()
        elseif name == 'codem-inventory' then list = exports['codem-inventory']:GetClientPlayerInventory()
        elseif ESX then list = fetch().inventory
        else list = fetch().items end
        local total = 0
        for _, i in ipairs(Core.Items(list)) do if i.name == item then total = total + i.count end end
        return total
    end)
    return ok and math.floor(tonumber(n) or 0) or 0
end)
Core.Expose('HasItem', function(item, n) return API.GetItemCount(item) >= (tonumber(n) or 1) end)

-- on the client only the names matter
for _, name in ipairs({ 'ox_inventory', 'jaksam_inventory', 'qs-inventory-pro', 'qs-inventory', 'codem-inventory', 'tgiann-inventory', 'origen_inventory', 'core_inventory',
    'ps-inventory', 'lj-inventory', 'qb-inventory' }) do Adapters.inventory[name] = {} end

-- ═══════════════════════════════════════════════════════════
--  EVENTS   nayzeee-bridge:playerLoaded / playerUnloaded / jobChanged
-- ═══════════════════════════════════════════════════════════
local function jobKey()
    local j = Core.Job(data.job)
    return j and ('%s:%d:%s'):format(j.name, j.grade, tostring(j.onDuty)) or nil
end

local function jobChanged()
    local key = jobKey()
    if not loaded or not key or key == lastJob then return end
    lastJob = key
    TriggerEvent('nayzeee-bridge:jobChanged', Core.Job(data.job))
end

local function onLoaded(d)
    data = type(d) == 'table' and d.identifier and d or fetch()
    local id = data.citizenid or data.identifier
    if loaded and (id == nil or id == who) then return end
    if loaded then TriggerEvent('nayzeee-bridge:playerUnloaded') end      -- another character without a logout in between
    loaded, who, lastJob = true, id, jobKey()
    TriggerEvent('nayzeee-bridge:playerLoaded')
end
local function onUnloaded()
    if not loaded then return end
    loaded, data, lastJob = false, {}, nil
    TriggerEvent('nayzeee-bridge:playerUnloaded')
end

RegisterNetEvent('esx:playerLoaded', onLoaded)
RegisterNetEvent('esx:onPlayerLogout', onUnloaded)
RegisterNetEvent('esx:setJob', function(job) data.job = job jobChanged() end)
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    for _ = 1, 50 do      -- the player data can arrive a moment later
        if fetch().citizenid then break end
        Wait(100)
    end
    onLoaded()
end)
RegisterNetEvent('QBCore:Client:OnPlayerUnload', onUnloaded)
RegisterNetEvent('QBCore:Client:OnJobUpdate', function(job) data.job = job jobChanged() end)
RegisterNetEvent('QBCore:Client:OnGangUpdate', function(gang) data.gang = gang end)
RegisterNetEvent('QBCore:Client:SetDuty', function(on) if data.job then data.job.onduty = on == true jobChanged() end end)
RegisterNetEvent('QBCore:Player:SetPlayerData', function(d) if loaded and type(d) == 'table' then data = d jobChanged() end end)

-- The bridge was restarted while playing, so no event comes. Asks until somebody is there: not every
-- character selection sets the login flag. During character selection the events above end this.
CreateThread(function()
    while not loaded do
        local ok, on = pcall(function()
            if Core.Framework == 'none' then return false end
            if Core.Alone then return NetworkIsSessionStarted() end
            if ESX then return framework().IsPlayerLoaded() end
            return LocalPlayer.state.isLoggedIn or (QBX and exports.qbx_core:GetPlayerData() or framework().Functions.GetPlayerData()).citizenid ~= nil
        end)
        if ok and on and not loaded then
            if Core.Alone then TriggerServerEvent('nayzeee-bridge:ready') end
            onLoaded()
            return
        end
        Wait(1500)
    end
end)
