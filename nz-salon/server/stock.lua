-- 25 products. `uses` and `present` describe the bottle on the shelf, `rack` is
-- how many sealed bottles are in the stock room.

local function save(sal, id)
    local s = sal.stock[id]
    MySQL.update('UPDATE nzsalon_stock SET uses = ?, present = ?, rack = ? WHERE salon = ? AND product = ?', { s.uses, s.present and 1 or 0, s.rack, sal.id, id })
    S.pushStock(sal)
end

local SHELF = { dye = 'colourShelf', polish = 'polishWall' }

--- Take one use out of the bottle on the shelf. False when it is empty.
function S.useProduct(sal, id)
    local s, p = sal.stock[id], Logic.products[id]
    if not s or not s.present or s.uses < 1 then return false end
    s.uses = s.uses - 1
    if s.uses == 0 and p.kind == 'polish' then s.present = false end  -- empty polishes leave the wall
    save(sal, id)
    if s.rack == 0 and s.uses <= Config.Stock.lowAt then
        S.tellStaff(sal, (s.uses == 0 and '%s has run out and there is no spare. Order more at the desk.' or '%s is almost empty and there is no spare. Order more at the desk.'):format(p.name), true)
    end
    return true
end

-- Swapping an empty bottle: shelf -> bin -> rack -> shelf --------------------
RPC.on('stock:take_empty', { staff = true, near = 'colourShelf' }, function(src, d, sal)
    local s, p = sal.stock[d.product], Logic.products[d.product]
    if not s or p.kind ~= 'dye' then return nil, 'Unknown bottle.' end
    if S.carry[src] then return nil, 'Your hands are full.' end
    if not s.present or s.uses > 0 then return nil, 'That bottle is not empty.' end
    s.present = false
    save(sal, d.product)
    S.setCarry(src, { sal = sal, kind = 'empty', product = d.product })
    return true
end)

RPC.on('stock:trash', { staff = true, near = 'bin' }, function(src)
    local c = S.carry[src]
    if not c or c.kind ~= 'empty' then return nil, 'You have nothing to throw away.' end
    S.setCarry(src, nil)
    return true
end)

RPC.on('stock:take_new', { staff = true, near = 'rack' }, function(src, d, sal)
    local s = sal.stock[d.product]
    if not s then return nil, 'Unknown bottle.' end
    if S.carry[src] then return nil, 'Your hands are full.' end
    if s.present then return nil, 'The shelf still has one of those.' end
    if s.rack < 1 then return nil, 'None left in the stock room. Order more from the Inventory tab.' end
    s.rack = s.rack - 1
    save(sal, d.product)
    S.setCarry(src, { sal = sal, kind = 'new', product = d.product })
    return true
end)

RPC.on('stock:place', { staff = true }, function(src, _, sal)
    local c = S.carry[src]
    if not c or c.kind ~= 'new' or c.sal ~= sal then return nil, 'You are not holding a new bottle.' end
    local s = sal.stock[c.product]
    if not S.near(src, sal.layout[SHELF[Logic.products[c.product].kind]]) then return nil, 'You are too far away.' end
    if s.present and s.uses > 0 then return nil, 'That space on the shelf is taken.' end
    s.present, s.uses = true, Config.Uses
    save(sal, c.product)
    S.setCarry(src, nil)
    return true
end)

--- Mid-service rescue: one full bottle straight onto the shelf at a markup.
local buying = {}
RPC.on('stock:emergency', { staff = true }, function(src, d, sal)
    local p, s = Logic.products[d.product], sal.stock[d.product]
    if not p then return nil, 'Unknown bottle.' end
    if not S.sessions[src] then return nil, 'Only available while you are with a client.' end
    if s.present and s.uses > 0 then return nil, ('There is still some %s left.'):format(p.name) end
    for _, c in pairs(S.carry) do if c.sal == sal and c.product == d.product and c.kind == 'new' then return nil, 'Someone is already bringing a fresh one.' end end
    if buying[s] then return nil, 'That bottle is already on its way.' end
    buying[s] = true
    local price = Logic.round(p.price * Config.Stock.emergencyMultiplier)
    local paid = Bridge.remove(src, price, 'salon-emergency-stock')
    buying[s] = nil
    if not paid then return nil, ('You need $%d in the bank.'):format(price) end
    s.present, s.uses = true, Config.Uses
    save(sal, d.product)
    return { price = price, name = p.name }
end)

-- Orders and delivery --------------------------------------------------------
local function toKerb(sal, id)
    if not sal.transit[id] then return end
    sal.transit[id] = nil
    sal.boxes[#sal.boxes + 1] = { id = id, count = sal.orders[id].count }
    S.pushBoxes(sal)
    S.tellStaff(sal, ('Vanity Salon Supply is outside with %d bottles.'):format(sal.orders[id].count))
end

function S.loadOrders(sal, rows)
    for _, r in ipairs(rows) do
        sal.orders[r.id] = { items = json.decode(r.items), count = r.count }
        sal.boxes[#sal.boxes + 1] = { id = r.id, count = r.count }
    end
end

--- What is on its way and what is on the kerb, for the Inventory tab.
function S.deliveries(sal)
    local out = { road = 0, kerb = 0 }
    for id in pairs(sal.transit) do out.road = out.road + sal.orders[id].count end
    for _, b in ipairs(sal.boxes) do out.kerb = out.kerb + b.count end
    return out
end

local function dispatch(sal, id, src)
    local host = S.near(src, sal.layout.dropBox, 200.0) and src or nil
    sal.transit[id] = { host = host, at = GetGameTimer() }
    if host then TriggerClientEvent('nz_salon:delivery', host, id, sal.id) end
    SetTimeout((host and Config.Stock.travelTimeout or 30) * 1000, function() toKerb(sal, id) end)
end

function S.canOrder(sal, src) return S.isOwner(sal, src) or (sal.owner == nil and S.isStaff(sal, src)) end

RPC.on('stock:order', { near = 'reception' }, function(src, d, sal)
    if not S.canOrder(sal, src) then return nil, 'Only the owner can order stock.' end
    if type(d.items) ~= 'table' then return nil, 'Your order is empty.' end
    local items, count, total, max = {}, 0, 0, Config.Stock.maxOrder
    for id, n in pairs(d.items) do
        local p = Logic.products[id]
        if not p or not Logic.int(n, 0, max) then return nil, 'That order is not valid.' end
        if n > 0 then items[id] = n; count = count + n; total = total + n * p.price end
    end
    if count == 0 then return nil, 'Your order is empty.' end
    if count > max then return nil, ('One truck holds %d bottles.'):format(max) end
    if not Bridge.remove(src, total, 'salon-stock') then return nil, ('You need $%d in the bank.'):format(total) end
    local id = MySQL.insert.await('INSERT INTO nzsalon_orders (salon, items, count) VALUES (?, ?, ?)', { sal.id, json.encode(items), count })
    if not id then Bridge.add(src, total, 'salon-stock-refund'); return nil, 'The order did not go through. You were not charged.' end
    sal.orders[id] = { items = items, count = count }
    dispatch(sal, id, src)
    return { count = count, total = total, deliveries = S.deliveries(sal) }
end)

RPC.on('box:dropped', {}, function(src, d, sal)
    local t = sal.transit[d.id]
    if not t or t.host ~= src or GetGameTimer() - t.at < 8000 then return nil end
    toKerb(sal, d.id)
    return true
end)

RPC.on('box:pick', { staff = true, near = 'dropBox' }, function(src, _, sal)
    if S.carry[src] or sal.vac.holder == src then return nil, 'Your hands are full.' end
    local b = table.remove(sal.boxes, 1)
    if not b then return nil, 'There is nothing to pick up.' end
    S.pushBoxes(sal)
    S.setCarry(src, { sal = sal, kind = 'box', id = b.id, count = b.count })
    return true
end)

--- Unpacking goes onto the stock room rack; shelves are refilled from there by hand.
RPC.on('box:store', { staff = true, near = 'rack' }, function(src, _, sal)
    local c = S.carry[src]
    if not c or c.kind ~= 'box' or c.sal ~= sal then return nil, 'You are not carrying a crate.' end
    S.setCarry(src, nil)
    for id, n in pairs(sal.orders[c.id].items) do
        sal.stock[id].rack = sal.stock[id].rack + n
        save(sal, id)
    end
    sal.orders[c.id] = nil
    MySQL.update('DELETE FROM nzsalon_orders WHERE id = ?', { c.id })
    return { count = c.count }
end)

--- Put whatever a player holds back where it came from: they left, clocked out
--- or chose to.
function S.dropCarry(src)
    local c = S.carry[src]
    if not c then return false end
    local sal = c.sal
    if c.kind == 'box' then
        sal.boxes[#sal.boxes + 1] = { id = c.id, count = c.count }
        S.pushBoxes(sal)
    else
        local s = sal.stock[c.product]
        if c.kind == 'new' then s.rack = s.rack + 1
        elseif not s.present then s.present, s.uses = true, 0 end
        save(sal, c.product)
    end
    S.setCarry(src, nil)
    return true
end
RPC.on('stock:return', { anywhere = true }, function(src) return S.dropCarry(src) or nil, 'You are not holding anything.' end)
