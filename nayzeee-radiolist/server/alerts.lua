--[[
    NAYZEEE RADIO LIST · ping, panic and member positions (server)

    PING   nzrl:s:ping (x, y, z)   → nzrl:c:ping (key, id, x, y, z) to the channel
           The point must be near the player (no pinging across the map).
    PANIC  nzrl:s:panic (on)       → nzrl:c:panic (id, data | false) to the channel and to
           on-duty Config.Panic.notifyJobs anywhere. The position always comes from
           the server, and is refreshed every 5 s while the panic is up.
    POS    nzrl:s:pos (on)         players who want distances; every Config.Distance.rateMs
           each channel gets its members' rounded positions → nzrl:c:pos (key, { [id] = { x, y } })
]]

local P, K, D = Config.Ping or {}, Config.Panic or {}, Config.Distance or {}
local lastPing, lastPanic = {}, {}
local Panics = {}        -- [src] = { untilT, key, receivers = { [id] = true } }

local function notify(src, msg, kind) TriggerClientEvent('nzrl:c:notify', src, msg, kind or 'inform') end

local function coords(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped)
end

local function relays(key)
    local c = RL.Channels[key]
    if not c then return false end
    local def = NZRL.Def(c.ch)
    return not (def and def.hideRoster)
end

local function toChannel(key, ev, ...)
    local c = RL.Channels[key]
    if not c then return end
    for m in pairs(c.members) do
        if RL.Seeing[m] then TriggerClientEvent(ev, m, key, ...) end
    end
end

-- ── ping ────────────────────────────────────────────────────────────
RegisterNetEvent('nzrl:s:ping', function(x, y, z)
    local src = source
    if not P.enabled then return end
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    local key = RL.PlayerKey[src]
    if not key or not x or not y or not z or not relays(key) then return end
    local now = os.time()
    if (lastPing[src] or 0) > now then return notify(src, L('cooldown', lastPing[src] - now), 'error') end
    local me = coords(src)
    if not me or #(me - vector3(x, y, z)) > (P.range or 600.0) + 60.0 then return end
    lastPing[src] = now + (P.cooldown or 5)
    toChannel(key, 'nzrl:c:ping', src, math.floor(x), math.floor(y), math.floor(z))
end)

-- ── panic ───────────────────────────────────────────────────────────
local function canPanic(src)
    if not K.enabled then return false end
    if not K.jobs then return true end
    local fw = Bridge.Info(src)
    return fw and fw.job and K.jobs[fw.job] and (not K.requireDuty or fw.duty) and true or false
end

local function receivers(src, key)
    local list = {}
    if key and relays(key) then
        for m in pairs(RL.Channels[key].members) do if RL.Seeing[m] then list[m] = true end end
    end
    if K.notifyJobs and next(K.notifyJobs) then
        for _, s in ipairs(GetPlayers()) do
            local id = tonumber(s)
            if not list[id] then
                local fw = Bridge.Info(id)
                if fw and fw.job and K.notifyJobs[fw.job] and fw.duty then list[id] = true end
            end
        end
    end
    return list
end

local function payload(src, key, on)
    if not on then return false end
    local pos = coords(src)
    local m = RL.Info[src]
    return {
        name = (m and m.name) or GetPlayerName(src), cs = m and m.cs or nil, tag = m and m.tag or nil,
        color = m and m.color or nil, key = key or false,
        label = key and RL.Meta(key).label or nil,
        x = pos and math.floor(pos.x) or 0, y = pos and math.floor(pos.y) or 0, z = pos and math.floor(pos.z) or 0,
        ttl = K.seconds or 60,
    }
end

local function stopPanic(src, silent)
    local p = Panics[src]
    if not p then return end
    Panics[src] = nil
    for id in pairs(p.receivers) do TriggerClientEvent('nzrl:c:panic', id, src, false) end
    if not silent then RL.Log('panic', 'Panic cleared', { RL.Who(src) }, 'grey') end
end

local ticking = false
local function tick()
    if ticking then return end
    ticking = true
    CreateThread(function()
        while next(Panics) do
            Wait(5000)
            local now = os.time()
            for src, p in pairs(Panics) do
                if now >= p.untilT or not GetPlayerName(src) then
                    stopPanic(src, true)
                else
                    local data = payload(src, RL.PlayerKey[src], true)
                    data.update = true
                    data.ttl = p.untilT - now
                    for id in pairs(p.receivers) do TriggerClientEvent('nzrl:c:panic', id, src, data) end
                end
            end
        end
        ticking = false
    end)
end

RegisterNetEvent('nzrl:s:panic', function(on)
    local src = source
    if not on then return stopPanic(src) end
    if Panics[src] then return stopPanic(src) end -- second press cancels
    if not canPanic(src) then return notify(src, L('panic_denied'), 'error') end
    local now = os.time()
    if (lastPanic[src] or 0) > now then return notify(src, L('cooldown', lastPanic[src] - now), 'error') end
    lastPanic[src] = now + (K.cooldown or 30)

    local key = RL.PlayerKey[src]
    local list = receivers(src, key)
    list[src] = true
    Panics[src] = { untilT = now + (K.seconds or 60), key = key, receivers = list }
    local data = payload(src, key, true)
    for id in pairs(list) do TriggerClientEvent('nzrl:c:panic', id, src, data) end
    RL.Log('panic', 'PANIC', { RL.Who(src), ('**Position:** %d, %d, %d'):format(data.x, data.y, data.z), key and ('**Channel:** ' .. key) or '' }, 'red')
    tick()
end)

-- ── positions for distance + direction ─────────────────────────────
local want = {}
RegisterNetEvent('nzrl:s:pos', function(on) want[source] = on == true or nil end)

if D.enabled then
    CreateThread(function()
        while true do
            Wait(math.max(1000, tonumber(D.rateMs) or 2500))
            if next(want) then
                for key, c in pairs(RL.Channels) do
                    if c.n >= 2 and relays(key) then
                        local def = NZRL.Def(c.ch)
                        if not (def and def.distance == false) then
                            local listeners, pos = nil, {}
                            for m in pairs(c.members) do
                                if want[m] then listeners = true end
                                local v = coords(m)
                                if v then pos[m] = { math.floor(v.x), math.floor(v.y) } end
                            end
                            if listeners then
                                for m in pairs(c.members) do
                                    if want[m] and RL.Seeing[m] then TriggerClientEvent('nzrl:c:pos', m, key, pos) end
                                end
                            end
                        end
                    end
                end
            end
        end
    end)
end

AddEventHandler('playerDropped', function()
    local src = source
    stopPanic(src, true)
    want[src], lastPing[src], lastPanic[src] = nil, nil, nil
end)
