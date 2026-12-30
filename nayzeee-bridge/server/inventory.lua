-- Items (server). Every inventory gets the same functions:
--   items(src)   add(src, item, count, metadata, slot)   remove(src, item, count, slot)   clear(src, keep)
--   carry(src, item, count, metadata)   meta(src, slot, metadata, item)   usable(name, fn)
local A = Adapters.inventory
local try = Core.Try

-- true unless the inventory clearly said no
local function yes(ok, r) return ok and r ~= false and r ~= nil end

-- the script that really asked, for inventories that log a reason
local function why() return API.GetCaller() or Core.Name end

-- ox_inventory takes the client part out of its items on the server, and own pictures are in there. So read them from its files.
-- The files get no functions of the game: only what they return is used.
local function oxPictures()
    local any
    local function same() return any end
    any = setmetatable({}, { __index = same, __call = same, __unm = same, __add = same, __sub = same, __mul = same, __div = same, __concat = same })
    local safe = { tostring = tostring, tonumber = tonumber, type = type, pairs = pairs, ipairs = ipairs, math = math, string = string, table = table }
    local env, out = setmetatable({}, { __index = function(_, k) return safe[k] or any end }), {}
    local function read(list)
        for name, v in pairs(type(list) == 'table' and list ~= any and list or {}) do
            local c = type(name) == 'string' and type(v) == 'table' and rawget(v, 'client')
            local file = type(c) == 'table' and rawget(c, 'image')
            if type(file) == 'string' and file ~= '' then out[name:lower()] = file end
        end
    end
    for _, path in ipairs({ 'data/items.lua', 'data/weapons.lua' }) do
        local fn = load(LoadResourceFile('ox_inventory', path) or '', '@' .. path, 't', env)
        local ok, data = pcall(fn or function() end)
        if ok and type(data) == 'table' and data ~= any then
            read(data)
            for _, group in ipairs({ 'Weapons', 'Ammo', 'Components' }) do read(rawget(data, group)) end
        end
    end
    return out
end

A['ox_inventory'] = {
    items = function(src) return exports.ox_inventory:GetInventoryItems(src) end,
    add = function(src, item, n, meta, slot) return exports.ox_inventory:AddItem(src, item, n, meta, slot) end,
    remove = function(src, item, n, slot) return exports.ox_inventory:RemoveItem(src, item, n, nil, slot) end,
    carry = function(src, item, n, meta)
        if exports.ox_inventory:CanCarryItem(src, item, n, meta) then return true end
        local _, reason = pcall(function()      -- it does not say why. No means no, also when this fails
            local def = exports.ox_inventory:Items(item)
            if not def then return 'unknown_item' end
            local inv = exports.ox_inventory:GetInventory(src, false)
            local weight = inv.weight + (tonumber(type(meta) == 'table' and meta.weight or def.weight) or 0) * n
            return weight > inv.maxWeight and 'weight' or 'slots'
        end)
        return false, (reason == 'weight' or reason == 'slots' or reason == 'unknown_item') and reason or nil
    end,
    meta = function(src, slot, meta) exports.ox_inventory:SetMetadata(src, slot, meta) return true end,
    list = function() return exports.ox_inventory:Items() end,
    images = function() return GetConvar('inventory:imagepath', 'nui://ox_inventory/web/images') end, pictures = oxPictures,
    clear = function(src, keep) exports.ox_inventory:ClearInventory(src, keep) return true end
}

local function sharedItems()        -- the item list of the framework
    if Core.Alone then return {} end
    if Core.ESX then
        local out = MySQL.query.await('SELECT * FROM items') or {}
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
-- the items are in the player data of the framework, so that is where the metadata changes
local function qbMeta(src, slot, meta)
    local p = Core.RawPlayer(src)
    local list, found = p and p.PlayerData and p.PlayerData.items or {}, false
    for k, v in pairs(list) do
        if type(v) == 'table' and (tonumber(v.slot) or tonumber(k)) == slot then v.info, found = meta, true end
    end
    if found then p.Functions.SetPlayerData('items', list) end
    return found
end

A['qb-inventory'] = {
    items = qbItems,
    add = function(src, item, n, meta, slot) return exports['qb-inventory']:AddItem(src, item, n, slot or false, meta or false, why()) end,
    remove = function(src, item, n, slot) return exports['qb-inventory']:RemoveItem(src, item, n, slot or false, why()) end,
    carry = function(src, item, n) return exports['qb-inventory']:CanAddItem(src, item, n) end,
    meta = function(src, slot, meta, item) return exports['qb-inventory']:SetItemData(src, item, 'info', meta, slot) end,
    list = sharedItems, images = folder('qb-inventory/html/images')
}
for _, res in ipairs({ 'ps-inventory', 'lj-inventory' }) do
    A[res] = {
        items = qbItems, meta = qbMeta,
        add = function(src, item, n, meta, slot) return exports[res]:AddItem(src, item, n, slot, meta) end,
        remove = function(src, item, n, slot) return exports[res]:RemoveItem(src, item, n, slot) end,
        list = sharedItems, images = folder(res .. '/html/images')
    }
end
for _, res in ipairs({ 'qs-inventory', 'qs-inventory-pro' }) do
    A[res] = {
        items = function(src) return exports[res]:GetInventory(src) end,
        add = function(src, item, n, meta, slot) return exports[res]:AddItem(src, item, n, slot, meta) end,
        remove = function(src, item, n, slot) return exports[res]:RemoveItem(src, item, n, slot) end,
        carry = function(src, item, n) return exports[res]:CanCarryItem(src, item, n) end,
        meta = function(src, slot, meta) exports[res]:SetItemMetadata(src, slot, meta) return true end,
        usable = function(name, fn) exports[res]:CreateUsableItem(name, fn) end,
        list = function() return exports[res]:GetItemList() end, images = folder(res .. '/html/images')
    }
end
A['codem-inventory'] = {
    items = function(src) return exports['codem-inventory']:GetInventory(API.GetIdentifier(src), src) end,
    add = function(src, item, n, meta, slot) return exports['codem-inventory']:AddItem(src, item, n, slot, meta) end,
    remove = function(src, item, n, slot) return exports['codem-inventory']:RemoveItem(src, item, n, slot) end,
    meta = function(src, slot, meta) exports['codem-inventory']:SetItemMetadata(src, slot, meta) return true end,
    list = function() return exports['codem-inventory']:GetItemList() end, images = folder('codem-inventory/html/itemimages')
}
A['tgiann-inventory'] = {
    items = function(src) return exports['tgiann-inventory']:GetPlayerItems(src) end,
    add = function(src, item, n, meta, slot) return exports['tgiann-inventory']:AddItem(src, item, n, slot, meta, false) end,
    remove = function(src, item, n, slot) return exports['tgiann-inventory']:RemoveItem(src, item, n, slot) end,
    carry = function(src, item, n) return exports['tgiann-inventory']:CanCarryItem(src, item, n) end,
    meta = function(src, slot, meta, item) exports['tgiann-inventory']:UpdateItemMetadata(src, item, slot, meta) return true end,
    list = function() return exports['tgiann-inventory']:GetItemList() end, images = folder('inventory_images/images')      -- a resource of its own
}
A['origen_inventory'] = {
    items = function(src) return exports.origen_inventory:getItems(src) end,
    add = function(src, item, n, meta, slot) return exports.origen_inventory:addItem(src, item, n, meta, slot) end,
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
    add = function(src, item, n, meta, slot) return (exports.jaksam_inventory:addItem(src, item, n, meta, slot)) end,
    meta = function(src, slot, meta) exports.jaksam_inventory:setItemMetadataInSlot(src, slot, meta) return true end,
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
    add = function(src, item, n, meta, slot)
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
        return p.Functions.AddItem(item, n, slot, meta)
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
        if isWeapon(item) then return n == 1 and not p.hasWeapon(item), 'slots' end
        return p.canCarryItem(item, n), 'weight'
    end,
    meta = function(src, slot, meta) return not Core.ESX and qbMeta(src, slot, meta) end,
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

-- true, or false and why: 'weight', 'slots', 'unknown_item'. nil when the inventory does not say why.
local info
local function carry(src, item, n, meta)
    local name, a = Core.Pick('inventory')
    n = Core.Amount(n or 1)
    if not a or not Core.Src(src) or type(item) ~= 'string' or not n then return false end
    item = nameOf(item)
    if not a.carry then return true end      -- this inventory answers when the item is added
    local ok, can, reason = try(name .. ' can carry', a.carry, Core.Src(src), item, n, meta)
    if not ok or can ~= false then return true end
    if not info(item) and next(API.GetItemList()) then reason = 'unknown_item' end
    return false, type(reason) == 'string' and reason or nil
end
Core.Expose('CanCarry', carry)

-- which entry of `after` is new or has more in it than `before`
function Core.NewItem(before, after, item)
    local was = {}
    for _, i in ipairs(before or {}) do was[i.slot or i.name] = i.name:lower() == item:lower() and i.count or 0 end
    for _, i in ipairs(after or {}) do if i.name:lower() == item:lower() and i.count > (was[i.slot or i.name] or 0) then return i end end
end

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
-- slot = where to put it. When something else is there it goes to a free one.
-- Second value: the item with its slot and metadata, or why not ('weight', 'slots', 'unknown_item').
Core.ExposeFor('AddItem', function(src, item, n, meta, slot)
    local name, a = Core.Pick('inventory')
    n = Core.Amount(n or 1)
    if not a or type(item) ~= 'string' or not n then return false end
    local fits, reason = carry(src, item, n, meta)
    if not fits then return false, reason end
    item, slot = nameOf(item), Core.Amount(slot)
    local there = slot and API.GetItemBySlot(src, slot)
    if there and (there.name ~= item or not same(there.metadata, meta) or not same(meta or {}, there.metadata)) then slot = nil end
    local own = name == 'ox_inventory'      -- it answers with the slot, the others are compared
    local before = not own and items(src)
    local ok, done, made = try(name .. ' add item', a.add, Core.Src(src), item, n, meta, slot)
    if not yes(ok, done) then return false end
    popup(name, src, item, 'add', n)
    if own then made = type(made) == 'table' and Core.Item(made.name and made or made[1]) else made = Core.NewItem(before, items(src), item) end
    return true, made or nil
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

-- Takes everything a player carries. keep = item names that stay. true when nothing else is left.
Core.ExposeFor('ClearInventory', function(src, keep)
    local name, a = Core.Pick('inventory')
    src = Core.Src(src)
    if not a or not src or not API.IsLoaded(src) then return false end
    local stay, names = {}, {}
    for _, item in ipairs(type(keep) == 'table' and keep or { keep }) do names[#names + 1] = nameOf(item) stay[nameOf(item)] = true end
    if a.clear then try(name .. ' clear', a.clear, src, names[1] and names or nil) end
    for _, i in ipairs(items(src)) do      -- the others one by one
        if not stay[i.name] then try(name .. ' remove item', a.remove, src, i.name, i.count, i.slot) end
    end
    for _, i in ipairs(items(src)) do if not stay[i.name] then return false end end
    return true
end)

-- ═══════════════════════════════════════════════════════════
--  ITEM LIST   { [name] = { name, label, image, weight, stack, weapon, description, ammo } }
--  image is an address for an <img>. Nothing is copied: the picture comes from the inventory's own folder.
-- ═══════════════════════════════════════════════════════════
local list, lower, listOf, listAt = {}, {}, nil, 0

-- the folder with the pictures. The player's game asks for it too (server/main.lua)
function Core.ImageFolder()
    local name, a = Core.Pick('inventory')
    local base = type(Config.ItemImages) == 'string' and Config.ItemImages ~= 'auto' and Config.ItemImages or nil
    if not base and a and a.images then local got, path = try(name .. ' images', a.images) base = got and path or nil end
    return base and base:gsub('/+$', '') or nil
end

-- kept for ten minutes, or until another inventory starts. Tried again after 30 seconds when nothing came back.
local function all()
    local name, a = Core.Pick('inventory')
    local now = GetGameTimer()
    if listOf == (name or 'none') and now - listAt < (next(list) and 600000 or 30000) then return list end
    local ok, raw = false, nil
    if a and a.list then ok, raw = try(name .. ' item list', a.list) end      -- can wait for the database, so nothing is replaced before this
    local new, small = {}, {}
    local base = Core.ImageFolder()
    local read, own = false, nil
    if a and a.pictures then read, own = try(name .. ' pictures', a.pictures) end
    own = read and own or {}
    for k, v in pairs(ok and type(raw) == 'table' and raw or {}) do
        local id = type(v) == 'table' and (type(v.name) == 'string' and v.name or type(k) == 'string' and k)
        if id then
            local file = own[id:lower()] or type(v.client) == 'table' and v.client.image or v.image
            local stack = v.stack
            if stack == nil then stack = not v.unique end
            new[id] = { name = id, label = tostring(v.label or id), image = Core.Picture(base, type(file) == 'string' and file ~= '' and file or id),
                weight = tonumber(v.weight) or 0, stack = stack ~= false, weapon = v.weapon == true or v.type == 'weapon' or isWeapon(id),
                description = type(v.description) == 'string' and v.description or nil, ammo = Core.Ammo(v) }
            small[id:lower()] = new[id]
        end
    end
    list, lower, listOf, listAt = new, small, name or 'none', now
    return list
end

function info(item)       -- WEAPON_PISTOL and weapon_pistol are the same item
    if type(item) ~= 'string' then return nil end
    return all()[item] or lower[item:lower()]
end
Core.Expose('GetItemList', all)
Core.Expose('GetItemInfo', info)
-- { resource, folder }, like { 'qb-inventory', 'html/images' }. nil when the pictures are not in a resource.
Core.Expose('GetItemImageFolder', function() return Core.SplitFolder(Core.ImageFolder()) end)
Core.Expose('GetItemLabel', function(item) local i = info(item) return i and i.label or item end)
Core.Expose('GetItemImage', function(item) local i = info(item) return i and i.image or nil end)

-- the item that is the ammunition of a gun. nil when it has none, or when this inventory does not say (then it is on the gun: metadata.ammo)
Core.Expose('GetAmmoItem', function(weapon)
    local i = info(weapon)
    local ammo = i and i.ammo and info(i.ammo)
    return ammo and ammo.name or nil
end)

-- the gun in somebody's hands: { name, label, slot, metadata, serial }, or nil. With two of the same gun only ox knows which one it is.
Core.Expose('GetCurrentWeapon', function(src)
    src = Core.Src(src)
    if not src then return nil end
    local found
    if Core.Pick('inventory') == 'ox_inventory' then
        local ok, w = try('ox_inventory current weapon', function() return exports.ox_inventory:GetCurrentWeapon(src) end)
        found = ok and Core.Item(w)
    else
        local ped = GetPlayerPed(tostring(src))
        local hash = ped ~= 0 and GetSelectedPedWeapon(ped) or 0
        for _, i in ipairs(hash ~= 0 and items(src) or {}) do
            if isWeapon(i.name) and (joaat(i.name) & 0xFFFFFFFF) == (hash & 0xFFFFFFFF) then found = i break end
        end
    end
    if not found then return nil end
    local serial = found.metadata.serial or found.metadata.serie
    found.count, found.serial = nil, serial and tostring(serial) or nil
    return found
end)

-- ═══════════════════════════════════════════════════════════
--  ITEMS OF SOMEBODY WHO IS OFFLINE   ox, qb, ps and lj: they keep them with the character
-- ═══════════════════════════════════════════════════════════
local SAVED = { ['ox_inventory'] = true, ['qb-inventory'] = true, ['ps-inventory'] = true, ['lj-inventory'] = true }
local function characters() if Core.ESX then return 'users', 'identifier' end return 'players', 'citizenid' end

-- for an online player this is GetItems. nil when there is no such character, or the inventory keeps them somewhere else.
Core.Expose('GetOfflineItems', function(id)
    local src = type(id) == 'string' and API.GetSource(id)
    if src then return items(src) end
    if type(id) ~= 'string' or not SAVED[Core.Pick('inventory')] or Core.Alone or Core.Framework == 'none' then return nil end
    local r = MySQL.query.await(('SELECT inventory FROM %s WHERE %s = ? LIMIT 1'):format(characters()), { id })
    return r and r[1] and Core.Items(Core.Json(r[1].inventory)) or nil
end)

-- Replaces everything they have. list = what GetOfflineItems gave, changed. false when they are online: use AddItem and RemoveItem then.
Core.Expose('SetOfflineItems', function(id, list)
    if type(id) ~= 'string' or type(list) ~= 'table' or not SAVED[Core.Pick('inventory')] or Core.Alone or Core.Framework == 'none' or API.GetSource(id) then return false end
    local out, used = {}, {}
    for _, i in ipairs(list) do
        local slot, n = Core.Amount(i.slot), Core.Amount(i.count)
        if type(i.name) ~= 'string' or not slot or not n or used[slot] then return false end
        used[slot] = true
        local meta = type(i.metadata) == 'table' and next(i.metadata) and i.metadata or nil
        if Core.Pick('inventory') == 'ox_inventory' then out[#out + 1] = { name = i.name, count = n, slot = slot, metadata = meta }
        else
            local def = info(i.name)
            out[#out + 1] = { name = i.name, amount = n, slot = slot, info = meta or {}, type = def and def.weapon and 'weapon' or 'item' }
        end
    end
    return (MySQL.update.await(('UPDATE %s SET inventory = ? WHERE %s = ?'):format(characters()), { #out > 0 and json.encode(out) or '[]', id }) or 0) > 0
end)

-- ═══════════════════════════════════════════════════════════
--  USABLE ITEMS
--  import.lua listens to nayzeee-bridge:useItem:<name>, this makes the inventory send it
-- ═══════════════════════════════════════════════════════════
local watched, lastUse = {}, {}

local function watch(item)
    local name, a = Core.Pick('inventory')
    if a and a.usable and try(name .. ' usable item', a.usable, item, watched[item]) then return end
    if Core.Alone then
        Core.WarnOnce('usable:' .. item, ('RegisterUsableItem("%s") does nothing without a framework. Give the item an export in your inventory script.'):format(item))
        return
    end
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
