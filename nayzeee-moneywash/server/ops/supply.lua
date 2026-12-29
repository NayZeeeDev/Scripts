--[[ Facilities: wallet, shipments, the pickup at the dock ]]

local O, R, C = Config.Ops, OpsRules, Catalog
local now = os.time

Ops.on('wallet:add', { where = 'laptop' }, function(ctx, a)
    local f, amount = ctx.f, Ops.int(a.amount, 1, O.walletMax)
    if not amount then return false, 'Enter an amount.' end
    if f.wallet + amount > O.walletMax then return false, ('The wallet holds %s at most.'):format(NZ.money(O.walletMax)) end
    if Bridge.getAccount(ctx.src, O.account) < amount then return false, 'You do not have that much in the bank.' end
    if not Bridge.removeAccount(ctx.src, O.account, amount, 'facility wallet') then return false, 'The payment failed.' end
    f.wallet = f.wallet + amount
    f.guide.fund = true
    Ops.log(f, 'money', 'Wallet funded', ctx.name, amount, ctx.name)
    Ops.sync(f)
    return { wallet = f.wallet }
end)
Ops.on('wallet:take', { where = 'laptop', perm = 'owner' }, function(ctx, a)
    local f, amount = ctx.f, Ops.int(a.amount, 1, O.walletMax)
    if not amount or not Ops.pay(f, amount) then return false, 'The wallet is short.' end
    Bridge.addMoney(ctx.src, O.account, amount, 'facility wallet')
    Ops.log(f, 'money', 'Taken from the wallet', ctx.name, -amount, ctx.name)
    Ops.sync(f)
    return { wallet = f.wallet }
end)

---------------------------------------------------------------------------------------------------
-- shipments
---------------------------------------------------------------------------------------------------
local function describe(key) return C.Items[key] or C.Supplies[key] end

--- Machines become crates in the inventory of `src`; the rest goes into the stock. Returns what did not fit.
local function unload(f, src, lines)
    local rest, got = {}, 0
    for _, l in ipairs(lines) do
        if C.Items[l.key] then
            local left = l.qty
            for _ = 1, l.qty do
                local serial = Ops.newCrate(l.key)
                if not Ops.giveCrate(src, serial) then
                    Ops.crates[serial] = nil
                    MySQL.update('DELETE FROM nzmw_crates WHERE serial = ?', { serial })
                    break
                end
                left, got = left - 1, got + 1
            end
            if left > 0 then rest[#rest + 1] = { key = l.key, qty = left, price = l.price } end
        else
            local s = C.Supplies[l.key]
            if s.kind == 'fitting' then f.fittings[l.key] = math.min(s.max, (f.fittings[l.key] or 0) + l.qty) else f.stock[l.key] = (f.stock[l.key] or 0) + l.qty end
            got = got + l.qty
        end
    end
    return rest, got
end

local function fittingsOnOrder(f, key)
    local n = f.fittings[key] or 0
    for _, o in ipairs(f.orders) do for _, l in ipairs(o.lines) do if l.key == key then n = n + l.qty end end end
    return n
end

Ops.on('order:create', { where = 'laptop', perm = 'buy' }, function(ctx, a)
    local f, D = ctx.f, O.delivery
    if type(a.lines) ~= 'table' then return false, 'Nothing selected.' end
    if #f.orders >= O.maxOrders + R.fx(f, 'orders') then return false, 'Collect your open orders first.' end
    local lines, total, tier = {}, 0, R.skill(f, 'facility')
    for key, qty in pairs(a.lines) do
        local d, n = describe(key), Ops.int(qty, 1, D.maxPerItem)
        if not d or not n then return false, ('Between 1 and %d per item.'):format(D.maxPerItem) end
        if d.tier and d.tier > tier then return false, ('%s needs facility tier %d.'):format(d.label, d.tier) end
        if d.max and fittingsOnOrder(f, key) + n > d.max then return false, ('%s: %d at most.'):format(d.label, d.max) end
        lines[#lines + 1] = { key = key, qty = n, price = d.price * n }
        total = total + d.price * n
    end
    if #lines == 0 then return false, 'Nothing selected.' end
    if #lines > D.maxLines then return false, ('%d lines per shipment at most.'):format(D.maxLines) end
    table.sort(lines, function(x, y) return x.key < y.key end)
    if not Ops.pay(f, total) then return false, ('The wallet needs %s more.'):format(NZ.money(total - f.wallet)) end
    f.guide.order = true
    local o = { id = f.nextOrder, lines = lines, total = total, at = now(), ready = now() + math.floor(D.prepare * (1 - R.fx(f, 'prep'))), by = ctx.name }
    f.nextOrder = f.nextOrder + 1
    Ops.log(f, 'money', ('Shipment %d'):format(o.id), 'Equipment and supplies', -total, ctx.name)
    if D.mode == 'instant' then
        local rest = unload(f, ctx.src, lines)
        f.guide.collect = true
        if #rest > 0 then o.lines, o.ready = rest, now() f.orders[#f.orders + 1] = o end
        Ops.sync(f)
        return { id = o.id, instant = #rest == 0 }
    end
    f.orders[#f.orders + 1] = o
    Ops.sync(f)
    return { id = o.id, ready = o.ready }
end)

local function order(f, id) for i, o in ipairs(f.orders) do if o.id == tonumber(id) then return o, i end end end

Ops.on('order:cancel', { where = 'laptop', perm = 'buy' }, function(ctx, a)
    local f = ctx.f
    local o, i = order(f, a.id)
    if not o then return false, 'That order is gone.' end
    if o.loading and now() - o.loading < 30 then return false, 'It is being loaded right now.' end
    local back = 0
    for _, l in ipairs(o.lines) do back = back + math.floor(describe(l.key).price * l.qty * 0.8) end
    table.remove(f.orders, i)
    f.wallet = f.wallet + back
    Ops.log(f, 'money', ('Shipment %d cancelled'):format(o.id), '80% refunded', back, ctx.name)
    Ops.sync(f)
    return { back = back }
end)

Ops.on('order:assign', { where = 'laptop', perm = 'buy' }, function(ctx, a)
    local f = ctx.f
    local o = order(f, a.id)
    if not o then return false, 'That order is gone.' end
    if a.cid and a.cid ~= f.owner and not (f.members[a.cid] and Ops.can(f, a.cid, 'pickup')) then return false, 'That person can not collect orders.' end
    o.runner = a.cid or nil
    o.runnerName = a.cid and (f.members[a.cid] and f.members[a.cid].name or f.ownerName) or nil
    local s = a.cid and Bridge.getSourceByIdentifier(a.cid)
    if s then
        Ops.toast(s, 'Pickup assigned', ('Shipment %d for %s waits at the dock.'):format(o.id, f.label), 'info', 9000)
        TriggerClientEvent('nzmw:ops:dock', s, { x = O.delivery.dock.x, y = O.delivery.dock.y, z = O.delivery.dock.z })
    end
    Ops.sync(f)
    return true
end)

--- Orders this player may load at the dock
local function mine(cid)
    local out = {}
    for _, f in pairs(Ops.list) do
        if f.owner and Ops.can(f, cid, 'pickup') then
            for _, o in ipairs(f.orders) do if not o.runner or o.runner == cid or f.owner == cid then out[#out + 1] = { f = f, o = o } end end
        end
    end
    table.sort(out, function(a, b) return a.o.ready < b.o.ready end)
    return out
end

local function atDock(src)
    local ped, d = GetPlayerPed(src), O.delivery.dock
    if not ped or ped == 0 or GetPlayerRoutingBucket(src) ~= 0 then return false end
    return #(GetEntityCoords(ped) - vec3(d.x, d.y, d.z)) <= O.distance.dock
end

local loading = {}
Ops.on('dock:start', { where = 'any' }, function(ctx)
    if not atDock(ctx.src) then return false, 'You are too far away.' end
    local list = mine(ctx.cid)
    if #list == 0 then return false, 'There is no order for you.' end
    local pick
    for _, x in ipairs(list) do if x.o.ready <= now() and not (x.o.loading and now() - x.o.loading < 30) then pick = x break end end
    if not pick then return false, ('Still packing. Ready in %d seconds.'):format(math.max(1, list[1].o.ready - now())) end
    pick.o.loading = now()
    loading[ctx.src] = { f = pick.f.id, id = pick.o.id, at = GetGameTimer() }
    return { ms = O.delivery.load, label = pick.f.label, id = pick.o.id }
end)
Ops.on('dock:cancel', { where = 'any' }, function(ctx)
    local l = loading[ctx.src]
    local o = l and Ops.list[l.f] and order(Ops.list[l.f], l.id)
    if o then o.loading = nil end
    loading[ctx.src] = nil
    return true
end)
Ops.on('dock:finish', { where = 'any' }, function(ctx)
    local l = loading[ctx.src]
    loading[ctx.src] = nil
    local f = l and Ops.list[l.f]
    if not f then return false, 'You were interrupted.' end
    local o, i = order(f, l.id)
    if not o then return false, 'That order is gone.' end
    o.loading = nil
    if not atDock(ctx.src) or GetGameTimer() - l.at < O.delivery.load * 0.9 then return false, 'You were interrupted.' end
    if not Ops.can(f, ctx.cid, 'pickup') then return false, 'Your role does not cover that.' end
    local rest, got = unload(f, ctx.src, o.lines)
    if got == 0 then return false, 'You can not carry any of it.' end
    f.guide.collect = true
    if #rest > 0 then o.lines = rest else table.remove(f.orders, i) end
    Ops.log(f, 'gear', ('Shipment %d collected'):format(o.id), ('%d items'):format(got), nil, ctx.name)
    Ops.sync(f)
    return { got = got, rest = #rest > 0, label = f.label }
end)
Ops.on('dock:list', { where = 'any' }, function(ctx)
    local n, next = 0, nil
    for _, x in ipairs(mine(ctx.cid)) do n = n + 1 next = next or x.o.ready end
    return { n = n, ready = next, now = now() }
end)
function Ops.dropLoading(src)
    local l = loading[src]
    local o = l and Ops.list[l.f] and order(Ops.list[l.f], l.id)
    if o then o.loading = nil end
    loading[src] = nil
end
