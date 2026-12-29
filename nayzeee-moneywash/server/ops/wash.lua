--[[ Facilities: storage, washers, batch queue, and the clock that drives power, heat, wear and police calls ]]

local O, R, C = Config.Ops, OpsRules, Catalog
local now = os.time

---------------------------------------------------------------------------------------------------
-- dirty cash in the storage: good, dyed and torn bills
---------------------------------------------------------------------------------------------------
--- Takes `amount` in the same mix the storage has
local function draw(f, amount)
    local total, out, left = R.dirty(f), { good = 0, dyed = 0, torn = 0 }, amount
    for _, k in ipairs({ 'dyed', 'torn' }) do
        out[k] = math.min(f.dirty[k], math.floor(amount * f.dirty[k] / total))
        left = left - out[k]
    end
    out.good = math.min(f.dirty.good, left)
    left = left - out.good
    for _, k in ipairs({ 'torn', 'dyed' }) do
        local more = math.min(left, f.dirty[k] - out[k])
        out[k], left = out[k] + more, left - more
    end
    for k, v in pairs(out) do f.dirty[k] = f.dirty[k] - v end
    return out
end

Ops.on('store:open', { where = 'inside', perm = 'storage' }, function(ctx)
    if not Ops.nearCat(ctx.src, ctx.f, 'storage') then return false, 'Stand at the storage.' end
    local f = ctx.f
    return { sources = Stations.dirtySources(ctx.src), dirty = f.dirty, dirtyTotal = R.dirty(f), clean = f.clean, room = R.room(f), used = R.used(f), label = f.label }
end)

Ops.on('store:deposit', { where = 'inside', perm = 'storage' }, function(ctx, a)
    local f, amount = ctx.f, Ops.int(a.amount, 1, 1e9)
    if not Ops.nearCat(ctx.src, f, 'storage') then return false, 'Stand at the storage.' end
    if not amount then return false, 'Enter an amount.' end
    if R.used(f) + amount > R.room(f) then return false, 'Storage is full.' end
    if not Stations.takeDirty(ctx.src, a.source, amount) then return false, 'You do not have that much.' end
    local mix = O.bills[a.source] or O.bills.default
    local dyed = math.floor(amount * mix.dyed * (0.6 + math.random() * 0.8))
    local torn = math.floor(amount * mix.torn * (0.6 + math.random() * 0.8))
    f.dirty.dyed, f.dirty.torn, f.dirty.good = f.dirty.dyed + dyed, f.dirty.torn + torn, f.dirty.good + amount - dyed - torn
    f.guide.deposit, f.cashKey = true, a.source
    Ops.log(f, 'wash', 'Dirty cash deposited', NZ.money(amount), nil, ctx.name)
    Ops.sync(f)
    return { amount = amount, dyed = dyed, torn = torn }
end)

Ops.on('store:withdraw', { where = 'inside', perm = 'storage' }, function(ctx, a)
    local f, amount = ctx.f, Ops.int(a.amount, 1, 1e9)
    if not Ops.nearCat(ctx.src, f, 'storage') then return false, 'Stand at the storage.' end
    if not amount or amount > R.dirty(f) then return false, 'There is not that much in the storage.' end
    if not Stations.giveDirty(ctx.src, amount, f.cashKey) then return false, 'You can not carry that.' end
    draw(f, amount)
    Ops.log(f, 'wash', 'Dirty cash taken out', NZ.money(amount), nil, ctx.name)
    Ops.sync(f)
    return { amount = amount }
end)

Ops.on('store:collect', { where = 'inside', perm = 'storage' }, function(ctx, a)
    local f = ctx.f
    local amount = Ops.int(a.amount or f.clean, 1, 1e9)
    if not Ops.nearCat(ctx.src, f, 'storage') then return false, 'Stand at the storage.' end
    if not amount or amount > f.clean then return false, 'No clean cash is ready.' end
    if not Bridge.addMoney(ctx.src, O.payout, amount, 'facility') then return false, 'You can not carry that.' end
    f.clean = f.clean - amount
    f.guide.payout = true
    Ops.log(f, 'money', 'Clean cash collected', ctx.name, -amount, ctx.name)
    Bridge.log('Clean cash collected', { { 'Player', ctx.name }, { 'Facility', f.label }, { 'Amount', NZ.money(amount) } })
    Ops.sync(f)
    return { amount = amount }
end)

---------------------------------------------------------------------------------------------------
-- washers
---------------------------------------------------------------------------------------------------
local function washer(f, id)
    local e = f.equip[tonumber(id)]
    return e and C.Items[e.item].cat == 'washer' and e or nil
end

--- Why the washer can not start right now, or nil
local function blocked(f, e)
    if e.broken then return 'This washer needs a repair.' end
    if e.cond < O.lockout then return ('Condition is below %d%%. Service it first.'):format(O.lockout) end
    if e.service then return 'Somebody is working on it.' end
    if not e.on then return 'The washer is switched off.' end
    local supply, use = R.power(f)
    if use + R.watts(f, e.item) - 5 > supply then return 'Not enough power. Add a generator or switch something off.' end
    if f.temp >= O.faultTemp then return 'The room is too hot.' end
end

local function begin(f, e, method, amount, who)
    local bills = R.bills(f)
    local q = R.quote(f, e, method, e.drum and e.drum.kind, bills)
    if amount > q.max or amount < O.minLoad then return nil, ('This method takes %s to %s.'):format(NZ.money(O.minLoad), NZ.money(q.max)) end
    if amount > R.dirty(f) then return nil, 'There is not that much in the storage.' end
    local why = blocked(f, e)
    if why then return nil, why end
    draw(f, amount)
    local t = now()
    e.batch = { amount = amount, method = method, yield = q.yield, expect = R.clean(amount, q.yield), time = q.time, heat = q.heat, wear = q.wear, start = t, endsAt = t + q.time, by = who, bad = math.floor(R.clean(amount, q.yield) * (bills.dyed + bills.torn) * O.counter.badShare * (1 - R.fx(f, 'bad'))),
        faultLeft = math.random() < R.fault(f, e, bills) and math.floor(q.time * (0.1 + math.random() * 0.6)) or nil }
    if e.drum then
        e.drum.left = e.drum.left - 1
        if e.drum.left <= 0 then e.drum = nil end
    end
    f.guide.wash = true
    return e.batch
end

Ops.on('washer:open', { where = 'inside', perm = 'wash' }, function(ctx, a)
    local f, e = ctx.f, washer(ctx.f, a.id)
    if not e then return false, 'That washer is gone.' end
    if not Ops.near(ctx.src, e) then return false, 'You are too far away.' end
    local bills, methods = R.bills(f), {}
    for i, m in ipairs(C.MethodOrder) do
        local q = R.quote(f, e, m, e.drum and e.drum.kind, bills)
        methods[i] = { id = m, label = C.Methods[m].label, max = q.max, yield = q.yield, time = q.time, heat = NZ.round(q.heat, 1) }
    end
    return { id = e.id, name = e.name, item = e.item, label = f.label, cond = math.floor(e.cond), on = e.on, broken = e.broken, batch = e.batch, drum = e.drum, stock = f.stock, bills = bills, methods = methods, min = O.minLoad,
        input = R.dirty(f), cap = R.quote(f, e, 'bulk').cap, temp = NZ.round(f.temp, 1), why = blocked(f, e), now = now(), forecast = R.forecast(f, e) }
end)

Ops.on('washer:start', { where = 'inside', perm = 'wash' }, function(ctx, a)
    local f, e = ctx.f, washer(ctx.f, a.id)
    if not e or not Ops.near(ctx.src, e) then return false, 'You are too far away.' end
    if e.batch then return false, 'There is already a load in the drum.' end
    if not C.Methods[a.method] then return false, 'Pick a wash method.' end
    local b, why = begin(f, e, a.method, Ops.int(a.amount, 0, O.maxLoad) or 0, ctx.name)
    if not b then return false, why end
    Ops.sync(f)
    return { endsAt = b.endsAt, expect = b.expect }
end)

local function empty(f, e)
    local b = e.batch
    e.batch = nil
    f.tray[#f.tray + 1] = { clean = b.clean, amount = b.amount, bad = math.min(b.clean, b.bad or 0), from = e.name, at = now() }
    return b
end

Ops.on('washer:collect', { where = 'inside', perm = 'wash' }, function(ctx, a)
    local f, e = ctx.f, washer(ctx.f, a.id)
    if not e or not Ops.near(ctx.src, e) then return false, 'You are too far away.' end
    if not e.batch or not e.batch.done then return false, 'The cycle is not finished.' end
    local b = empty(f, e)
    Ops.sync(f)
    return { clean = b.clean }
end)

Ops.on('washer:abort', { where = 'laptop', perm = 'wash' }, function(ctx, a)
    local f, e = ctx.f, washer(ctx.f, a.id)
    if not e or not e.batch or e.batch.done then return false, 'There is nothing running.' end
    local back = math.floor(e.batch.amount * 0.9)
    e.batch = nil
    f.dirty.good = f.dirty.good + math.min(back, math.max(0, R.room(f) - R.used(f)))
    Ops.log(f, 'wash', 'Cycle cancelled', ('%s · %s back in storage'):format(e.name, NZ.money(back)), nil, ctx.name)
    Ops.sync(f)
    return { back = back }
end)

Ops.on('washer:plumb', { where = 'inside', perm = 'wash' }, function(ctx, a)
    local f, e, s = ctx.f, washer(ctx.f, a.id), C.Supplies[a.kind]
    if not e or not s or s.kind ~= 'detergent' then return false, 'Pick a detergent.' end
    local ses = Ops.sessions[ctx.src]
    if not (ses and ses.open) and not Ops.near(ctx.src, e) then return false, 'You are too far away.' end
    if (f.stock[a.kind] or 0) < 1 then return false, 'None in stock. Order it under Supply.' end
    if e.drum and e.drum.kind == a.kind then return false, 'That drum is already connected.' end
    if e.drum and e.drum.left == e.drum.full then f.stock[e.drum.kind] = (f.stock[e.drum.kind] or 0) + 1 end -- untouched drums go back on the shelf
    f.stock[a.kind] = f.stock[a.kind] - 1
    e.drum = { kind = a.kind, left = R.dose(f), full = R.dose(f) }
    Ops.sync(f)
    return true
end)

---------------------------------------------------------------------------------------------------
-- recipes and the queue
---------------------------------------------------------------------------------------------------
Ops.on('recipe:save', { where = 'laptop', perm = 'wash' }, function(ctx, a)
    local f = ctx.f
    local name, split = Ops.text(a.name, 24), Ops.int(a.split, 10, 100)
    if not name or not split or not C.Methods[a.method] then return false, 'Give the recipe a name and a method.' end
    if a.detergent and (not C.Supplies[a.detergent] or C.Supplies[a.detergent].kind ~= 'detergent') then return false, 'Pick a detergent.' end
    local limit = O.maxPresets + R.fx(f, 'presets')
    if #f.recipes >= limit then return false, ('%d presets at most.'):format(limit) end
    f.recipes[#f.recipes + 1] = { id = Ops.serial('R'), name = name, method = a.method, detergent = a.detergent, split = split }
    Ops.sync(f)
    return true
end)
Ops.on('recipe:delete', { where = 'laptop', perm = 'wash' }, function(ctx, a)
    local f = ctx.f
    for i, r in ipairs(f.recipes) do if r.id == a.id then table.remove(f.recipes, i) break end end
    for _, l in pairs(f.queue) do for i = #l, 1, -1 do if l[i] == a.id then table.remove(l, i) end end end
    Ops.sync(f)
    return true
end)
Ops.on('queue:add', { where = 'laptop', perm = 'wash' }, function(ctx, a)
    local f, e = ctx.f, washer(ctx.f, a.id)
    local most, found = R.skill(f, 'automation'), false
    for _, r in ipairs(f.recipes) do if r.id == a.recipe then found = true end end
    if not e or not found then return false, 'Pick a washer and a recipe.' end
    if most == 0 then return false, 'Unlock Queued Loads under Skills first.' end
    local l = f.queue[e.id] or {}
    if #l >= most then return false, ('%d loads at most.'):format(most) end
    l[#l + 1] = a.recipe
    f.queue[e.id] = l
    Ops.step(f, 0)
    Ops.sync(f)
    return true
end)
Ops.on('queue:clear', { where = 'laptop', perm = 'wash' }, function(ctx, a)
    ctx.f.queue[tonumber(a.id) or 0] = nil
    Ops.sync(ctx.f)
    return true
end)

--- Starts the next queued load once the drum is empty, the room has cooled down and there is enough cash
local function feed(f, e)
    local l = f.queue[e.id]
    if not l or #l == 0 or (e.batch and not e.batch.done) then return false end
    if f.temp >= O.queueTemp + R.fx(f, 'qtemp') or blocked(f, e) then return false end
    local r
    for _, x in ipairs(f.recipes) do if x.id == l[1] then r = x end end
    if not r then table.remove(l, 1) return true end
    if r.detergent and (not e.drum or e.drum.kind ~= r.detergent) and (f.stock[r.detergent] or 0) > 0 then
        f.stock[r.detergent] = f.stock[r.detergent] - 1
        e.drum = { kind = r.detergent, left = R.dose(f), full = R.dose(f) }
    end
    local q = R.quote(f, e, r.method, e.drum and e.drum.kind, R.bills(f))
    local amount = math.min(math.floor(q.max * r.split / 100), R.dirty(f))
    if amount < O.minLoad then return false end
    if e.batch then empty(f, e) end
    if not begin(f, e, r.method, amount, 'Queue') then return false end
    table.remove(l, 1)
    Ops.log(f, 'wash', 'Queued load started', ('%s · %s'):format(e.name, r.name))
    return true
end

---------------------------------------------------------------------------------------------------
-- the clock
---------------------------------------------------------------------------------------------------
local function finish(f, e)
    local b = e.batch
    b.done, b.clean, b.left = true, b.expect, nil
    e.cond = math.max(0, e.cond - b.wear)
    local h = e.hist
    h.cycles, h.money, h.wear = h.cycles + 1, h.money + b.amount, NZ.round((h.wear or 0) + b.wear, 2)
    f.stats.batches, f.stats.washed, f.stats.clean = f.stats.batches + 1, f.stats.washed + b.amount, f.stats.clean + b.clean
    f.evidence = math.min(100, f.evidence + b.amount / 10000 * O.evidence.per10k * (1 - R.fx(f, 'evid')))
    f.rep = f.rep + 1
    Ops.log(f, 'wash', C.Methods[b.method].label .. ' finished', ('%s in · %s out · %d%% yield'):format(NZ.money(b.amount), NZ.money(b.clean), math.floor(b.yield * 100 + 0.5)), nil, b.by)
    Ops.tell(f, 'Cycle finished', ('%s has %s ready to count.'):format(e.name, NZ.money(b.clean)), 'success')
    if R.fx(f, 'unload') > 0 then empty(f, e) end
end

local function breakDown(f, e, why)
    e.broken = true
    e.hist.faults = e.hist.faults + 1
    if e.batch and not e.batch.done then e.batch.expect = math.floor(e.batch.expect * 0.9) end
    Ops.log(f, 'repair', 'Machine fault', ('%s · %s'):format(e.name, why))
    Ops.tell(f, 'Machine fault', ('%s stopped: %s.'):format(e.name, why), 'warning', 8000)
end

--- One step of the simulation. dt in seconds; 0 = only bring the states in line.
--- Returns true when something changed that people have to see.
function Ops.step(f, dt)
    local changed, t = false, now()
    local supply, use = R.power(f)
    local powered = use <= supply
    if powered ~= (f.powered ~= false) then
        f.powered, changed = powered, true
        if not powered then
            for _, e in pairs(f.equip) do
                if e.batch and not e.batch.done and e.on and R.works(e) then
                    e.cond = math.max(0, e.cond - 2)
                    if math.random() < 0.06 then breakDown(f, e, 'power surge') end
                end
            end
            Ops.tell(f, 'Power tripped', 'The generators can not carry the load. Every washer is on hold.', 'warning', 8000)
        end
    end
    for _, e in pairs(f.equip) do
        local b = e.batch
        if b and not b.done then
            if e.cond < O.lockout and not e.broken then breakDown(f, e, 'worn out') changed = true end
            local live = e.on and powered and R.works(e)
            if live and b.left then b.endsAt, b.left, changed = t + b.left, nil, true
            elseif not live and not b.left then b.left, changed = math.max(0, b.endsAt - t), true end
            if live then
                if b.faultLeft and b.endsAt - t <= b.faultLeft then
                    b.faultLeft, b.left, changed = nil, math.max(0, b.endsAt - t), true
                    breakDown(f, e, 'motor fault')
                elseif t >= b.endsAt then finish(f, e) changed = true end
            end
        end
    end
    if dt > 0 then
        local gain, cool = R.climate(f, powered)
        local was = f.temp
        f.temp = math.max(O.ambient, math.min(O.maxTemp, f.temp + (gain - cool - (f.temp - O.ambient) * O.naturalLoss * (1 + R.fx(f, 'loss'))) * dt / 60))
        if math.floor(was * 2) ~= math.floor(f.temp * 2) then changed = true end
        if was < O.hotTemp and f.temp >= O.hotTemp then Ops.tell(f, 'Room is hot', 'Yield drops and machines wear twice as fast. Add cooling.', 'warning', 8000) end
        if f.temp >= O.faultTemp then
            for _, e in pairs(f.equip) do if e.batch and not e.batch.done and R.works(e) and math.random() < 0.15 * dt / 60 then breakDown(f, e, 'overheated') changed = true end end
        end
        f.evidence = math.max(0, f.evidence - O.evidence.fadePerMinute * (1 + R.fx(f, 'fade')) * dt / 60)
        for _, e in pairs(f.equip) do if e.on and e.cond > 0 and C.Items[e.item].cat == 'generator' and use > 0 then e.cond = math.max(0, e.cond - 0.12 * dt / 60) end end
    end
    for _, e in pairs(f.equip) do if C.Items[e.item].cat == 'washer' and feed(f, e) then changed = true end end
    return changed
end

CreateThread(function()
    local beat = 0
    while true do
        Wait(O.tick * 1000)
        beat = beat + 1
        for _, f in pairs(Ops.list) do
            if f.owner then
                local ok, changed = pcall(Ops.step, f, O.tick)
                if not ok then print(('^1[%s] %s: %s^7'):format(NZ.Resource, f.label, changed)) end
                if Ops.watch(f, beat * O.tick) then changed = true end
                if changed == true then Ops.sync(f) end
                if f.unsaved then Ops.save(f) end
            end
        end
    end
end)
