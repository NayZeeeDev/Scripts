-- A service in progress. The client reports single actions (this snip, that
-- nail); lengths, colours, scores and money are all kept and worked out here.

local STATION = { cut = 'chairs', dye = 'chairs', nails = 'desks' }

--- who: { net, client } for a walk-in or { customer } for a player, with hair and rgb.
function S.beginService(sal, src, kind, req, who)
    if S.sessions[src] then return nil, 'You are already with a client.' end
    if S.carry[src] or sal.vac.holder == src then return nil, 'Empty your hands first.' end
    local s = {
        sal = sal, src = src, kind = kind, req = req, price = Logic.price(kind, req), stepAt = GetGameTimer(), step = kind == 'dye' and 'wash' or 1,
        net = who.net, client = who.client, customer = who.customer, rgb = who.rgb, level = S.levelFor(sal, src, kind),
        hair = { who.hair[1], who.hair[2], who.hair[3] }, from = { who.hair[1], who.hair[2], who.hair[3] }, stationKind = STATION[kind],
    }
    s.station = S.takeStation(sal, s.stationKind)
    if not s.station then return nil, 'Every station is taken. Wait for one to free up.' end
    if kind == 'dye' then
        s.basin = S.takeStation(sal, 'basins')
        if not s.basin then S.freeStation(sal, 'chairs', s.station); return nil, 'Every wash basin is in use.' end
        s.mix, s.drops = {}, {}
    elseif kind == 'nails' then
        s.nails = {}
        for i = 1, 10 do s.nails[i] = { len = math.random(Config.Nails.tip[1], Config.Nails.tip[2]) } end
    end
    S.sessions[src] = s
    return s
end

--- What the stylist's client needs to run it.
function S.sessionView(s, name)
    local tips
    if s.nails then tips = {}; for i = 1, 10 do tips[i] = s.nails[i].len end end
    return { kind = s.kind, req = s.req, station = s.station, basin = s.basin, net = s.net, customer = s.customer, name = name,
        price = s.price, tips = tips, hair = s.hair, rgb = s.rgb, level = s.level }
end

local function current(src, kind, step)
    local s = S.sessions[src]
    if s and s.kind == kind and (not step or s.step == step) then return s end
end
local function tooFast(s, need) return (GetGameTimer() - s.stepAt) / 1000 < need / (1 + Config.Staff.levelSpeed * (s.level - 1)) end
local function advance(s, step) s.step, s.stepAt = step, GetGameTimer() end
local SLOW = 'That was too quick. Take your time.'

-- Manicure: 1 prep, 2 glue and tips, 3 lamp, 4 cut, 5 pick polish, 6 paint, 7 file, 8 finish
RPC.on('nails:cut', {}, function(src, d)
    local s = current(src, 'nails', 4)
    if not s or not Logic.int(d.i, 1, 10) or not Logic.num(d.len) then return nil end
    local n = s.nails[d.i]
    if n.cut then return nil, 'That tip is already cut.' end
    n.len, n.cut = Logic.clamp(math.floor(d.len * 10 + 0.5) / 10, Config.Nails.minLength, n.len), true
    return { len = n.len }
end)

RPC.on('nails:grab', { near = 'polishWall' }, function(src, d, sal)
    local s = current(src, 'nails', 5)
    if not s then return nil, 'You do not need a polish right now.' end
    if s.polish then return nil, 'You already have a bottle.' end
    if not Logic.find(Config.Polishes, d.polish) then return nil, 'Unknown shade.' end
    if not S.useProduct(sal, 'polish_' .. d.polish) then return nil, 'That bottle is empty.' end
    s.polish = d.polish
    return true
end)

RPC.on('nails:file', {}, function(src, d)
    local s = current(src, 'nails', 7)
    if not s or not Logic.int(d.i, 1, 10) or not Logic.find(Config.Shapes, d.shape) then return nil end
    s.nails[d.i].shape = d.shape
    return true
end)

RPC.on('nails:step', {}, function(src, d)
    local s = current(src, 'nails')
    if not s or d.step ~= s.step or s.step >= 8 then return nil end
    if tooFast(s, Config.MinTime.nails[s.step]) then return nil, SLOW end
    if s.step == 4 then for i = 1, 10 do if not s.nails[i].cut then return nil, 'Cut every tip first.' end end end
    if s.step == 5 and not s.polish then return nil, 'Take a polish off the wall first.' end
    if s.step == 7 then for i = 1, 10 do if not s.nails[i].shape then return nil, 'File every nail first.' end end end
    advance(s, s.step + 1)
    return { step = s.step }
end)

-- Haircut --------------------------------------------------------------------
local function addPile(s)
    local sal = s.sal
    if #sal.piles >= Config.Mess.maxPiles then return end
    local chair, seat, p = sal.layout.chairs[s.station], math.random() < 0.3, nil
    if seat then
        p = Logic.offset(chair, math.random(-15, 15) / 100, math.random(-15, 15) / 100, Config.SeatHeight.chairs + 0.02)
    else
        local a, r = math.random() * math.pi * 2, 0.45 + math.random() * 0.8
        p = Logic.offset(chair, math.cos(a) * r, math.sin(a) * r, 0.015)
    end
    sal.piles[#sal.piles + 1] = { id = S.nextId(), k = seat and 's' or 'f', x = p.x, y = p.y, z = p.z, r = math.random(0, 359), v = math.random(1, 3), c = s.rgb }
    S.pushPiles(sal)
    S.pushShift(sal)
end

RPC.on('hair:snip', {}, function(src, d)
    local s = current(src, 'cut')
    if not s or not Logic.int(d.s, 1, 3) or not Logic.num(d.len) then return nil end
    local new = math.max(Config.Hair.minLength, math.floor(d.len * 10 + 0.5) / 10)
    local off = s.hair[d.s] - new
    if off >= 0.3 then   -- anything less and the blades are below the ends
        s.hair[d.s] = new
        if off > 1.5 then addPile(s) end
        local shown = { s.hair[1], s.hair[2], s.hair[3], rgb = s.rgb }
        if s.net then S.setPedState(s.net, 'nzHair', shown) elseif s.customer then Player(s.customer).state:set('nzHair', shown, true) end
    end
    return { hair = s.hair, remaining = Logic.remaining(s.req.cut, s.hair, s.from) }
end)

-- Colour ---------------------------------------------------------------------
RPC.on('dye:washed', { near = 'basins', dist = 6.0 }, function(src)
    local s = current(src, 'dye', 'wash')
    if not s then return nil end
    if tooFast(s, Config.MinTime.wash) then return nil, 'Rinse it properly first.' end
    advance(s, 'mix')
    return true
end)

--- The bowl as the page shows it. Pigments are numbered from 0 there.
local function bowlView(s)
    return { drops = s.drops, whisked = s.whisked == true, colour = s.whisked and Logic.bowl(s.mix) or false, test = s.test or false }
end

RPC.on('dye:pour', { near = 'colourShelf', dist = 6.0 }, function(src, d, sal)
    local s = current(src, 'dye', 'mix')
    local dye, i = Logic.find(Config.Dyes, d.dye)
    if not s or not dye then return nil end
    if #s.drops >= Config.Dye.maxMeasures then return nil, ('The bowl holds %d doses.'):format(Config.Dye.maxMeasures) end
    if not S.useProduct(sal, 'dye_' .. d.dye) then return nil, 'That bottle is empty.' end
    s.mix[d.dye] = (s.mix[d.dye] or 0) + 1
    s.drops[#s.drops + 1] = i - 1
    s.whisked, s.test, s.stirAt = nil, nil, GetGameTimer()
    return bowlView(s)
end)

RPC.on('dye:whisk', {}, function(src)
    local s = current(src, 'dye', 'mix')
    if not s or #s.drops == 0 then return nil, 'Add pigment to the bowl first.' end
    if GetGameTimer() - s.stirAt < Config.MinTime.whisk * 1000 then return nil, 'Keep whisking.' end
    s.whisked = true
    return bowlView(s)
end)

--- The strand test paints a real strand, so it shows the mix on this client's hair.
RPC.on('dye:strand', {}, function(src)
    local s = current(src, 'dye', 'mix')
    if not s or not s.whisked then return nil, 'Whisk the bowl before testing.' end
    local got, want = Logic.develop(s.mix, s.rgb), Logic.find(Config.Dyes, s.req.dye).rgb
    local match = Logic.colourScore(want, got)
    s.test = match >= Config.Dye.matched and want or got
    local view = bowlView(s)
    view.match = match
    return view
end)

RPC.on('dye:clear', {}, function(src)
    local s = current(src, 'dye', 'mix')
    if not s then return nil end
    s.mix, s.drops, s.whisked, s.test = {}, {}, nil, nil
    return bowlView(s)
end)

RPC.on('dye:apply', {}, function(src)
    local s = current(src, 'dye', 'mix')
    if not s or not s.whisked then return nil, 'Whisk the bowl first.' end
    if not s.test then return nil, 'Test a strand first.' end
    s.result = Logic.develop(s.mix, s.rgb)
    advance(s, 'paint')
    return { rgb = s.result }
end)

-- Finishing ------------------------------------------------------------------
local function release(s)
    S.freeStation(s.sal, s.stationKind, s.station)
    S.freeStation(s.sal, 'basins', s.basin)
end

--- What the finished service leaves on the person in the chair.
local function resultLook(s)
    if s.kind == 'cut' then return { hair = { cut = s.req.cut } } end
    if s.kind == 'dye' then return { hair = { rgb = s.result } } end
    local votes, best, len = {}, s.nails[1].shape, 0
    for i = 1, 10 do
        local n = s.nails[i]
        votes[n.shape] = (votes[n.shape] or 0) + 1; len = len + n.len
        if votes[n.shape] > votes[best] then best = n.shape end
    end
    return { nails = { s = best, c = s.polish, l = Logic.round(len / 10) } }
end

local function complete(s, score, detail)
    local src, sal, id, c = s.src, s.sal, S.ids[s.src], s.client
    S.sessions[src] = nil     -- first, so nothing below can be reached twice
    local patience, clean = c and c.patience or 100, S.cleanliness(sal)
    local gross = Logic.gross(s.price, score)
    local tip = c and Logic.tip(s.price, score, patience, s.level, clean) or 0
    local percent = S.percentFor(sal, src)
    local mine, owners = Logic.split(gross, percent)
    local look = resultLook(s)
    S.credit(sal, id, mine, 'service', s.kind)
    S.credit(sal, id, tip, 'tip', s.kind)
    S.credit(sal, sal.owner, owners, 'owner', s.kind)
    if s.customer then S.finishBooking(s, gross, score, detail, look) end
    S.rate(sal, Logic.stars(score, patience, clean))
    if sal.shift then sal.shift.revenue = sal.shift.revenue + gross + tip; sal.shift.served = sal.shift.served + 1 end
    S.pushShift(sal)
    S.addSkill(sal, src, s.kind, score)
    if c then
        if look.hair then
            c.look.cut, c.look.rgb = look.hair.cut or c.look.cut, look.hair.rgb or c.look.rgb
            S.setPedState(c.net, 'nzHair', nil)
            S.setPedState(c.net, 'nzLook', c.look)
        else
            S.setPedState(c.net, 'nzNails', look.nails)
        end
    end
    SetTimeout(12000, function() if c then S.sendAway(c) end; release(s) end)   -- time for the reveal
    return { kind = s.kind, req = s.req, score = score, letter = Logic.letter(score), detail = detail, base = s.price,
        percent = Logic.round(gross / s.price * 1000) / 10, gross = gross, share = percent, earned = mine, tip = tip }
end

RPC.on('svc:finish', { anywhere = true }, function(src, d)
    local s = S.sessions[src]
    if not s then return nil, 'You have no client.' end
    if not S.near(src, s.sal.layout[s.stationKind][s.station], 8.0) then return nil, 'Go back to your client.' end
    if s.kind == 'nails' then
        if s.step ~= 8 then return nil, 'The manicure is not finished.' end
        if tooFast(s, Config.MinTime.nails[8]) then return nil, SLOW end
        return complete(s, Logic.gradeNails(s.req, s.nails, s.polish))
    elseif s.kind == 'cut' then
        if tooFast(s, Config.MinTime.cut) then return nil, 'You have only just started.' end
        return complete(s, Logic.gradeCut(s.req.cut, s.hair))
    end
    if s.step ~= 'paint' or not Logic.num(d.coverage) then return nil, 'The colour is not on yet.' end
    if tooFast(s, Config.MinTime.paint * Logic.clamp(d.coverage, 0, 1)) then return nil, SLOW end
    return complete(s, Logic.gradeDye(s.req.dye, s.result, d.coverage))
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
        S.rate(s.sal, Config.Shift.walkOutRating); S.pushShift(s.sal)
        S.setPedState(s.net, 'nzHair', nil)
        S.sendAway(s.client)
    end
end

RPC.on('svc:cancel', { anywhere = true }, function(src)
    if not S.sessions[src] then return nil end
    S.abort(src)
    return true
end)

-- The stylist's client asks for a pose; the point is always looked up here, so
-- a customer can only ever be moved to a station of this salon.
RegisterNetEvent('nz_salon:pose', function(key, atBasin)
    local s = S.sessions[source]
    if not s or not s.customer or (key ~= 'hands' and key ~= 'lie' and key ~= 'seat') then return end
    local p = atBasin == true and s.basin and s.sal.layout.basins[s.basin] or s.sal.layout[s.stationKind][s.station]
    if s.kind == 'nails' then p = Logic.offset(p, 0.0, 0.72); p.w = p.w + 180.0 end
    TriggerClientEvent('nz_salon:pose', s.customer, key, p)
end)
