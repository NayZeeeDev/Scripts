--[[ Facilities: noise and police, the door camera, breaching, the emergency purge ]]

local O, R, C = Config.Ops, OpsRules, Catalog
local now = os.time

local function spot(f) return vec3(f.entrance.x + 0.0, f.entrance.y + 0.0, f.entrance.z + 0.0) end

--- Chance per check that somebody calls the noise in
function Ops.noiseRisk(f)
    local db = R.noise(f)
    if db <= O.noise.quiet then return 0, db end
    return math.min(0.6, (db - O.noise.quiet) * O.noise.perDb * (1 + f.evidence / 50) * (1 - R.fx(f, 'calls'))), db
end

local seen = {}
local function motion(f)
    if (f.fittings.camera or 0) < 1 then return false end
    local n, e = 0, spot(f)
    for _, sid in ipairs(GetPlayers()) do
        local src = tonumber(sid)
        local ped = GetPlayerPed(src)
        if ped ~= 0 and GetPlayerRoutingBucket(src) == 0 and #(GetEntityCoords(ped) - e) < 9.0 and not Ops.role(f, Bridge.getIdentifier(src)) then n = n + 1 end
    end
    if n == 0 then seen[f.id] = nil return false end
    if seen[f.id] and now() - seen[f.id] < 45 then return false end
    seen[f.id] = now()
    table.insert(f.motion, 1, { at = now(), n = n })
    while #f.motion > 12 do f.motion[#f.motion] = nil end
    return true
end

--- Runs with the clock. t = seconds since the start of the resource
function Ops.watch(f, t)
    local changed = false
    if t % 10 == 0 and motion(f) then changed = true end
    if f.contract and now() > f.contract.due then
        Ops.failContract(f, 'Contract missed')
        Ops.tell(f, 'Contract missed', 'The deadline passed. The broker took it badly.', 'warning', 8000)
        changed = true
    end
    if t % O.noise.checkEvery == 0 then
        local risk = Ops.noiseRisk(f)
        if risk > 0 and math.random() < risk then
            f.flagged = now()
            Police.alert(spot(f), 'Noise complaint', 'Caller reports heavy machinery running behind a closed door.', '10-66')
            Ops.log(f, 'security', 'Noise complaint', 'Somebody outside called it in')
            if (f.fittings.camera or 0) > 0 then Ops.tell(f, 'Noise complaint', 'Somebody outside called the police.', 'warning', 9000) end
            changed = true
        end
    end
    return changed
end

Ops.on('camera', { where = 'laptop' }, function(ctx, a)
    local f, s = ctx.f, Ops.sessions[ctx.src]
    if a.on ~= true then s.camera = nil return true end
    if (f.fittings.camera or 0) < 1 then return false, 'Order the door camera under Supply.' end
    s.camera = true
    return { entrance = f.entrance, motion = f.motion }
end)

---------------------------------------------------------------------------------------------------
-- police
---------------------------------------------------------------------------------------------------
local breaching = {}
Ops.on('breach:start', { where = 'any' }, function(ctx, a)
    local f = Ops.list[tonumber(a.id)]
    if not f or not f.owner or not Ops.atDoor(ctx.src, f) then return false, 'You are too far away.' end
    if not NZ.isPoliceJob(Bridge.getJob(ctx.src)) then return false, 'Police only.' end
    breaching[ctx.src] = { id = f.id, at = GetGameTimer() }
    if (f.fittings.camera or 0) > 0 then Ops.tell(f, 'Tamper alert', ('Somebody is forcing the door of %s.'):format(f.label), 'warning', 12000) end
    Ops.log(f, 'security', 'Forced entry', 'The door was tampered with')
    return { ms = O.breach.time }
end)
Ops.on('breach:finish', { where = 'any' }, function(ctx)
    local b = breaching[ctx.src]
    breaching[ctx.src] = nil
    local f = b and Ops.list[b.id]
    if not f or GetGameTimer() - b.at < O.breach.time * 0.9 or not Ops.atDoor(ctx.src, f) then return false, 'You were interrupted.' end
    if not NZ.isPoliceJob(Bridge.getJob(ctx.src)) then return false, 'Police only.' end
    Bridge.log('Facility breached', { { 'Officer', ctx.name }, { 'Facility', f.label }, { 'Owner', f.ownerName } })
    return Ops.enter(ctx.src, f, 'police')
end)
Ops.on('seize', { where = 'inside', guest = true }, function(ctx)
    local f = ctx.f
    if f.inside[ctx.src] ~= 'police' or not NZ.isPoliceJob(Bridge.getJob(ctx.src)) then return false, 'Police only.' end
    if not Ops.nearCat(ctx.src, f, 'storage') then return false, 'Stand at the storage.' end
    local amount = R.dirty(f)
    if amount < 1 then return false, 'There is no dirty cash here.' end
    f.dirty = { good = 0, dyed = 0, torn = 0 }
    Ops.log(f, 'security', 'Cash seized', NZ.money(amount), nil, ctx.name)
    Bridge.log('Cash seized', { { 'Officer', ctx.name }, { 'Facility', f.label }, { 'Amount', NZ.money(amount) } })
    Ops.sync(f)
    return { amount = amount }
end)

---------------------------------------------------------------------------------------------------
-- emergency purge
---------------------------------------------------------------------------------------------------
Ops.on('purge', { where = 'laptop', perm = 'funds' }, function(ctx)
    local f = ctx.f
    if now() < (f.purgeAt or 0) then return false, ('Ready again in %d minutes.'):format(math.ceil((f.purgeAt - now()) / 60)) end
    local before, keep = R.dirty(f), 1 - O.evidence.purgeLoss
    for _, e in pairs(f.equip) do
        if e.batch and not e.batch.done then before = before + e.batch.amount f.dirty.good = f.dirty.good + e.batch.amount e.batch = nil end
    end
    for k, v in pairs(f.dirty) do f.dirty[k] = math.floor(v * keep) end
    f.temp, f.evidence, f.flagged, f.queue, f.purgeAt = O.ambient, 0, nil, {}, now() + O.evidence.purgeCooldown
    local lost = before - R.dirty(f)
    Ops.log(f, 'security', 'Emergency purge', ('%s of dirty cash destroyed'):format(NZ.money(lost)), nil, ctx.name)
    Ops.tell(f, 'Emergency purge', 'Heat and evidence are gone. Every running load was dumped.', 'warning', 9000)
    Ops.sync(f)
    return { lost = lost }
end)
