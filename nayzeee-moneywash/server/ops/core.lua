--[[ Facilities, server core: registry of requests, access, loading and saving, entering and leaving, views.
     Everything a client asks for comes through one callback and is checked here first. ]]

Ops = { list = {}, sessions = {}, crates = {}, bricks = {}, handlers = {}, ready = false }

local O, R, C = Config.Ops, OpsRules, Catalog
local now = os.time

---------------------------------------------------------------------------------------------------
-- helpers
---------------------------------------------------------------------------------------------------
function Ops.int(v, lo, hi)
    v = tonumber(v)
    if not v or v ~= v or v < lo or v > hi then return nil end
    return math.floor(v)
end
function Ops.text(v, len)
    if type(v) ~= 'string' then return nil end
    v = v:gsub('[%c<>]', ''):match('^%s*(.-)%s*$')
    return #v > 0 and #v <= (len or 40) and v or nil
end
local serialNo = 0
function Ops.serial(prefix)
    serialNo = (serialNo + 1) % 46656
    return ('%s-%06X-%03d%02d'):format(prefix, now() % 0xFFFFFF, serialNo % 1000, math.random(0, 99))
end

function Ops.isAdmin(src)
    if IsPlayerAceAllowed(src, O.adminAce) then return true end
    for _, g in ipairs(O.adminGroups) do if IsPlayerAceAllowed(src, 'group.' .. g) then return true end end
    return Bridge.hasGroup ~= nil and Bridge.hasGroup(src, O.adminGroups) or false
end

function Ops.toast(src, title, message, kind, ms) Bridge.notify(src, title, message, kind, ms) end

---------------------------------------------------------------------------------------------------
-- storage
---------------------------------------------------------------------------------------------------
local function blank()
    return {
        wallet = 0, skills = {}, members = {}, equip = {}, nextId = 1, fittings = {}, stock = {}, orders = {}, nextOrder = 1,
        dirty = { good = 0, dyed = 0, torn = 0 }, clean = 0, tray = {}, temp = O.ambient, evidence = 0, rep = 0,
        log = {}, stats = { clean = 0, washed = 0, batches = 0, moneyIn = 0, moneyOut = 0 }, recipes = {}, queue = {}, guide = {}, motion = {}, purgeAt = 0,
    }
end

function Ops.load(row)
    local f = blank()
    local ok, d = pcall(json.decode, row.data or '{}')
    for k, v in pairs(ok and type(d) == 'table' and d or {}) do f[k] = v end
    -- json turns number keys into strings
    local eq, q = {}, {}
    for k, e in pairs(f.equip) do if C.Items[e.item] then eq[tonumber(k) or e.id] = e end end
    for k, list in pairs(f.queue) do q[tonumber(k) or k] = list end
    f.equip, f.queue = eq, q
    f.id, f.label, f.shell, f.price = row.id, row.label, Config.Shells[row.shell] and row.shell or 'small', row.price
    f.owner, f.ownerName = row.owner ~= '' and row.owner or nil, row.owner_name or ''
    f.entrance = json.decode(row.entrance)
    f.inside = {}
    for _, e in pairs(f.equip) do e.service = nil end -- a repair does not survive a restart
    Ops.list[f.id] = f
    return f
end

local SAVE = { 'wallet', 'skills', 'members', 'equip', 'nextId', 'fittings', 'stock', 'orders', 'nextOrder', 'dirty', 'clean', 'tray', 'temp', 'evidence', 'rep',
    'log', 'stats', 'recipes', 'queue', 'guide', 'motion', 'purgeAt', 'laptop', 'offers', 'contract', 'flagged', 'cashKey' }

function Ops.pack(f)
    local d = {}
    for _, k in ipairs(SAVE) do d[k] = f[k] end
    local eq, q = {}, {}
    for id, e in pairs(f.equip) do eq[tostring(id)] = e end
    for id, l in pairs(f.queue) do q[tostring(id)] = l end
    d.equip, d.queue = eq, q
    return json.encode(d)
end

function Ops.save(f)
    f.unsaved = nil
    MySQL.update('UPDATE nzmw_ops SET label = ?, shell = ?, price = ?, owner = ?, owner_name = ?, entrance = ?, data = ? WHERE id = ?',
        { f.label, f.shell, f.price, f.owner or '', f.ownerName or '', json.encode(f.entrance), Ops.pack(f), f.id })
end

function Ops.insert(label, shell, price, e)
    local id = MySQL.insert.await('INSERT INTO nzmw_ops (label, shell, price, owner, owner_name, entrance, data) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { label, shell, price, '', '', json.encode({ x = e.x, y = e.y, z = e.z, h = e.h or e.w or 0.0 }), '{}' })
    if not id then return nil end
    return Ops.load({ id = id, label = label, shell = shell, price = price, owner = '', owner_name = '', entrance = json.encode({ x = e.x, y = e.y, z = e.z, h = e.h or e.w or 0.0 }), data = '{}' })
end

function Ops.reset(f)
    for k, v in pairs(blank()) do f[k] = v end
    f.laptop, f.offers, f.contract, f.flagged = nil, nil, nil, nil
end

---------------------------------------------------------------------------------------------------
-- people
---------------------------------------------------------------------------------------------------
function Ops.role(f, cid)
    if not cid then return nil end
    if f.owner == cid then return 'owner' end
    return f.members[cid] and f.members[cid].role or nil
end
function Ops.can(f, cid, perm)
    if f.owner == cid then return true end
    local m = f.members[cid]
    if not m then return false end
    for _, p in ipairs(m.perms or {}) do if p == perm then return true end end
    return false
end
function Ops.crew(f)
    local out = {}
    local function add(cid) local s = Bridge.getSourceByIdentifier(cid) if s then out[#out + 1] = s end end
    if f.owner then add(f.owner) end
    for cid in pairs(f.members) do add(cid) end
    return out
end
function Ops.tell(f, title, message, kind, ms) for _, s in ipairs(Ops.crew(f)) do Ops.toast(s, title, message, kind, ms) end end

function Ops.bucket(f) return O.bucketBase + f.id end
function Ops.byBucket(b) return Ops.list[(tonumber(b) or 0) - O.bucketBase] end
function Ops.inside(src) return Ops.byBucket(GetPlayerRoutingBucket(src)) end

--- Where the player stands, in the space of the shell
function Ops.at(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    local p = GetEntityCoords(ped)
    return p.x - O.origin.x, p.y - O.origin.y, p.z - O.origin.z
end
function Ops.near(src, e, reach)
    local x, y, z = Ops.at(src)
    if not x then return false end
    return Fit.Distance(e, x, y) <= (reach or O.distance.machine) and math.abs(z - e.z) < 3.2
end
function Ops.nearCat(src, f, cat)
    for _, e in pairs(f.equip) do if C.Items[e.item].cat == cat and R.works(e) and Ops.near(src, e) then return e end end
end

---------------------------------------------------------------------------------------------------
-- ledger
---------------------------------------------------------------------------------------------------
--- kind: money | wash | repair | gear | team | security
function Ops.log(f, kind, title, text, amount, who)
    table.insert(f.log, 1, { at = now(), kind = kind, title = title, text = text, amount = amount, who = who })
    while #f.log > 80 do f.log[#f.log] = nil end
    if amount and kind == 'money' then
        if amount > 0 then f.stats.moneyIn = f.stats.moneyIn + amount else f.stats.moneyOut = f.stats.moneyOut - amount end
    end
end
function Ops.pay(f, amount) if f.wallet < amount then return false end f.wallet = f.wallet - amount return true end

---------------------------------------------------------------------------------------------------
-- views
---------------------------------------------------------------------------------------------------
--- What everybody inside needs to draw the room
function Ops.world(f)
    local list = {}
    for id, e in pairs(f.equip) do
        local b = e.batch
        list[#list + 1] = { id = id, item = e.item, x = e.x, y = e.y, z = e.z, h = e.h, parent = e.parent, on = e.on, cond = math.floor(e.cond), broken = e.broken, service = e.service ~= nil,
            running = b ~= nil and not b.done and f.powered ~= false, done = b ~= nil and b.done or nil, loaded = b ~= nil }
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    local room = R.room(f)
    local supply, draw = R.power(f)
    local soon
    for _, e in pairs(f.equip) do
        local b = e.batch
        if b and not b.done and not b.left and (not soon or b.endsAt < soon.endsAt) then soon = { name = e.name, start = b.start, endsAt = b.endsAt, expect = b.expect } end
    end
    return { supply = supply, draw = draw, soon = soon, now = now(), noise = NZ.round(R.noise(f), 0), equip = list, laptop = f.laptop, fill = room > 0 and NZ.round(R.used(f) / room, 2) or 0, temp = NZ.round(f.temp, 1), powered = f.powered ~= false, tray = #f.tray }
end

function Ops.guideStep(f)
    local r, g = R.ready(f), f.guide
    local done = { laptop = r.laptop, open = g.open, supply = g.supply or g.order, fund = g.fund or g.order, order = g.order, collect = g.collect or r.power or r.washer or r.storage or r.packing,
        power = r.power, washer = r.washer, storage = r.storage, packing = r.packing, deposit = g.deposit, wash = g.wash, payout = g.payout }
    for i, s in ipairs(C.Guide) do if not done[s.id] then return i end end
    return nil
end

local function washerView(f, e)
    local d, b = C.Items[e.item], e.batch
    return { id = e.id, item = e.item, name = e.name, cond = math.floor(e.cond), on = e.on, broken = e.broken, service = e.service ~= nil, power = R.watts(f, e.item), drum = e.drum,
        batch = b and { amount = b.amount, expect = b.expect, method = b.method, start = b.start, endsAt = b.endsAt, done = b.done, heat = NZ.round(b.heat, 1), yield = b.yield, held = f.powered == false and not b.done or nil, left = b.left } or nil,
        queue = f.queue[e.id] or {}, forecast = R.forecast(f, e), hist = e.hist }
end

function Ops.view(f, src, readOnly)
    local cid = Bridge.getIdentifier(src)
    local supply, draw, gens = R.power(f)
    local gain, cool, coolers = R.climate(f, f.powered ~= false)
    local washers, equip, coolTotal = {}, {}, 0
    for id, e in pairs(f.equip) do
        local d = C.Items[e.item]
        if d.cat == 'washer' then washers[#washers + 1] = washerView(f, e) end
        if d.cat == 'cooling' then coolTotal = coolTotal + 1 end
        equip[#equip + 1] = { id = id, item = e.item, name = e.name, cond = math.floor(e.cond), on = e.on, broken = e.broken, busy = e.batch ~= nil or e.service ~= nil, refund = R.refund(f, e), hist = e.hist, forecast = d.cat == 'washer' and R.forecast(f, e) or nil }
    end
    table.sort(washers, function(a, b) return a.id < b.id end)
    table.sort(equip, function(a, b) return a.id < b.id end)
    local members, count = {}, {}
    for mcid, m in pairs(f.members) do
        members[#members + 1] = { cid = mcid, name = m.name, role = m.role, perms = m.perms, online = Bridge.getSourceByIdentifier(mcid) ~= nil }
        count[m.role] = (count[m.role] or 0) + 1
    end
    table.sort(members, function(a, b) return a.name < b.name end)
    local perms = {}
    for _, p in ipairs(C.Perms) do perms[p.id] = not readOnly and Ops.can(f, cid, p.id) end
    local inWash, tray = 0, 0
    for _, w in ipairs(washers) do if w.batch then inWash = inWash + w.batch.amount end end
    for _, t in ipairs(f.tray) do tray = tray + t.clean end
    local bills = R.bills(f)
    return {
        id = f.id, label = f.label, shell = f.shell, shellLabel = Config.Shells[f.shell].label, now = now(), readOnly = readOnly or false, version = GetResourceMetadata(NZ.Resource, 'version', 0), framework = Bridge.framework,
        me = { name = Bridge.getName(src), role = Ops.role(f, cid) or 'guest', perms = perms, bank = Bridge.getAccount(src, O.account) }, owner = f.ownerName, isOwner = f.owner == cid,
        wallet = f.wallet, walletMax = O.walletMax, tier = R.skill(f, 'facility'), rep = f.rep, ready = R.ready(f), skills = f.skills,
        power = { supply = supply, draw = draw, gens = gens, ok = f.powered ~= false }, temp = NZ.round(f.temp, 1), climate = { gain = NZ.round(gain, 2), cool = NZ.round(cool, 2), on = coolers, total = coolTotal },
        noise = NZ.round(R.noise(f), 1), evidence = NZ.round(f.evidence, 1), dirty = f.dirty, dirtyTotal = R.dirty(f), clean = f.clean, tray = f.tray, trayTotal = tray, inWash = inWash, room = R.room(f), bills = bills,
        washers = washers, equip = equip, stock = f.stock, fittings = f.fittings, orders = f.orders, members = members, coverage = count, ownerOnline = f.owner and Bridge.getSourceByIdentifier(f.owner) ~= nil,
        log = f.log, stats = f.stats, recipes = f.recipes, offers = Ops.offers and Ops.offers(f) or {}, contract = f.contract, motion = f.motion, flagged = f.flagged, purgeAt = f.purgeAt, guide = Ops.guideStep(f),
        packLimit = R.skill(f, 'packing'), queueMax = R.skill(f, 'automation'), queueTemp = O.queueTemp + R.fx(f, 'qtemp'), presetMax = O.maxPresets + R.fx(f, 'presets'), cooling = 1 + R.fx(f, 'cool'),
    }
end

--- Tell everybody inside what changed. The full pages only go to people who have them open.
function Ops.sync(f, quiet)
    f.unsaved = true
    if quiet then return end
    local world
    for src in pairs(f.inside) do
        world = world or Ops.world(f)
        local s = Ops.sessions[src]
        TriggerClientEvent('nzmw:ops:world', src, world, Ops.role(f, s and s.cid) and Ops.guideStep(f) or nil)
        if s and s.open then TriggerClientEvent('nzmw:ops:view', src, Ops.view(f, src)) end
    end
    for src, s in pairs(Ops.sessions) do if s.remote == f.id then TriggerClientEvent('nzmw:ops:view', src, Ops.view(f, src, true)) end end
end

---------------------------------------------------------------------------------------------------
-- requests
---------------------------------------------------------------------------------------------------
--- where: 'any' (no facility needed) | 'inside' | 'laptop' (sitting at it)    perm: see Catalog.Perms, or 'owner'
function Ops.on(name, opts, fn) Ops.handlers[name] = { opts = opts, fn = fn } end

local rate = {}
local function tooFast(src)
    local r, t = rate[src], GetGameTimer()
    if not r or t - r.t > 2000 then rate[src] = { t = t, n = 1 } return false end
    r.n = r.n + 1
    return r.n > 24
end

local function fail(msg) return { ok = false, err = msg } end

function Ops.call(src, name, a)
    local h = Ops.handlers[name]
    if not h or not Ops.ready then return fail('Not available right now.') end
    if tooFast(src) then return fail('One thing at a time.') end
    local cid = Bridge.getIdentifier(src)
    if not cid then return fail('Your character is not loaded.') end
    local ctx, o = { src = src, cid = cid, name = Bridge.getName(src) }, h.opts
    if o.where ~= 'any' then
        local f = Ops.inside(src)
        if not f then return fail('You have to be inside the facility.') end
        ctx.f, ctx.role = f, Ops.role(f, cid)
        if not o.guest and not ctx.role then return fail('You are not part of this team.') end
        if o.where == 'laptop' and not (Ops.sessions[src] and Ops.sessions[src].open) then return fail('Use the laptop for that.') end
        if o.perm == 'owner' then if ctx.role ~= 'owner' then return fail('Only the owner can do that.') end
        elseif o.perm and not Ops.can(f, cid, o.perm) then return fail('Your role does not cover that.') end
    end
    if o.admin and not Ops.isAdmin(src) then return fail('Admins only.') end
    local good, ok, data = pcall(h.fn, ctx, type(a) == 'table' and a or {})
    if not good then print(('^1[%s] %s: %s^7'):format(NZ.Resource, name, ok)) return fail('Something went wrong.') end
    if not ok then return fail(data or 'That did not work.') end
    return { ok = true, data = ok ~= true and ok or data }
end

lib.callback.register('nzmw:ops', function(src, name, a) return Ops.call(src, name, a) end)

---------------------------------------------------------------------------------------------------
-- the door
---------------------------------------------------------------------------------------------------
local moving = {}

function Ops.atDoor(src, f)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or GetPlayerRoutingBucket(src) ~= 0 then return false end
    local p, e = GetEntityCoords(ped), f.entrance
    return ((p.x - e.x) ^ 2 + (p.y - e.y) ^ 2) ^ 0.5 <= O.distance.door and math.abs(p.z - e.z) < 3.0
end

function Ops.publicList()
    local out = {}
    for id, f in pairs(Ops.list) do out[#out + 1] = { id = id, label = f.label, entrance = f.entrance, sale = f.owner == nil, shell = f.shell } end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end
function Ops.broadcast(src) TriggerClientEvent('nzmw:ops:doors', src or -1, Ops.publicList()) end

Ops.on('doors', { where = 'any' }, function(ctx) return { doors = Ops.publicList(), admin = Ops.isAdmin(ctx.src) } end)

local function owned(cid) local n = 0 for _, f in pairs(Ops.list) do if f.owner == cid then n = n + 1 end end return n end

Ops.on('door', { where = 'any' }, function(ctx, a)
    local f = Ops.list[tonumber(a.id)]
    if not f or not Ops.atDoor(ctx.src, f) then return false, 'You are too far away.' end
    local s = Config.Shells[f.shell]
    return { id = f.id, label = f.label, shell = f.shell, shellLabel = s.label, size = { s.size.w, s.size.d }, price = f.price, sale = f.owner == nil, ownerName = f.ownerName, role = Ops.role(f, ctx.cid),
        bank = Bridge.getAccount(ctx.src, O.account), canBuy = owned(ctx.cid) < O.maxOwned, police = NZ.isPoliceJob(Bridge.getJob(ctx.src)), flagged = f.flagged and now() - f.flagged < O.noise.flagMinutes * 60 or false }
end)

function Ops.enter(src, f, how)
    local cid = Bridge.getIdentifier(src)
    moving[src] = now()
    local bucket = Ops.bucket(f)
    SetRoutingBucketPopulationEnabled(bucket, false)
    SetPlayerRoutingBucket(src, bucket)
    f.inside[src] = how or true
    Ops.sessions[src] = { id = f.id, cid = cid }
    return { id = f.id, shell = f.shell, label = f.label, role = Ops.role(f, cid), how = how, back = f.entrance, world = Ops.world(f), guide = Ops.role(f, cid) and Ops.guideStep(f) or nil }
end

--- Forget the player. back = also send them to the street
function Ops.exit(src, back)
    local f = Ops.inside(src)
    if Ops.onExit then Ops.onExit(src, f) end
    if f then f.inside[src] = nil end
    Ops.sessions[src] = nil
    moving[src] = now()
    if GetPlayerRoutingBucket(src) ~= 0 then SetPlayerRoutingBucket(src, 0) end
    if back and f then TriggerClientEvent('nzmw:ops:out', src, f.entrance) end
    return f
end

Ops.on('enter', { where = 'any' }, function(ctx, a)
    local f = Ops.list[tonumber(a.id)]
    if not f or not Ops.atDoor(ctx.src, f) then return false, 'You are too far away.' end
    if not Ops.role(f, ctx.cid) then return false, 'You do not have access to this place.' end
    return Ops.enter(ctx.src, f)
end)

Ops.on('leave', { where = 'inside', guest = true }, function(ctx)
    local f = Ops.exit(ctx.src)
    return { back = f and f.entrance }
end)

local buying = {}
Ops.on('buyFacility', { where = 'any' }, function(ctx, a)
    local f = Ops.list[tonumber(a.id)]
    if not f or not Ops.atDoor(ctx.src, f) then return false, 'You are too far away.' end
    if f.owner or buying[f.id] then return false, 'This place is already taken.' end
    if owned(ctx.cid) >= O.maxOwned then return false, 'You already own a facility.' end
    if Bridge.getAccount(ctx.src, O.account) < f.price then return false, ('You need %s in the bank.'):format(NZ.money(f.price)) end
    buying[f.id] = true
    local paid = Bridge.removeAccount(ctx.src, O.account, f.price, 'facility')
    buying[f.id] = nil
    if not paid then return false, 'The payment failed.' end
    Ops.reset(f)
    f.owner, f.ownerName = ctx.cid, ctx.name
    Ops.log(f, 'team', 'Facility bought', ctx.name, nil, ctx.name)
    if not Inv.add(ctx.src, O.laptopItem, 1, { facility = f.id, description = f.label }) then f.guide.owed = true end
    Ops.save(f)
    Ops.broadcast()
    Bridge.log('Facility bought', { { 'Player', ctx.name }, { 'Facility', f.label }, { 'Price', NZ.money(f.price) } })
    return { id = f.id }
end)

--- Back to the market. Everything inside is gone, so the wallet and stored clean cash go to the owner first.
Ops.on('facility:sell', { where = 'laptop', perm = 'owner' }, function(ctx)
    local f = ctx.f
    for _, e in pairs(f.equip) do if e.batch then return false, 'Wait until every washer is empty.' end end
    if f.contract then return false, 'Finish or drop the contract first.' end
    local pay = math.floor(f.price * O.resell) + f.wallet + f.clean
    for _, t in ipairs(f.tray) do pay = pay + t.clean end
    for _, e in pairs(f.equip) do pay = pay + R.refund(f, e) end
    f.owner, f.ownerName = nil, ''
    local people = {}
    for s in pairs(f.inside) do people[#people + 1] = s end
    for _, s in ipairs(people) do Ops.exit(s, true) end
    Ops.reset(f)
    Ops.save(f)
    Bridge.addMoney(ctx.src, O.account, pay, 'facility sold')
    Ops.broadcast()
    Bridge.log('Facility sold', { { 'Player', ctx.name }, { 'Facility', f.label }, { 'Paid out', NZ.money(pay) } })
    return { paid = pay }
end)

AddEventHandler('playerDropped', function()
    local src = source
    local f = Ops.inside(src)
    if Ops.onExit then Ops.onExit(src, f) end
    if f then f.inside[src] = nil end
    Ops.sessions[src], moving[src], rate[src] = nil, nil, nil
end)

-- Nobody stays in the bucket of a facility outside its room (respawn, teleport), or in the room without the bucket.
CreateThread(function()
    while true do
        Wait(5000)
        for _, sid in ipairs(GetPlayers()) do
            local src = tonumber(sid)
            local ped, f = GetPlayerPed(src), Ops.inside(src)
            if f and ped ~= 0 and now() - (moving[src] or 0) > 15 and not (Ops.sessions[src] or {}).camera then
                local x, y, z = Ops.at(src)
                if (x * x + y * y + z * z) ^ 0.5 > 60.0 then
                    Ops.exit(src)
                    TriggerClientEvent('nzmw:ops:out', src, nil)
                end
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= NZ.Resource then return end
    for _, f in pairs(Ops.list) do if f.unsaved then Ops.save(f) end end
    for _, sid in ipairs(GetPlayers()) do if Ops.inside(tonumber(sid)) then SetPlayerRoutingBucket(tonumber(sid), 0) end end
end)

function Ops.start()
    if not O.enabled then return end
    for _, row in ipairs(MySQL.query.await('SELECT * FROM nzmw_ops') or {}) do Ops.load(row) end
    for _, row in ipairs(MySQL.query.await('SELECT * FROM nzmw_crates') or {}) do
        local ok, d = pcall(json.decode, row.data)
        Ops.crates[row.serial] = { item = row.item, cond = ok and d.cond or 100, hist = ok and d.hist or nil }
    end
    for _, row in ipairs(MySQL.query.await('SELECT serial, amount FROM nzmw_bricks') or {}) do Ops.bricks[row.serial] = row.amount end
    if not next(Ops.list) and GetResourceKvpInt('nzmw_ops_seeded') == 0 then
        for _, s in ipairs(O.starters) do Ops.insert(s.label, s.shell, s.price, s.entrance) end
        SetResourceKvpInt('nzmw_ops_seeded', 1)
    end
    Ops.ready = true
    Ops.broadcast()
end
