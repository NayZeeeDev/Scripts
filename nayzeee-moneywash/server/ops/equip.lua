--[[ Facilities: laptop, crates, placing, moving, storing and selling equipment ]]

local O, R, C = Config.Ops, OpsRules, Catalog

---------------------------------------------------------------------------------------------------
-- crates: every machine keeps its serial, condition and history when it is packed up
---------------------------------------------------------------------------------------------------
function Ops.newCrate(item)
    local serial = Ops.serial('EQ')
    Ops.crates[serial] = { item = item, cond = 100 }
    MySQL.insert('INSERT INTO nzmw_crates (serial, item, data) VALUES (?, ?, ?)', { serial, item, json.encode({ cond = 100 }) })
    return serial
end
local function keepCrate(serial, e)
    Ops.crates[serial] = { item = e.item, cond = e.cond, hist = e.hist }
    MySQL.insert('INSERT INTO nzmw_crates (serial, item, data) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE data = VALUES(data)', { serial, e.item, json.encode({ cond = e.cond, hist = e.hist }) })
end
function Ops.crateMeta(serial)
    local c = Ops.crates[serial]
    return { serial = serial, condition = math.floor(c.cond), description = ('Serial %s · condition %d%%'):format(serial, math.floor(c.cond)) }
end
function Ops.giveCrate(src, serial)
    local d = C.Items[Ops.crates[serial].item]
    return Inv.canCarry(src, d.item, 1, Ops.crateMeta(serial)) and Inv.add(src, d.item, 1, Ops.crateMeta(serial))
end

--- Takes the crate out of the inventory. Crates without a serial (given by an admin) count as new.
local function takeCrate(src, key, serial)
    local item, pick = C.Items[key].item, nil
    for _, s in ipairs(Inv.slots(src, item)) do
        local m = s.metadata and s.metadata.serial
        if serial and m == serial or not serial and not pick then pick = s end
        if serial and m == serial then break end
    end
    if not pick then return nil end
    local m = pick.metadata and pick.metadata.serial
    if m and (not Ops.crates[m] or Ops.crates[m].item ~= key) then return nil, 'This crate was already used.' end
    if not Inv.remove(src, item, 1, pick.slot) then return nil end
    local crate = m and Ops.crates[m] or { item = key, cond = 100 }
    if m then
        Ops.crates[m] = nil
        MySQL.update('DELETE FROM nzmw_crates WHERE serial = ?', { m })
    end
    return { serial = m or Ops.serial('EQ'), cond = crate.cond, hist = crate.hist }
end

local function position(a) if type(a.pos) ~= 'table' then return nil end
    return { x = tonumber(a.pos.x), y = tonumber(a.pos.y), z = tonumber(a.pos.z), h = (tonumber(a.pos.h) or 0) % 360, parent = tonumber(a.pos.parent) } end

local function reachable(src, p)
    local x, y = Ops.at(src)
    return x ~= nil and p.x and p.y and ((p.x - x) ^ 2 + (p.y - y) ^ 2) ^ 0.5 <= O.distance.place
end

Ops.on('place', { where = 'inside', perm = 'install' }, function(ctx, a)
    local f, key, p = ctx.f, a.item, position(a)
    if not C.Items[key] or not p then return false, 'This can not be placed.' end
    if C.Items[key].tier > R.skill(f, 'facility') then return false, ('Needs facility tier %d.'):format(C.Items[key].tier) end
    if not reachable(ctx.src, p) then return false, 'Stand closer to the spot.' end
    local ok, why = Fit.Check(f.shell, f.equip, key, p)
    if not ok then return false, why end
    local crate, err = takeCrate(ctx.src, key, a.serial)
    if not crate then return false, err or 'You do not have that crate.' end
    local id, n = f.nextId, 1
    f.nextId = id + 1
    for _, e in pairs(f.equip) do if e.item == key then n = math.max(n, (e.n or 0) + 1) end end
    f.equip[id] = { id = id, item = key, n = n, name = ('%s · %d'):format(C.Items[key].label, n), serial = crate.serial, cond = crate.cond, x = p.x, y = p.y, z = p.z, h = p.h, parent = p.parent, on = true,
        hist = crate.hist or { cycles = 0, money = 0, faults = 0, wear = 0, swaps = {} } }
    Ops.log(f, 'gear', 'Equipment installed', f.equip[id].name, nil, ctx.name)
    Ops.sync(f)
    return { id = id, name = f.equip[id].name }
end)

local function idle(f, id)
    local e = f.equip[tonumber(id)]
    if not e then return nil, 'That machine is gone.' end
    if e.batch then return nil, 'Empty the machine first.' end
    if e.service then return nil, 'Somebody is working on it.' end
    if Fit.Child(f.equip, e.id) then return nil, 'Take the washer on top off first.' end
    return e
end

--- Storage can only leave when what is in it still fits in the rest
local function spare(f, e)
    local room = C.Items[e.item].room
    return not room or R.used(f) <= R.room(f) - room
end

Ops.on('move:check', { where = 'inside', perm = 'install' }, function(ctx, a)
    local e, why = idle(ctx.f, a.id)
    if not e then return false, why end
    if not Ops.near(ctx.src, e, O.distance.place) then return false, 'Stand closer to the machine.' end
    return true
end)
Ops.on('move', { where = 'inside', perm = 'install' }, function(ctx, a)
    local f, p = ctx.f, position(a)
    local e, why = idle(f, a.id)
    if not e then return false, why end
    if not p or not reachable(ctx.src, p) then return false, 'Stand closer to the spot.' end
    local ok, no = Fit.Check(f.shell, f.equip, e.item, p, e.id)
    if not ok then return false, no end
    e.x, e.y, e.z, e.h, e.parent = p.x, p.y, p.z, p.h, p.parent
    Ops.sync(f)
    return true
end)

Ops.on('stow', { where = 'inside', perm = 'install' }, function(ctx, a)
    local f = ctx.f
    local e, why = idle(f, a.id)
    if not e then return false, why end
    if e.broken then return false, 'Repair it before you pack it up.' end
    if not spare(f, e) then return false, 'There is too much cash in the storage.' end
    keepCrate(e.serial, e)
    if not Ops.giveCrate(ctx.src, e.serial) then
        Ops.crates[e.serial] = nil
        MySQL.update('DELETE FROM nzmw_crates WHERE serial = ?', { e.serial })
        return false, 'You can not carry that.'
    end
    f.equip[e.id], f.queue[e.id] = nil, nil
    Ops.log(f, 'gear', 'Equipment packed up', e.name, nil, ctx.name)
    Ops.sync(f)
    return true
end)

Ops.on('scrap', { where = 'laptop', perm = 'funds' }, function(ctx, a)
    local f = ctx.f
    local e, why = idle(f, a.id)
    if not e then return false, why end
    if not spare(f, e) then return false, 'There is too much cash in the storage.' end
    local pay = R.refund(ctx.f, e)
    f.equip[e.id], f.queue[e.id] = nil, nil
    f.wallet = f.wallet + pay
    Ops.log(f, 'money', 'Equipment sold', e.name, pay, ctx.name)
    Ops.sync(f)
    return { paid = pay }
end)

Ops.on('toggle', { where = 'inside', perm = 'wash' }, function(ctx, a)
    local f, e = ctx.f, ctx.f.equip[tonumber(a.id)]
    if not e then return false, 'That machine is gone.' end
    local s = Ops.sessions[ctx.src]
    if not (s and s.open) and not Ops.near(ctx.src, e) then return false, 'You are too far away.' end
    if e.service then return false, 'The power is isolated for the repair.' end
    if a.on == true and not R.works(e) then return false, 'This machine needs a repair first.' end
    e.on = a.on == true
    Ops.step(f, 0)
    Ops.sync(f)
    return true
end)

---------------------------------------------------------------------------------------------------
-- the laptop
---------------------------------------------------------------------------------------------------
Ops.on('laptop:place', { where = 'inside' }, function(ctx, a)
    local f = ctx.f
    if ctx.role ~= 'owner' and ctx.role ~= 'manager' then return false, 'Only the owner or a manager sets up the laptop.' end
    if f.laptop then return false, 'There is already a laptop on the desk.' end
    local p = Fit.Desk(f.shell, tonumber(a.x), tonumber(a.y), tonumber(a.h) or 0)
    if not p or not reachable(ctx.src, p) then return false, 'Stand at the desk.' end
    local pick
    for _, s in ipairs(Inv.slots(ctx.src, O.laptopItem)) do if not s.metadata.facility or s.metadata.facility == f.id then pick = s break end end
    if not pick or not Inv.remove(ctx.src, O.laptopItem, 1, pick.slot) then return false, 'You need the laptop of this facility.' end
    f.laptop = p
    Ops.sync(f)
    return true
end)

Ops.on('laptop:take', { where = 'inside' }, function(ctx)
    local f = ctx.f
    if ctx.role ~= 'owner' and ctx.role ~= 'manager' then return false, 'Only the owner or a manager can take the laptop.' end
    if not f.laptop then return false, 'There is no laptop.' end
    if not Inv.canCarry(ctx.src, O.laptopItem, 1) or not Inv.add(ctx.src, O.laptopItem, 1, { facility = f.id, description = f.label }) then return false, 'You can not carry that.' end
    f.laptop = nil
    Ops.sync(f)
    return true
end)

--- a.computer: opened with /mwcomputer instead of walking up to it
Ops.on('open', { where = 'inside' }, function(ctx, a)
    local f, s = ctx.f, Ops.sessions[ctx.src]
    if not f.laptop then return false, 'Place the laptop on the desk first.' end
    if not a.computer then
        local x, y, z = Ops.at(ctx.src)
        if not x or ((x - f.laptop.x) ^ 2 + (y - f.laptop.y) ^ 2) ^ 0.5 > O.distance.laptop or math.abs(z - f.laptop.z) > 2.5 then return false, 'You are too far away.' end
    end
    s.open = true
    if not f.guide.open then f.guide.open = true Ops.sync(f) end
    return Ops.view(f, ctx.src)
end)
Ops.on('close', { where = 'any' }, function(ctx)
    local s = Ops.sessions[ctx.src]
    if s then s.open, s.remote = nil, nil if not s.id then Ops.sessions[ctx.src] = nil end end
    return true
end)
Ops.on('page', { where = 'laptop' }, function(ctx, a)
    if a.page == 'supply' and not ctx.f.guide.supply then ctx.f.guide.supply = true Ops.sync(ctx.f) end
    return true
end)

---------------------------------------------------------------------------------------------------
-- the encrypted ledger: the same pages, read-only, from anywhere
---------------------------------------------------------------------------------------------------
Ops.on('ledger:open', { where = 'any' }, function(ctx, a)
    if Inv.count(ctx.src, O.ledgerItem) < 1 then return false, 'You need the encrypted ledger.' end
    local pick
    for id, f in pairs(Ops.list) do if Ops.role(f, ctx.cid) and (tonumber(a.id) == id or not a.id and (not pick or f.owner == ctx.cid)) then pick = f end end
    if not pick then return false, 'You are not part of a facility.' end
    local s = Ops.sessions[ctx.src] or { cid = ctx.cid }
    s.remote, s.open = pick.id, nil
    Ops.sessions[ctx.src] = s
    return Ops.view(pick, ctx.src, true)
end)
Ops.on('ledger:issue', { where = 'laptop', perm = 'owner' }, function(ctx)
    if not Inv.canCarry(ctx.src, O.ledgerItem, 1) then return false, 'You can not carry that.' end
    if not Ops.pay(ctx.f, 2500) then return false, 'The wallet is short.' end
    Inv.add(ctx.src, O.ledgerItem, 1)
    Ops.log(ctx.f, 'money', 'Encrypted ledger issued', ctx.name, -2500, ctx.name)
    Ops.sync(ctx.f)
    return true
end)

---------------------------------------------------------------------------------------------------
-- using the items
---------------------------------------------------------------------------------------------------
local function usable(item, fn)
    Bridge.registerUsable(item, fn)
    exports(item, function(event, _, inventory) if event == 'usingItem' then fn(inventory.id) return false end end)
end
for key, d in pairs(C.Items) do usable(d.item, function(src) TriggerClientEvent('nzmw:ops:use', src, 'crate', key) end) end
usable(O.laptopItem, function(src) TriggerClientEvent('nzmw:ops:use', src, 'laptop') end)
usable(O.ledgerItem, function(src) TriggerClientEvent('nzmw:ops:use', src, 'ledger') end)
usable(O.brickItem, function(src) TriggerClientEvent('nzmw:ops:use', src, 'brick') end)
