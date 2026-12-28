--[[
    nayzeee-cryptomining - physical parts: serial numbers, condition, storage, carrying, resale

    A part is in exactly one state:
      storage    in the facility store             facility set
      inventory  carried by somebody               holder set, no facility
      placed     standing in the room              equip = its own serial
      installed  mounted in a rack                 equip = rack serial, slot set
]]

Components = { carried = {} }

-- f.partsOf[rack][slot] = part, kept in step with every state change
local function index(f, c)
    if c.state ~= 'installed' then return end
    f.partsOf[c.equip] = f.partsOf[c.equip] or {}
    f.partsOf[c.equip][c.slot] = c
end

local function unindex(f, c)
    local t = f and c.equip and f.partsOf[c.equip]
    if t and t[c.slot] == c then
        t[c.slot] = nil
        if not next(t) then f.partsOf[c.equip] = nil end
    end
end

function Components.Track(c)
    if c.state == 'inventory' or not c.facility then
        c.facility, c.state = nil, 'inventory'
        Components.carried[c.serial] = c
        return c
    end
    local f = Facilities.Get(c.facility)
    if f then f.components[c.serial] = c index(f, c) end
    return c
end

--- Rack in storage or on the marketplace that still has its parts mounted
function Components.Crated(f, c) return Catalog.Items[c.item].cat == 'rack' and f.partsOf[c.serial] ~= nil and f.equipment[c.serial] == nil end

function Components.Create(f, item)
    local serial
    repeat serial = Core.Serial(Catalog.Items[item].cat) until not f.components[serial] and not Components.carried[serial]
    local c = { serial = serial, facility = f.id, item = item, cond = 100.0, state = 'storage', d = {} }
    f.components[serial] = c
    DB.SaveComponent(c)
    return c
end

function Components.HeldBy(identifier)
    local out = {}
    for _, c in pairs(Components.carried) do if c.holder == identifier then out[#out + 1] = c end end
    table.sort(out, function(a, b) return a.serial < b.serial end)
    return out
end

function Components.Delete(c)
    local f = c.facility and Facilities.Get(c.facility)
    if f then unindex(f, c) f.components[c.serial] = nil end
    Components.carried[c.serial] = nil
    DB.DeleteComponent(c.serial)
end

--- Moves a part into a facility store or slot
function Components.Put(f, c, state, equip, slot)
    Components.carried[c.serial] = nil
    if c.facility then
        local old = Facilities.Get(c.facility)
        unindex(old, c)
        if old and old ~= f then old.components[c.serial] = nil end
    end
    c.facility, c.state, c.holder, c.equip, c.slot = f.id, state, nil, equip, slot
    f.components[c.serial] = c
    index(f, c)
    DB.SaveComponent(c)
end

function Components.Carry(c, identifier)
    local f = c.facility and Facilities.Get(c.facility)
    if f then unindex(f, c) f.components[c.serial] = nil end
    c.facility, c.state, c.holder, c.equip, c.slot = nil, 'inventory', identifier, nil, nil
    Components.carried[c.serial] = c
    DB.SaveComponent(c)
end

-- ── storage space ───────────────────────────────────────────────────────────
function Components.Capacity(f)
    local n = Sim.Level('storage', f.levels.storage)
    for _, e in pairs(f.equipment) do n = n + (Catalog.Items[e.item].space or 0) end
    return n
end

function Components.Used(f)
    local n = 0
    for _, c in pairs(f.components) do if c.state == 'storage' then n = n + 1 end end
    for _, o in ipairs(f.orders) do for k, q in pairs(o.items) do if k:sub(1, 1) ~= '@' then n = n + q end end end
    return n
end

function Components.HasSpace(f, n) return Components.Used(f) + (n or 1) <= Components.Capacity(f) end

--- A part the player can use right now: from this facility's store, or really in their pockets.
--- Returns the part and whether it is carried.
function Components.Available(f, src, serial)
    local c = f.components[serial]
    if c then
        if c.state ~= 'storage' then return nil, 'This part is already in use' end
        if c.lock then return nil, 'Somebody is using this part' end
        return c, false
    end
    c = Components.carried[serial]
    if not c or c.lock or not Inv.Has(src, c.item, serial) then return nil, 'Part not found' end
    return c, true
end

function Components.View(f)
    local out = {}
    for _, c in pairs(f.components) do
        out[#out + 1] = Components.One(c, Components.Crated(f, c))
    end
    return out
end

--- One part as the pages see it. Silicon and faults only show once somebody measured them.
function Components.One(c, crated)
    local d = c.d or {}
    local cat = Catalog.Items[c.item].cat
    return { serial = c.serial, item = c.item, cond = Sim.Round(c.cond, 1), state = c.state, equip = c.equip, slot = c.slot, hours = d.h and Sim.Round(d.h, 1) or nil,
        paste = (cat == 'gpu' or cat == 'cpu') and Sim.Round(d.p or 100) or nil, q = d.t and Silicon.Report(c) or nil, fault = d.f and (d.k and d.f or 'unknown') or nil,
        repairs = d.n, tenant = d.tn and d.tl or nil, crated = crated or nil, charge = cat == 'suppression' and (d.empty and 0 or 1) or nil }
end

--- Parts the player carries
function Components.Pockets(src)
    local out = {}
    for _, s in ipairs(Inv.List(src)) do
        local c = Components.carried[s.serial]
        if c and c.item == s.item then out[#out + 1] = Components.One(c) end
    end
    return out
end

function Components.ResellPrice(c)
    if c.d and c.d.f then return math.floor(Catalog.Items[c.item].price * Config.ResellRate * c.cond / 100 * 0.5) end -- broken
    return math.floor(Catalog.Items[c.item].price * Config.ResellRate * c.cond / 100)
end

--- Runs an inventory call with the part reserved: an inventory that waits in between can not be used
--- to sell or take the same part a second time.
function Components.Locked(c, src, fn, ...)
    if c.lock then return false end
    c.lock = src
    local ok, r = pcall(fn, ...)
    c.lock = nil
    if not ok then Core.Log('error', 'inventory call failed: ' .. tostring(r)) end
    return ok and r
end

-- ── requests ────────────────────────────────────────────────────────────────
Core.Register('storage:take', { args = { serial = V.serial }, where = 'laptop', perm = 'storage', limit = { 12, 5000 } }, function(ctx, a)
    local c = ctx.f.components[a.serial]
    if not c or c.state ~= 'storage' or c.lock then return false, 'This part is not in storage' end
    if Components.Crated(ctx.f, c) then return false, 'This rack still has its parts mounted. Place it first' end
    if not Components.Locked(c, ctx.src, Inv.Add, ctx.src, c.item, c.serial, c.cond) then return false, 'You can not carry this' end
    Components.Carry(c, ctx.id)
    Log.Add(ctx.f, ctx, 'storage', ('Took %s %s'):format(Catalog.Items[c.item].label, c.serial))
    Facilities.Sync(ctx.f, false)
    return true
end)

Core.Register('storage:store', { args = { serial = V.serial }, where = 'laptop', perm = 'member', limit = { 12, 5000 } }, function(ctx, a)
    local c = Components.carried[a.serial]
    if not c or c.lock then return false, 'You do not have this part' end
    if not Components.HasSpace(ctx.f) then return false, 'The storage is full' end
    if not Inv.Has(ctx.src, c.item, c.serial) or not Components.Locked(c, ctx.src, Inv.Remove, ctx.src, c.item, c.serial) then return false, 'You do not have this part' end
    Components.Put(ctx.f, c, 'storage')
    Facilities.Sync(ctx.f, false)
    return true
end)

Core.Register('storage:resell', { args = { serial = V.serial }, where = 'laptop', perm = 'storage', limit = { 12, 5000 } }, function(ctx, a)
    local f, c = ctx.f, ctx.f.components[a.serial]
    if not c or c.state ~= 'storage' or c.lock then return false, 'This part is not in storage' end
    if Components.Crated(f, c) then return false, 'This rack still has its parts mounted' end
    local price = Components.ResellPrice(c)
    Components.Delete(c) -- gone before the money moves
    if price > 0 and not FW.Pay(ctx.src, price, 'hardware-resale') then
        f.components[c.serial] = c
        DB.SaveComponent(c)
        return false, 'The payment failed'
    end
    DB.Ledger(f, ctx.id, 'resale', price, c.item)
    Log.Add(f, ctx, 'storage', ('Resold %s for $%d'):format(c.serial, price))
    Facilities.Sync(f, false)
    return { price = price }
end)

-- ── consumables ─────────────────────────────────────────────────────────────
function Components.Supply(f, k, n)
    local have = f.s.supplies[k] or 0
    if have + n < 0 then return false end
    f.s.supplies[k] = have + n > 0 and have + n or nil
    return true
end
