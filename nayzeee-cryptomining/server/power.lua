--[[
    nayzeee-cryptomining - electricity: breaker panel, tariff, city grid, bill, auto-pay
]]

Power, Grid = {}, { hour = 12, band = 'day', factor = 1.0, demand = 1.0, level = 1.0, until_ = 0 }

-- ── tariff and city grid (the same for everybody) ───────────────────────────
local shown

function Grid.Update(dt)
    Grid.hour = Config.GetHour()
    Grid.band, Grid.factor = Sim.Band(Grid.hour)
    Grid.demand = 1 + math.sin(Core.Now() / 1700) * Config.Tariff.demand * 0.6 + math.sin(Core.Now() / 410) * Config.Tariff.demand * 0.4
    local now, E = Core.Now(), Config.GridEvents
    if Grid.level < 1 and now >= Grid.until_ then
        Grid.level = 1.0
        for _, f in pairs(Facilities.list) do if f.owner then Rigs.Refresh(f) Rigs.Tell(f, 'success', 'City power', 'The power is back') Rigs.Resume(f) end end
    elseif Grid.level >= 1 and E.chance > 0 and math.random() < E.chance * dt / 3600 then
        Grid.Outage(E.level[1] + math.random() * (E.level[2] - E.level[1]), math.random(E.minutes[1], E.minutes[2]))
    end
end

--- level = what is left of the supply (0 = blackout)
function Grid.Outage(level, minutes)
    Grid.level, Grid.until_ = level, Core.Now() + minutes * 60
    for _, f in pairs(Facilities.list) do
        if f.owner then
            Rigs.Tell(f, 'warning', level < 0.1 and 'Blackout' or 'Weak power', level < 0.1 and 'The whole city has no power. It comes back by itself' or ('The city only delivers %d%% of its power for a while'):format(math.floor(level * 100)))
            if Rigs.CheckLoad(f) then Facilities.Sync(f) end
        end
    end
end

--- Price of one kWh right now
function Grid.Rate() return Config.Billing.rate * (Config.Tariff.enabled and Grid.factor * Grid.demand or 1) end

function Grid.View()
    if shown and shown.at == Core.Now() then return shown end
    local bands = {}
    for h = 0, 23 do local b, k = Sim.Band(h) bands[h + 1] = { b, k } end
    shown = { at = Core.Now(), hour = Grid.hour, band = Grid.band, rate = Sim.Round(Grid.Rate(), 2), base = Config.Billing.rate, bands = bands, level = Sim.Round(Grid.level, 2), back = Grid.level < 1 and Grid.until_ or nil, on = Config.Tariff.enabled }
    return shown
end

-- ── panel ───────────────────────────────────────────────────────────────────
--- Is there power? Without a circuit: behind the main breaker.
function Power.On(f, circuit)
    if not f.s.main or f.tripped or f.disconnected or f.black then return false end
    return not circuit or not f.s.off[circuit] and not f.s.trip[circuit]
end

local function isCircuit(f, k) for _, c in ipairs(Catalog.Circuits(f.shell)) do if c == k then return true end end return false end

--- One circuit drops. The rest of the building keeps running.
function Power.Trip(f, k, load, limit)
    f.s.trip[k] = true
    local row = tonumber(k:match('^row(%d)$'))
    for _, e in pairs(f.equipment) do
        if row and e.rig and e.rig.running and Catalog.Row(f.shell, e.x) == row then
            e.rig.running, e.rig.resume = false, true
            DB.SaveEquipment(f, e)
        end
    end
    Log.Add(f, nil, 'breaker', ('%s tripped at %.1f of %.1f kW'):format(Catalog.CircuitLabel(k), load, limit))
    Rigs.Tell(f, 'error', Catalog.CircuitLabel(k) .. ': switch dropped', ('Too much power: %.1f of %.1f kW. Stop a rig on this row, then push the switch up again.'):format(load, limit))
end

--- Panel by hand. circuit = 'main' or one of the circuits
Core.Register('panel:set', { args = { circuit = V.str(8, '^%l+%d?$'), on = V.bool }, where = 'panel', perm = 'rigs', limit = { 12, 5000 } }, function(ctx, a)
    local f, s = ctx.f, ctx.f.s
    if a.circuit == 'main' then
        if a.on then
            if f.disconnected then return false, 'Your power was cut off. Pay the electricity bill first' end
            if s.main and not f.tripped then return true end
            local first = not s.started
            s.main, s.started, f.tripped = true, true, false
            Log.Add(f, ctx, 'breaker', first and 'Powered the facility up for the first time' or 'Main breaker on')
            Rigs.Resume(f)
        else
            s.main = false
            Rigs.StopAll(f, true)
            Log.Add(f, ctx, 'breaker', 'Main breaker off')
        end
    else
        if not isCircuit(f, a.circuit) then return false, 'There is no such breaker' end
        local was = s.trip[a.circuit]
        s.trip[a.circuit], s.off[a.circuit] = nil, not a.on or nil
        local row = tonumber(a.circuit:match('^row(%d)$'))
        if row and not a.on then
            for _, e in pairs(f.equipment) do
                if e.rig and e.rig.running and Catalog.Row(f.shell, e.x) == row then e.rig.running, e.rig.resume = false, true DB.SaveEquipment(f, e) end
            end
        elseif row then Rigs.Resume(f, row) end
        Log.Add(f, ctx, 'breaker', ('%s %s'):format(Catalog.CircuitLabel(a.circuit), was and a.on and 'reset' or a.on and 'on' or 'off'))
    end
    DB.SaveFacility(f)
    local dropped = Rigs.CheckLoad(f)
    Facilities.Sync(f)
    if dropped then return false, 'It dropped again: too much power is used. Stop a rig first' end
    return { room = Facilities.Room(f) }
end)

Core.Register('panel:open', { where = 'panel', perm = 'member', adminBypass = true, limit = { 6, 5000 } }, function(ctx)
    local f = ctx.f
    local live = f.live or Rigs.Refresh(f)
    local list = {}
    for _, k in ipairs(Catalog.Circuits(f.shell)) do list[#list + 1] = { id = k, label = Catalog.CircuitLabel(k), load = Sim.Round(live.rows[k] or 0, 2), limit = live.limits[k] and Sim.Round(live.limits[k], 1) or nil } end
    return { room = Facilities.Room(f), list = list, load = live.load, capacity = live.capacity, can = Core.Can(f, ctx.id, 'rigs'), disconnected = f.disconnected }
end)

-- kept from version 1. The breaker is reset where it hangs, not from the laptop
Core.Register('power:reset', { where = 'panel', perm = 'rigs', limit = { 3, 5000 } }, function(ctx)
    local f = ctx.f
    if not f.tripped then return false, 'The breaker is fine' end
    f.tripped, f.s.main = false, true
    Rigs.Resume(f)
    DB.SaveFacility(f)
    Facilities.Sync(f)
    return true
end)

-- ── bill ────────────────────────────────────────────────────────────────────
local function reconnect(f)
    if f.disconnected then
        f.disconnected = false
        Rigs.Resume(f)
    end
end

--- Bill review. Runs from the simulation step. Returns true when the supply was cut or restored.
function Power.Review(f)
    local now = Core.Now()
    if f.billNext == 0 then f.billNext = now + Config.Billing.reviewHours * 3600 return end
    if now < f.billNext then return end
    while f.billNext <= now do f.billNext = f.billNext + Config.Billing.reviewHours * 3600 end
    local due = math.floor(f.bill)
    if due <= 0 then return end
    if f.autopay and f.owner then
        local src = FW.Source(f.owner)
        local paid
        if src then paid = FW.Take(src, Config.Money.account, due, 'electricity') else paid = FW.TakeOffline(f.owner, due) end
        if paid then
            f.bill = math.max(0, f.bill - due)
            DB.Ledger(f, f.owner, 'power', -due, 'auto-pay')
            Core.Notify(src, 'success', f.label, ('Electricity bill of $%d was paid'):format(due))
            local back = f.disconnected
            reconnect(f)
            return back
        end
        Core.Notify(src, 'warning', f.label, 'The electricity bill could not be paid: not enough money in the bank')
    end
    if f.bill >= Config.Billing.floor and not f.disconnected then
        f.disconnected = true
        Rigs.StopAll(f, true)
        Log.Add(f, nil, 'power', 'Supply disconnected: the bill was not paid')
        Rigs.Tell(f, 'error', 'Power cut off', ('The electricity bill of $%d was not paid. Pay it on the laptop'):format(due))
        return true
    end
end

Core.Register('power:pay', { where = 'laptop', perm = 'power', limit = { 3, 5000 } }, function(ctx)
    local f = ctx.f
    local due = math.ceil(f.bill)
    if due < 1 then return false, 'There is nothing to pay' end
    if not FW.Charge(ctx.src, due, 'electricity') then return false, 'You do not have enough money for this' end
    f.bill = 0
    DB.Ledger(f, ctx.id, 'power', -due)
    Log.Add(f, ctx, 'power', ('Paid the electricity bill of $%d'):format(due))
    reconnect(f)
    Rigs.Refresh(f)
    DB.SaveFacility(f)
    Facilities.Sync(f)
    return { paid = due }
end)

-- auto-pay spends the owner's money, so only the owner can switch it
Core.Register('power:auto', { args = { on = V.bool }, where = 'laptop', perm = 'owner', limit = { 6, 5000 } }, function(ctx, a)
    ctx.f.autopay = a.on
    DB.SaveFacility(ctx.f)
    Facilities.Sync(ctx.f, false)
    return true
end)

--- Thermostat target and what the batteries are for
Core.Register('climate:set', { args = { target = V.optional(V.num(18, 40)), battery = V.optional(V.str(8, '^%l+$')) }, where = 'laptop', perm = 'rigs', limit = { 12, 5000 } }, function(ctx, a)
    local f = ctx.f
    if a.target then
        if not (f.live and f.live.thermostat) then return false, 'Buy a thermostat and hang it on a wall first' end
        f.s.target = Sim.Round(a.target, 1)
    end
    if a.battery then
        if a.battery ~= 'peak' and a.battery ~= 'backup' then return false, 'This does not exist' end
        f.s.battery = a.battery
    end
    Rigs.Refresh(f)
    DB.SaveFacility(f)
    Facilities.Sync(f)
    return true
end)
