-- A service in progress. The client reports single actions (this snip, that
-- nail); lengths, colours, scores and money are all kept and worked out here.

local STATION = { cut = 'chairs', dye = 'chairs', nails = 'desks', lash = 'beds', facial = 'beds' }

--- item: { kind, req, price }. The price may already carry a discount.
local function begin(src, item, who)
    local kind, req = item.kind, item.req
    local s = {
        src = src, kind = kind, req = req, price = item.price, factor = item.price / Logic.price(kind, req), done = {}, started = GetGameTimer(), stepAt = GetGameTimer(),
        step = kind == 'dye' and 'wash' or 1, net = who.net, client = who.client, customer = who.customer,
        hair = who.hair, rgb = who.rgb, level = S.levelFor(src, kind),
    }
    s.stationKind = STATION[kind]
    s.station = S.takeStation(s.stationKind)
    if not s.station then return nil, 'Every station is taken. Wait for one to free up.' end
    if kind == 'dye' then
        s.basin = S.takeStation('basins')
        if not s.basin then S.freeStation('chairs', s.station); return nil, 'Both wash basins are in use.' end
    end
    if kind == 'nails' then
        s.nails = {}
        for i = 1, 10 do s.nails[i] = { len = math.random(Config.Nails.tip[1], Config.Nails.tip[2]) } end
    elseif kind == 'dye' then
        s.mix, s.strands, s.foils = {}, 0, {}
    elseif kind == 'lash' then
        s.brows, s.lift, s.tint = {}, {}, {}
    elseif kind == 'facial' then
        s.quality = {}
    end
    S.sessions[src] = s
    return s
end
S.beginService = begin

function S.sessionView(s, name)
    local tips
    if s.nails then tips = {}; for i = 1, 10 do tips[i] = s.nails[i].len end end
    return {
        kind = s.kind, req = s.req, station = s.station, basin = s.basin, net = s.net, customer = s.customer, name = name,
        price = s.price, tips = tips, hair = s.hair, rgb = s.rgb, level = s.level,
        patience = s.client and S.clients[s.client] and S.clients[s.client].patience or 100,
        decay = s.client and Config.Shift.patienceService or 0,
    }
end

RPC.on('client:accept', { staff = true }, function(src, d)
    local c = S.clients[d.id]
    if not S.near(src, 'waiting') and not S.near(src, 'reception') then return nil, 'You are too far away.' end
    if not c or c.status ~= 'waiting' then return nil, 'They have already left.' end
    if S.sessions[src] then return nil, 'You are already with a client.' end
    if S.carry[src] or S.vac.holder == src then return nil, 'Empty your hands first.' end
    local s, err = begin(src, c.items[1], { net = c.net, client = c.id, hair = { table.unpack(c.hair) }, rgb = c.look.rgb })
    if not s then return nil, err end
    c.status, c.seat, c.host, c.next = 'service', nil, src, 2
    S.pushClients()
    return S.sessionView(s, c.name)
end)

--- The next service of a bundle, with the same stylist.
RPC.on('svc:next', { staff = true }, function(src)
    if S.sessions[src] then return nil, 'You are already with a client.' end
    for _, c in pairs(S.clients) do
        if c.status == 'between' and c.host == src then
            local s, err = begin(src, c.items[c.next], { net = c.net, client = c.id, hair = { table.unpack(c.hair) }, rgb = c.look.rgb })
            if not s then return nil, err end
            c.status, c.next = 'service', c.next + 1
            return S.sessionView(s, c.name)
        end
    end
    for cust, b in pairs(S.bookings) do
        if b.status == 'between' and b.stylist == src then
            local s, err = S.beginBooking(src, cust, b)
            if not s then return nil, err end
            return S.sessionView(s, b.name)
        end
    end
    return nil, 'They have already left.'
end)

local function current(src, kind, step)
    local s = S.sessions[src]
    if not s or s.kind ~= kind or (step and s.step ~= step) then return end
    return s
end

local function elapsed(s) return (GetGameTimer() - s.stepAt) / 1000 end
local function tooFast(s, need) return elapsed(s) < need / (1 + Config.Staff.levelSpeed * (s.level - 1)) end
local function advance(s, step) s.step, s.stepAt = step, GetGameTimer() end

-- Manicure -------------------------------------------------------------------
RPC.on('nails:cut', {}, function(src, d)
    local s = current(src, 'nails', 5)
    if not s or not Logic.int(d.i, 1, 10) or not Logic.num(d.len) then return nil end
    local n = s.nails[d.i]
    if n.cut then return nil, 'That tip is already cut.' end
    n.len = Logic.clamp(math.floor(d.len * 10 + 0.5) / 10, Config.Nails.minLength, n.len)
    n.cut = true
    return { len = n.len }
end)

RPC.on('nails:grab', { near = 'polishWall' }, function(src, d)
    local s = current(src, 'nails', 6)
    if not s then return nil, 'You do not need a polish right now.' end
    if s.polish then return nil, 'You already have a bottle.' end
    if not Logic.find(Config.Polishes, d.polish) then return nil, 'Unknown shade.' end
    if not S.useProduct('polish_' .. d.polish) then return nil, 'That bottle is empty.' end
    s.polish = d.polish
    return true
end)

RPC.on('nails:file', {}, function(src, d)
    local s = current(src, 'nails', 8)
    if not s or not Logic.int(d.i, 1, 10) or not Logic.num(d.angle) then return nil end
    s.nails[d.i].angle = Logic.clamp(d.angle, 0, 90)
    return true
end)

RPC.on('nails:step', {}, function(src, d)
    local s = current(src, 'nails')
    if not s or d.step ~= s.step or s.step >= 8 then return nil end
    if tooFast(s, Config.MinTime.nails[s.step]) then return nil, 'That was too quick. Take your time.' end
    if s.step == 5 then for i = 1, 10 do if not s.nails[i].cut then return nil, 'Cut every tip first.' end end end
    if s.step == 6 and not s.polish then return nil, 'Take a polish off the wall first.' end
    advance(s, s.step + 1)
    return { step = s.step }
end)

RPC.on('nails:oil', {}, function(src)
    local s = current(src, 'nails', 8)
    if not s then return nil end
    for i = 1, 10 do if not s.nails[i].angle then return nil, 'File every nail first.' end end
    if tooFast(s, Config.MinTime.nails[8] + Config.MinTime.oil) then return nil, 'That was too quick. Take your time.' end
    s.done.oil = true
    return true
end)

-- Haircut --------------------------------------------------------------------
local function addPile(s)
    if #S.piles >= Config.Mess.maxPiles then return end
    local chair, seat = S.layout.chairs[s.station], math.random() < 0.3
    local p
    if seat then
        p = Logic.offset(chair, math.random(-15, 15) / 100, math.random(-15, 15) / 100, Config.SeatHeight.chairs + 0.02)
    else
        local a, r = math.random() * math.pi * 2, 0.45 + math.random() * 0.8
        p = Logic.offset(chair, math.cos(a) * r, math.sin(a) * r, 0.015)
    end
    S.piles[#S.piles + 1] = { id = S.nextId(), k = seat and 's' or 'f', x = p.x, y = p.y, z = p.z, r = math.random(0, 359),
        v = math.random(1, 3), c = s.rgb }
    GlobalState.nzPiles = S.piles
    S.pushShift()
end

RPC.on('hair:snip', {}, function(src, d)
    local s = current(src, 'cut')
    if not s or not Logic.int(d.s, 1, 3) or not Logic.num(d.len) then return nil end
    local new = math.max(Config.Hair.minLength, math.floor(d.len * 10 + 0.5) / 10)
    local off = s.hair[d.s] - new
    if off < 0.3 then return { hair = s.hair } end   -- blade is below the ends: nothing to cut
    s.hair[d.s] = new
    if off > 1.5 then addPile(s) end
    if s.net then S.setPedState(s.net, 'nzHair', { s.hair[1], s.hair[2], s.hair[3], rgb = s.rgb })
    elseif s.customer then Player(s.customer).state:set('nzHair', { s.hair[1], s.hair[2], s.hair[3], rgb = s.rgb }, true) end
    return { hair = s.hair }
end)

--- Styled finish: quality is how well the heat was kept moving, 0 to 1.
RPC.on('hair:finish', {}, function(src, d)
    local s = current(src, 'cut')
    if not s or not Logic.find(Config.Finishes, d.style) or not Logic.num(d.quality) then return nil end
    if tooFast(s, Config.MinTime.cut + Config.MinTime.finish) then return nil, 'That was too quick. Take your time.' end
    s.finish = { style = d.style, quality = Logic.clamp(d.quality, 0, 1) }
    s.done.finish = true
    return true
end)

-- Colour ---------------------------------------------------------------------
RPC.on('dye:washed', { near = 'basins', dist = 6.0 }, function(src)
    local s = current(src, 'dye', 'wash')
    if not s then return nil end
    if tooFast(s, Config.MinTime.wash) then return nil, 'Rinse it properly first.' end
    advance(s, 'mix')
    return true
end)

RPC.on('dye:mask', { near = 'basins', dist = 6.0 }, function(src)
    local s = current(src, 'dye', 'mix')
    if not s or s.done.mask then return nil end
    if elapsed(s) < Config.MinTime.mask then return nil, 'Work it through first.' end
    s.done.mask = true
    return true
end)

RPC.on('dye:foil', {}, function(src, d)
    local s = current(src, 'dye', 'paint')
    if not s or not Logic.wants(s.req, 'foils') or not Logic.int(d.i, 1, Config.Foils) then return nil end
    s.foils[d.i] = true
    local n = 0
    for i = 1, Config.Foils do if s.foils[i] then n = n + 1 end end
    if n == Config.Foils then s.done.foils = true end
    return { placed = n }
end)

local function measures(mix) local n = 0; for _, c in pairs(mix) do n = n + c end; return n end

RPC.on('dye:pour', { near = 'colourShelf', dist = 6.0 }, function(src, d)
    local s = current(src, 'dye', 'mix')
    if not s or not Logic.find(Config.Dyes, d.dye) then return nil end
    if measures(s.mix) >= Config.Dye.maxMeasures then return nil, 'The bowl is full.' end
    if not S.useProduct('dye_' .. d.dye) then return nil, 'That bottle is empty.' end
    s.mix[d.dye] = (s.mix[d.dye] or 0) + 1
    s.whisked = nil
    return { mix = s.mix }
end)

RPC.on('dye:whisk', {}, function(src)
    local s = current(src, 'dye', 'mix')
    if not s or measures(s.mix) == 0 then return nil, 'Pour some colour first.' end
    s.whisked = Logic.mix(s.mix)
    return { rgb = s.whisked }
end)

RPC.on('dye:strand', {}, function(src)
    local s = current(src, 'dye', 'mix')
    if not s or not s.whisked then return nil, 'Whisk the bowl first.' end
    if s.strands >= Config.Dye.strandTests then return nil, 'No test strands left.' end
    s.strands = s.strands + 1
    return { rgb = s.whisked, match = Logic.colourScore(Logic.find(Config.Shades, s.req.shade).rgb, s.whisked), left = Config.Dye.strandTests - s.strands }
end)

RPC.on('dye:discard', {}, function(src)
    local s = current(src, 'dye', 'mix')
    if not s then return nil end
    s.mix, s.whisked = {}, nil
    return true
end)

RPC.on('dye:lock', {}, function(src)
    local s = current(src, 'dye', 'mix')
    if not s or not s.whisked then return nil, 'Whisk the bowl first.' end
    advance(s, 'paint')
    return { rgb = s.whisked }
end)

-- Lash and brow ----------------------------------------------------------------
RPC.on('lash:step', {}, function(src, d)
    local s = current(src, 'lash', d.step)
    if not s then return nil end
    if tooFast(s, Config.MinTime.lash[s.step]) then return nil, 'That was too quick. Take your time.' end
    if s.step == 1 then
        if type(d.brows) ~= 'table' then return nil end
        for i = 1, 6 do
            local p = d.brows[i]
            if type(p) ~= 'table' or not Logic.num(p[1]) or not Logic.num(p[2]) then return nil, 'Set all six points.' end
            s.brows[i] = { Logic.clamp(p[1], 0, 80), Logic.clamp(p[2], 0, 80) }
        end
    elseif s.step == 2 then
        if type(d.lift) ~= 'table' or not Logic.num(d.lift[1]) or not Logic.num(d.lift[2]) then return nil end
        s.lift = { Logic.clamp(d.lift[1], -50, 50), Logic.clamp(d.lift[2], -50, 50) }
    else
        if type(d.tint) ~= 'table' then return nil end
        for i = 1, 2 do
            local t = d.tint[i]
            if type(t) ~= 'table' or not Logic.num(t[1]) or not Logic.num(t[2]) then return nil end
            s.tint[i] = { Logic.clamp(t[1], 0, 1), Logic.clamp(t[2], 0, 1) }
        end
    end
    advance(s, s.step + 1)
    return { step = s.step }
end)

-- Facial -------------------------------------------------------------------------
RPC.on('facial:step', {}, function(src, d)
    local s = current(src, 'facial', d.step)
    if not s or not Logic.num(d.quality) then return nil end
    if tooFast(s, Config.MinTime.facial[s.step]) then return nil, 'That was too quick. Take your time.' end
    s.quality[s.step] = Logic.clamp(d.quality, 0, 1)
    advance(s, s.step + 1)
    return { step = s.step }
end)

-- Finishing ------------------------------------------------------------------
local function release(s)
    S.freeStation(s.stationKind, s.station)
    S.freeStation('basins', s.basin)
end

--- What the finished service leaves behind on the person in the chair.
local function resultLook(s)
    if s.kind == 'cut' then return { hair = { cut = s.req.cut } } end
    if s.kind == 'dye' then return { hair = { rgb = s.whisked, foils = s.done.foils or false } } end
    if s.kind == 'lash' then return { brow = s.req.brow } end
    if s.kind == 'facial' then return { boost = Config.FacialBoost.minutes } end
    -- One persistent set of nails: the average file angle decides the shape kept.
    local sum, len = 0, 0
    for i = 1, 10 do sum = sum + (s.nails[i].angle or 0); len = len + s.nails[i].len end
    local best
    for _, sh in ipairs(Config.Shapes) do
        if not best or math.abs(sh.angle - sum / 10) < math.abs(best.angle - sum / 10) then best = sh end
    end
    return { nails = { s = best.id, c = s.polish, d = 'none', l = Logic.round(len / 10) } }
end

local function complete(s, score, detail)
    local src, id = s.src, S.ids[s.src]
    S.sessions[src] = nil
    local c = s.client and S.clients[s.client]
    local patience, clean = c and c.patience or 100, S.cleanliness()
    -- Add-ons that were asked for but not done are not charged.
    local price = Logic.round(Logic.price(s.kind, s.req, s.done) * s.factor)
    local gross = Logic.gross(price, score)
    local tip = c and Logic.tip(price, score, patience, s.level, clean) or 0
    if s.finish then tip = Logic.round(tip * (1 + Config.Pay.finishTip * s.finish.quality)) end
    if s.done.mask and not Logic.wants(s.req, 'mask') then tip = Logic.round(tip * (1 + Config.Pay.maskTip)) end
    local percent = S.percentFor(src)
    local mine, owners = Logic.split(gross, percent)
    S.credit(id, mine + tip, 'salon-service')
    S.credit(S.owner, owners, 'salon-owner-cut')
    local look, more = resultLook(s), false
    if s.customer then more = S.finishBooking(s, gross, score, detail, look) end
    local before = S.rating()
    S.rate(Logic.stars(score, patience, clean))
    if S.shift then S.shift.revenue = S.shift.revenue + gross + tip; S.shift.served = S.shift.served + 1 end
    S.pushShift()
    S.addSkill(src, s.kind, score)
    MySQL.insert('INSERT INTO nz_salon_log (stylist, customer, kind, score, gross, tip, stylist_cut, owner_cut) VALUES (?, NULLIF(?, \'\'), ?, ?, ?, ?, ?, ?)',
        { id, s.customer and S.ids[s.customer] or '', s.kind, score, gross, tip, mine, owners })
    local bought
    if c then
        if look.hair then
            c.look.cut, c.look.rgb = look.hair.cut or c.look.cut, look.hair.rgb or c.look.rgb
            c.look.foils = look.hair.foils or c.look.foils
            if look.hair.cut then local L = Logic.find(Config.Cuts, look.hair.cut).len; c.hair = { L[1], L[2], L[3] } end
            S.setPedState(c.net, 'nzHair', nil)
            S.setPedState(c.net, 'nzLook', c.look)
        elseif look.nails then
            S.setPedState(c.net, 'nzNails', look.nails)
        elseif look.boost then
            c.patience = math.min(100, c.patience + Config.FacialBoost.moodForWalkIns)
        end
        more = c.items[c.next] ~= nil
        if more then c.status, c.since = 'between', GetGameTimer() else bought = S.walkInBuys(src, score) end
    end
    if more then release(s) else
        SetTimeout(9000, function() if c then S.sendAway(c) end; release(s) end)
    end
    return { kind = s.kind, req = s.req, score = score, letter = Logic.letter(score), detail = detail, gross = gross, earned = mine, tip = tip,
        total = mine + tip, percent = percent, level = S.levelFor(src, s.kind), finish = s.finish and s.finish.style, bought = bought, more = more,
        rating = { before, S.rating() }, full = price, visits = s.customer and S.visits(S.ids[s.customer]) or nil, every = Config.Loyalty.every }
end

RPC.on('svc:finish', {}, function(src, d)
    local s = S.sessions[src]
    if not s then return nil, 'You have no client.' end
    if not S.near(src, S.layout[s.stationKind][s.station], 8.0) then return nil, 'Go back to your client.' end
    if s.kind == 'nails' then
        if s.step ~= 8 then return nil, 'The manicure is not finished.' end
        for i = 1, 10 do if not s.nails[i].angle then return nil, 'File every nail first.' end end
        if tooFast(s, Config.MinTime.nails[8]) then return nil, 'That was too quick. Take your time.' end
        return complete(s, Logic.gradeNails(s.req, s.nails, s.polish))
    elseif s.kind == 'lash' then
        if s.step ~= 4 then return nil, 'The treatment is not finished.' end
        return complete(s, Logic.gradeLash(s.req.brow, s.brows, s.lift, s.tint))
    elseif s.kind == 'facial' then
        if s.step ~= #Config.FacialSteps + 1 then return nil, 'The treatment is not finished.' end
        return complete(s, Logic.gradeFacial(s.quality))
    elseif s.kind == 'cut' then
        if tooFast(s, Config.MinTime.cut) then return nil, 'You have only just started.' end
        return complete(s, Logic.gradeCut(s.req.cut, s.hair))
    end
    if s.step ~= 'paint' or not Logic.num(d.coverage) then return nil, 'The colour is not on yet.' end
    if tooFast(s, Config.MinTime.paint * Logic.clamp(d.coverage, 0, 1)) then return nil, 'That was too quick. Take your time.' end
    return complete(s, Logic.gradeDye(s.req.shade, s.whisked, d.coverage))
end)

--- Stop a service with no pay: the stylist cancelled, left or crashed.
function S.abort(src, why)
    local s = S.sessions[src]
    if not s then return end
    S.sessions[src] = nil
    release(s)
    if s.customer then
        S.refundBooking(s.customer, why or 'Your stylist had to stop. You were refunded in full.')
    else
        local c = S.clients[s.client]
        S.rate(Config.Shift.walkOutRating); S.pushShift()
        if c then S.sendAway(c) end
    end
end

RPC.on('svc:cancel', {}, function(src)
    if not S.sessions[src] then return nil end
    S.abort(src)
    return true
end)

-- The stylist's client asks for a pose; the point is always looked up here, so
-- a customer can only ever be moved to a station of this salon.
RegisterNetEvent('nz_salon:pose', function(key, basin, seat)
    local s = S.sessions[source]
    if not s or not s.customer or (key ~= 'hands' and key ~= 'lie' and key ~= 'seat' and key ~= 'bed') then return end
    local p
    if basin == 'basin' and s.basin then p = S.layout.basins[s.basin]
    else p = S.layout[s.stationKind][s.station] end
    if s.kind == 'nails' then p = Logic.offset(p, 0.0, 0.72); p.w = p.w + 180.0 end
    TriggerClientEvent('nz_salon:pose', s.customer, key, p, seat and Config.SeatHeight[s.stationKind] or nil)
end)
