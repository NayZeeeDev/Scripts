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

--- Starts a job. The result is worked out again when it ends, so nothing can be used twice.
local function start(ctx, kind, amount, ms, extra)
    jobs[ctx.src] = { kind = kind, f = ctx.f.id, amount = amount, ms = ms, at = GetGameTimer() }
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
    if not Ops.nearCat(ctx.src, f, 'packing') then return false, 'Stand at the packing table.' end
    return { label = f.label, tray = trayTotal(f), batches = #f.tray, dirty = f.dirty, clean = f.clean, room = R.room(f), used = R.used(f), limit = R.skill(f, 'packing'), bricks = O.bricks, contract = f.contract, now = now() }
end)

Ops.on('count:start', { where = 'inside', perm = 'storage' }, function(ctx)
    local f = ctx.f
    if not Ops.nearCat(ctx.src, f, 'packing') then return false, 'Stand at the packing table.' end
    local amount = math.min(trayTotal(f), R.skill(f, 'packing'))
    if amount < 1 then return false, 'There is nothing to count.' end
    if R.used(f) + amount > R.room(f) then return false, 'Storage is full. Make room first.' end
    return start(ctx, 'count', amount, 3500, { bundles = amount > 100000 and 3 or 2 })
end)
Ops.on('count:finish', { where = 'inside', perm = 'storage' }, function(ctx)
    local f = ctx.f
    local j, why = finish(ctx, 'count')
    if not j then return false, why end
    local amount = math.min(j.amount, trayTotal(f), R.room(f) - R.used(f))
    if amount < 1 then return false, 'Storage is full. Make room first.' end
    local left = amount
    while left > 0 do
        local t = f.tray[1]
        local n = math.min(left, t.clean)
        t.clean, left = t.clean - n, left - n
        if t.clean <= 0 then table.remove(f.tray, 1) end
    end
    f.clean = f.clean + amount
    Ops.log(f, 'wash', 'Clean cash counted', NZ.money(amount), nil, ctx.name)
    Ops.sync(f)
    return { amount = amount, more = #f.tray > 0 }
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
