-- 25 products. `uses` and `present` describe the bottle on the shelf, `rack` is
-- how many sealed bottles are in the stock room.

function S.pushStock()
    local out = {}
    for id, s in pairs(S.stock) do out[id] = { s.uses, s.present and 1 or 0, s.rack } end
    GlobalState.nzStock = out
end

local function save(id)
    local s = S.stock[id]
    MySQL.update('UPDATE nz_salon_stock SET uses = ?, present = ?, rack = ? WHERE product = ?', { s.uses, s.present and 1 or 0, s.rack, id })
end

local SHELF = { dye = 'colourShelf', polish = 'polishWall', retail = 'retail' }
local function shelfOf(p) return SHELF[p.kind] end

--- Take one use out of the bottle on the shelf. False when it is empty.
function S.useProduct(id)
    local s = S.stock[id]
    if not s or not s.present or s.uses < 1 then return false end
    s.uses = s.uses - 1
    if s.uses == 0 and Logic.products[id].kind ~= 'dye' then s.present = false end  -- empty polishes leave the wall
    save(id); S.pushStock()
    if s.rack == 0 and s.uses <= Config.Stock.lowAt then S.lowStock(Logic.products[id], s.uses) end
    return true
end

--- Tells everyone on shift, and the owner wherever they are, that a product is
--- about to run out with no spare in the stock room.
function S.lowStock(p, uses)
    local text = uses == 0 and ('%s has run out and there is no spare. Order more at the desk.') or ('%s is almost empty and there is no spare. Order more at the desk.')
    local told = {}
    for src in pairs(S.duty) do told[src] = true end
    for src, id in pairs(S.ids) do if id == S.owner then told[src] = true end end
    for src in pairs(told) do S.toast(src, text:format(p.name), 'warn') end
end

-- Swapping an empty bottle: shelf -> bin -> rack -> shelf --------------------
RPC.on('stock:take_empty', { staff = true, near = 'colourShelf' }, function(src, d)
    local s, p = S.stock[d.product], Logic.products[d.product]
    if not s or p.kind ~= 'dye' then return nil, 'Unknown bottle.' end
    if S.carry[src] then return nil, 'Your hands are full.' end
    if not s.present or s.uses > 0 then return nil, 'That bottle is not empty.' end
    s.present = false
    save(d.product); S.pushStock()
    S.setCarry(src, { kind = 'empty', product = d.product })
    return true
end)

RPC.on('stock:trash', { staff = true, near = 'bin' }, function(src)
    local c = S.carry[src]
    if not c or c.kind ~= 'empty' then return nil, 'You have nothing to throw away.' end
    S.setCarry(src, nil)
    return true
end)

RPC.on('stock:take_new', { staff = true, near = 'rack' }, function(src, d)
    local s = S.stock[d.product]
    if not s then return nil, 'Unknown bottle.' end
    if S.carry[src] then return nil, 'Your hands are full.' end
    if s.present then return nil, 'The shelf still has one of those.' end
    if s.rack < 1 then return nil, 'None left in the stock room. Order more from the Inventory tab.' end
    s.rack = s.rack - 1
    save(d.product); S.pushStock()
    S.setCarry(src, { kind = 'new', product = d.product })
    return true
end)

--- Puts whatever bottle a player holds back where it came from.
function S.returnBottle(src)
    local c = S.carry[src]
    if not c or (c.kind ~= 'empty' and c.kind ~= 'new') then return false end
    local s = S.stock[c.product]
    if c.kind == 'empty' then
        if not s.present then s.present, s.uses = true, 0 end
    else
        s.rack = s.rack + 1
    end
    save(c.product); S.pushStock()
    S.setCarry(src, nil)
    return true
end
RPC.on('stock:return', {}, function(src) return S.returnBottle(src) or nil, 'You are not holding a bottle.' end)

RPC.on('stock:place', { staff = true }, function(src)
    local c = S.carry[src]
    if not c or c.kind ~= 'new' then return nil, 'You are not holding a new bottle.' end
    local p, s = Logic.products[c.product], S.stock[c.product]
    if not S.near(src, shelfOf(p)) then return nil, 'You are too far away.' end
    if s.present then return nil, 'That space on the shelf is taken.' end
    s.present, s.uses = true, Config.Uses
    save(c.product); S.pushStock()
    S.setCarry(src, nil)
    return true
end)

--- The retail shelf holds up to five of each; a box from the rack fills it.
local function sold(p, buyer, stylist)
    local owners = p.sell
    if stylist and not (S.owner == nil or S.ids[stylist] == S.owner) then
        local mine = Logic.round(p.sell * Config.RetailSale.stylistShare)
        S.credit(S.ids[stylist], mine, 'salon-retail'); owners = owners - mine
    end
    S.credit(S.owner, owners, 'salon-retail')
    if S.shift then S.shift.revenue = S.shift.revenue + p.sell; S.pushShift() end
    MySQL.insert("INSERT INTO nz_salon_log (stylist, customer, kind, score, gross, tip, stylist_cut, owner_cut) VALUES (?, NULLIF(?, ''), 'retail', 0, ?, 0, ?, ?)",
        { stylist and S.ids[stylist] or '', buyer or '', p.sell, p.sell - owners, owners })
end

RPC.on('retail:buy', { near = 'retail' }, function(src, d)
    local p, s = Logic.products[d.product], S.stock[d.product]
    if not p or p.kind ~= 'retail' then return nil, 'Unknown product.' end
    if not s.present or s.uses < 1 then return nil, 'Sold out.' end
    if not Bridge.remove(src, p.sell, 'salon-retail') then return nil, ('You need $%d in the bank.'):format(p.sell) end
    if not S.useProduct(d.product) then Bridge.add(src, p.sell, 'salon-retail-refund'); return nil, 'Sold out.' end
    if not Bridge.giveItem(src, p.item) then
        s.present, s.uses = true, s.uses + 1
        save(d.product); S.pushStock()
        Bridge.add(src, p.sell, 'salon-retail-refund')
        return nil, 'That would not go into your inventory. You were not charged.'
    end
    sold(p, S.ids[src])
    return { name = p.name, price = p.sell }
end)

--- A happy walk-in may take something home. Returns what they bought.
function S.walkInBuys(stylist, score)
    if score < Config.RetailSale.npcFrom or math.random() > Config.RetailSale.npcChance then return end
    local have = {}
    for _, p in ipairs(Logic.productList) do if p.kind == 'retail' and S.stock[p.id].present and S.stock[p.id].uses > 0 then have[#have + 1] = p end end
    if #have == 0 then return end
    local p = have[math.random(#have)]
    S.useProduct(p.id); sold(p, nil, stylist)
    return { name = p.name, price = p.sell }
end

--- Mid-service rescue: a full bottle straight onto the shelf at a premium.
RPC.on('stock:emergency', { staff = true }, function(src, d)
    local p, s = Logic.products[d.product], S.stock[d.product]
    if not p or p.kind == 'retail' then return nil, 'Unknown bottle.' end
    if not next(S.sessions) then return nil, 'Only available while someone is with a client.' end
    if s.present and s.uses > 0 then return nil, 'There is still some left.' end
    local price = Logic.round(p.price * Config.Stock.emergencyMultiplier)
    if not Bridge.remove(src, price, 'salon-emergency-stock') then return nil, ('You need $%d in the bank.'):format(price) end
    s.present, s.uses = true, Config.Uses
    save(d.product); S.pushStock()
    return { price = price }
end)

-- Orders and delivery --------------------------------------------------------
local transit = {}  -- order id -> { host, at }

local function toKerb(id, items, count)
    transit[id] = nil
    for _, b in ipairs(S.boxes) do if b.id == id then return end end
    S.boxes[#S.boxes + 1] = { id = id, count = count }
    S.orders[id] = { items = items, count = count }
    S.pushBoxes()
    for src in pairs(S.duty) do S.toast(src, ('Delivery outside: %d products.'):format(count), 'good') end
end

S.orders = {}
--- What is on its way and what is on the kerb, for the Inventory tab.
function S.deliveries()
    local out = { road = 0, kerb = 0, boxes = #S.boxes }
    for id in pairs(transit) do out.road = out.road + S.orders[id].count end
    for _, b in ipairs(S.boxes) do out.kerb = out.kerb + b.count end
    return out
end
function S.loadOrders(rows)
    for _, r in ipairs(rows) do toKerb(r.id, json.decode(r.items), r.count) end
end

local function dispatch(id, items, count, orderedBy)
    local host = S.near(orderedBy, 'dropBox', 200.0) and orderedBy or nil
    for src in pairs(S.duty) do if not host and S.near(src, 'dropBox', 200.0) then host = src end end
    transit[id] = { host = host, at = GetGameTimer() }
    if host then TriggerClientEvent('nz_salon:delivery', host, id) end
    SetTimeout((host and Config.Stock.travelTimeout or 30) * 1000, function()
        if transit[id] then toKerb(id, items, count) end
    end)
    S.orders[id] = { items = items, count = count }
end

RPC.on('stock:order', { near = 'reception' }, function(src, d)
    if not S.isOwner(src) and not (S.owner == nil and S.isStaff(src)) then return nil, 'Only the owner can order stock.' end
    if type(d.items) ~= 'table' then return nil, 'Your order is empty.' end
    local items, count, total = {}, 0, 0
    for id, n in pairs(d.items) do
        local p = Logic.products[id]
        if not p or not Logic.int(n, 0, Config.Stock.maxOrder) then return nil, 'That order is not valid.' end
        if n > 0 then items[id] = n; count = count + n; total = total + n * p.price end
    end
    if count == 0 then return nil, 'Your order is empty.' end
    if count > Config.Stock.maxOrder then return nil, ('One delivery holds %d products.'):format(Config.Stock.maxOrder) end
    if not Bridge.remove(src, total, 'salon-stock') then return nil, ('You need $%d in the bank.'):format(total) end
    local id = MySQL.insert.await('INSERT INTO nz_salon_orders (items, count) VALUES (?, ?)', { json.encode(items), count })
    if not id then Bridge.add(src, total, 'salon-stock-refund'); return nil, 'The order did not go through. You were not charged.' end
    dispatch(id, items, count, src)
    return { count = count, total = total }
end)

RPC.on('box:dropped', {}, function(src, d)
    local t = transit[d.id]
    if not t or t.host ~= src or GetGameTimer() - t.at < 8000 then return nil end
    local o = S.orders[d.id]
    toKerb(d.id, o.items, o.count)
    return true
end)

RPC.on('box:pick', { staff = true, near = 'dropBox' }, function(src)
    if S.carry[src] then return nil, 'Your hands are full.' end
    local b = table.remove(S.boxes, 1)
    if not b then return nil, 'There is nothing to pick up.' end
    S.pushBoxes()
    S.setCarry(src, { kind = 'box', id = b.id, count = b.count })
    return true
end)

RPC.on('box:store', { staff = true, near = 'rack' }, function(src)
    local c = S.carry[src]
    if not c or c.kind ~= 'box' then return nil, 'You are not carrying a box.' end
    S.setCarry(src, nil)
    for id, n in pairs(S.orders[c.id].items) do
        S.stock[id].rack = S.stock[id].rack + n
        save(id)
    end
    S.orders[c.id] = nil
    MySQL.update('DELETE FROM nz_salon_orders WHERE id = ?', { c.id })
    S.pushStock()
    return { count = c.count }
end)

--- Called when someone leaves or clocks out with something in their hands.
function S.dropCarry(src)
    local c = S.carry[src]
    if not c then return end
    if c.kind == 'box' then
        S.boxes[#S.boxes + 1] = { id = c.id, count = c.count }
        S.pushBoxes()
        S.setCarry(src, nil)
    else
        S.returnBottle(src)
    end
end
