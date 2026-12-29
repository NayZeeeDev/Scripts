-- Opening and closing, walk-in clients, patience and moods.

--- Someone on shift and close enough to create and move this salon's walk-ins.
local function host(sal)
    for src, at in pairs(S.duty) do if at == sal and S.near(src, sal.layout.door, 80.0) then return src end end
end

local function entityOf(net)
    if not net then return end
    local e = NetworkGetEntityFromNetworkId(net)
    if e and e ~= 0 and DoesEntityExist(e) then return e end
end

--- Looks and hair length live in state bags on the ped, so every nearby player
--- draws the same thing.
function S.setPedState(net, key, value)
    local e = entityOf(net)
    if e then Entity(e).state:set(key, value, true) end
end

local function pick(list) return list[math.random(#list)] end

local function rollRequest()
    local total = 0
    for _, w in pairs(Config.Shift.weights) do total = total + w end
    local n, kind = math.random() * total, 'cut'
    for _, k in ipairs({ 'nails', 'cut', 'dye' }) do
        n = n - (Config.Shift.weights[k] or 0)
        if n <= 0 then kind = k; break end
    end
    if kind == 'cut' then return kind, { cut = pick(Config.Cuts).id } end
    if kind == 'dye' then return kind, { dye = pick(Config.Dyes).id } end
    return kind, { shape = pick(Config.Shapes).id, polish = pick(Config.Polishes).id, length = math.random(#Config.Nails.lengths) }
end

function S.spawnClient(sal)
    local taken, free, count = {}, {}, 0
    for _, c in pairs(sal.clients) do if c.seat then taken[c.seat] = true; count = count + 1 end end
    for i in ipairs(sal.layout.waiting) do if not taken[i] then free[#free + 1] = i end end
    local h = host(sal)
    if #free == 0 or count >= Config.Shift.maxClients or not h then return end
    local g = math.random() < Config.Shift.femaleChance and 'f' or 'm'
    local kind, req = rollRequest()
    local start = math.random(Config.Hair.startLength[1], Config.Hair.startLength[2])
    local c = {
        id = S.nextId(), sal = sal, seat = pick(free), kind = kind, req = req, patience = 100, status = 'arriving', host = h, at = GetGameTimer(),
        name = pick(Config.Names[g]), hair = { start, start, start },
        look = { g = g, face = math.random(0, 20), skin = math.random(0, 20), outfit = math.random(#Config.Outfits[g]), rgb = pick(Config.Hair.natural) },
    }
    sal.clients[c.id] = c
    TriggerClientEvent('nz_salon:npc:spawn', h, { salon = sal.id, id = c.id, seat = c.seat, look = c.look })
    S.pushClients(sal)
    return c
end

--- Walk a client out. The host handles the walking; the entity is deleted here
--- if that never finishes.
function S.sendAway(c)
    if c.sal.clients[c.id] ~= c then return end
    c.sal.clients[c.id] = nil
    S.pushClients(c.sal)
    if not c.net then return end
    local h = GetPlayerPed(c.host) ~= 0 and c.host or host(c.sal)
    if h then TriggerClientEvent('nz_salon:npc:leave', h, c.net, c.sal.id) end
    SetTimeout(h and 45000 or 0, function()
        local e = entityOf(c.net)
        if e then DeleteEntity(e) end
    end)
end

local function tick(sal)
    local cfg, changed, gone, now = Config.Shift, false, {}, GetGameTimer()
    for _, c in pairs(sal.clients) do
        local before = Logic.mood(c.patience)
        if c.status == 'waiting' then
            c.patience = math.max(0, c.patience - cfg.patienceWaiting)
            if c.patience == 0 then S.rate(sal, cfg.walkOutRating); S.pushShift(sal); gone[#gone + 1] = c end
        elseif c.status == 'service' then
            c.patience = math.max(0, c.patience - cfg.patienceService)
        elseif c.status == 'arriving' and now - c.at > 90000 then
            gone[#gone + 1] = c
        end
        if Logic.mood(c.patience) ~= before then changed = true end
    end
    for _, c in ipairs(gone) do S.sendAway(c) end
    if changed then S.pushClients(sal) end
    if sal.shift and now >= sal.shift.nextAt then
        S.spawnClient(sal)
        -- A clean, well-rated salon fills faster: x0.75 at best, x1.5 at worst.
        local quality = (S.rating(sal) / 5 + S.cleanliness(sal) / 100) / 2
        sal.shift.nextAt = now + math.random(cfg.spawnEvery[1], cfg.spawnEvery[2]) * 1000 * (1.5 - 0.75 * quality)
    end
end

-- One loop for all salons. It exists only while one is open or has someone in it.
local looping = false
local function loop()
    if looping then return end
    looping = true
    CreateThread(function()
        local active = true
        while active do
            Wait(1000)
            active = false
            for _, sal in pairs(S.salons) do
                if sal.shift or next(sal.clients) then active = true; tick(sal) end
            end
        end
        looping = false
    end)
end

function S.openShift(sal)
    sal.shift = { started = os.time(), revenue = 0, served = 0, nextAt = GetGameTimer() + 10000 }
    S.pushShift(sal)
    loop()
end

function S.closeShift(sal)
    local s = sal.shift
    if not s then return end
    sal.shift = nil
    S.pushShift(sal)
    local leaving = {}
    for _, c in pairs(sal.clients) do if c.status ~= 'service' then leaving[#leaving + 1] = c end end
    for _, c in ipairs(leaving) do S.sendAway(c) end
    S.refundWaiting(sal, 'The salon has closed. Your booking was refunded.')
    S.tellStaff(sal, ('Shift over. %d served, $%d taken.'):format(s.served, s.revenue))
end

RPC.on('shift:toggle', { staff = true, near = 'door' }, function(_, _, sal)
    if sal.shift then S.closeShift(sal) else S.openShift(sal) end
    return { open = sal.shift ~= nil }
end)

RPC.on('elapsed', {}, function(_, _, sal) return sal.shift and os.time() - sal.shift.started or 0 end)

-- Host callbacks -------------------------------------------------------------
RPC.on('npc:spawned', {}, function(src, d, sal)
    local c = sal.clients[d.id]
    if not c or c.host ~= src or c.net or not Logic.int(d.net, 1, 65535) then return nil end
    local e = entityOf(d.net)
    if not e or GetEntityType(e) ~= 1 or IsPedAPlayer(e) then return nil end
    c.net = d.net
    S.setPedState(c.net, 'nzLook', c.look)
    S.pushClients(sal)
    return true
end)

RPC.on('npc:seated', {}, function(src, d, sal)
    local c = sal.clients[d.id]
    if not c or c.host ~= src or c.status ~= 'arriving' or not c.net then return nil end
    c.status = 'waiting'
    S.pushClients(sal)
    return true
end)

-- Consultation -----------------------------------------------------------------
local function waiting(sal, src, id)
    local c = sal.clients[id]
    if not c or c.status ~= 'waiting' then return nil, 'They have already left.' end
    if not S.near(src, sal.layout.waiting[c.seat]) then return nil, 'You are too far away.' end
    return c
end

RPC.on('client:view', { staff = true }, function(src, d, sal)
    local c, err = waiting(sal, src, d.id)
    if not c then return nil, err end
    return { id = c.id, name = c.name, kind = c.kind, req = c.req, mood = Logic.mood(c.patience), price = Logic.price(c.kind, c.req) }
end)

--- A polite no at the consultation. They leave without marking the salon down.
RPC.on('client:decline', { staff = true }, function(src, d, sal)
    local c, err = waiting(sal, src, d.id)
    if not c then return nil, err end
    S.sendAway(c)
    return true
end)

RPC.on('client:accept', { staff = true }, function(src, d, sal)
    local c, err = waiting(sal, src, d.id)
    if not c then return nil, err end
    local s
    s, err = S.beginService(sal, src, c.kind, c.req, { net = c.net, client = c, hair = c.hair, rgb = c.look.rgb })
    if not s then return nil, err end
    c.status, c.seat, c.host = 'service', nil, src
    S.pushClients(sal)
    return S.sessionView(s, c.name)
end)

--- The player who was moving these walk-ins has gone.
function S.rehost(gone)
    for _, sal in pairs(S.salons) do
        local lost = {}
        for _, c in pairs(sal.clients) do
            if c.host == gone then
                c.host = host(sal) or c.host
                if c.status ~= 'service' and (c.status == 'arriving' or not entityOf(c.net)) then lost[#lost + 1] = c end
            end
        end
        for _, c in ipairs(lost) do S.sendAway(c) end
    end
end
