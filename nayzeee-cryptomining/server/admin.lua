--[[
    nayzeee-cryptomining - facility registry (admins only). Every request checks the admin right again.
]]

local function jobName(v) return v ~= nil and v ~= '' and v or nil end

local FIELDS = {
    label = V.str(60, nil, 2), shell = V.key(Config.Shells), price = V.int(0, 100000000),
    tier = V.int(1, Config.MaxTier), maxTier = V.int(1, Config.MaxTier),
    entrance = V.obj({ x = V.num(-10000, 10000), y = V.num(-10000, 10000), z = V.num(-500, 3000), h = V.num(-360, 360), r = V.optional(V.num(Config.Distance.entranceRadius[1], Config.Distance.entranceRadius[2])) }),
    job = V.optional(V.str(50, '^[%w_%-]*$', 0)), gang = V.optional(V.str(50, '^[%w_%-]*$', 0)),
    levels = V.map(V.key(Config.Infrastructure), V.int(1, Config.MaxTier), 7),
}

local function view()
    local out = {}
    for _, f in pairs(Facilities.list) do
        local inside, n, crew = 0, 0, 0
        for _, s in pairs(Core.sessions) do if s.id == f.id then inside = inside + 1 end end
        for _ in pairs(f.equipment) do n = n + 1 end
        for _ in pairs(f.crew) do crew = crew + 1 end
        out[#out + 1] = { id = f.id, label = f.label, shell = f.shell, price = f.price, tier = f.tier, maxTier = f.maxTier, entrance = f.entrance, job = f.job, gang = f.gang,
            owner = f.owner, ownerName = f.ownerName, levels = f.levels, inside = inside, equipment = n, crew = crew, online = f.live and f.live.online or 0, rigs = f.live and f.live.rigs or 0,
            bill = Sim.Round(f.bill), disconnected = f.disconnected, tripped = f.tripped }
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

local function admin(name, args, limit, fn)
    Core.Register('admin:' .. name, { facility = args.id and 'arg' or false, admin = true, args = args, limit = limit }, fn)
end

local ID = V.int(1, 1e9)

admin('list', {}, { 6, 5000 }, function() return { list = view() } end)

local function apply(f, a)
    f.label, f.price, f.entrance = a.label, a.price, a.entrance
    f.job, f.gang = jobName(a.job), jobName(a.gang)
    f.maxTier = math.max(a.tier, a.maxTier)
    f.tier = a.tier
    f.levels = Facilities.CleanLevels(a.levels, a.tier)
end

admin('create', FIELDS, { 3, 5000 }, function(ctx, a)
    if a.tier < Config.Shells[a.shell].minTier then return false, ('%s needs tier %d'):format(Config.Shells[a.shell].label, Config.Shells[a.shell].minTier) end
    local maxTier, levels = math.max(a.tier, a.maxTier), Facilities.CleanLevels(a.levels, a.tier)
    local id = DB.Insert("INSERT INTO nayzeee_cryptomining_facilities (label, shell, price, tier, max_tier, entrance, job, gang, levels) VALUES (?, ?, ?, ?, ?, ?, NULLIF(?, ''), NULLIF(?, ''), ?)",
        { a.label, a.shell, a.price, a.tier, maxTier, json.encode(a.entrance), a.job or '', a.gang or '', json.encode(levels) })
    if not id then return false, 'The database refused the entry' end
    local f = Facilities.New({ id = id, label = a.label, shell = a.shell, price = a.price, tier = a.tier, max_tier = maxTier, entrance = json.encode(a.entrance),
        job = jobName(a.job), gang = jobName(a.gang), levels = json.encode(levels) })
    f.entrance, f.levels = a.entrance, levels
    Rigs.Refresh(f)
    Facilities.SendPublic()
    Core.Log('info', ('%s created facility %d (%s)'):format(GetPlayerName(ctx.src), id, a.label))
    return { id = id, list = view() }
end)

local EDIT = { id = ID }
for k, v in pairs(FIELDS) do EDIT[k] = v end

admin('save', EDIT, { 5, 5000 }, function(ctx, a)
    local f = ctx.f
    if a.tier < Config.Shells[a.shell].minTier then return false, ('%s needs tier %d'):format(Config.Shells[a.shell].label, Config.Shells[a.shell].minTier) end
    if a.shell ~= f.shell then
        if next(f.equipment) then return false, 'There is still equipment in this building. Pack it up first' end
        for src, s in pairs(Core.sessions) do if s.id == f.id then Facilities.Eject(src) end end
        f.shell = a.shell
    end
    apply(f, a)
    DB.SaveFacility(f)
    Rigs.CheckLoad(f)
    Facilities.SendPublic()
    Facilities.Sync(f)
    return { id = f.id, list = view() }
end)

admin('owner', { id = ID, target = V.int(0, 65535) }, { 5, 5000 }, function(ctx, a)
    local f = ctx.f
    if a.target == 0 then
        if not f.owner then return false, 'There is no owner' end
        Rigs.StopAll(f, false)
        Facilities.Release(f)
    else
        local id = FW.Identifier(a.target)
        if not id then return false, 'No player with this ID' end
        if f.owner == id then return false, 'This player already owns it' end
        Facilities.Release(f)
        f.owner, f.ownerName = id, FW.Name(a.target)
        f.billNext = Core.Now() + Config.Billing.reviewHours * 3600
        Core.Notify(a.target, 'success', 'Facility', ('You now own %s'):format(f.label))
    end
    Rigs.Refresh(f)
    DB.SaveFacility(f)
    Facilities.SendPublic()
    Core.Log('info', ('%s set the owner of facility %d to %s'):format(GetPlayerName(ctx.src), f.id, f.owner or 'nobody'))
    return { list = view() }
end)

--- Computer reset: rigs off and back to their first boot, breaker and faults cleared, pool to default
admin('reset', { id = ID }, { 3, 5000 }, function(ctx)
    local f = ctx.f
    for _, e in pairs(f.equipment) do
        if e.rig then
            e.risk, e.hot, e.rig.tune, e.rig.night = nil, nil, nil, nil
            e.rig.running, e.rig.booted, e.rig.fault, e.rig.resume, e.rig.profile, e.rig.coin = false, false, nil, false, 'balanced', Config.CoinOrder[1]
            DB.SaveEquipment(f, e)
        end
    end
    f.s.trip, f.fires, f.fluid = {}, {}, nil
    f.tripped, f.pool, f.temp = false, Config.PoolOrder[1], Config.Sim.ambient
    Rigs.Refresh(f)
    DB.SaveFacility(f)
    Facilities.Sync(f)
    return { list = view() }
end)

admin('delete', { id = ID }, { 2, 5000 }, function(ctx)
    local f = ctx.f
    for src, s in pairs(Core.sessions) do if s.id == f.id then Facilities.Eject(src) end end
    Market.CloseAll(f)
    Facilities.list[f.id] = nil
    DeleteResourceKvp('history:' .. f.id)
    DB.Write('DELETE FROM nayzeee_cryptomining_facilities WHERE id = ?', { f.id }) -- everything else follows through the foreign keys
    Facilities.SendPublic()
    Core.Log('info', ('%s deleted facility %d (%s)'):format(GetPlayerName(ctx.src), f.id, f.label))
    return { list = view() }
end)

admin('teleport', { id = ID }, { 4, 5000 }, function(ctx)
    if Core.sessions[ctx.src] then Facilities.Eject(ctx.src, true) end
    return { to = ctx.f.entrance }
end)

--- Everything installed in a facility, for the registry
admin('gear', { id = ID }, { 6, 5000 }, function(_, a)
    local f, out = Facilities.Get(a.id), {}
    for id, e in pairs(f.equipment) do
        local parts = {}
        for slot, c in pairs(Equipment.Parts(f, id)) do parts[#parts + 1] = { slot = slot, item = c.item, serial = c.serial, cond = Sim.Round(c.cond, 1) } end
        table.sort(parts, function(x, y) return x.slot < y.slot end)
        out[#out + 1] = { id = id, item = e.item, name = e.rig and e.rig.name, running = e.rig and e.rig.running or nil, off = e.off, cond = Sim.Round(f.components[id].cond, 1), parts = parts }
    end
    table.sort(out, function(x, y) return x.item == y.item and x.id < y.id or x.item < y.item end)
    local stored = 0
    for _, c in pairs(f.components) do if c.state == 'storage' then stored = stored + 1 end end
    return { gear = out, stored = stored }
end)

-- ── server economy ──────────────────────────────────────────────────────────
local function economy()
    local quotes = {}
    for _, c in ipairs(Config.CoinOrder) do quotes[c] = Market.prices[c].price end
    return { now = Economy.Get(), defaults = Economy.Defaults, quotes = quotes }
end

local function publish()
    Rigs.count = Rigs.count or 0
    TriggerClientEvent('nayzeee-cryptomining:economy', -1, Economy.Get())
    for _, c in ipairs(Config.CoinOrder) do
        local p = Market.prices[c]
        p.price = Market.Clamp(c, p.price)
    end
    for _, f in pairs(Facilities.list) do Rigs.Refresh(f) Facilities.Sync(f, false) end
end

admin('economy', {}, { 5, 5000 }, function() return economy() end)

admin('economy:save', { data = function(v) return Economy.Clean(v, true) end, quotes = V.optional(V.map(V.key(Config.Coins), V.num(0.0001, 10000000), 8)) }, { 3, 5000 }, function(ctx, a)
    Economy.Apply(a.data)
    DB.SetMeta('economy', json.encode(a.data))
    for c, q in pairs(a.quotes or {}) do
        local p = Market.prices[c]
        if math.abs(p.price - q) > 0.00005 then
            p.price = Market.Clamp(c, q)
            p.history[#p.history + 1] = p.price
            DB.SavePrice(c, p)
        end
    end
    publish()
    Core.Log('info', ('%s changed the server economy'):format(GetPlayerName(ctx.src)))
    return economy()
end)

admin('economy:reset', {}, { 2, 5000 }, function(ctx)
    Economy.Apply(Economy.Defaults)
    DB.DeleteMeta('economy')
    publish()
    Core.Log('info', ('%s put the server economy back to the config files'):format(GetPlayerName(ctx.src)))
    return economy()
end)

--- Tells the client whether to open the registry at all
Core.Register('admin:open', { facility = false, admin = true, limit = { 4, 5000 } }, function() return { list = view() } end)
