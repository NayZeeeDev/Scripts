-- Opening and closing, walk-in clients, patience and moods.

local busy = { chairs = {}, basins = {}, desks = {}, beds = {} }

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

local function rollItem(kind)
    local req
    if kind == 'cut' then req = { cut = pick(Config.Cuts).id }
    elseif kind == 'dye' then req = { shade = pick(Config.Shades).id }
    elseif kind == 'lash' then req = { brow = pick(Config.Brows).id }
    elseif kind == 'facial' then req = { facial = pick(Config.Facials).id }
    else req = { shape = pick(Config.Shapes).id, polish = pick(Config.Polishes).id, length = math.random(Config.Nails.length[1], Config.Nails.length[2]) } end
    req.addons = {}
    for _, a in ipairs(Config.Addons) do
        if a.kind == kind and math.random() < Config.Shift.addonChance then req.addons[#req.addons + 1] = a.id end
    end
    return { kind = kind, req = req, price = Logic.price(kind, req) }
end

--- One service, or now and then a bundle.
local function rollItems()
    if math.random() < Config.Shift.bundleChance then
        local b, items = pick(Config.Bundles), {}
        for i, kind in ipairs(b.kinds) do items[i] = rollItem(kind); items[i].price = Logic.round(items[i].price * (1 - b.off)) end
        return items
    end
    local total = 0
    for _, w in pairs(Config.Shift.weights) do total = total + w end
    local n = math.random() * total
    for kind, w in pairs(Config.Shift.weights) do n = n - w; if n <= 0 then return { rollItem(kind) } end end
    return { rollItem('cut') }
end

function S.itemsPrice(items) local t = 0; for _, i in ipairs(items) do t = t + i.price end; return t end

function S.spawnClient()
    local seats, taken, free, count = S.layout.waiting, {}, {}, 0
    for _, c in pairs(S.clients) do if c.seat then taken[c.seat] = true; count = count + 1 end end
    for i in ipairs(seats) do if not taken[i] then free[#free + 1] = i end end
    if #free == 0 or count >= Config.Shift.maxClients then return end
    local h = host()
    if not h then return end
    local g = math.random() < Config.Shift.femaleChance and 'f' or 'm'
    local start = math.random(Config.Hair.startLength[1], Config.Hair.startLength[2])
    local c = {
        id = S.nextId(), seat = pick(free), items = rollItems(), patience = 100, status = 'arriving', host = h, at = GetGameTimer(),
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
        elseif c.status == 'service' or c.status == 'between' then
            c.patience = math.max(0, c.patience - cfg.patienceService)
        end
        -- Between two services of a bundle they will not sit there for ever.
        if c.status == 'between' and GetGameTimer() - c.since > 120000 then
            S.sendAway(c)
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
    for _, c in pairs(S.clients) do if c.status ~= 'service' and c.status ~= 'between' then leaving[#leaving + 1] = c end end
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
    return { id = c.id, name = c.name, quote = c.quote, items = c.items, patience = c.patience,
        price = S.itemsPrice(c.items), rate = Config.Shift.patienceWaiting }
end)

--- A polite no at the consultation. They leave without marking the salon down.
RPC.on('client:decline', { staff = true }, function(_, d)
    local c = S.clients[d.id]
    if not c or c.status ~= 'waiting' then return nil, 'They have already left.' end
    S.sendAway(c)
    return true
end)

function S.rehost(gone)
    local lost = {}
    for _, c in pairs(S.clients) do
        if c.host == gone then
            c.host = host() or c.host
            if c.status == 'arriving' or not entityOf(c.net) then lost[#lost + 1] = c end
        end
    end
    for _, c in ipairs(lost) do if c.status ~= 'service' and c.status ~= 'between' then S.sendAway(c) end end
end
