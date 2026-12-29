--[[ Facilities: work with the hands. Repairs, counting, screening, wrapping, contracts ]]

local O, R, C = Config.Ops, OpsRules, Catalog
local now = os.time

---------------------------------------------------------------------------------------------------
-- repair: eleven steps, each one confirmed in order
---------------------------------------------------------------------------------------------------
local function servicing(ctx, id)
    local e = ctx.f.equip[tonumber(id)]
    if not e or not e.service or e.service.src ~= ctx.src then return nil end
    return e
end

local function endService(f, e)
    if e.service and e.service.wasOn then e.on = true end
    e.service = nil
end

Ops.on('service:start', { where = 'inside', perm = 'service' }, function(ctx, a)
    local f, e = ctx.f, ctx.f.equip[tonumber(a.id)]
    if not e then return false, 'That machine is gone.' end
    if not Ops.near(ctx.src, e) then return false, 'You are too far away.' end
    if e.service then return false, 'Somebody is already working on it.' end
    if e.batch and not e.batch.done and not e.broken then return false, 'Wait until the cycle is finished.' end
    if e.cond >= 95 and not e.broken then return false, 'It does not need a repair.' end
    if (f.stock.parts or 0) < 1 and Inv.count(ctx.src, O.partsItem) < 1 then return false, 'You need a Machine Parts Kit.' end
    e.service = { src = ctx.src, step = 0, at = GetGameTimer(), start = GetGameTimer(), wasOn = e.on }
    e.on = false
    Ops.step(f, 0)
    Ops.sync(f)
    local gain = O.repair.gain
    for _, x in pairs(f.equip) do if C.Items[x.item].cat == 'maintenance' then gain = gain + O.repair.bench break end end
    return { name = e.name, item = e.item, cond = math.floor(e.cond), gain = gain, steps = #C.Repair, session = O.repair.session }
end)

Ops.on('service:step', { where = 'inside', perm = 'service' }, function(ctx, a)
    local e = servicing(ctx, a.id)
    if not e then return false, 'The repair was interrupted.' end
    local s, t = e.service, GetGameTimer()
    if tonumber(a.n) ~= s.step + 1 or t - s.at < O.repair.minStep * 1000 then return false, 'One step after the other.' end
    if t - s.start > O.repair.session * 1000 or not Ops.near(ctx.src, e) then endService(ctx.f, e) Ops.sync(ctx.f) return false, 'The repair was interrupted.' end
    s.step, s.at = s.step + 1, t
    if s.step < #C.Repair then return { step = s.step } end
    -- done: use the kit, book the motor
    local f = ctx.f
    if (f.stock.parts or 0) > 0 then f.stock.parts = f.stock.parts - 1
    elseif not Inv.remove(ctx.src, O.partsItem, 1) then endService(f, e) Ops.sync(f) return false, 'The parts kit is gone.' end
    local gain = O.repair.gain
    for _, x in pairs(f.equip) do if C.Items[x.item].cat == 'maintenance' then gain = gain + O.repair.bench break end end
    e.cond, e.broken = math.min(100, e.cond + gain), nil
    table.insert(e.hist.swaps, 1, { at = now(), by = ctx.name, cond = math.floor(e.cond) })
    while #e.hist.swaps > 6 do e.hist.swaps[#e.hist.swaps] = nil end
    endService(f, e)
    Ops.log(f, 'repair', 'Machine repaired', ('%s · now %d%%'):format(e.name, math.floor(e.cond)), nil, ctx.name)
    Ops.step(f, 0)
    Ops.sync(f)
    return { step = s.step, done = true, cond = math.floor(e.cond) }
end)

Ops.on('service:cancel', { where = 'inside', guest = true }, function(ctx)
    for _, e in pairs(ctx.f.equip) do if e.service and e.service.src == ctx.src then endService(ctx.f, e) end end
    Ops.sync(ctx.f)
    return true
end)

---------------------------------------------------------------------------------------------------
-- the packing table: one job at a time per person
---------------------------------------------------------------------------------------------------
local jobs = {}

local function trayTotal(f) local n = 0 for _, t in ipairs(f.tray) do n = n + t.clean end return n end

--- The table in reach, or why it can not be used
local function tableAt(ctx)
    for _, e in pairs(ctx.f.equip) do
        if C.Items[e.item].cat == 'packing' and Ops.near(ctx.src, e) then
            if e.service then return nil, 'Somebody is working on it.' end
            if not R.works(e) then return nil, 'The packing table needs a repair first.' end
            return e
        end
    end
    return nil, 'Stand at the packing table.'
end

--- Starts a job. The result is worked out again when it ends, so nothing can be used twice.
local function start(ctx, kind, amount, ms, extra)
    jobs[ctx.src] = { kind = kind, f = ctx.f.id, amount = amount, ms = ms, at = GetGameTimer(), mode = extra and extra.mode, batch = extra and extra.batch }
    local r = extra or {}
    r.kind, r.amount, r.ms = kind, amount, ms
    return r
end
local function finish(ctx, kind)
    local j = jobs[ctx.src]
    jobs[ctx.src] = nil
    if not j or j.kind ~= kind or j.f ~= ctx.f.id then return nil, 'You were interrupted.' end
    if GetGameTimer() - j.at < j.ms * 0.9 then return nil, 'Not so fast.' end
    if not Ops.nearCat(ctx.src, ctx.f, 'packing') then return nil, 'Stay at the packing table.' end
    return j
end

Ops.on('table:open', { where = 'inside', perm = 'storage' }, function(ctx)
    local f = ctx.f
    local e, why = tableAt(ctx)
    if not e then return false, why end
    return { label = f.label, tray = trayTotal(f), batches = #f.tray, dirty = f.dirty, clean = f.clean, room = R.room(f), used = R.used(f), limit = R.skill(f, 'packing'), bricks = O.bricks, contract = f.contract, now = now(), cond = math.floor(e.cond) }
end)

--- Takes `amount` off the tray, oldest first. Returns how much of it is bad. dry = only look
local function take(f, amount, dry)
    local left, bad, damp = amount, 0, false
    for i = 1, #f.tray do
        local t = f.tray[i]
        if left <= 0 then break end
        local n = math.min(left, t.clean)
        local b = t.clean > 0 and math.floor((t.bad or 0) * n / t.clean) or 0
        bad, left = bad + b, left - n
        if now() - (t.at or 0) < O.counter.damp then damp = true end
        if not dry then t.clean, t.bad = t.clean - n, (t.bad or 0) - b end
    end
    if not dry then for i = #f.tray, 1, -1 do if f.tray[i].clean <= 0 then table.remove(f.tray, i) end end end
    return bad, damp
end

--- START on the keypad. a.mode = mix | cnt | sort, a.batch = notes per strap (0 = off)
Ops.on('count:start', { where = 'inside', perm = 'storage' }, function(ctx, a)
    local f, K = ctx.f, O.counter
    local e, why = tableAt(ctx)
    if not e then return false, why end
    local mode, batch = C.Counter.modes[a.mode or 'mix'], 0
    if not mode then return false, 'Pick a mode.' end
    for _, n in ipairs(C.Counter.batches) do if n == tonumber(a.batch) then batch = n end end
    local amount = math.min(trayTotal(f), R.skill(f, 'packing'))
    if amount < 1 then return false, 'There is nothing to count.' end
    if R.used(f) + amount > R.room(f) then return false, 'Storage is full. Make room first.' end
    local bad, damp = take(f, amount, true)
    local pieces = math.ceil(amount / 100)
    local ms = math.floor(math.max(K.minMs, math.min(K.maxMs, pieces / mode.speed * 60000)))
    local jam = math.random() < K.jam.base + (damp and K.jam.damp or 0) + (100 - e.cond) / 100 * K.jam.worn
    return start(ctx, 'count', amount, ms, { mode = a.mode or 'mix', batch = batch, bundles = amount > 100000 and 3 or 2, pieces = pieces, rejected = math.floor(bad * mode.finds), speed = mode.speed, jamAt = jam and NZ.round(0.25 + math.random() * 0.5, 2) or nil, damp = damp })
end)
--- a.reject = 'screen' (the rejected notes go back to the dirty cash) | 'discard'
Ops.on('count:finish', { where = 'inside', perm = 'storage' }, function(ctx, a)
    local f, K = ctx.f, O.counter
    local j, why = finish(ctx, 'count')
    if not j then return false, why end
    local amount = math.min(j.amount, trayTotal(f), R.room(f) - R.used(f))
    if amount < 1 then return false, 'Storage is full. Make room first.' end
    local bad = take(f, amount)
    local rejected = math.floor(bad * C.Counter.modes[j.mode].finds)
    local clean = amount - rejected
    f.clean = f.clean + clean
    if rejected > 0 and a.reject ~= 'discard' then f.dirty.dyed = f.dirty.dyed + rejected end
    f.evidence = math.min(100, f.evidence + (bad - rejected) / 1000 * K.evidencePer1k)
    if j.batch > 0 then f.rep = f.rep + 1 end
    local e = Ops.nearCat(ctx.src, f, 'packing')
    if e then e.cond = math.max(0, e.cond - K.wear) end
    Ops.log(f, 'wash', 'Clean cash counted', rejected > 0 and ('%s, %s rejected'):format(NZ.money(clean), NZ.money(rejected)) or NZ.money(clean), nil, ctx.name)
    Ops.sync(f)
    return { amount = clean, rejected = rejected, kept = a.reject ~= 'discard', more = #f.tray > 0 }
end)

Ops.on('screen:start', { where = 'inside', perm = 'storage' }, function(ctx)
    local f = ctx.f
    if not Ops.nearCat(ctx.src, f, 'packing') then return false, 'Stand at the packing table.' end
    local bad = f.dirty.dyed + f.dirty.torn
    if bad < 1 then return false, 'There are no dyed or torn bills in the storage.' end
    return start(ctx, 'screen', math.min(bad, R.skill(f, 'packing')), 6000)
end)
Ops.on('screen:finish', { where = 'inside', perm = 'storage' }, function(ctx)
    local f = ctx.f
    local j, why = finish(ctx, 'screen')
    if not j then return false, why end
    local dyed = math.min(j.amount, f.dirty.dyed)
    local torn = math.min(j.amount - dyed, f.dirty.torn)
    local good = math.floor((dyed + torn) * (1 - O.screenLoss))
    f.dirty.dyed, f.dirty.torn, f.dirty.good = f.dirty.dyed - dyed, f.dirty.torn - torn, f.dirty.good + good
    Ops.log(f, 'wash', 'Bills screened', ('%s sorted, %s rejected'):format(NZ.money(good), NZ.money(dyed + torn - good)), nil, ctx.name)
    Ops.sync(f)
    return { good = good, lost = dyed + torn - good }
end)

Ops.on('wrap:start', { where = 'inside', perm = 'storage' }, function(ctx, a)
    local f, size = ctx.f, nil
    for _, s in ipairs(O.bricks) do if s == tonumber(a.size) then size = s end end
    if not size then return false, 'Pick a size.' end
    if not Ops.nearCat(ctx.src, f, 'packing') then return false, 'Stand at the packing table.' end
    if size > R.skill(f, 'packing') then return false, 'Your packing line can not handle that size yet.' end
    if f.clean < size then return false, 'There is not enough clean cash in the storage.' end
    return start(ctx, 'wrap', size, 5000)
end)
Ops.on('wrap:finish', { where = 'inside', perm = 'storage' }, function(ctx)
    local f = ctx.f
    local j, why = finish(ctx, 'wrap')
    if not j then return false, why end
    if f.clean < j.amount then return false, 'There is not enough clean cash in the storage.' end
    local serial = Ops.serial('BR')
    if not Inv.canCarry(ctx.src, O.brickItem, 1) or not Inv.add(ctx.src, O.brickItem, 1, { serial = serial, amount = j.amount, description = ('%s wrapped · %s'):format(NZ.money(j.amount), serial) }) then return false, 'You can not carry that.' end
    f.clean = f.clean - j.amount
    Ops.bricks[serial] = j.amount
    MySQL.insert('INSERT INTO nzmw_bricks (serial, amount) VALUES (?, ?)', { serial, j.amount })
    Ops.log(f, 'money', 'Cash wrapped', ('%s · %s'):format(NZ.money(j.amount), serial), -j.amount, ctx.name)
    Ops.sync(f)
    return { serial = serial, amount = j.amount }
end)

--- Cutting a brick open works anywhere. The serial is good for one payout.
Ops.on('brick:open', { where = 'any' }, function(ctx)
    for _, s in ipairs(Inv.slots(ctx.src, O.brickItem)) do
        local serial = s.metadata and s.metadata.serial
        local amount = serial and Ops.bricks[serial]
        if amount and Inv.remove(ctx.src, O.brickItem, 1, s.slot) then
            Ops.bricks[serial] = nil
            MySQL.update('DELETE FROM nzmw_bricks WHERE serial = ?', { serial })
            Bridge.addMoney(ctx.src, O.payout, amount, 'cash brick')
            return { amount = amount }
        end
    end
    return false, 'This brick is not genuine.'
end)

Ops.on('job:cancel', { where = 'any' }, function(ctx) jobs[ctx.src] = nil return true end)

---------------------------------------------------------------------------------------------------
-- contracts: deliver clean cash in time, get the fee on top
---------------------------------------------------------------------------------------------------
local function window() return math.floor(now() / O.contracts.refresh) end

function Ops.offers(f)
    local out, w = {}, window()
    for i, c in ipairs(O.contracts.offers) do
        out[i] = { n = i, label = c.label, amount = c.amount, minutes = c.minutes, fee = c.fee, rep = c.rep, minRep = c.minRep, open = f.rep >= c.minRep and f.offers ~= w and not f.contract }
    end
    return out
end

Ops.on('contract:accept', { where = 'laptop', perm = 'funds' }, function(ctx, a)
    local f, c = ctx.f, O.contracts.offers[tonumber(a.n)]
    if not c then return false, 'That offer is gone.' end
    if f.contract then return false, 'Finish the running contract first.' end
    if f.offers == window() then return false, 'New offers come in soon.' end
    if f.rep < c.minRep then return false, ('Needs %d reputation.'):format(c.minRep) end
    f.offers = window()
    f.contract = { label = c.label, amount = c.amount, fee = c.fee, rep = c.rep, due = now() + c.minutes * 60, start = now(), delivered = 0 }
    Ops.log(f, 'wash', 'Contract accepted', ('%s · %s'):format(c.label, NZ.money(c.amount)), nil, ctx.name)
    Ops.sync(f)
    return true
end)
Ops.on('contract:deliver', { where = 'laptop', perm = 'storage' }, function(ctx)
    local f, c = ctx.f, ctx.f.contract
    if not c then return false, 'There is no contract.' end
    local n = math.min(f.clean, c.amount - c.delivered)
    if n < 1 then return false, 'There is no clean cash in the storage.' end
    f.clean, c.delivered = f.clean - n, c.delivered + n
    local paid
    if c.delivered >= c.amount then
        paid = math.floor(c.amount * (1 + c.fee))
        f.wallet, f.rep, f.contract = f.wallet + paid, f.rep + c.rep, nil
        Ops.log(f, 'money', 'Contract paid', c.label, paid, ctx.name)
    end
    Ops.sync(f)
    return { delivered = n, paid = paid }
end)

--- Deadline passed or dropped: what was delivered comes back without the fee, the broker remembers
function Ops.failContract(f, why)
    local c = f.contract
    if not c then return end
    f.contract, f.wallet, f.rep = nil, f.wallet + c.delivered, math.max(0, f.rep - O.contracts.failRep)
    Ops.log(f, 'money', why, ('%s · -%d reputation'):format(c.label, O.contracts.failRep), c.delivered)
end
Ops.on('contract:drop', { where = 'laptop', perm = 'funds' }, function(ctx)
    if not ctx.f.contract then return false, 'There is no contract.' end
    Ops.failContract(ctx.f, 'Contract dropped')
    Ops.sync(ctx.f)
    return true
end)

--- Called when somebody leaves, disconnects or is put out
function Ops.onExit(src, f)
    jobs[src] = nil
    Ops.dropLoading(src)
    if not f then return end
    for _, e in pairs(f.equip) do if e.service and e.service.src == src then endService(f, e) f.unsaved = true end end
end
