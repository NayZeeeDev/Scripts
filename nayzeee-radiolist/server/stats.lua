--[[
    NAYZEEE RADIO LIST · talk statistics (server, admin monitor)

    Counts talk time and transmissions per player and per channel for this
    server session, from the pma-voice talk events the server already gets.
    Nothing is sent anywhere until an admin opens the monitor.

      RL.Stats() → { players = { { id, name, talk, tx, online } }, channels = { [key] = { talk, tx } } }
]]

if not (Config.Stats and Config.Stats.enabled) then
    function RL.Stats() return nil end
    return
end

local players = {}   -- [identifier] = { name, talk, tx, src }
local channels = {}  -- [key] = { talk, tx }
local open = {}      -- [src] = { t0, key }

local MAX_TX = 120   -- ignore stuck-open mics longer than this

local function close(src)
    local o = open[src]
    if not o then return end
    open[src] = nil
    local secs = math.min(MAX_TX, (GetGameTimer() - o.t0) / 1000)
    if secs < 0.3 then return end
    local id = RL.Ident(src)
    local p = players[id] or { talk = 0, tx = 0 }
    p.name = (RL.Info[src] and RL.Info[src].name) or GetPlayerName(src) or p.name
    p.src = src
    p.talk, p.tx = p.talk + secs, p.tx + 1
    players[id] = p
    local c = channels[o.key] or { talk = 0, tx = 0 }
    c.talk, c.tx = c.talk + secs, c.tx + 1
    channels[o.key] = c
end

RL.On('talk', function(src, key, on)
    if on then
        close(src)
        open[src] = { t0 = GetGameTimer(), key = key }
    else
        close(src)
    end
end)

RL.On('left', function(src) close(src) end)

AddEventHandler('playerDropped', function()
    local src = source
    close(src)
    for _, p in pairs(players) do if p.src == src then p.src = nil end end
end)

function RL.Stats()
    local list = {}
    for _, p in pairs(players) do
        list[#list + 1] = { id = p.src or false, name = p.name or '?', talk = math.floor(p.talk), tx = p.tx, online = p.src ~= nil }
    end
    table.sort(list, function(a, b) return a.talk > b.talk end)
    while #list > 25 do table.remove(list) end
    local chans = {}
    for key, c in pairs(channels) do chans[#chans + 1] = { key = key, label = RL.Meta(key).label, talk = math.floor(c.talk), tx = c.tx } end
    table.sort(chans, function(a, b) return a.talk > b.talk end)
    while #chans > 15 do table.remove(chans) end
    return { players = list, channels = chans }
end
