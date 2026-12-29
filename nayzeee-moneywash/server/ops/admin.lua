--[[ Facilities: registry for admins (/mwadmin, /mwcreator) ]]

local O, C = Config.Ops, Catalog

local function row(f)
    local n, members = 0, 0
    for _ in pairs(f.equip) do n = n + 1 end
    for _ in pairs(f.members) do members = members + 1 end
    return { id = f.id, label = f.label, shell = f.shell, price = f.price, owner = f.ownerName, sale = f.owner == nil, entrance = f.entrance, equip = n, members = members, wallet = f.wallet, dirty = OpsRules.dirty(f), clean = f.clean, inside = next(f.inside) ~= nil, rep = f.rep }
end
local function all()
    local out, shells = {}, {}
    for _, f in pairs(Ops.list) do out[#out + 1] = row(f) end
    table.sort(out, function(a, b) return a.id < b.id end)
    for id, s in pairs(Config.Shells) do shells[#shells + 1] = { id = id, label = s.label } end
    table.sort(shells, function(a, b) return a.id > b.id end)
    return { list = out, shells = shells }
end

local function spot(e)
    if type(e) ~= 'table' then return nil end
    local p = { x = tonumber(e.x), y = tonumber(e.y), z = tonumber(e.z), h = (tonumber(e.h) or 0) % 360 }
    if not p.x or not p.y or not p.z or math.abs(p.x) > 1e5 or math.abs(p.y) > 1e5 or math.abs(p.z) > 1e4 then return nil end
    return p
end
local function find(a) return Ops.list[tonumber(a.id)] end
local function put(name, fn) Ops.on('admin:' .. name, { where = 'any', admin = true }, fn) end
local function done(f, what, ctx) if f then Ops.save(f) end Ops.broadcast() Bridge.log('Facility registry', { { 'Admin', ctx.name }, { 'Change', what }, { 'Facility', f and f.label or '-' } }) return all() end
local function clear(f) local l = {} for s in pairs(f.inside) do l[#l + 1] = s end for _, s in ipairs(l) do Ops.exit(s, true) end end

put('list', function() return all() end)
put('create', function(ctx, a)
    local label, e, price = Ops.text(a.label, 32), spot(a.entrance), Ops.int(a.price, 0, 1e9)
    if not label or not e or not price or not Config.Shells[a.shell] then return false, 'Fill in name, size, price and entrance.' end
    local f = Ops.insert(label, a.shell, price, e)
    if not f then return false, 'Database error.' end
    return done(f, 'created', ctx)
end)
put('update', function(ctx, a)
    local f, label, price = find(a), Ops.text(a.label, 32), Ops.int(a.price, 0, 1e9)
    if not f or not label or not price then return false, 'Fill in name and price.' end
    if a.shell and a.shell ~= f.shell then
        if not Config.Shells[a.shell] then return false, 'Unknown size.' end
        if next(f.equip) or f.laptop then return false, 'Only an empty facility can change its size.' end
        clear(f)
        f.shell = a.shell
    end
    f.label, f.price = label, price
    return done(f, 'updated', ctx)
end)
put('entrance', function(ctx, a)
    local f, e = find(a), spot(a.entrance)
    if not f or not e then return false, 'Bad position.' end
    f.entrance = e
    return done(f, 'entrance moved', ctx)
end)
put('owner', function(ctx, a)
    local f, target = find(a), tonumber(a.target)
    if not f or not target or not GetPlayerName(target) then return false, 'No player with that ID.' end
    local cid = Bridge.getIdentifier(target)
    if not cid then return false, 'That player is not loaded in.' end
    f.owner, f.ownerName, f.members[cid] = cid, Bridge.getName(target), nil
    if not f.laptop then Inv.add(target, O.laptopItem, 1, { facility = f.id, description = f.label }) end
    return done(f, 'owner set', ctx)
end)
put('money', function(ctx, a)
    local f, n = find(a), Ops.int(a.amount, 1, 1e8)
    if not f or not n then return false, 'Enter an amount.' end
    f.wallet = f.wallet + n
    Ops.log(f, 'money', 'Added by an admin', ctx.name, n, ctx.name)
    Ops.sync(f)
    return done(f, 'wallet +' .. n, ctx)
end)
put('reset', function(ctx, a)
    local f = find(a)
    if not f then return false, 'Unknown facility.' end
    clear(f)
    f.owner, f.ownerName = nil, ''
    Ops.reset(f)
    return done(f, 'reset', ctx)
end)
put('delete', function(ctx, a)
    local f = find(a)
    if not f then return false, 'Unknown facility.' end
    clear(f)
    Ops.list[f.id] = nil
    MySQL.update('DELETE FROM nzmw_ops WHERE id = ?', { f.id })
    return done(nil, 'deleted ' .. f.label, ctx)
end)
--- Finish what is running, for testing
put('finish', function(ctx, a)
    local f = find(a)
    if not f then return false, 'Unknown facility.' end
    for _, e in pairs(f.equip) do if e.batch and not e.batch.done then e.batch.faultLeft, e.batch.endsAt = nil, os.time() if e.batch.left then e.batch.left = 0 end end end
    for _, o in ipairs(f.orders) do o.ready = os.time() end
    Ops.step(f, 0)
    Ops.sync(f)
    return done(f, 'timers finished', ctx)
end)
put('teleport', function(_, a)
    local f = find(a)
    if not f then return false, 'Unknown facility.' end
    return { to = f.entrance }
end)
