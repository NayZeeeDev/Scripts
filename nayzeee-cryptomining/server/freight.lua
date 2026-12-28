--[[
    nayzeee-cryptomining - self pickup. Cheaper than a delivery: load the crates at the depot into a van and
    unload them at the entrance. The server counts crates and checks every position itself.
]]

Freight = { jobs = {} } -- order id -> { f, src, crates, loaded, delivered, van, at }

local function crates(o)
    local n = 0
    for k, q in pairs(o.items) do n = n + (k:sub(1, 1) == '@' and 1 or q) end
    return math.max(1, math.min(Config.Freight.maxCrates, math.ceil(n / Config.Freight.perCrate)))
end

function Freight.Stage(o)
    local j = Freight.jobs[o.id]
    return { crates = crates(o), loaded = j and j.loaded or 0, delivered = j and j.delivered or 0, by = j and j.name or nil }
end

local function order(f, id) for _, o in ipairs(f.orders) do if o.id == id and o.mode == 'pickup' then return o end end end

local function mine(src) for id, j in pairs(Freight.jobs) do if j.src == src then return j, id end end end

local function near(src, p, d)
    local q = Core.PlayerPos(src)
    return q ~= nil and ((q.x - p.x) ^ 2 + (q.y - p.y) ^ 2) ^ 0.5 <= d and math.abs(q.z - p.z) < 8
end

local function vanNear(src, j)
    if not j.van or not DoesEntityExist(j.van) then return false end
    local q, v = Core.PlayerPos(src), GetEntityCoords(j.van)
    return q ~= nil and #(q - v) <= Config.Freight.vanReach
end

local function finish(j) if j.van and DoesEntityExist(j.van) then DeleteEntity(j.van) end end

function Freight.Drop(src)
    local j, id = mine(src)
    if not j then return end
    finish(j)
    Freight.jobs[id] = nil
end

Core.Register('freight:claim', { args = { id = V.serial }, where = 'laptop', perm = 'storage', limit = { 4, 5000 } }, function(ctx, a)
    local f, o = ctx.f, order(ctx.f, a.id)
    if not o then return false, 'Order not found' end
    if o.ready > Core.Now() then return false, 'The depot is still packing' end
    local j = Freight.jobs[o.id]
    if j and j.src ~= ctx.src and GetPlayerName(j.src) then return false, j.name .. ' is already on the way' end
    if mine(ctx.src) then Freight.Drop(ctx.src) end
    Freight.jobs[o.id] = { f = f.id, src = ctx.src, name = FW.Name(ctx.src), crates = crates(o), loaded = 0, delivered = 0, at = 0 }
    Log.Add(f, ctx, 'order', 'Drives to the depot for ' .. o.id)
    Facilities.Sync(f, false)
    return { crates = crates(o), depot = Config.Freight.depot, entrance = f.entrance, label = f.label }
end)

Core.Register('freight:van', { facility = false, limit = { 3, 10000 } }, function(ctx)
    local j, F = mine(ctx.src), Config.Freight
    if not j then return false, 'You have no order to pick up' end
    if not near(ctx.src, F.depot, 25.0) then return false, 'You are too far away' end
    if j.van and DoesEntityExist(j.van) then return { net = NetworkGetNetworkIdFromEntity(j.van), plate = j.plate } end
    if j.spawning then return false, 'The van is on its way' end
    j.spawning = true
    local v = CreateVehicleServerSetter(joaat(F.model), 'automobile', F.van.x, F.van.y, F.van.z, F.van.h)
    local stop = GetGameTimer() + 5000
    while not DoesEntityExist(v) and GetGameTimer() < stop do Wait(50) end
    j.spawning = nil
    if not DoesEntityExist(v) then return false, 'No van available right now' end
    if mine(ctx.src) ~= j then DeleteEntity(v) return false, 'You have no order to pick up' end -- given up or left while it was spawning
    j.van, j.plate = v, ('MINE%04d'):format(math.random(0, 9999))
    SetVehicleNumberPlateText(v, j.plate)
    return { net = NetworkGetNetworkIdFromEntity(v), plate = j.plate }
end)

local function step(ctx, load)
    local j, id = mine(ctx.src)
    if not j then return false, 'You have no order to pick up' end
    local f = Facilities.Get(j.f)
    local o = f and order(f, id)
    if not o then Freight.jobs[id] = nil return false, 'The order is gone' end
    if GetGameTimer() - j.at < Config.Freight.seconds * 900 then return false, 'One crate at a time' end
    if not vanNear(ctx.src, j) then return false, 'The van is too far away' end
    if load then
        if not near(ctx.src, Config.Freight.depot, Config.Freight.vanReach) then return false, 'You are too far away' end
        if j.loaded >= j.crates then return false, 'Everything is loaded' end
        j.loaded = j.loaded + 1
    else
        if j.loaded < j.crates then return false, 'Load every crate first' end
        if not near(ctx.src, f.entrance, Config.Freight.vanReach + 6) then return false, 'You are too far away' end
        j.delivered = j.delivered + 1
    end
    j.at = GetGameTimer()
    if j.delivered >= j.crates then
        finish(j)
        Freight.jobs[id] = nil
        Market.Deliver(f, o)
        Log.Add(f, ctx, 'order', 'Brought in ' .. id)
        Facilities.Sync(f)
        return { done = true, crates = j.crates, loaded = j.loaded, delivered = j.delivered }
    end
    return { crates = j.crates, loaded = j.loaded, delivered = j.delivered }
end

Core.Register('freight:load', { facility = false, limit = { 6, 5000 } }, function(ctx) return step(ctx, true) end)
Core.Register('freight:unload', { facility = false, limit = { 6, 5000 } }, function(ctx) return step(ctx, false) end)
Core.Register('freight:cancel', { facility = false, limit = { 4, 5000 } }, function(ctx)
    if not mine(ctx.src) then return false, 'You have no order to pick up' end
    Freight.Drop(ctx.src)
    return true
end)
