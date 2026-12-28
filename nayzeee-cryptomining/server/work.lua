--[[
    nayzeee-cryptomining - timed hand work besides the assembly: cleaning, repasting, measuring, repairing,
    benchmarking, wiring, refuelling, extinguishing.

    The client plays the animation or the little game, the server says whether it may start, how long
    it takes at least, what it costs, and does it when it is finished. One job per player.
]]

Work = { jobs = {}, kinds = {} }

--- def = { where, perm, seconds, target(ctx, a) -> key, data | false, reason ; done(ctx, job, a) -> result | false, reason }
function Work.Kind(name, def) Work.kinds[name] = def end

function Work.Drop(src)
    local j = Work.jobs[src]
    if not j then return end
    Work.jobs[src] = nil
    if j.c then j.c.lock = nil end
    if j.e and j.e.busy then j.e.busy.work = nil end
end

--- A tool chest in the room speeds everything up
local function pace(f)
    local m = Sim.Level('workbench', f.levels.workbench)
    for _, e in pairs(f.equipment) do local d = Catalog.Items[e.item] if d.faster then return m * d.faster end end
    return m
end

local KIND = function(v) return type(v) == 'string' and Work.kinds[v] and v or nil end

local function begin(ctx, a)
    local k, f = Work.kinds[a.kind], ctx.f
    Work.Drop(ctx.src)
    local job, why = k.target(ctx, a)
    if not job then return false, why or 'Not possible right now' end
    if job.e then
        job.e.busy = job.e.busy or {}
        if next(job.e.busy) then return false, 'Somebody is already working here' end
        job.e.busy.work = ctx.src
    end
    if job.c then
        if job.c.lock then return false, 'Somebody is using this part' end
        job.c.lock = ctx.src
    end
    local ms = math.floor(k.seconds * (k.fixed and 1 or pace(f)) * 1000)
    job.kind, job.token, job.f, job.ready, job.stop = a.kind, math.random(100000, 999999999), f.id, GetGameTimer() + math.floor(ms * 0.9), GetGameTimer() + ms * 4 + 90000
    Work.jobs[ctx.src] = job
    return { token = job.token, ms = ms, info = job.info }
end

local ARGS = { kind = KIND, equip = V.optional(V.serial), serial = V.optional(V.serial), what = V.optional(V.str(12, '^%l+$')) }

-- one callback per place, so the distance check of the gate always fits the job
for _, w in ipairs({ 'equipment', 'service' }) do
    local args = {}
    for k, v in pairs(ARGS) do args[k] = v end
    if w == 'equipment' then args.equip = V.serial end
    Core.Register('work:' .. w, { args = args, where = w, perm = 'member', limit = { 8, 5000 } }, function(ctx, a)
        local k = Work.kinds[a.kind]
        if k.where ~= w then return false, 'You can not do this here' end
        if not Core.Can(ctx.f, ctx.id, k.perm) then return false, 'You are not allowed to do this' end
        return begin(ctx, a)
    end)
end

Core.Register('work:finish', { args = { token = V.int(1, 1e9), result = V.optional(V.num(0, 100)) }, where = 'inside', perm = 'member', limit = { 8, 5000 } }, function(ctx, a)
    local j = Work.jobs[ctx.src]
    if not j or j.token ~= a.token or j.f ~= ctx.f.id then return false, 'Start again' end
    local now = GetGameTimer()
    if now < j.ready then return false, 'That was too fast. Try again' end
    Work.Drop(ctx.src)
    if now > j.stop then return false, 'Start again' end
    -- still next to it, and it is still there
    if j.e then
        local p = Core.LocalPos(ctx.src, ctx.f)
        if ctx.f.equipment[j.e.id] ~= j.e or not p or Placement.Distance(j.e, p.x, p.y) > Config.Distance.equipment + 0.5 then return false, 'You are too far away' end
    end
    if j.c and ctx.f.components[j.c.serial] ~= j.c then return false, 'The part is gone' end
    local r, why = Work.kinds[j.kind].done(ctx, j, a)
    if r then Facilities.Sync(ctx.f) end
    return r, why
end)

Core.Register('work:cancel', { limit = { 10, 5000 } }, function(ctx) Work.Drop(ctx.src) return true end)

-- ── helpers ─────────────────────────────────────────────────────────────────
local function rack(ctx, idle)
    local e = ctx.e
    if not e or not e.rig then return nil, 'This is not a rack' end
    if ctx.f.fires[e.id] then return nil, 'The rack is burning' end
    if idle and e.rig.running then return nil, 'Stop the rig first' end
    return e
end

local function stored(ctx, a, cats)
    local c = a.serial and ctx.f.components[a.serial]
    if not c or c.state ~= 'storage' then return nil, 'The part has to be in storage' end
    if Components.Crated(ctx.f, c) then return nil, 'Place this rack first' end
    if cats and not cats[Catalog.Items[c.item].cat] then return nil, 'This does not work with this part' end
    return c
end

local function need(f, list)
    for k, n in pairs(list) do if (f.s.supplies[k] or 0) < n then return false, ('You need %d x %s'):format(n, Catalog.Supplies[k].label) end end
    return true
end

local function use(f, list)
    local ok, why = need(f, list)
    if not ok then return false, why end
    for k, n in pairs(list) do Components.Supply(f, k, -n) end
    return true
end

-- ── at the rack ─────────────────────────────────────────────────────────────
-- result = share of the dirt that was hit in the little game
Work.Kind('dust', { where = 'equipment', perm = 'build', seconds = 5.0, fixed = true,
    target = function(ctx)
        local e, why = rack(ctx)
        if not e then return false, why end
        if Catalog.Items[e.item].immersion then return false, 'There is no dust in the fluid' end
        if (e.rig.dust or 0) < 4 then return false, 'This rack is clean' end
        local ok, no = need(ctx.f, { air = 1 })
        if not ok then return false, no end
        return { e = e, info = { dust = Sim.Round(e.rig.dust) } }
    end,
    done = function(ctx, j, a)
        local ok, why = use(ctx.f, { air = 1 })
        if not ok then return false, why end
        local r = j.e.rig
        r.dust = r.dust * (1 - math.min(1, (a.result or 0) / 95))
        if r.dust < 3 then r.dust = 0 end
        DB.SaveEquipment(ctx.f, j.e) DB.SaveFacility(ctx.f)
        Log.Add(ctx.f, ctx, 'care', 'Cleaned ' .. r.name)
        Rigs.Refresh(ctx.f)
        return { left = Sim.Round(r.dust) }
    end })

-- what = riser | cable
Work.Kind('kit', { where = 'equipment', perm = 'build', seconds = 8.0,
    target = function(ctx, a)
        local e, why = rack(ctx, true)
        if not e then return false, why end
        if a.what ~= 'riser' and a.what ~= 'cable' then return false, 'This does not exist' end
        local ok, no = need(ctx.f, { [a.what] = 1 })
        if not ok then return false, no end
        return { e = e, what = a.what }
    end,
    done = function(ctx, j)
        local ok, why = use(ctx.f, { [j.what] = 1 })
        if not ok then return false, why end
        local r = j.e.rig
        if j.what == 'riser' then r.riser, r.rh = 'shielded', 100 else r.cable, r.ch = 'dedicated', 100 end
        for _, c in pairs(Equipment.Parts(ctx.f, j.e.id)) do if j.what == 'riser' and c.d.f == 'riser' then c.d.f, c.d.k = nil, nil DB.SaveComponent(c) end end
        DB.SaveEquipment(ctx.f, j.e) DB.SaveFacility(ctx.f)
        Log.Add(ctx.f, ctx, 'care', ('New %s in %s'):format(j.what == 'riser' and 'risers' or 'power cables', r.name))
        Rigs.Refresh(ctx.f)
        return { ok = true }
    end })

Work.Kind('extinguish', { where = 'equipment', perm = 'view', seconds = 4.5, fixed = true,
    target = function(ctx)
        if not ctx.e or not ctx.f.fires[ctx.e.id] then return false, 'Nothing is burning here' end
        return { equip = ctx.e.id }
    end,
    done = function(ctx, j)
        if not ctx.f.fires[j.equip] then return { ok = true } end
        Fire.Out(ctx.f, j.equip, 'hand')
        Log.Add(ctx.f, ctx, 'fire', 'Put out the fire')
        return { ok = true }
    end })

Work.Kind('refuel', { where = 'equipment', perm = 'power', seconds = 6.0, fixed = true,
    target = function(ctx)
        local d = ctx.e and Catalog.Items[ctx.e.item]
        if not d or not d.litres then return false, 'This does not burn fuel' end
        if (ctx.e.fuel or d.litres) > d.litres - 2 then return false, 'The tank is full' end
        local ok, why = need(ctx.f, { fuel = 1 })
        if not ok then return false, why end
        return { e = ctx.e }
    end,
    done = function(ctx, j)
        local ok, why = use(ctx.f, { fuel = 1 })
        if not ok then return false, why end
        local d = Catalog.Items[j.e.item]
        j.e.fuel = math.min(d.litres, (j.e.fuel or d.litres) + Config.Fuel.can)
        j.e.dry = nil
        DB.SaveEquipment(ctx.f, j.e) DB.SaveFacility(ctx.f)
        Log.Add(ctx.f, ctx, 'power', 'Refuelled ' .. d.label)
        Rigs.CheckLoad(ctx.f)
        return { fuel = Sim.Round(j.e.fuel) }
    end })

Work.Kind('canister', { where = 'equipment', perm = 'security', seconds = 6.0, fixed = true,
    target = function(ctx)
        local c = ctx.e and ctx.f.components[ctx.e.id]
        if not c or Catalog.Items[c.item].cat ~= 'suppression' then return false, 'This is no canister' end
        if not c.d.empty then return false, 'The canister is full' end
        local ok, why = need(ctx.f, { co2 = 1 })
        if not ok then return false, why end
        return { e = ctx.e, c = c }
    end,
    done = function(ctx, j)
        local ok, why = use(ctx.f, { co2 = 1 })
        if not ok then return false, why end
        j.c.d.empty = nil
        DB.SaveComponent(j.c) DB.SaveFacility(ctx.f)
        Log.Add(ctx.f, ctx, 'fire', 'Refilled a suppression canister')
        return { ok = true }
    end })

-- ── at the repair bench ─────────────────────────────────────────────────────
local CHIP = { gpu = true, cpu = true }
local FIX = { gpu = true, psu = true, cooling = true, cpu = true, mobo = true }

-- new paste, and pads for a card
Work.Kind('repaste', { where = 'service', perm = 'build', seconds = 9.0,
    target = function(ctx, a)
        local c, why = stored(ctx, a, CHIP)
        if not c then return false, why end
        local list = Catalog.Items[c.item].cat == 'gpu' and { paste = 1, pads = 1 } or { paste = 1 }
        local ok, no = need(ctx.f, list)
        if not ok then return false, no end
        return { c = c, list = list }
    end,
    done = function(ctx, j)
        local ok, why = use(ctx.f, j.list)
        if not ok then return false, why end
        j.c.d.p = 100
        DB.SaveComponent(j.c) DB.SaveFacility(ctx.f)
        Log.Add(ctx.f, ctx, 'care', 'Repasted ' .. j.c.serial)
        return { paste = 100 }
    end })

Work.Kind('bench', { where = 'service', perm = 'build', seconds = 7.0,
    target = function(ctx, a)
        local c, why = stored(ctx, a, CHIP)
        if not c then return false, why end
        if c.d.f then return false, 'Repair it first' end
        return { c = c }
    end,
    done = function(ctx, j)
        j.c.d.t = true
        DB.SaveComponent(j.c)
        local q = Silicon.Report(j.c)
        Log.Add(ctx.f, ctx, 'care', ('Benchmarked %s: grade %s'):format(j.c.serial, q.grade))
        return q
    end })

-- Measuring: the client gets readings for some test points. One is out of range, and only for the fault
-- that is really there. The answer (the point) is checked here.
local POINTS = {
    gpu = { { 'fan', 'Fan header', 'V', 12.0 }, { 'vrm', 'Power stage', 'V', 1.05 }, { 'riser', 'Riser contact', 'ohm', 0.4 }, { nil, 'Input fuse', 'ohm', 0.1 } },
    psu = { { 'psu', '12 V rail', 'V', 12.0 }, { nil, '5 V standby', 'V', 5.0 }, { nil, 'Earth', 'ohm', 0.1 } },
    cooling = { { 'fan', 'Motor winding', 'ohm', 18.0 }, { nil, 'Speed signal', 'V', 5.0 }, { nil, 'Supply', 'V', 12.0 } },
    cpu = { { nil, 'Core voltage', 'V', 1.2 }, { nil, 'Contact pads', 'ohm', 0.2 } }, mobo = { { nil, '3.3 V rail', 'V', 3.3 }, { nil, 'Slot power', 'V', 12.0 } },
}
Work.Kind('measure', { where = 'service', perm = 'build', seconds = 4.0, fixed = true,
    target = function(ctx, a)
        local c, why = stored(ctx, a, FIX)
        if not c then return false, why end
        local info, hit = {}, 0
        for i, p in ipairs(POINTS[Catalog.Items[c.item].cat]) do
            local v = p[4] * (1 + (math.random() - 0.5) * 0.04)
            if p[1] and p[1] == c.d.f then hit = i v = p[3] == 'ohm' and p[4] * (4 + math.random() * 5) or p[4] * (0.15 + math.random() * 0.45) end
            info[i] = { name = p[2], unit = p[3], want = p[4], value = Sim.Round(v, 2) }
        end
        return { c = c, hit = hit, info = info }
    end,
    done = function(ctx, j, a) -- result = number of the point that looks wrong, 0 = everything fine
        if math.floor(a.result or -1) ~= j.hit then return { right = false } end
        if j.hit > 0 then j.c.d.k = true DB.SaveComponent(j.c) end
        return { right = true, fault = j.c.d.f }
    end })

local PARTS = { fan = 1, vrm = 2, psu = 2, riser = 1 }
Work.Kind('repair', { where = 'service', perm = 'build', seconds = 10.0,
    target = function(ctx, a)
        local c, why = stored(ctx, a, FIX)
        if not c then return false, why end
        local d = c.d
        if d.f and not d.k then return false, 'Press Measure first to find out what is broken' end
        local top = 100 - (d.n or 0) * Config.Care.repairLoss
        if not d.f and c.cond > top - 8 then return false, 'There is nothing to repair' end
        local list = { spares = d.f and PARTS[d.f] or math.max(1, math.ceil((top - c.cond) / 35)) }
        local ok, no = need(ctx.f, list)
        if not ok then return false, no end
        return { c = c, list = list, top = top }
    end,
    done = function(ctx, j)
        local ok, why = use(ctx.f, j.list)
        if not ok then return false, why end
        local c, d = j.c, j.c.d
        c.cond = math.max(c.cond, math.min(j.top, c.cond + Config.Care.repairGain * j.list.spares))
        d.f, d.k, d.n = nil, nil, (d.n or 0) + 1
        DB.SaveComponent(c) DB.SaveFacility(ctx.f)
        Log.Add(ctx.f, ctx, 'care', ('Repaired %s %s'):format(Catalog.Items[c.item].label, c.serial))
        return { cond = Sim.Round(c.cond, 1) }
    end })

--- Everything the repair bench panel shows
Core.Register('service:open', { where = 'service', perm = 'build', limit = { 12, 5000 } }, function(ctx)
    local list = {}
    for _, c in pairs(ctx.f.components) do
        local cat = Catalog.Items[c.item].cat
        if c.state == 'storage' and (cat == 'gpu' or cat == 'cpu' or cat == 'psu' or cat == 'cooling') and not Components.Crated(ctx.f, c) then list[#list + 1] = Components.One(c) end
    end
    table.sort(list, function(a, b) if (a.fault ~= nil) ~= (b.fault ~= nil) then return a.fault ~= nil end return a.cond == b.cond and a.serial < b.serial or a.cond < b.cond end)
    return { parts = list, supplies = ctx.f.s.supplies }
end)

--- What a thermal camera sees: temperature per rack, cards that stick out, hot cables
Core.Register('thermal', { where = 'inside', perm = 'member', limit = { 6, 5000 } }, function(ctx)
    local f, out, has = ctx.f, {}, false
    for _, e in pairs(f.equipment) do if Catalog.Items[e.item].cat == 'tools' then has = true end end
    if not has then return false, 'The thermal camera is in the tool chest' end
    local live = f.live or Rigs.Refresh(f)
    for id, e in pairs(f.equipment) do
        local s = live.stats[id]
        if s then
            local on, spots = Rigs.Active(f, e), {}
            local base = on and s.core or f.temp
            if on then
                for slot, c in pairs(Equipment.Parts(f, id)) do
                    if Catalog.SlotCategory(slot) == 'gpu' then
                        local extra = (100 - (c.d.p or 100)) * 0.18 + (c.d.f == 'fan' and 16 or 0) + (Silicon.Of(c).therm - 1) * 40
                        if extra > 5 then spots[slot] = Sim.Round(base + extra) end
                    end
                end
            end
            local wire = on and Rigs.Wiring(e.rig, s.each) or 0
            out[#out + 1] = { id = id, temp = f.fires[id] and 320 or Sim.Round(base), spots = spots, wire = wire, note = f.fires[id] and 'fire' or wire > 1 and 'cables' or (e.rig.dust or 0) > 50 and 'dust' or next(spots) and 'cards' or nil }
        end
    end
    return out
end)
