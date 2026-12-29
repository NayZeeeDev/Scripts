-- Items (server). Every inventory gets the same functions:
--   items(src)   add(src, item, count, metadata)   remove(src, item, count, slot)
--   carry(src, item, count, metadata)   meta(src, slot, metadata, item)   usable(name, fn)
local A = Adapters.inventory
local try = Core.Try

-- true unless the inventory clearly said no
local function yes(ok, r) return ok and r ~= false and r ~= nil end

A['ox_inventory'] = {
    items = function(src) return exports.ox_inventory:GetInventoryItems(src) end,
    add = function(src, item, n, meta) return exports.ox_inventory:AddItem(src, item, n, meta) end,
    remove = function(src, item, n, slot) return exports.ox_inventory:RemoveItem(src, item, n, nil, slot) end,
    carry = function(src, item, n, meta) return exports.ox_inventory:CanCarryItem(src, item, n, meta) end,
    meta = function(src, slot, meta) exports.ox_inventory:SetMetadata(src, slot, meta) return true end,
    list = function() return exports.ox_inventory:Items() end,
    images = function() return GetConvar('inventory:imagepath', 'nui://ox_inventory/web/images') end
}

local function sharedItems()        -- the item list of the framework
    if Core.Alone then return {} end
    if Core.ESX then
        local out = MySQL.query.await('SELECT name, label FROM items') or {}
        local esx = exports.es_extended:getSharedObject()
        for _, w in pairs(esx.GetWeaponList and esx.GetWeaponList() or {}) do out[#out + 1] = { name = w.name, label = w.label } end
        return out
    end
    return exports['qb-core']:GetCoreObject().Shared.Items
end
local function folder(path) return function() return 'nui://' .. path end end

local function qbItems(src)
    local p = Core.RawPlayer(src)
    return p and p.PlayerData and p.PlayerData.items or {}
end

A['qb-inventory'] = {
    items = qbItems,
    add = function(src, item, n, meta) return exports['qb-inventory']:AddItem(src, item, n, false, meta or false, 'nayzeee-bridge') end,
    remove = function(src, item, n, slot) return exports['qb-inventory']:RemoveItem(src, item, n, slot or false, 'nayzeee-bridge') end,
    carry = function(src, item, n) return (exports['qb-inventory']:CanAddItem(src, item, n)) end,
    meta = function(src, slot, meta, item) return exports['qb-inventory']:SetItemData(src, item, 'info', meta, slot) end,
    list = sharedItems, images = folder('qb-inventory/html/images')
}
for _, res in ipairs({ 'ps-inventory', 'lj-inventory' }) do
    A[res] = {
        items = qbItems,
        add = function(src, item, n, meta) return exports[res]:AddItem(src, item, n, nil, meta) end,
        remove = function(src, item, n, slot) return exports[res]:RemoveItem(src, item, n, slot) end,
        list = sharedItems, images = folder(res .. '/html/images')
    }
end
for _, res in ipairs({ 'qs-inventory', 'qs-inventory-pro' }) do
    A[res] = {
        items = function(src) return exports[res]:GetInventory(src) end,
        add = function(src, item, n, meta) return exports[res]:AddItem(src, item, n, nil, meta) end,
        remove = function(src, item, n, slot) return exports[res]:RemoveItem(src, item, n, slot) end,
        carry = function(src, item, n) return exports[res]:CanCarryItem(src, item, n) end,
        meta = function(src, slot, meta) exports[res]:SetItemMetadata(src, slot, meta) return true end,
        usable = function(name, fn) exports[res]:CreateUsableItem(name, fn) end,
        list = function() return exports[res]:GetItemList() end, images = folder(res .. '/html/images')
    }
end
A['codem-inventory'] = {
    items = function(src) return exports['codem-inventory']:GetInventory(API.GetIdentifier(src), src) end,
    add = function(src, item, n, meta) return exports['codem-inventory']:AddItem(src, item, n, nil, meta) end,
    remove = function(src, item, n, slot) return exports['codem-inventory']:RemoveItem(src, item, n, slot) end,
    meta = function(src, slot, meta) exports['codem-inventory']:SetItemMetadata(src, slot, meta) return true end,
    list = function() return exports['codem-inventory']:GetItemList() end, images = folder('codem-inventory/html/itemimages')
}
A['tgiann-inventory'] = {
    items = function(src) return exports['tgiann-inventory']:GetPlayerItems(src) end,
    add = function(src, item, n, meta) return exports['tgiann-inventory']:AddItem(src, item, n, nil, meta, false) end,
    remove = function(src, item, n, slot) return exports['tgiann-inventory']:RemoveItem(src, item, n, slot) end,
    carry = function(src, item, n) return exports['tgiann-inventory']:CanCarryItem(src, item, n) end,
    meta = function(src, slot, meta, item) exports['tgiann-inventory']:UpdateItemMetadata(src, item, slot, meta) return true end,
    list = function() return exports['tgiann-inventory']:GetItemList() end, images = folder('inventory_images/images')      -- a resource of its own
}
A['origen_inventory'] = {
    items = function(src) return exports.origen_inventory:getItems(src) end,
    add = function(src, item, n, meta) return exports.origen_inventory:addItem(src, item, n, meta) end,
    remove = function(src, item, n, slot) return exports.origen_inventory:removeItem(src, item, n, nil, slot) end,
    carry = function(src, item, n) return exports.origen_inventory:canCarryItem(src, item, n) end,
    meta = function(src, slot, meta) exports.origen_inventory:setMetadata(src, slot, meta) return true end,
    usable = function(name, fn) exports.origen_inventory:CreateUseableItem(name, fn) end,
    list = function() return exports.origen_inventory:Items() end, images = folder('origen_inventory/html/images')
}
A['core_inventory'] = {
    items = function(src)
        local inv = exports.core_inventory:getInventory(src)
        return type(inv) == 'table' and inv.items or inv
    end,
    add = function(src, item, n, meta) return exports.core_inventory:addItem(src, item, n, meta) end,
    remove = function(src, item, n, slot)
        if slot then exports.core_inventory:removeItemExact(src, slot, n) return true end
        return exports.core_inventory:removeItem(src, item, n) ~= false
    end,
    carry = function(src, item, n) return exports.core_inventory:canCarry(src, item, n) end,
    meta = function(src, slot, meta) exports.core_inventory:setMetadata(src, slot, meta) return true end,
    list = function() return exports.core_inventory:getItemsList() end, images = folder('core_inventory/html/img')
}

A['jaksam_inventory'] = {
    items = function(src)
        local inv = exports.jaksam_inventory:getInventory(src)
        return type(inv) == 'table' and (inv.items or inv) or {}
    end,
    add = function(src, item, n, meta) return (exports.jaksam_inventory:addItem(src, item, n, meta)) end,
    remove = function(src, item, n, slot) return (exports.jaksam_inventory:removeItem(src, item, n, nil, slot)) end
}

local function isWeapon(item) return item:lower():sub(1, 7) == 'weapon_' end
local function held(p, item)
    local n = 0
    for _, i in pairs(p.getInventory() or {}) do if i.name == item then n = n + (tonumber(i.count) or 0) end end
    return n
end

-- weapon_pistol or WEAPON_PISTOL: every inventory gets it the way it is written there
local CASE = { ['ox_inventory'] = 'upper', ['qb-inventory'] = 'lower', ['ps-inventory'] = 'lower', ['lj-inventory'] = 'lower', ['framework'] = 'lower' }
local function nameOf(item)
    if type(item) ~= 'string' or not isWeapon(item) then return item end
    local inv = Core.Pick('inventory')
    local case = inv == 'framework' and Core.ESX and 'upper' or CASE[inv]
    return case and item[case](item) or item
end

-- no inventory resource: the framework keeps the items, without metadata on ESX
A['framework'] = {
    items = function(src)
        if Core.Alone then return {} end
        local p = Core.RawPlayer(src)
        if not Core.ESX then return qbItems(src) end
        local out = {}
        for _, i in pairs(p and p.getInventory() or {}) do out[#out + 1] = i end
        for _, w in pairs(p and p.getLoadout and p.getLoadout() or {}) do      -- guns are not items on plain ESX
            out[#out + 1] = { name = w.name, label = w.label, count = 1, metadata = { ammo = w.ammo } }
        end
        return out
    end,
    add = function(src, item, n, meta)
        local p = Core.RawPlayer(src)
        if not p then return false end
        if Core.ESX and isWeapon(item) then
            if n > 1 or p.hasWeapon(item) then return false end
            p.addWeapon(item, math.max(0, math.floor(tonumber(meta and meta.ammo) or 0)))
            return Core.RawPlayer(src).hasWeapon(item) == true
        end
        if Core.ESX then      -- ESX says nothing about an item that does not exist, so look whether it arrived
            local before = held(p, item)
            p.addInventoryItem(item, n)
            return held(Core.RawPlayer(src), item) >= before + n
        end
        return p.Functions.AddItem(item, n, nil, meta)
    end,
    remove = function(src, item, n, slot)
        local p = Core.RawPlayer(src)
        if not p then return false end
        if Core.ESX and isWeapon(item) then p.removeWeapon(item) return true end
        if Core.ESX then p.removeInventoryItem(item, n) return true end
        return p.Functions.RemoveItem(item, n, slot)
    end,
    carry = function(src, item, n)
        local p = Core.RawPlayer(src)
        if not Core.ESX or not p then return true end
        if isWeapon(item) then return n == 1 and not p.hasWeapon(item) end
        return p.canCarryItem(item, n)
    end,
    list = sharedItems
}

-- ═══════════════════════════════════════════════════════════
local function same(meta, want)
    for k, v in pairs(want or {}) do if meta[k] ~= v then return false end end
    return true
end

local function items(src)
    local name, a = Core.Pick('inventory')
    src = Core.Src(src)
    if not a or not src then return {} end
    local ok, list = try(name .. ' items', a.items, src)
    return Core.Items(ok and list)
end

local function count(src, item, meta)
    local n = 0
    item = nameOf(item)
    for _, i in ipairs(items(src)) do if i.name == item and same(i.metadata, meta) then n = n + i.count end end
    return math.floor(n)
end

-- with an item name only the slots of that item
Core.Expose('GetItems', function(src, item)
    if type(item) ~= 'string' then return items(src) end
    local out = {}
    item = nameOf(item)
    for _, i in ipairs(items(src)) do if i.name == item then out[#out + 1] = i end end
    return out
end)
Core.Expose('GetItemCount', count)
Core.Expose('HasItem', function(src, item, n, meta) return count(src, item, meta) >= (tonumber(n) or 1) end)
Core.Expose('GetItem', function(src, item, meta)
    item = nameOf(item)
    for _, i in ipairs(items(src)) do if i.name == item and same(i.metadata, meta) then return i end end
end)
Core.Expose('GetItemBySlot', function(src, slot)
    for _, i in ipairs(items(src)) do if i.slot == tonumber(slot) then return i end end
end)

local function carry(src, item, n, meta)
    local name, a = Core.Pick('inventory')
    n = Core.Amount(n or 1)
    if not a or not Core.Src(src) or type(item) ~= 'string' or not n then return false end
    item = nameOf(item)
    if not a.carry then return true end      -- this inventory answers when the item is added
    local ok, can = try(name .. ' can carry', a.carry, Core.Src(src), item, n, meta)
    return not ok or can ~= false
end
Core.Expose('CanCarry', carry)

-- the little picture at the side of the screen: ox and the others show it themselves, these leave it to the script
local BOX = { ['qb-inventory'] = 'qb-inventory:client:ItemBox', ['ps-inventory'] = 'ps-inventory:client:ItemBox', ['lj-inventory'] = 'inventory:client:ItemBox' }
local function popup(name, src, item, what, n)
    if not BOX[name] then return end
    local ok, def = pcall(function() return exports['qb-core']:GetCoreObject().Shared.Items[item:lower()] end)
    if not ok or not def then return end
    TriggerClientEvent(BOX[name], src, def, what, n)
    if name ~= 'lj-inventory' then TriggerClientEvent('inventory:client:ItemBox', src, def, what, n) end      -- the name in older versions
end

-- false when the player cannot carry it, already has that gun (plain ESX), or the item does not exist
Core.ExposeFor('AddItem', function(src, item, n, meta)
    local name, a = Core.Pick('inventory')
    n = Core.Amount(n or 1)
    if not a or type(item) ~= 'string' or not n or not carry(src, item, n, meta) then return false end
    item = nameOf(item)
    local got = yes(try(name .. ' add item', a.add, Core.Src(src), item, n, meta))
    if got then popup(name, src, item, 'add', n) end
    return got
end)

-- false, and nothing is taken, when the player has less than n.
-- where = a slot number, or a table of metadata the item must have
Core.ExposeFor('RemoveItem', function(src, item, n, where)
    local name, a = Core.Pick('inventory')
    src, n = Core.Src(src), Core.Amount(n or 1)
    if not a or not src or type(item) ~= 'string' or not n then return false end
    item = nameOf(item)
    local meta = type(where) == 'table' and where or nil
    local slot = type(where) == 'number' and where or nil
    if not meta and not slot then
        if count(src, item) < n then return false end
        local gone = yes(try(name .. ' remove item', a.remove, src, item, n))
        if gone then popup(name, src, item, 'remove', n) end
        return gone
    end
    local from, left = {}, n
    for _, i in ipairs(items(src)) do
        if left > 0 and i.name == item and i.slot and (slot and i.slot == slot or meta and same(i.metadata, meta)) then
            local take = math.min(left, i.count)
            from[#from + 1] = { slot = i.slot, n = take }
            left = left - take
        end
    end
    if left > 0 then return false end
    for _, f in ipairs(from) do
        if not yes(try(name .. ' remove item', a.remove, src, item, f.n, f.slot)) then return false end
    end
    popup(name, src, item, 'remove', n)
    return true
end)

Core.ExposeFor('SetItemMetadata', function(src, slot, meta)
    local name, a = Core.Pick('inventory')
    local item = API.GetItemBySlot(src, slot)
    if not a or not a.meta or not item or type(meta) ~= 'table' then return false end
    return yes(try(name .. ' set metadata', a.meta, Core.Src(src), item.slot, meta, item.name))
end)

-- ═══════════════════════════════════════════════════════════
--  ITEM LIST   { [name] = { name, label, image } }
--  image is an address for an <img>. Nothing is copied: the picture comes from the inventory's own folder.
-- ═══════════════════════════════════════════════════════════
local list, lower, listOf, listAt = {}, {}, nil, 0

local function picture(base, file)
    if Config.ItemImages == false then return nil end
    if not file:match('^%w+://') then
        if not base then return nil end
        file = base .. '/' .. (file:match('%.%w+$') and file or file .. '.png')
    end
    return (file:match('^nui://') or file:match('^https://')) and file or nil
end

-- kept for ten minutes, or until another inventory starts. Tried again after 30 seconds when nothing came back.
local function all()
    local name, a = Core.Pick('inventory')
    local now = GetGameTimer()
    if listOf == (name or 'none') and now - listAt < (next(list) and 600000 or 30000) then return list end
    local ok, raw = false, nil
    if a and a.list then ok, raw = try(name .. ' item list', a.list) end      -- can wait for the database, so nothing is replaced before this
    local new, small = {}, {}
    local base = type(Config.ItemImages) == 'string' and Config.ItemImages ~= 'auto' and Config.ItemImages or nil
    if not base and a and a.images then local got, path = try(name .. ' images', a.images) base = got and path or nil end
    base = base and base:gsub('/+$', '') or nil
    for k, v in pairs(ok and type(raw) == 'table' and raw or {}) do
        local id = type(v) == 'table' and (type(v.name) == 'string' and v.name or type(k) == 'string' and k)
        if id then
            local file = type(v.client) == 'table' and v.client.image or v.image
            new[id] = { name = id, label = tostring(v.label or id), image = picture(base, type(file) == 'string' and file ~= '' and file or id) }
            small[id:lower()] = new[id]
        end
    end
    list, lower, listOf, listAt = new, small, name or 'none', now
    return list
end

local function info(item)       -- WEAPON_PISTOL and weapon_pistol are the same item
    if type(item) ~= 'string' then return nil end
    return all()[item] or lower[item:lower()]
end
Core.Expose('GetItemList', all)
Core.Expose('GetItemInfo', info)
Core.Expose('GetItemLabel', function(item) local i = info(item) return i and i.label or item end)
Core.Expose('GetItemImage', function(item) local i = info(item) return i and i.image or nil end)

-- ═══════════════════════════════════════════════════════════
--  USABLE ITEMS
--  import.lua listens to nayzeee-bridge:useItem:<name>, this makes the inventory send it
-- ═══════════════════════════════════════════════════════════
local watched, lastUse = {}, {}

local function watch(item)
    local name, a = Core.Pick('inventory')
    if a and a.usable and try(name .. ' usable item', a.usable, item, watched[item]) then return end
    Core.FrameworkUsable(item, watched[item])
end
Core.OnFramework(function() for item in pairs(watched) do watch(item) end end)

Core.Expose('WatchUsableItem', function(item)
    if type(item) ~= 'string' or watched[item] then return end
    watched[item] = function(src, data)
        src = Core.Src(src)
        if not src or not API.IsLoaded(src) then return end
        -- two inventories can report the same use
        local mine, now = lastUse[src] or {}, GetGameTimer()
        lastUse[src] = mine
        if mine[item] and now - mine[item] < 250 then return end
        mine[item] = now
        TriggerEvent('nayzeee-bridge:useItem:' .. item, src, Core.Item(type(data) == 'table' and data or nil) or API.GetItem(src, item) or { name = item, count = 1, metadata = {} })
    end
    watch(item)
end)
AddEventHandler('playerDropped', function() lastUse[source] = nil end)
