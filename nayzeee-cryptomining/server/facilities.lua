--[[
    nayzeee-cryptomining - facilities: loading, entering and leaving, buying, upgrades, crew
]]

Facilities = { list = {}, ready = false }

local function decode(s, fallback)
    local ok, v = pcall(json.decode, s or '')
    if ok and type(v) == 'table' then return v end
    return fallback
end

function Facilities.Get(id) return Facilities.list[id] end

function Facilities.CleanLevels(levels, tier)
    local out = {}
    for _, k in ipairs(Config.InfraOrder) do
        out[k] = math.max(1, math.min(tier, math.floor(tonumber(levels and levels[k]) or 1)))
    end
    return out
end

--- Everything about a facility that has no column of its own. A new one starts dark: main lever off.
function Facilities.State(s)
    local old = s.started == true and s.main == nil -- moved over from version 1: was running, stays on, rows without their own limit
    return {
        started = s.started == true, main = s.main == true or old, legacy = s.legacy == true or old or nil,
        off = type(s.off) == 'table' and s.off or {}, trip = type(s.trip) == 'table' and s.trip or {},
        supplies = type(s.supplies) == 'table' and s.supplies or {}, cash = tonumber(s.cash) or 0,
        target = tonumber(s.target) or 26, battery = s.battery == 'backup' and 'backup' or 'peak',
        guide = (s.guide == 'on' or s.guide == 'done') and s.guide or nil, sold = s.sold == true or nil, ran = s.ran == true or nil,
        access = type(s.access) == 'table' and s.access or {}, colo = type(s.colo) == 'table' and s.colo or {},
    }
end

function Facilities.New(row)
    local f = {
        id = row.id, label = row.label, shell = Config.Shells[row.shell] and row.shell or 'compact', price = tonumber(row.price) or 0,
        tier = row.tier, maxTier = row.max_tier, entrance = decode(row.entrance, { x = 0.0, y = 0.0, z = 0.0, h = 0.0 }),
        job = row.job, gang = row.gang, owner = row.owner, ownerName = row.owner_name,
        pool = Config.Pools[row.pool] and row.pool or Config.PoolOrder[1],
        autopay = row.autopay == 1 or row.autopay == true, bill = tonumber(row.bill) or 0, kwh = tonumber(row.kwh) or 0,
        billNext = tonumber(row.bill_next) or 0, disconnected = row.disconnected == 1 or row.disconnected == true,
        tripped = row.tripped == 1 or row.tripped == true, temp = tonumber(row.temp) or Config.Sim.ambient,
        crew = {}, components = {}, partsOf = {}, equipment = {}, orders = {}, wallet = {}, live = nil, fires = {}, log = {}, guests = {},
    }
    f.s = Facilities.State(decode(row.state, {}))
    f.levels = Facilities.CleanLevels(decode(row.levels, {}), f.tier)
    for _, c in ipairs(Config.CoinOrder) do f.wallet[c] = 0 end
    f.history = { t = {}, temp = {}, load = {}, cost = {} }
    Facilities.list[f.id] = f
    return f
end

function Facilities.Load()
    for _, row in ipairs(DB.Query('SELECT * FROM nayzeee_cryptomining_facilities')) do Facilities.New(row) end
    for _, r in ipairs(DB.Query('SELECT * FROM nayzeee_cryptomining_crew')) do
        local f = Facilities.list[r.facility_id]
        if f then f.crew[r.identifier] = { identifier = r.identifier, name = r.name, perms = decode(r.perms, {}), accepted = r.accepted == 1 or r.accepted == true } end
    end
    for _, r in ipairs(DB.Query('SELECT * FROM nayzeee_cryptomining_components')) do
        local d = Catalog.Items[r.item]
        if d then Components.Track({ serial = r.serial, facility = r.facility_id, item = r.item, cond = tonumber(r.cond) or 0, state = r.state, holder = r.holder, equip = r.equip_id, slot = r.slot, d = decode(r.data, {}) }) end
    end
    for _, r in ipairs(DB.Query('SELECT * FROM nayzeee_cryptomining_equipment')) do
        local f = Facilities.list[r.facility_id]
        local comp = f and f.components[r.id]
        if comp then
            local e = { id = r.id, item = r.item, x = tonumber(r.x), y = tonumber(r.y), z = tonumber(r.z), h = tonumber(r.h), parent = r.parent }
            local g = decode(r.rig, {})
            if Catalog.Items[r.item].cat ~= 'rack' then
                e.off, e.fuel, e.charge = g.off == true or nil, tonumber(g.fuel), tonumber(g.charge)
            else
                e.rig = { name = g.name or 'Rig', booted = g.booted == true, running = g.running == true, profile = Config.Profiles[g.profile] and g.profile or 'balanced',
                    coin = Config.Coins[g.coin] and g.coin or Config.CoinOrder[1], fault = g.fault, resume = g.resume == true,
                    tune = type(g.tune) == 'table' and g.tune or nil, dust = tonumber(g.dust) or 0, night = g.night == true or nil, rh = tonumber(g.rh) or 100, ch = tonumber(g.ch) or 100,
                    -- racks from version 1 were built with good wiring
                    riser = Config.Wiring.riser[g.riser] and g.riser or 'shielded', cable = Config.Wiring.cable[g.cable] and g.cable or 'dedicated' }
            end
            if Catalog.Items[e.item] and Catalog.Cat[Catalog.Items[e.item].cat].wall then local w = Placement.OnWall(f.shell, e.item, e.x, e.y) e.x, e.y, e.z, e.h = w.x, w.y, w.z, w.h end -- older versions hung it inside the cladding
            f.equipment[e.id] = e
        end
    end
    for _, r in ipairs(DB.Query('SELECT * FROM nayzeee_cryptomining_orders ORDER BY ready_at')) do
        local f = Facilities.list[r.facility_id]
        if f then f.orders[#f.orders + 1] = { id = r.id, items = decode(r.items, {}), total = r.total, buyer = r.buyer, at = r.ordered_at, ready = r.ready_at, mode = r.mode or 'delivery' } end
    end
    for _, r in ipairs(DB.Query('SELECT * FROM nayzeee_cryptomining_wallets')) do
        local f = Facilities.list[r.facility_id]
        if f and f.wallet[r.coin] then f.wallet[r.coin] = tonumber(r.balance) or 0 end
    end
    for _, f in pairs(Facilities.list) do
        for _, e in pairs(f.equipment) do e.level = Equipment.Level(f, e) end
        History.Load(f)
        Rigs.Refresh(f)
    end
    Facilities.ready = true
end

-- ── what clients may know about facilities they are not inside ─────────────
function Facilities.Public(f)
    return { id = f.id, label = f.label, entrance = f.entrance, sale = f.owner == nil, price = f.owner == nil and f.price or nil }
end

function Facilities.SendPublic(target)
    local out = {}
    for _, f in pairs(Facilities.list) do out[#out + 1] = Facilities.Public(f) end
    table.sort(out, function(a, b) return a.id < b.id end)
    TriggerClientEvent('nayzeee-cryptomining:facilities', target or -1, out)
end

--- Everybody inside (and at the laptop) gets the new state
--- Changes are collected for a moment, so many requests cost one update instead of one each.
function Facilities.Sync(f, worldToo)
    if worldToo ~= false then f.syncWorld = true end
    if f.syncing then return end
    f.syncing = true
    CreateThread(function()
        Wait(300)
        local world, base = f.syncWorld and Equipment.World(f)
        f.syncing, f.syncWorld = false, false
        if Facilities.list[f.id] ~= f then return end
        for src, s in pairs(Core.sessions) do
            if s.id == f.id then
                if world then TriggerClientEvent('nayzeee-cryptomining:world', src, world, Facilities.Room(f)) end
                if s.ui then
                    local snap
                    snap, base = Facilities.Snapshot(f, src, base)
                    TriggerClientEvent('nayzeee-cryptomining:push', src, snap)
                end
            end
        end
    end)
end

--- What the building itself looks like right now: light, panel, warning beacon
function Facilities.Room(f)
    local s, live = f.s, f.live or Rigs.Refresh(f)
    local main = Power.On(f)
    local circuits = {}
    for _, k in ipairs(Catalog.Circuits(f.shell)) do circuits[k] = s.trip[k] and 'trip' or s.off[k] and 'off' or 'on' end
    local red = f.tripped or f.disconnected or next(s.trip) ~= nil or next(f.fires) ~= nil
    return { main = main, lever = s.main and not f.tripped, black = f.black, tripped = f.tripped, started = s.started, light = main and circuits.light == 'on', circuits = circuits,
        beacon = not main and not red and 'off' or red and 'red' or (f.temp >= Config.Sim.warn or live.load > live.capacity * 0.88 or live.faulty) and 'amber' or 'green',
        temp = Sim.Round(f.temp, 1), target = s.target, guide = Guide.Next(f) }
end

--- Pages never see framework identifiers, only a key that means nothing outside this list
function Facilities.CrewKey(m)
    if not m.key then m.key = Core.Serial('crew') end
    return m.key
end

local function byKey(f, key)
    for _, m in pairs(f.crew) do if m.key == key then return m end end
end

--- A facility that changes hands starts clean: no crew, no auto-pay on a stranger's bank, no old debts
function Facilities.Release(f)
    for id in pairs(f.crew) do DB.DeleteCrew(f, id) end
    f.crew = {}
    f.owner, f.ownerName, f.autopay, f.bill, f.disconnected = nil, nil, false, 0, false
    f.s.cash, f.s.access, f.guests = 0, {}, {}
    Market.CloseAll(f)
    for src, s in pairs(Core.sessions) do if s.id == f.id then Facilities.Eject(src) end end
end

-- ── the laptop's view ───────────────────────────────────────────────────────
--- The part that is the same for everybody looking at this facility
local function shared(f)
    local live = f.live or Rigs.Refresh(f)
    local crew = {}
    for _, m in pairs(f.crew) do crew[#crew + 1] = { id = Facilities.CrewKey(m), name = m.name, perms = m.perms, accepted = m.accepted, card = m.perms.card ~= false } end
    table.sort(crew, function(a, b) return a.name < b.name end)
    return {
        facility = { id = f.id, label = f.label, shell = f.shell, shellLabel = Config.Shells[f.shell].label, tier = f.tier, maxTier = f.maxTier, levels = f.levels,
            owner = f.ownerName, pool = f.pool, crewMax = Sim.Level('security', f.levels.security),
            tierPrice = f.tier < f.maxTier and Config.TierPrice[f.tier + 1] or nil, move = Facilities.NextShell(f), row = Config.Shells[f.shell].rows },
        panel = Facilities.Room(f), rows = live.rows, limits = live.limits, supplies = f.s.supplies, cash = math.floor(f.s.cash), tariff = Grid.View(), mix = live.mix, sun = Sim.Round(live.sun or 0, 2),
        battery = { mode = f.s.battery, charge = Sim.Round(live.charge or 0, 2), size = live.batteryKwh or 0, kw = live.batteryKw or 0 }, fluid = { temp = Sim.Round(live.fluid or 0, 1), heat = Sim.Round(live.tankHeat or 0, 2), dry = Sim.Round(live.dry or 0, 2), tanks = live.tanks or 0 },
        chain = Chain.View(), news = Chain.News(), pings = Chain.Pings(), trades = Trades.View(f), contracts = Contracts.View(f), plans = Plans.View(f), colo = Colo.View(f), listings = Listings.View(f), access = Access.View(f),
        power = { load = live.load, capacity = live.capacity, grid = live.grid, generators = live.generators, tripped = f.tripped, disconnected = f.disconnected,
            online = live.online, rigs = live.rigs, cooling = live.cooling, heat = live.heat, temp = Sim.Round(f.temp, 1), target = live.target,
            bill = Sim.Round(f.bill, 2), kwh = Sim.Round(f.kwh, 2), rate = Config.Billing.rate, next = f.billNext, floor = Config.Billing.floor, autopay = f.autopay, cost = live.cost },
        cooling = { temp = Sim.Round(f.temp, 1), ambient = Config.Sim.ambient, target = live.target, zone = Sim.Zone(f.temp), heat = live.heat, building = Sim.Level('cooling', f.levels.cooling),
            fans = live.fans, air = live.air, capacity = live.cooling, reserve = Sim.Round(live.cooling - live.heat, 2), airDraw = live.airDraw, airMax = live.airMax, duty = live.duty, thermostat = live.thermostat, setpoint = f.s.target },
        units = Equipment.Units(f), history = f.history,
        rigs = Rigs.View(f), components = Components.View(f), capacity = Components.Capacity(f), used = Components.Used(f),
        orders = Market.View(f), wallet = f.wallet, prices = Market.PriceView(), crew = crew,
        network = Sim.Level('network', f.levels.network),
    }
end

--- base = result of an earlier call for the same facility, so several viewers cost little more than one
function Facilities.Snapshot(f, src, base)
    base = base or shared(f)
    local id = FW.Identifier(src)
    local role = Core.Role(f, id)
    local out, perms = {}, {}
    for k, v in pairs(base) do out[k] = v end
    for _, p in ipairs(Core.PermOrder) do perms[p] = Core.Can(f, id, p) end
    out.now, out.role, out.perms = Core.Now(), role == 'owner' and 'owner' or role and (role.guest and 'guest' or 'crew') or 'admin', perms
    if role ~= 'owner' and not perms.security and not FW.IsAdmin(src) then out.access = nil out.log = nil else out.log = f.log end
    local mine = Components.Pockets(src)
    if #mine > 0 then
        out.components = table.move(base.components, 1, #base.components, 1, {})
        table.move(mine, 1, #mine, #out.components + 1, out.components)
    end
    return out, base
end

-- ── entering and leaving ────────────────────────────────────────────────────
local function gate(f, src)
    if f.job and FW.Job(src) ~= f.job then return false, 'Only for ' .. f.job end
    if f.gang and FW.Gang(src) ~= f.gang then return false, 'Only for ' .. f.gang end
    return true
end
Facilities.Gate = gate

function Facilities.Put(src, f)
    local b = GetPlayerRoutingBucket(src)
    Core.sessions[src] = { id = f.id, ui = false, at = GetGameTimer(), bucket = not Core.OwnBucket(b) and b or 0 } -- where to put them back
    SetPlayerRoutingBucket(src, Config.Interior.bucketBase + f.id)
end

function Facilities.Eject(src, quiet)
    local s = Core.sessions[src]
    if not s then return end
    Core.sessions[src] = nil
    Bench.Drop(src)
    Work.Drop(src)
    SetPlayerRoutingBucket(src, s.bucket or 0)
    Core.ClearEntry(src)
    local f = Facilities.list[s.id]
    TriggerClientEvent('nayzeee-cryptomining:leave', src, f and f.entrance or nil)
    if not quiet then Core.Notify(src, 'info', nil, 'You were taken back to the entrance') end
end

Core.Register('entrance', { facility = 'arg', args = { id = V.int(1, 1e9) }, where = 'entrance', limit = { 6, 5000 } }, function(ctx)
    local f = ctx.f
    local role = Core.Role(f, ctx.id)
    local mine = f.crew[ctx.id]
    local pass, why = gate(f, ctx.src)
    return {
        id = f.id, label = f.label, shell = Config.Shells[f.shell].label, tier = f.tier, maxTier = f.maxTier, price = f.price, sale = f.owner == nil,
        role = role == 'owner' and 'owner' or role and (role.guest and 'guest' or 'crew') or nil, keypad = f.s.access.pin ~= nil, invited = mine ~= nil and not mine.accepted, admin = role == nil and FW.IsAdmin(ctx.src) or nil, blocked = not pass and why or nil,
        funds = FW.Balance(ctx.src, Config.Money.account), levels = f.levels, power = Sim.Level('power', f.levels.power), storage = Sim.Level('storage', f.levels.storage),
        crew = Sim.Level('security', f.levels.security),
    }
end)

Core.Register('buy', { facility = 'arg', args = { id = V.int(1, 1e9) }, where = 'entrance', limit = { 2, 5000 } }, function(ctx)
    local f = ctx.f
    if f.owner then return false, 'This facility already has an owner' end
    local pass, why = gate(f, ctx.src)
    if not pass then return false, why end
    f.owner = ctx.id -- taken before the money call, so two buyers can never both pay
    if not FW.Charge(ctx.src, f.price, 'facility-purchase') then f.owner = nil return false, 'You do not have enough money for this' end
    f.ownerName = FW.Name(ctx.src)
    f.billNext = Core.Now() + Config.Billing.reviewHours * 3600
    f.autopay, f.bill, f.disconnected = false, 0, false
    f.crew[ctx.id] = nil
    if not next(f.equipment) then f.s = Facilities.State({}) f.tripped = false Rigs.Refresh(f) end -- a new owner finds the building dark
    Log.Add(f, f.ownerName, 'owner', 'Bought the facility')
    DB.SaveFacility(f)
    DB.DeleteCrew(f, ctx.id)
    DB.Ledger(f, ctx.id, 'purchase', -f.price)
    Facilities.SendPublic()
    return true
end)

Core.Register('enter', { facility = 'arg', args = { id = V.int(1, 1e9) }, where = 'entrance', perm = 'member', adminBypass = true, limit = { 6, 5000 } }, function(ctx)
    local f = ctx.f
    Core.sessions[ctx.src] = nil -- the check above proved that they stand outside
    local pass, why = gate(f, ctx.src)
    if not pass and not FW.IsAdmin(ctx.src) then return false, why end
    local ok, reason = Access.Pass(ctx, f)
    if not ok then return false, reason end
    Facilities.Put(ctx.src, f)
    return { shell = f.shell, world = Equipment.World(f), room = Facilities.Room(f), label = f.label, back = f.entrance, guest = type(ctx.role) == 'table' and ctx.role.guest or nil }
end)

Core.Register('leave', { where = 'exit', limit = { 4, 5000 } }, function(ctx)
    local f, s = ctx.f, Core.sessions[ctx.src]
    Core.sessions[ctx.src] = nil
    Bench.Drop(ctx.src)
    Work.Drop(ctx.src)
    SetPlayerRoutingBucket(ctx.src, s.bucket or 0)
    Core.ClearEntry(ctx.src)
    return { back = f.entrance }
end)

Core.Register('invite:answer', { facility = 'arg', args = { id = V.int(1, 1e9), accept = V.bool }, where = 'entrance', limit = { 3, 5000 } }, function(ctx, a)
    local m = ctx.f.crew[ctx.id]
    if not m or m.accepted then return false, 'There is no open invitation' end
    if a.accept then
        m.accepted, m.name = true, FW.Name(ctx.src)
        DB.SaveCrew(ctx.f, m)
        Core.Notify(FW.Source(ctx.f.owner), 'success', 'Crew', m.name .. ' joined your crew')
    else
        ctx.f.crew[ctx.id] = nil
        DB.DeleteCrew(ctx.f, ctx.id)
    end
    Facilities.Sync(ctx.f, false)
    return true
end)

-- ── laptop session ──────────────────────────────────────────────────────────
Core.Register('laptop:open', { where = 'laptop', perm = 'view', adminBypass = true, limit = { 5, 5000 } }, function(ctx)
    Core.sessions[ctx.src].ui = true
    return Facilities.Snapshot(ctx.f, ctx.src)
end)

Core.Register('laptop:close', { limit = { 10, 5000 } }, function(ctx)
    Core.sessions[ctx.src].ui = false
    return true
end)

-- ── upgrades (owner) ────────────────────────────────────────────────────────
function Facilities.InfraPrice(key, level)
    return math.floor(Config.Infrastructure[key].price * Config.UpgradeFactor ^ (level - 1))
end

Core.Register('infra:upgrade', { args = { key = V.key(Config.Infrastructure) }, where = 'laptop', perm = 'owner', limit = { 4, 5000 } }, function(ctx, a)
    local f = ctx.f
    local lvl = f.levels[a.key]
    if lvl >= Config.MaxTier then return false, 'Already at the highest level' end
    if lvl >= f.tier then return false, 'Raise the tier of the facility first (Overview, Upgrades)' end
    local price = Facilities.InfraPrice(a.key, lvl)
    if not FW.Charge(ctx.src, price, 'facility-upgrade') then return false, 'You do not have enough money for this' end
    f.levels[a.key] = lvl + 1
    DB.SaveFacility(f)
    DB.Ledger(f, ctx.id, 'upgrade', -price, a.key)
    Log.Add(f, ctx, 'upgrade', ('%s to level %d'):format(Config.Infrastructure[a.key].label, lvl + 1))
    Rigs.Refresh(f)
    Facilities.Sync(f, false)
    return true
end)

Core.Register('tier:upgrade', { where = 'laptop', perm = 'owner', limit = { 3, 5000 } }, function(ctx)
    local f = ctx.f
    if f.tier >= f.maxTier then return false, 'This building can not grow any further' end
    local price = Config.TierPrice[f.tier + 1]
    if not price then return false, 'Not available' end
    if not FW.Charge(ctx.src, price, 'facility-tier') then return false, 'You do not have enough money for this' end
    f.tier = f.tier + 1
    DB.SaveFacility(f)
    DB.Ledger(f, ctx.id, 'tier', -price, 'tier ' .. f.tier)
    Log.Add(f, ctx, 'upgrade', 'Expanded to tier ' .. f.tier)
    Facilities.Sync(f, false)
    return true
end)

--- The next larger building this facility could move into: { id, label, price, tier }
local SIZES = { 'compact', 'industrial', 'mega' }
function Facilities.NextShell(f)
    for i, id in ipairs(SIZES) do
        if id == f.shell then
            local n = SIZES[i + 1]
            if not n or not Config.ShellPrice[n] then return nil end
            return { id = n, label = Config.Shells[n].label, price = Config.ShellPrice[n], tier = Config.Shells[n].minTier }
        end
    end
end

--- Moves everything into a larger building. Equipment keeps its place where it fits, the rest goes to storage.
Core.Register('shell:upgrade', { where = 'laptop', perm = 'owner', limit = { 2, 5000 } }, function(ctx)
    local f = ctx.f
    local n = Facilities.NextShell(f)
    if not n then return false, 'There is no larger building' end
    if f.tier < n.tier then return false, ('Needs a tier %d facility'):format(n.tier) end
    if f.live and f.live.online > 0 then return false, 'Stop every rig first' end
    for _, e in pairs(f.equipment) do if e.busy and next(e.busy) then return false, 'Somebody is working on a rack' end end
    if not FW.Charge(ctx.src, n.price, 'facility-building') then return false, 'You do not have enough money for this' end
    f.shell = n.id
    f.s.legacy = nil
    local list, kept, leases = {}, {}, {}
    for _, e in pairs(f.equipment) do list[#list + 1] = e end
    table.sort(list, function(a, b) return (a.level or 1) < (b.level or 1) end)
    local moved = 0
    for _, e in ipairs(list) do
        local pos = { x = e.x, y = e.y, z = e.z, h = e.h, parent = e.parent and kept[e.parent] and e.parent or nil }
        if Catalog.Cat[Catalog.Items[e.item].cat].wall then local w = Placement.OnWall(f.shell, e.item, e.x, e.y) pos = { x = w.x, y = w.y, z = w.z, h = w.h } end
        if Placement.Check(f.shell, kept, e.item, pos) then
            e.x, e.y, e.z, e.h, e.parent = pos.x, pos.y, pos.z, pos.h, pos.parent
            kept[e.id] = e
            DB.SaveEquipment(f, e)
        else -- a rack goes into storage with its parts still mounted
            moved = moved + 1
            for _, p in pairs(Equipment.Parts(f, e.id)) do if p.d.tn then leases[#leases + 1] = p end end
            DB.DeleteEquipment(e.id)
            Components.Put(f, f.components[e.id], 'storage')
        end
    end
    f.equipment = kept
    for _, p in ipairs(leases) do Colo.End(f, p, 'The rack was moved out') end -- rented cards never go into somebody's storage
    DB.SaveFacility(f)
    DB.Ledger(f, ctx.id, 'building', -n.price, n.id)
    Log.Add(f, ctx, 'upgrade', 'Moved into the ' .. n.label)
    Rigs.Refresh(f)
    for src, s in pairs(Core.sessions) do if s.id == f.id then Facilities.Eject(src, true) Core.Notify(src, 'success', f.label, 'The new building is ready. Go in again.', 9000) end end
    return { moved = moved }
end)

-- ── crew (owner) ────────────────────────────────────────────────────────────
local PERMS = V.map(function(k) return (Core.Perms[k] or k == 'card') and k or nil end, V.bool, 10)

Core.Register('crew:invite', { args = { target = V.int(1, 65535), perms = PERMS }, where = 'laptop', perm = 'owner', limit = { 4, 10000 } }, function(ctx, a)
    local f = ctx.f
    if a.target == ctx.src then return false, 'You already own this place' end
    local id = FW.Identifier(a.target)
    -- they answer at the door anyway; without this an owner could look up every player on the server
    local s, p, e = Core.sessions[a.target], Core.PlayerPos(a.target), f.entrance
    local close = s and s.id == f.id or p and not Core.OwnBucket(GetPlayerRoutingBucket(a.target)) and #(p - vector3(e.x, e.y, e.z)) <= Config.Distance.invite
    if not id or not close then return false, 'This player is not at the entrance' end
    if f.crew[id] then return false, 'Already in your crew or invited' end
    local n = 0
    for _ in pairs(f.crew) do n = n + 1 end
    if n >= Sim.Level('security', f.levels.security) then return false, 'All crew seats are taken' end
    f.crew[id] = { identifier = id, name = FW.Name(a.target), perms = a.perms, accepted = false }
    DB.SaveCrew(f, f.crew[id])
    Core.Notify(a.target, 'info', 'Crew invitation', ('You are invited to %s. Go to the entrance to answer.'):format(f.label), 9000)
    Facilities.Sync(f, false)
    return true
end)

Core.Register('crew:perms', { args = { id = V.serial, perms = PERMS }, where = 'laptop', perm = 'owner', limit = { 15, 5000 } }, function(ctx, a)
    local m = byKey(ctx.f, a.id)
    if not m then return false, 'Not in your crew' end
    m.perms = a.perms
    Log.Add(ctx.f, ctx, 'crew', 'Changed the rights of ' .. m.name)
    DB.SaveCrew(ctx.f, m)
    Facilities.Sync(ctx.f, false)
    return true
end)

Core.Register('crew:remove', { args = { id = V.serial }, where = 'laptop', perm = 'owner', limit = { 6, 5000 } }, function(ctx, a)
    local f, m = ctx.f, byKey(ctx.f, a.id)
    if not m then return false, 'Not in your crew' end
    f.crew[m.identifier] = nil
    DB.DeleteCrew(f, m.identifier)
    Log.Add(f, ctx, 'crew', 'Removed ' .. m.name)
    local src = FW.Source(m.identifier)
    if src then
        if Core.sessions[src] and Core.sessions[src].id == f.id then Facilities.Eject(src) end
        Core.Notify(src, 'warning', 'Crew', ('You are no longer part of %s'):format(f.label))
    end
    Facilities.Sync(f, false)
    return true
end)
