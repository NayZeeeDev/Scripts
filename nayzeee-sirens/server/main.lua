if RES ~= 'nayzeee-sirens' then print('^1[nayzeee-sirens] The folder must be named nayzeee-sirens (it is "' .. RES .. '"). Exports will not work.^7') end
for _, other in ipairs({ 'lvc', 'lux_vehcontrol' }) do
    if GetResourceState(other) == 'started' then print('^3[nayzeee-sirens] ' .. other .. ' is running too. Two siren scripts fight over the same keys and sounds, stop one of them.^7') end
end

-- ═══════════════════════════════════════════════════════════
--  JOBS (optional)
-- ═══════════════════════════════════════════════════════════
local ESX, QB
if GetResourceState('es_extended') == 'started' then ESX = exports['es_extended']:getSharedObject()
elseif GetResourceState('qb-core') == 'started' then QB = exports['qb-core']:GetCoreObject() end

local function jobOf(src)
    if ESX then local p = ESX.GetPlayerFromId(src) return p and p.job and p.job.name end
    if QB then local p = QB.Functions.GetPlayer(src) return p and p.PlayerData.job.name end
end
local function allowed(src) return not Config.Access.jobs or Has(Config.Access.jobs, jobOf(src)) end

-- ═══════════════════════════════════════════════════════════
--  STATE   checked here, then stored on the vehicle. No broadcasts.
-- ═══════════════════════════════════════════════════════════
local holders = {}     -- [entity] = last player who worked this controller
local budget = {}      -- [src] = tokens against event spam

local function spend(src)
    local now = GetGameTimer()
    local b = budget[src]
    if not b then b = { n = 30, at = now } budget[src] = b end
    b.n = math.min(30, b.n + (now - b.at) / 1000 * 15)
    b.at = now
    if b.n < 1 then return false end
    b.n = b.n - 1
    return true
end

local function store(ent, s, by)
    s.by = by
    Entity(ent).state:set('nzs', s, true)
    TriggerEvent('nayzeee-sirens:changed', NetworkGetNetworkIdFromEntity(ent), s, by)
end

RegisterNetEvent('nzs:set', function(net, state)
    local src = source
    if type(net) ~= 'number' or not spend(src) then return end
    local ent = NetworkGetEntityFromNetworkId(net)
    if not ent or ent == 0 or not DoesEntityExist(ent) or GetEntityType(ent) ~= 2 then return end
    local ped = GetPlayerPed(src)
    local seated = GetPedInVehicleSeat(ent, -1) == ped or (Config.Access.passenger and GetPedInVehicleSeat(ent, 0) == ped)
    local s = CleanState(state)
    if not s then return end
    if not seated then
        -- somebody who just got out may still switch things off, nothing else
        if holders[ent] ~= src then return end
        local old = Entity(ent).state.nzs or Blank
        s.l, s.i, s.t, s.p = math.min(s.l, old.l), old.i, old.t, false
        s.d, s.al, s.ar = s.d and old.d, s.al and old.al, s.ar and old.ar
        s.s, s.a, s.h, s.r = false, false, false, false
    elseif not allowed(src) then return TriggerClientEvent('nzs:denied', src, net) end
    holders[ent] = src
    store(ent, s, src)
end)

AddEventHandler('playerDropped', function()
    local src = source
    budget[src] = nil
    for ent, who in pairs(holders) do
        if who == src then
            holders[ent] = nil
            if DoesEntityExist(ent) then
                local s = CleanState(Entity(ent).state.nzs)
                if s then s.s, s.a, s.h, s.r, s.p = false, false, false, false, false store(ent, s, 0) end
            end
        end
    end
end)
AddEventHandler('entityRemoved', function(ent) holders[ent] = nil end)

-- ═══════════════════════════════════════════════════════════
--  VEHICLE SETUPS MADE IN GAME
-- ═══════════════════════════════════════════════════════════
local setups = {}
do
    local ok, raw = pcall(json.decode, LoadResourceFile(RES, 'data/vehicles.json') or '{}')
    for model, v in pairs(ok and type(raw) == 'table' and raw or {}) do setups[tostring(model):lower()] = CleanVehicle(v) end
end

local function isAdmin(src) return src == 0 or IsPlayerAceAllowed(src, Config.Access.admin) end

RegisterNetEvent('nzs:hello', function()
    TriggerClientEvent('nzs:setups', source, setups, isAdmin(source))
end)

RegisterNetEvent('nzs:setup', function(model, v)
    local src = source
    if not isAdmin(src) or not spend(src) then return end
    model = type(model) == 'string' and model:lower() or ''
    if not model:match('^[%w_%-]+$') or #model > 32 then return end
    setups[model] = v and CleanVehicle(v) or nil
    SaveResourceFile(RES, 'data/vehicles.json', json.encode(setups), -1)
    TriggerClientEvent('nzs:setups', -1, setups)
    print(('[nayzeee-sirens] %s %s the setup of %s'):format(GetPlayerName(src), v and 'saved' or 'removed', model))
end)

-- ═══════════════════════════════════════════════════════════
--  EXPORTS
-- ═══════════════════════════════════════════════════════════
-- GetState(netId) -> table | nil      SetState(netId, { l = 3, s = 'wail' }) -> bool, only the given fields change
exports('GetState', function(net)
    local ent = NetworkGetEntityFromNetworkId(tonumber(net) or 0)
    return ent ~= 0 and DoesEntityExist(ent) and Entity(ent).state.nzs or nil
end)
exports('SetState', function(net, patch)
    local ent = NetworkGetEntityFromNetworkId(tonumber(net) or 0)
    if ent == 0 or not DoesEntityExist(ent) or type(patch) ~= 'table' then return false end
    local s = {}
    for k, v in pairs(Entity(ent).state.nzs or Blank) do s[k] = v end
    for k, v in pairs(patch) do s[k] = v end
    store(ent, CleanState(s), 0)
    return true
end)
