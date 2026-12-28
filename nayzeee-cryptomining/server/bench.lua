--[[
    nayzeee-cryptomining - assembly. The client shows the part, the camera and the screwdriver; the server
    decides whether the step is allowed, reserves the part and only seats it when the full
    working time has really passed.
]]

Bench = { jobs = {} }

local function filled(f, id)
    local parts, gpus = Equipment.Parts(f, id), 0
    for slot in pairs(parts) do if slot:sub(1, 3) == 'gpu' then gpus = gpus + 1 end end
    return parts, gpus
end

--- Milliseconds the player needs for a step in this facility
function Bench.Duration(f, cat)
    return math.floor(Assembly.Seconds(cat) * Sim.Level('workbench', f.levels.workbench) * 1000)
end

--- Is this part allowed in this slot right now?
function Bench.Check(f, e, slot, item)
    local cat, n = Catalog.SlotCategory(slot)
    local d = Catalog.Items[item]
    if not e.rig then return false, 'This is not a rack' end
    if not cat or not d or d.cat ~= cat then return false, 'This part does not fit here' end
    if e.rig.running then return false, 'Stop the rig first' end
    if f.fires[e.id] then return false, 'The rack is burning' end
    if d.tier > f.tier then return false, ('Needs a tier %d facility'):format(d.tier) end
    local parts, gpus = filled(f, e.id)
    if parts[slot] then return false, 'There is already a part in this slot' end
    if e.busy and e.busy[slot] then return false, 'Somebody is already working here' end
    for _, s in ipairs(Catalog.Steps) do
        if s == cat then break end
        if not parts[s] then return false, ('Install the %s first'):format(Catalog.Cat[s].label:lower()) end
    end
    if cat == 'gpu' then
        local slots = Catalog.Items[e.item].slots
        if n < 1 or n > slots then return false, 'This rack has no such slot' end
        for _, s in ipairs({ 'mobo', 'cpu', 'ram' }) do
            local limit = Catalog.Items[parts[s].item].maxGpus
            if gpus + 1 > limit then return false, ('The %s drives %d cards at most'):format(Catalog.Cat[s].label:lower(), limit) end
        end
    elseif d.maxGpus and gpus > d.maxGpus then
        return false, ('This part only drives %d cards'):format(d.maxGpus)
    end
    return true
end

local function release(job)
    local f = Facilities.Get(job.f)
    local e = f and f.equipment[job.e]
    if e and e.busy then e.busy[job.slot] = nil end
    if job.c then job.c.lock = nil end
end

--- The player left, disconnected or gave up
function Bench.Drop(src)
    local job = Bench.jobs[src]
    if not job then return end
    Bench.jobs[src] = nil
    release(job)
end

Core.Register('bench:begin', { args = { equip = V.serial, slot = V.slot, serial = V.serial }, where = 'equipment', perm = 'build', limit = { 8, 5000 } }, function(ctx, a)
    local f, e = ctx.f, ctx.e
    Bench.Drop(ctx.src)
    local c, carried = Components.Available(f, ctx.src, a.serial)
    if not c then return false, carried end
    local ok, why = Bench.Check(f, e, a.slot, c.item)
    if not ok then return false, why end
    local ms = Bench.Duration(f, Catalog.Items[c.item].cat)
    local token = math.random(100000, 999999999)
    e.busy = e.busy or {}
    e.busy[a.slot] = ctx.src
    c.lock = ctx.src
    Bench.jobs[ctx.src] = { token = token, f = f.id, e = e.id, slot = a.slot, c = c, carried = carried, ready = GetGameTimer() + math.floor(ms * 0.9), stop = GetGameTimer() + ms * 6 + 60000 }
    return { token = token, ms = ms }
end)

Core.Register('bench:finish', { args = { token = V.int(1, 1e9), equip = V.serial }, where = 'equipment', perm = 'build', limit = { 8, 5000 } }, function(ctx, a)
    local job = Bench.jobs[ctx.src]
    if not job or job.token ~= a.token or job.e ~= a.equip or job.f ~= ctx.f.id then return false, 'Start this step again' end
    local now = GetGameTimer()
    if now < job.ready then return false, 'That was too fast. Try again' end
    Bench.Drop(ctx.src)
    if now > job.stop then return false, 'Start this step again' end
    local f, e, c = ctx.f, ctx.e, job.c
    local ok, why = Bench.Check(f, e, job.slot, c.item)
    if not ok then return false, why end
    if job.carried then
        if not Inv.Remove(ctx.src, c.item, c.serial) then return false, 'You no longer have this part' end
    elseif f.components[c.serial] ~= c or c.state ~= 'storage' then
        return false, 'This part is no longer in storage'
    end
    Components.Put(f, c, 'installed', e.id, job.slot)
    Log.Add(f, ctx, 'part', ('Mounted %s %s in %s'):format(Catalog.Items[c.item].label, c.serial, e.rig.name))
    if Catalog.Items[c.item].cat == 'cpu' then c.d.p = 100 end -- fresh paste comes with the cooler
    e.rig.booted, e.rig.fault, e.rig.resume = false, nil, false
    DB.SaveEquipment(f, e)
    Rigs.Refresh(f)
    Facilities.Sync(f)
    return true
end)

Core.Register('bench:cancel', { limit = { 10, 5000 } }, function(ctx)
    Bench.Drop(ctx.src)
    return true
end)

Core.Register('bench:remove', { args = { equip = V.serial, slot = V.slot }, where = 'equipment', perm = 'build', limit = { 12, 5000 } }, function(ctx, a)
    local f, e = ctx.f, ctx.e
    if not e.rig then return false, 'This is not a rack' end
    if e.rig.running then return false, 'Stop the rig first' end
    if e.busy and next(e.busy) then return false, 'Somebody is working on this rack' end
    local parts = filled(f, e.id)
    local c = parts[a.slot]
    if not c then return false, 'This slot is empty' end
    if a.slot == 'mobo' then
        for slot in pairs(parts) do
            if slot == 'cpu' or slot == 'ram' or slot == 'm2' or slot:sub(1, 3) == 'gpu' then return false, 'Take the parts off the board first' end
        end
    end
    if c.d.tn then return Colo.End(f, c, 'The owner of the rack returned it') end
    if not Components.HasSpace(f) then return false, 'The storage is full' end
    Components.Put(f, c, 'storage')
    Log.Add(f, ctx, 'part', ('Took %s %s out of %s'):format(Catalog.Items[c.item].label, c.serial, e.rig.name))
    e.rig.booted, e.rig.resume = false, false
    DB.SaveEquipment(f, e)
    Rigs.Refresh(f)
    Facilities.Sync(f)
    return true
end)

--- Everything the left-hand checklist needs
Core.Register('bench:open', { args = { equip = V.serial }, where = 'equipment', perm = 'build', limit = { 12, 5000 } }, function(ctx)
    local f, e = ctx.f, ctx.e
    if not e.rig then return false, 'This is not a rack' end
    if e.rig.running then return false, 'Stop the rig first' end
    local parts, gpus = filled(f, e.id)
    local mounted, stock = {}, {}
    for slot, c in pairs(parts) do mounted[slot] = Components.One(c) end
    for _, list in ipairs({ Components.View(f), Components.Pockets(ctx.src) }) do
        for _, c in ipairs(list) do
            if (c.state == 'storage' or c.state == 'inventory') and Config.Bench.seconds[Catalog.Items[c.item].cat] then stock[#stock + 1] = c end
        end
    end
    local busy, ms = {}, {}
    for slot, who in pairs(e.busy or {}) do if who ~= ctx.src then busy[slot] = true end end
    for cat in pairs(Config.Bench.seconds) do ms[cat] = Bench.Duration(f, cat) end
    return { id = e.id, item = e.item, name = e.rig.name, slots = Catalog.Items[e.item].slots, gpus = gpus, mounted = mounted, stock = stock, ms = ms, booted = e.rig.booted, busy = busy,
        care = { riser = e.rig.riser, cable = e.rig.cable, rh = Sim.Round(e.rig.rh or 100), ch = Sim.Round(e.rig.ch or 100), kits = { riser = f.s.supplies.riser or 0, cable = f.s.supplies.cable or 0 } } }
end)
