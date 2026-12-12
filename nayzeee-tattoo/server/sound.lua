--[[
    NAYZEEE TATTOO - Server: 3D sound relay (NZT.Sound)

    The server decides who hears what. A sound is announced only to players
    within range of where it starts; every client then positions it itself
    (client/audio.lua) so it follows the entity it is attached to.

      NZT.Sound.Play(src, name, { netId?, coords?, id? }) → id
          name = a Config.Audio.sounds key, or 'machine' (idle + skin layers)
      NZT.Sound.Layer(id, layer)    machine: 'idle' | 'skin' (crossfade)
      NZT.Sound.Stop(id)
      NZT.Sound.StopAll(src)        every sound a player started

    Client requests ('sound:request' / 'sound:layer' / 'sound:stop') are only
    honoured from a player with an active tattoo session or printer job, for
    whitelisted names, and rate limited.
]]

NZT.Sound = {}
local Sound = NZT.Sound

local active = {}        -- id → { src, recipients = { [player] = true } }
local seq = 0
local lastRequest = {}   -- src → ms
local HEAR_PAD = 15.0    -- extra metres so people walking in still get it

local function origin(src, opts)
    if opts.coords then return NZT.Vec(opts.coords) end
    if opts.netId then
        local ent = NetworkGetEntityFromNetworkId(opts.netId)
        if ent and ent ~= 0 and DoesEntityExist(ent) then return GetEntityCoords(ent) end
    end
    return GetEntityCoords(GetPlayerPed(src))
end

local function listeners(pos)
    local out, range = {}, Config.Audio.range + HEAR_PAD
    for _, id in ipairs(GetPlayers()) do
        local p = tonumber(id)
        local ped = GetPlayerPed(p)
        if ped ~= 0 and #(GetEntityCoords(ped) - pos) <= range then out[p] = true end
    end
    return out
end

function Sound.Play(src, name, opts)
    opts = opts or {}
    seq = seq + 1
    local id = opts.id or ('%d:%s:%d'):format(src, name, seq)
    if active[id] then Sound.Stop(id) end
    local pos = origin(src, opts)
    local rec = listeners(pos)
    active[id] = { src = src, name = name, recipients = rec, layer = opts.layer }
    local payload = { id = id, name = name, netId = opts.netId, coords = opts.coords or (not opts.netId and pos) or nil, layer = opts.layer }
    for p in pairs(rec) do TriggerClientEvent(NZT.Event('sound:play'), p, payload) end
    -- one-shots tidy themselves up on the client; forget them here after a while
    local def = Config.Audio.sounds[name]
    if def and not def.loop then SetTimeout(15000, function() if active[id] and active[id].name == name then active[id] = nil end end) end
    return id
end

function Sound.Layer(id, layer)
    local a = active[id]
    if not a then return end
    for p in pairs(a.recipients) do TriggerClientEvent(NZT.Event('sound:layer'), p, id, layer) end
end

function Sound.Stop(id)
    local a = active[id]
    if not a then return end
    active[id] = nil
    for p in pairs(a.recipients) do TriggerClientEvent(NZT.Event('sound:stop'), p, id) end
end

function Sound.StopAll(src)
    for id, a in pairs(active) do
        if a.src == src then Sound.Stop(id) end
    end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- CLIENT REQUESTS
-- ═══════════════════════════════════════════════════════════════════════════

local ALLOWED = { machine = true }
for k in pairs(Config.Audio.sounds) do ALLOWED[k] = true end

-- server/main.lua and server/items.lua register who may emit
Sound.CanEmit = function() return false end

local function allowed(src, name)
    if name and not ALLOWED[name] then return false end
    if not Sound.CanEmit(src) then return false end
    local now = GetGameTimer()
    if lastRequest[src] and now - lastRequest[src] < 120 then return false end
    lastRequest[src] = now
    return true
end

-- the id is derived from the player + name so a client can only ever touch its own sounds
local function ownId(src, name) return ('%d:%s'):format(src, name) end

RegisterNetEvent(NZT.Event('sound:request'), function(name, layer)
    local src = source
    if type(name) ~= 'string' or not allowed(src, name) then return end
    Sound.Play(src, name, { id = ownId(src, name), netId = NetworkGetNetworkIdFromEntity(GetPlayerPed(src)), layer = layer })
end)

RegisterNetEvent(NZT.Event('sound:layer'), function(name, layer)
    local src = source
    if type(name) ~= 'string' or (layer ~= 'idle' and layer ~= 'skin') then return end
    if not Sound.CanEmit(src) then return end
    local a = active[ownId(src, name)]
    if not a or a.layer == layer then return end
    a.layer = layer
    Sound.Layer(ownId(src, name), layer)
end)

RegisterNetEvent(NZT.Event('sound:stop'), function(name)
    local src = source
    if type(name) ~= 'string' then return end
    Sound.Stop(ownId(src, name))
end)

AddEventHandler('playerDropped', function()
    local src = source
    Sound.StopAll(src)
    lastRequest[src] = nil
end)
