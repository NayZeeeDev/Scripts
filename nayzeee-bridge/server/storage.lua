-- Stashes, searching somebody and what lies in a vehicle (server)
--   register(id, stash)   stash(src, id, stash)   player(src, target)      stash = { label, slots, weight, jobs, coords, owner }
--   items(id, stash)   add(id, item, count, metadata, stash, slot)   take(id, item, count, slot, stash)   resize(id, stash)   clear(id)
local S = {}

local function legacy(src, kind, id, data) TriggerClientEvent('nayzeee-bridge:openLegacy', src, kind, id, data) return true end
local function size(s) return { maxweight = s.weight, slots = s.slots, label = s.label } end

S['ox_inventory'] = {
    register = function(id, s) exports.ox_inventory:RegisterStash(id, s.label, s.slots, s.weight, s.owner, s.jobs, s.coords) end,
    items = function(id) return exports.ox_inventory:GetInventoryItems(id) end,
    add = function(id, item, n, meta, _, slot) return exports.ox_inventory:CanCarryItem(id, item, n, meta) and exports.ox_inventory:AddItem(id, item, n, meta, slot) end,
    clear = function(id) exports.ox_inventory:ClearInventory(id) end,
    resize = function(id, s)      -- also while it is open
        exports.ox_inventory:SetSlotCount(id, s.slots)
        exports.ox_inventory:SetMaxWeight(id, s.weight)
    end,
    take = function(id, item, n, slot) return exports.ox_inventory:RemoveItem(id, item, n, nil, slot) end,
    stash = function(src, id) exports.ox_inventory:forceOpenInventory(src, 'stash', id) return true end,
    player = function(src, target) exports.ox_inventory:forceOpenInventory(src, 'player', target) return true end
}
S['qb-inventory'] = {      -- 2.0 opens from the server, older ones from the player's game
    items = function(id)
        local inv = exports['qb-inventory']:GetInventory(id)
        return inv and inv.items or {}      -- it makes a stash when something is put in
    end,
    add = function(id, item, n, meta, s, slot)
        exports['qb-inventory']:CreateInventory(id, size(s))
        return exports['qb-inventory']:CanAddItem(id, item, n) and exports['qb-inventory']:AddItem(id, item, n, slot or false, meta or false, Core.Name)
    end,
    clear = function(id) exports['qb-inventory']:ClearStash(id) end,
    resize = function(id, s) exports['qb-inventory']:CreateInventory(id, size(s)) end,
    take = function(id, item, n, slot) return exports['qb-inventory']:RemoveItem(id, item, n, slot, Core.Name) end,
    stash = function(src, id, s)
        if pcall(function() exports['qb-inventory']:OpenInventory(src, id, size(s)) end) then return true end
        return legacy(src, 'stash', id, size(s))
    end,
    player = function(src, target)
        if pcall(function() exports['qb-inventory']:OpenInventoryById(src, target) end) then return true end
        return legacy(src, 'otherplayer', target)
    end
}
S['ps-inventory'] = {
    stash = function(src, id, s)
        if pcall(function() exports['ps-inventory']:OpenInventory('stash', id, size(s), src) end) then return true end
        return legacy(src, 'stash', id, size(s))
    end,
    player = function(src, target) return legacy(src, 'otherplayer', target) end
}
for _, res in ipairs({ 'lj-inventory', 'qs-inventory', 'qs-inventory-pro', 'codem-inventory' }) do
    S[res] = {
        stash = function(src, id, s) return legacy(src, 'stash', id, size(s)) end,
        player = function(src, target) return legacy(src, 'otherplayer', target) end
    }
end
S['core_inventory'] = {
    stash = function(src, id, s) exports.core_inventory:openInventory(src, 'stash-' .. id, 'stash', s.label) return true end,
    player = function(src, target) exports.core_inventory:openOtherPlayerInventory(src, target) return true end
}
S['origen_inventory'] = {
    register = function(id, s) exports.origen_inventory:registerStash(id, { label = s.label, slots = s.slots, weight = s.weight }) end,
    stash = function(src, id) exports.origen_inventory:openInventory(src, 'stash', id) return true end,
    player = function(src, target) exports.origen_inventory:openInventory(src, 'otherplayer', target) return true end
}
S['tgiann-inventory'] = {
    stash = function(src, id, s) exports['tgiann-inventory']:OpenInventory(src, 'stash', id, size(s)) return true end,
    player = function(src, target) exports['tgiann-inventory']:OpenInventory(src, 'otherplayer', target) return true end
}
S['jaksam_inventory'] = {      -- opens in the player's own game only
    register = function(id, s) exports.jaksam_inventory:registerStash({ id = id, label = s.label, maxSlots = s.slots, maxWeight = s.weight }) end,
    stash = function(src, id) return legacy(src, 'jaksam', id) end,
    player = function(src, target) return legacy(src, 'jaksam', target) end
}

-- What lies in a stash. AddStashItem counts afterwards, so an inventory that did nothing is noticed.
local function rows(sql, params) return MySQL.query.await(sql, params) or {} end
for _, res in ipairs({ 'ps-inventory', 'lj-inventory' }) do      -- reading only: they overwrite the stash when somebody closes it
    S[res].items = function(id)
        local r = rows('SELECT items FROM stashitems WHERE stash = ? LIMIT 1', { id })[1]
        return r and Core.Json(r.items) or {}
    end
end
for _, res in ipairs({ 'qs-inventory', 'qs-inventory-pro' }) do
    S[res].items = function(id) return exports[res]:GetStashItems(id) end
    S[res].add = function(id, item, n, meta, s) return exports[res]:AddItemIntoStash(id, item, n, nil, meta, s.slots, s.weight) ~= false end
    S[res].take = function(id, item, n, slot, s) return exports[res]:RemoveItemIntoStash(id, item, n, slot, s.slots, s.weight) ~= false end
end
-- not confirmed by their makers' documentation
S['codem-inventory'].items = function(id) return exports['codem-inventory']:GetStashItems(id) end
S['origen_inventory'].items = function(id) return exports.origen_inventory:getItems(id) end
S['origen_inventory'].add = function(id, item, n, meta) return exports.origen_inventory:addItem(id, item, n, meta) end
S['origen_inventory'].take = function(id, item, n, slot) return exports.origen_inventory:removeItem(id, item, n, nil, slot) end
S['tgiann-inventory'].items = function(id) return exports['tgiann-inventory']:GetSecondaryInventoryItems('stash', id) end
S['tgiann-inventory'].add = function(id, item, n, meta) return exports['tgiann-inventory']:AddItemToSecondaryInventory('stash', id, item, n, nil, meta) ~= false end
S['tgiann-inventory'].take = function(id, item, n, slot) return exports['tgiann-inventory']:RemoveItemFromSecondaryInventory('stash', id, item, n, slot) ~= false end
S['core_inventory'].items = function(id)
    local inv = exports.core_inventory:getInventory('stash-' .. id)
    return type(inv) == 'table' and (inv.content or inv.items) or inv
end
S['core_inventory'].add = function(id, item, n, meta) return exports.core_inventory:addItem('stash-' .. id, item, n, meta, 'stash') end
S['jaksam_inventory'].items = function(id)
    local inv = exports.jaksam_inventory:getInventory(id)
    return type(inv) == 'table' and (inv.items or inv) or nil
end
S['jaksam_inventory'].add = function(id, item, n, meta) return (exports.jaksam_inventory:addItem(id, item, n, meta)) end
S['jaksam_inventory'].take = function(id, item, n, slot) return (exports.jaksam_inventory:removeItem(id, item, n, nil, slot)) end

-- plain ESX: esx_addoninventory keeps shared stores, but cannot open them
local function addon(id)
    local found
    if Core.ESX and Core.Started('esx_addoninventory') then TriggerEvent('esx_addoninventory:getSharedInventory', id, function(inv) found = inv end) end
    return found
end
S['framework'] = {
    register = function(id, s)
        if Core.ESX and Core.Started('esx_addoninventory') then MySQL.insert.await('INSERT IGNORE INTO addon_inventory (name, label, shared) VALUES (?, ?, 1)', { id, s.label }) end
    end,
    items = function(id) local inv = addon(id) return inv and inv.items end,
    add = function(id, item, n)
        local inv = addon(id)
        if inv then inv.addItem(item, n) end
        return inv ~= nil
    end,
    take = function(id, item, n)
        local inv = addon(id)
        if inv then inv.removeItem(item, n) end
        return inv ~= nil
    end
}

-- ═══════════════════════════════════════════════════════════
local stashes = {}

local function pick(action)
    local name, a = Core.Pick('inventory')
    -- your own adapter in custom/server.lua can have these functions too
    return name, S[name] and S[name][action] or a and a[action]
end

-- what lies inside. Your own adapter can have stash = function and inside = { items, add, take }
local function within(action)
    local name, a = Core.Pick('inventory')
    local t = S[name] or a and a.inside
    return name, t and t[action]
end

local function register(id, s)
    local name, fn = pick('register')
    if fn then Core.Try(name .. ' register stash', fn, id, s) end
end

local function jobMap(jobs)      -- 'police', { 'police' } or { police = 2 }  →  { police = 2 }
    if type(jobs) == 'string' then return { [jobs] = 0 } end
    local out = {}
    for k, v in pairs(type(jobs) == 'table' and jobs or {}) do
        if type(k) == 'string' then out[k] = tonumber(v) or 0 elseif type(v) == 'string' then out[v] = 0 end
    end
    return next(out) and out or nil
end

-- weight in grams. Call it at the start of your script; calling it again changes the size.
-- lock = { jobs = { police = 2 }, coords = vector3, owner = identifier }: who may open it with the inventory script itself (ox_inventory).
-- Without it a modified game can ask ox_inventory for the stash by its name. OpenStash does not look at it: your script decides there.
Core.Expose('RegisterStash', function(id, label, slots, weight, lock)
    if type(id) ~= 'string' or id == '' then return false end
    lock = type(lock) == 'table' and lock or {}
    local c = lock.coords
    stashes[id] = { label = tostring(label or 'Stash'), slots = Core.Amount(slots) or 50, weight = Core.Amount(weight) or 100000,
        jobs = jobMap(lock.jobs), coords = c and vector3(c.x + 0.0, c.y + 0.0, c.z + 0.0) or nil, owner = lock.owner }
    register(id, stashes[id])
    return true
end)

-- false when there is no inventory script that has stashes (plain ESX).
-- Your script has to check first whether this player may open it: the bridge cannot know.
Core.Expose('OpenStash', function(src, id)
    src = Core.Src(src)
    if not src or type(id) ~= 'string' or id == '' then return false end
    if not stashes[id] then API.RegisterStash(id) end
    local name, fn = pick('stash')
    if not fn then return false end
    local ok, opened = Core.Try(name .. ' open stash', fn, src, id, stashes[id])
    return ok and opened ~= false
end)

-- { { name, label, count, slot, metadata } }, or nil when this inventory cannot be asked
local function inside(id)
    if type(id) ~= 'string' or id == '' then return nil end
    local name, fn = within('items')
    if not fn then return nil end
    local ok, list = Core.Try(name .. ' stash items', fn, id, stashes[id])
    return ok and type(list) == 'table' and Core.Items(list) or nil
end
local function same(meta, want)
    for k, v in pairs(want or {}) do if meta[k] ~= v then return false end end
    return true
end
local function amount(id, item, meta)
    local list = inside(id)
    if not list or type(item) ~= 'string' then return nil end
    local n = 0
    for _, i in ipairs(list) do if i.name:lower() == item:lower() and same(i.metadata, meta) then n = n + i.count end end
    return math.floor(n)
end
Core.Expose('GetStashItems', inside)
Core.Expose('GetStashItemCount', amount)      -- nil when it cannot be asked: that is not the same as empty

-- For a stash that was registered: another size, also while it is open. The rest stays as it was.
Core.Expose('ResizeStash', function(id, slots, weight)
    local s = stashes[id]
    if not s then return false end
    s.slots, s.weight = Core.Amount(slots) or s.slots, Core.Amount(weight) or s.weight
    register(id, s)
    local name, fn = within('resize')
    if fn then return (Core.Try(name .. ' resize stash', fn, id, s)) end
    return true
end)

-- false when it does not fit, or when this inventory cannot do it. Second value: the item with its slot and metadata.
-- slot = where to put it. When something else is there it goes to a free one.
Core.ExposeFor('AddStashItem', function(id, item, n, meta, slot)
    n = Core.Amount(n or 1)
    local name, fn = within('add')
    if type(id) ~= 'string' or id == '' or type(item) ~= 'string' or not n or not fn then return false end
    if not stashes[id] then API.RegisterStash(id) end
    local list, before = inside(id), amount(id, item) or 0
    slot = Core.Amount(slot)
    for _, i in ipairs(slot and list or {}) do if i.slot == slot then slot = nil break end end
    local ok, done = Core.Try(name .. ' add to stash', fn, id, item, n, meta, stashes[id], slot)
    if not ok or not done or (amount(id, item) or 0) < before + n then return false end
    return true, Core.NewItem(list, inside(id), item)
end)

-- false, and nothing is taken, when there is less than n. where = a slot number, or a table of metadata the item must have
Core.ExposeFor('RemoveStashItem', function(id, item, n, where)
    local list, name, fn = inside(id), within('take')
    n = Core.Amount(n or 1)
    if not list or not fn or not n or type(item) ~= 'string' then return false end
    local from, left = {}, n
    for _, i in ipairs(list) do
        local here = where == nil or type(where) == 'number' and i.slot == where or type(where) == 'table' and same(i.metadata, where)
        if left > 0 and here and i.name:lower() == item:lower() then
            local take = math.min(left, i.count)
            from[#from + 1] = { name = i.name, slot = i.slot, n = take }
            left = left - take
        end
    end
    if left > 0 then return false end
    for _, f in ipairs(from) do
        local ok, done = Core.Try(name .. ' take from stash', fn, id, f.name, f.n, f.slot, stashes[id] or {})
        if not ok or not done then return false end
    end
    return true
end)

-- keep = item names that stay. true when nothing else is left.
Core.ExposeFor('ClearStash', function(id, keep)
    local list = inside(id)
    if not list then return false end
    local stay = {}
    for _, item in ipairs(type(keep) == 'table' and keep or { keep }) do stay[tostring(item):lower()] = true end
    local name, fn = within('clear')
    if fn and not next(stay) and #list > 0 then
        Core.Try(name .. ' clear stash', fn, id)
        list = inside(id) or list
    end
    for _, i in ipairs(list) do if not stay[i.name:lower()] and not API.RemoveStashItem(id, i.name, i.count, i.slot) then return false end end
    return true
end)

-- Puts items on the ground, for everybody. items = { { name, count, metadata } }, o = { label, model, slots, weight, bucket }
-- Returns the name of the drop: it can be read like a stash (GetStashItems). nil when this inventory cannot do it: only ox_inventory can.
Core.Expose('DropItems', function(coords, items, o)
    if Core.Pick('inventory') ~= 'ox_inventory' or type(items) ~= 'table' or not coords then return nil end
    if items.name then items = { items } end
    o = type(o) == 'table' and o or {}
    local list = {}
    for _, i in ipairs(items) do
        local n = Core.Amount(i.count or 1)
        if type(i.name) ~= 'string' or not n or not API.GetItemInfo(i.name) then return nil end      -- all of it or nothing
        list[#list + 1] = { API.GetItemInfo(i.name).name, n, i.metadata }
    end
    if #list == 0 then return nil end
    local model = type(o.model) == 'string' and joaat(o.model) or o.model
    local ok, id = Core.Try('ox_inventory drop', function()
        return exports.ox_inventory:CustomDrop(tostring(o.label or 'Drop'), list, vector3(coords.x + 0.0, coords.y + 0.0, coords.z + 0.0), Core.Amount(o.slots), Core.Amount(o.weight),
            tonumber(o.bucket), model)
    end)
    return ok and id or nil
end)

-- the names of all stashes that were ever saved, without boots and gloveboxes. ox, qb, ps and lj.
Core.Expose('GetStashes', function()
    local name, out, seen = Core.Pick('inventory'), {}, {}
    local function add(id) if type(id) == 'string' and id ~= '' and not seen[id] then seen[id] = true out[#out + 1] = id end end
    if name == 'ox_inventory' then
        for _, r in ipairs(rows('SELECT owner, name FROM ox_inventory')) do add(r.owner and r.owner ~= '' and r.name .. ':' .. r.owner or r.name) end
    elseif name == 'qb-inventory' then
        for _, r in ipairs(rows('SELECT identifier FROM inventories')) do if not r.identifier:find('^trunk%-') and not r.identifier:find('^glovebox%-') then add(r.identifier) end end
    elseif name == 'ps-inventory' or name == 'lj-inventory' then
        for _, r in ipairs(rows('SELECT stash FROM stashitems')) do add(r.stash) end
    end
    for id in pairs(stashes) do add(id) end
    table.sort(out)
    return out
end)

-- Opens the pockets of target for src. Check the distance and the job before you call it.
Core.Expose('OpenPlayerInventory', function(src, target)
    src, target = Core.Src(src), Core.Src(target)
    if not src or not target or src == target or not API.IsLoaded(target) then return false end
    local name, fn = pick('player')
    if not fn then return false end
    local ok, opened = Core.Try(name .. ' search', fn, src, target)
    return ok and opened ~= false
end)

AddEventHandler('onResourceStart', function(res)      -- the inventory was restarted and forgot them
    if not S[res] or not next(stashes) then return end
    SetTimeout(2000, function() for id, s in pairs(stashes) do register(id, s) end end)
end)

-- ═══════════════════════════════════════════════════════════
--  VEHICLE CONTENTS   ox, qb, ps and lj: open ones first, else as they were saved last. origen, tgiann, core and jaksam: what they answer.
-- ═══════════════════════════════════════════════════════════
local dec = Core.Json

local V = {}
V['ox_inventory'] = function(plate, raw)
    local out = { trunk = nil, glovebox = nil }
    for kind, prefix in pairs({ trunk = 'trunk', glovebox = 'glove' }) do
        for _, p in ipairs(plate == raw and { plate } or { plate, raw }) do
            local ok, list = pcall(function() return exports.ox_inventory:GetInventoryItems(prefix .. p) end)
            if ok and type(list) == 'table' and next(list) then out[kind] = list break end
        end
    end
    if not out.trunk or not out.glovebox then
        local r = rows(('SELECT trunk, glovebox FROM %s WHERE TRIM(plate) = ? LIMIT 1'):format(Core.ESX and 'owned_vehicles' or 'player_vehicles'), { plate })[1]
        out.trunk, out.glovebox = out.trunk or r and dec(r.trunk), out.glovebox or r and dec(r.glovebox)
    end
    return out
end

local tables = {}
local function has(name)
    if tables[name] == nil then
        tables[name] = #rows('SELECT TABLE_NAME FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?', { name }) > 0
    end
    return tables[name]
end
local function qb(res)
    return function(plate)
        local out = {}
        for kind, old in pairs({ trunk = 'trunkitems', glovebox = 'gloveboxitems' }) do
            local id = kind .. '-' .. plate
            local ok, live = pcall(function() return exports[res]:GetInventory(id) end)
            if ok and type(live) == 'table' then out[kind] = live.items
            else
                local r = has('inventories') and rows('SELECT items FROM inventories WHERE identifier = ? LIMIT 1', { id })[1]
                    or has(old) and rows(('SELECT items FROM %s WHERE TRIM(plate) = ? LIMIT 1'):format(old), { plate })[1]
                out[kind] = r and dec(r.items) or nil
            end
        end
        return out
    end
end
for _, res in ipairs({ 'qb-inventory', 'ps-inventory', 'lj-inventory' }) do V[res] = qb(res) end

-- These could not be confirmed. When they do not answer with a list, the result is nil and not an empty boot.
local function asked(fn)
    return function(plate)
        local out = {}
        for _, kind in ipairs({ 'trunk', 'glovebox' }) do
            local ok, list = pcall(fn, kind, plate)
            if ok and type(list) == 'table' then out[kind] = list.content or list.items or list end
        end
        return next(out) and out or nil
    end
end
V['origen_inventory'] = asked(function(kind, plate) return exports.origen_inventory:getItems(kind .. '_' .. plate) end)
V['tgiann-inventory'] = asked(function(kind, plate) return exports['tgiann-inventory']:GetSecondaryInventoryItems(kind, plate) end)
V['core_inventory'] = asked(function(kind, plate) return exports.core_inventory:getInventory(kind .. '-' .. plate) end)
V['jaksam_inventory'] = asked(function(kind, plate) return exports.jaksam_inventory:getInventory(kind .. '-' .. plate) end)

-- { trunk = { item, ... }, glovebox = { item, ... } }, items like GetItems. nil when this inventory cannot be asked.
Core.Expose('GetVehicleItems', function(plate)
    local name, a = Core.Pick('inventory')
    local fn = V[name] or a and a.vehicle
    if not fn or type(plate) ~= 'string' or Core.Trim(plate) == '' then return nil end
    local ok, out = Core.Try(name .. ' vehicle items', fn, Core.Trim(plate), plate)
    if not ok or type(out) ~= 'table' then return nil end
    return { trunk = Core.Items(out.trunk), glovebox = Core.Items(out.glovebox) }
end)
