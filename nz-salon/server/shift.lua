-- Opening and closing, walk-in clients, patience and moods.

local busy = { chairs = {}, basins = {}, desks = {} }

function S.takeStation(kind)
    for i in ipairs(S.layout[kind]) do
        if not busy[kind][i] then busy[kind][i] = true; return i end
    end
end
function S.freeStation(kind, i) if i then busy[kind][i] = nil end end

local function host()
    for src in pairs(S.duty) do if S.near(src, 'door', 80.0) then return src end end
end

local function entityOf(net)
    if not net then return end
    local e = NetworkGetEntityFromNetworkId(net)
    if e and e ~= 0 and DoesEntityExist(e) then return e end
end

--- Look and hair length live in state bags on the ped, so every nearby player
--- draws the same thing.
function S.setPedState(net, key, value)
    local e = entityOf(net)
    if e then Entity(e).state:set(key, value, true) end
end

local function pick(list) return list[math.random(#list)] end

local function rollRequest()
    local W = Config.Shift.weights
    local n = math.random(W.cut + W.dye + W.nails)
    if n <= W.cut then return 'cut', { cut = pick(Config.Cuts).id } end
    if n <= W.cut + W.dye then return 'dye', { shade = pick(Config.Shades).id } end
    return 'nails', { shape = pick(Config.Shapes).id, polish = pick(Config.Polishes).id,
        length = math.random(Config.Nails.length[1], Config.Nails.length[2]) }
end

function S.spawnClient()
    local seats, taken, free, count = S.layout.waiting, {}, {}, 0
    for _, c in pairs(S.clients) do if c.seat then taken[c.seat] = true; count = count + 1 end end
    for i in ipairs(seats) do if not taken[i] then free[#free + 1] = i end end
    if #free == 0 or count >= Config.Shift.maxClients then return end
    local h = host()
    if not h then return end
    local kind, req = rollRequest()
    local g = math.random() < Config.Shift.femaleChance and 'f' or 'm'
    local start = math.random(Config.Hair.startLength[1], Config.Hair.startLength[2])
    local c = {
        id = S.nextId(), seat = pick(free), kind = kind, req = req, patience = 100, status = 'arriving', host = h, at = GetGameTimer(),
        name = pick(Config.Names[g]), quote = pick(Config.Quotes), hair = { start, start, start },
        look = { g = g, face = math.random(0, 20), skin = math.random(0, 20), outfit = math.random(#Config.Outfits[g]), rgb = pick(Config.Hair.natural) },
    }
    S.clients[c.id] = c
    TriggerClientEvent('nz_salon:npc:spawn', h, { id = c.id, seat = c.seat, look = c.look })
    S.pushClients()
    return c
end

--- Walk a client out. Whoever is hosting handles the walking; the entity is
--- deleted here if that never finishes.
function S.sendAway(c)
    S.clients[c.id] = nil
    S.pushClients()
    if not c.net then return end
    local h = GetPlayerPed(c.host) ~= 0 and c.host or host()
    if h then TriggerClientEvent('nz_salon:npc:leave', h, c.net) end
    SetTimeout(h and 45000 or 0, function()
        local e = entityOf(c.net)
        if e then DeleteEntity(e) end
    end)
end

local function tick()
    local cfg, changed = Config.Shift, false
    for _, c in pairs(S.clients) do
        local before = Logic.mood(c.patience)
        if c.status == 'waiting' then
            c.patience = math.max(0, c.patience - cfg.patienceWaiting)
            if c.patience == 0 then
                S.rate(cfg.walkOutRating); S.pushShift()
                S.sendAway(c)
            end
        elseif c.status == 'service' then
            c.patience = math.max(0, c.patience - cfg.patienceService)
        elseif c.status == 'arriving' and GetGameTimer() - c.at > 90000 then
            S.sendAway(c)
        end
        if Logic.mood(c.patience) ~= before then changed = true end
    end
    if changed then S.pushClients() end
    if S.shift and GetGameTimer() >= S.shift.nextAt then
        S.spawnClient()
        -- A clean, well-rated salon fills faster: x0.75 at best, x1.5 at worst.
        local quality = (S.rating() / 5 + S.cleanliness() / 100) / 2
        S.shift.nextAt = GetGameTimer() + math.random(cfg.spawnEvery[1], cfg.spawnEvery[2]) * 1000 * (1.5 - 0.75 * quality)
    end
end
S.tick = tick

-- Runs only while the salon is open or someone is still inside it.
local looping = false
local function loop()
    if looping then return end
    looping = true
    CreateThread(function()
        while S.shift or next(S.clients) do Wait(1000); tick() end
        looping = false
    end)
end

function S.openShift()
    S.shift = { started = os.time(), revenue = 0, served = 0, nextAt = GetGameTimer() + 10000 }
    S.pushShift()
    loop()
end

function S.closeShift()
    if not S.shift then return end
    local s = S.shift
    S.shift = nil
    S.pushShift()
    local leaving = {}
    for _, c in pairs(S.clients) do if c.status ~= 'service' then leaving[#leaving + 1] = c end end
    for _, c in ipairs(leaving) do S.sendAway(c) end
    S.refundWaitingBookings('The salon has closed. Your booking was refunded.')
    for src in pairs(S.duty) do
        S.toast(src, ('Shift over. %d served, $%d taken.'):format(s.served, s.revenue), 'good')
    end
end

RPC.on('shift:toggle', { staff = true, near = 'door' }, function()
    if S.shift then S.closeShift() else S.openShift() end
    return { open = S.shift ~= nil }
end)

-- Host callbacks -------------------------------------------------------------
RPC.on('npc:spawned', {}, function(src, d)
    local c = S.clients[d.id]
    if not c or c.host ~= src or c.net or not Logic.int(d.net, 1, 65535) then return nil end
    local e = entityOf(d.net)
    if not e or GetEntityType(e) ~= 1 or IsPedAPlayer(e) then return nil end
    c.net = d.net
    S.setPedState(c.net, 'nzLook', c.look)
    S.pushClients()
    return true
end)

RPC.on('npc:seated', {}, function(src, d)
    local c = S.clients[d.id]
    if not c or c.host ~= src or c.status ~= 'arriving' or not c.net then return nil end
    c.status = 'waiting'
    S.pushClients()
    return true
end)

RPC.on('client:view', { staff = true }, function(_, d)
    local c = S.clients[d.id]
    if not c or c.status ~= 'waiting' then return nil, 'They have already left.' end
    return { id = c.id, name = c.name, quote = c.quote, kind = c.kind, req = c.req, patience = c.patience,
        price = Logic.price(c.kind, c.req), rate = Config.Shift.patienceWaiting }
end)

function S.rehost(gone)
    local lost = {}
    for _, c in pairs(S.clients) do
        if c.host == gone then
            c.host = host() or c.host
            if c.status == 'arriving' or not entityOf(c.net) then lost[#lost + 1] = c end
        end
    end
    for _, c in ipairs(lost) do if c.status ~= 'service' then S.sendAway(c) end end
end
