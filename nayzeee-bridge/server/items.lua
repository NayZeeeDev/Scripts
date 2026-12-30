-- What happens to items (server): received, gone, moved, used, bought, crafted, and inventories that open and close.
-- ox_inventory, and qb-inventory 2.2 or newer. Received and gone also without them: H['compare'].
--   NZBridge.OnItemMove({ 'lockpick' }, function(e) return false end)      items can be left out: then it is about every item
local W = { added = {}, move = {}, used = {}, bought = {}, crafted = {}, removed = {}, create = {}, open = {}, closed = {} }      -- [kind][id] = { owner, items, fn }
local nextId = 0

local function wanted(list)      -- 'a', { 'a', 'b' } or { a = true }  →  { a = true }
    if list == nil then return nil end
    local out = {}
    for k, v in pairs(type(list) == 'table' and list or { list }) do
        if type(k) == 'string' and v then out[k:lower()] = true elseif type(v) == 'string' then out[v:lower()] = true end
    end
    return out
end

-- false when somebody refused (moves only)
local function fire(kind, e)
    local fine = true
    for _, w in pairs(W[kind]) do
        local name = e.item and e.item.name
        if not w.items or type(name) == 'string' and w.items[name:lower()] then
            local ok, answer = Core.Try(w.owner .. ' item ' .. kind, w.fn, e)
            if ok and answer == false then fine = false end
            if ok and kind == 'create' and type(answer) == 'table' then fine, e.item.metadata = answer, answer end
        end
    end
    return fine
end

local function itemOf(v, count, meta)
    if type(v) ~= 'table' then v = { name = v } end
    local item = Core.Item({ name = v.name, label = v.label, count = count or v.count or v.amount, slot = v.slot, metadata = meta or v.metadata or v.info })
    return item
end

-- A moment later, and only when it is really there: another script can still refuse, or the pockets can be full
local function received(src, item, from, how, by)
    src = Core.Src(src)
    if not src or not item or not next(W.added) then return end
    SetTimeout(200, function()
        if API.GetItemCount(src, item.name) > 0 then fire('added', { source = src, item = item, count = item.count, from = from, how = how, by = by }) end
    end)
end

-- It left the pockets: a moment later, and only when there really is less of it
local function gone(src, item, to, how, by, was)
    src = Core.Src(src)
    if not src or not item or not next(W.removed) then return end
    was = was or API.GetItemCount(src, item.name)
    SetTimeout(200, function()
        if API.GetItemCount(src, item.name) < was then fire('removed', { source = src, item = item, count = item.count, to = to, how = how, by = by }) end
    end)
end

-- one item from one place to another. from, to = { type, id }. Returns false when it was refused.
local function moved(src, item, from, to, swap, action)
    if not item or from.type == to.type and tostring(from.id) == tostring(to.id) then return true end
    if not fire('move', { source = src, item = item, count = item.count, from = from, to = to, swap = swap == true, action = action }) then return false end
    if from.type == 'player' then gone(from.id, item, to, 'moved') end
    return true
end

-- An item is made. Who watches can give it other metadata by returning a table.
local function created(place, item, by)
    if not item or not next(W.create) then return nil end
    local meta = fire('create', { item = item, count = item.count, to = place, by = by })
    return type(meta) == 'table' and meta or nil
end

local function by(res) return res == Core.Name and API.GetCaller() or res end

-- ox_inventory --------------------------------------------------------------
local H = {}
local listening = {}      -- ox tells the end of an action with an event named after the hook
H['ox_inventory'] = {
    move = function()
        exports.ox_inventory:registerHook('swapItems', function(p)
            local from = { type = p.fromType, id = p.fromInventory }
            local to = { type = p.toType == 'newdrop' and 'drop' or p.toType, id = p.dropId or p.toInventory }
            local item = itemOf(p.fromSlot, p.count)
            local back = p.action == 'swap' and type(p.toSlot) == 'table' and itemOf(p.toSlot) or nil
            if not moved(p.source, item, from, to, back ~= nil, p.action) or back and not moved(p.source, back, to, from, true, p.action) then return false end
            if p.action == 'give' or from.type == to.type and from.id == to.id then return end      -- what is given is made again: created below
            if to.type == 'player' then received(to.id, item, from, 'moved') end
            if back and from.type == 'player' then received(from.id, back, to, 'moved') end
        end, { print = false })
    end,
    added = function()
        exports.ox_inventory:registerHook('createItem', function(p)
            local person, item = type(p.inventoryId) == 'number', itemOf(p.item, p.count, p.metadata)
            local meta = created({ type = person and 'player' or 'other', id = p.inventoryId }, item, by(p.resource))
            if person then received(p.inventoryId, item, nil, 'created', by(p.resource)) end
            return meta
        end, { print = false })
    end,
    open = function()
        exports.ox_inventory:registerHook('openInventory', function(p)
            if not fire('open', { source = p.source, inventory = { type = p.inventoryType, id = p.inventoryId }, slot = p.slot }) then return false end
        end, { print = false })
    end,
    bought = function()
        exports.ox_inventory:registerHook('buyItem', function(p)
            local e = { source = p.source, item = itemOf(p.itemName, p.count, p.metadata), count = p.count, price = p.totalPrice, currency = p.currency, shop = p.shopType, shopId = p.shopId }
            SetTimeout(200, function() fire('bought', e) end)
        end, { print = false })
    end,
    crafted = function()
        local id = exports.ox_inventory:registerHook('craftItem', { print = false })
        if not id or listening[id] then return end
        listening[id] = true
        AddEventHandler(id, function(done, p)
            local r = done and type(p) == 'table' and type(p.recipe) == 'table' and p.recipe
            if r then fire('crafted', { source = p.source, item = itemOf(r.name, type(r.count) == 'number' and r.count or 1, r.metadata), count = r.count, bench = p.benchId }) end
        end)
    end
}
AddEventHandler('ox_inventory:usedItem', function(src, name, slot, meta)
    if not next(W.used) or tonumber(source) and tonumber(source) > 0 and tonumber(source) ~= src then return end
    fire('used', { source = src, item = itemOf({ name = name, slot = slot, metadata = type(meta) == 'table' and meta or nil }, 1) })
end)

AddEventHandler('ox_inventory:closedInventory', function(src, id)
    if next(W.closed) and Core.Src(src) then fire('closed', { source = Core.Src(src), inventory = id and { id = id } or nil }) end
end)

-- qb-inventory --------------------------------------------------------------
local KIND = { inventory = 'stash' }
local function slotOf(inv, slot)
    for _, i in pairs(type(inv) == 'table' and inv.items or {}) do if type(i) == 'table' and tonumber(i.slot) == tonumber(slot) then return i end end
end
-- before the move. For players it is looked up: while somebody is searched, qb-inventory names the wrong pockets
local function before(place, inv, slot)
    if place.type == 'player' then return API.GetItemBySlot(place.id, slot) end
    local raw = slotOf(inv, slot)
    return raw and itemOf(raw) or nil
end
local viewing = {}      -- [who is searched] = who does it
local function qb(what, kind, fn)      -- false for versions before 2.2
    local ok, id = pcall(function() return exports['qb-inventory'][what](nil, kind, fn) end)
    return ok and id ~= nil
end
local ACTION = { given = 'give', swapped = 'swap', stacked = 'stack' }
H['qb-inventory'] = {
    move = function()
        qb('AddListener', 'InventoryOpened', function(_, d)
            local target = type(d) == 'table' and tonumber(d.inventoryId)
            if target then viewing[target] = tonumber(d.source) end
        end)
        qb('AddHook', 'ItemDropped', function(_, d)
            local item = type(d) == 'table' and itemOf(d.item, d.amount)
            if item and not moved(d.source, item, { type = 'player', id = d.source }, { type = 'drop', id = 'new' }, false, 'move') then return false end
        end)
        return qb('AddHook', 'ItemMoved', function(sub, d)
            if type(d) ~= 'table' then return end
            local from, to = { type = KIND[d.fromType] or d.fromType, id = tonumber(d.fromId) or d.fromId }, { type = KIND[d.toType] or d.toType, id = tonumber(d.toId) or d.toId }
            local src = from.type == 'player' and from.id or to.id
            if from.type == 'player' and to.type == 'player' and sub ~= 'given' and viewing[from.id] == to.id then src = to.id end
            local item = before(from, d.fromInventory, d.fromSlot)
            local back = sub == 'swapped' and before(to, d.toInventory, d.toSlot) or nil
            if item and not back then item.count = math.floor(tonumber(d.amount) or item.count) end      -- a swap moves all of it
            local action = ACTION[sub] or 'move'
            if not moved(src, item, from, to, back ~= nil, action) or back and not moved(src, back, to, from, true, action) then return false end
            if sub == 'given' or from.type == to.type and from.id == to.id then return end
            if to.type == 'player' then received(to.id, item, from, 'moved') end
            if back and from.type == 'player' then received(from.id, back, to, 'moved') end
        end)
    end,
    create = function()
        return qb('AddHook', 'ItemAdded', function(_, d)
            if type(d) == 'table' then return created({ type = KIND[d.toType] or d.toType, id = d.toId }, itemOf(d.item, d.amount), by(d.resource)) end
        end)
    end,
    removed = function()
        return qb('AddListener', 'ItemRemoved', function(_, d)
            if type(d) ~= 'table' or d.fromType ~= 'player' then return end
            local item = itemOf(d.item, d.amount)
            fire('removed', { source = tonumber(d.fromId), item = item, count = d.amount, how = 'removed', by = by(d.resource) })
        end)
    end,
    open = function()
        return qb('AddHook', 'InventoryOpened', function(kind, d)
            if type(d) ~= 'table' or d.inventoryId == nil then return end      -- their own pockets
            if not fire('open', { source = d.source, inventory = { type = KIND[kind] or kind, id = tonumber(d.inventoryId) or d.inventoryId } }) then return false end
        end)
    end,
    added = function()
        return qb('AddListener', 'ItemAdded', function(_, d)
            if type(d) == 'table' and d.toType == 'player' then received(d.toId, itemOf(d.item, d.amount), nil, 'created', by(d.resource)) end
        end)
    end,
    used = function()
        return qb('AddListener', 'ItemUsed', function(_, d)
            if type(d) == 'table' then fire('used', { source = d.source, item = itemOf(d.item, 1) }) end
        end)
    end,
    bought = function()
        return qb('AddListener', 'ItemBought', function(_, d)
            if type(d) ~= 'table' then return end
            local shop = type(d.shop) == 'table' and d.shop or {}
            fire('bought', { source = d.toId, item = itemOf(d.item, d.amount), count = d.amount, price = d.totalPrice, currency = 'cash', shop = shop.name or d.shopType })
        end)
    end
}

-- without hooks ----------------------------------------------------------------
-- QBCore says when the player data changes, ESX when an item count changes. What was there before is compared with what is there now.
-- For qb (before 2.2), ps, lj and an inventory that is the framework's own. Nothing can be refused this way.
local pockets, looking = {}, {}      -- [source] = { [item] = { count, item } }
local function look(src)
    local out = {}
    for _, i in ipairs(API.GetItems(src)) do
        local o = out[i.name]
        if o then o.count = o.count + i.count else out[i.name] = { count = i.count, item = i } end
    end
    return out
end
local function compare(src)
    src = Core.Src(src)
    if not src or looking[src] or not next(W.added) and not next(W.removed) then return end
    looking[src] = true
    SetTimeout(150, function()      -- several changes at once are looked at once
        looking[src] = nil
        if not API.IsLoaded(src) then pockets[src] = nil return end
        local was, now = pockets[src], look(src)
        pockets[src] = now
        if not was then return end
        for name, n in pairs(now) do
            local more = n.count - (was[name] and was[name].count or 0)
            if more > 0 then fire('added', { source = src, item = n.item, count = more, how = 'changed' }) end
        end
        for name, w in pairs(was) do
            local less = w.count - (now[name] and now[name].count or 0)
            if less > 0 then fire('removed', { source = src, item = w.item, count = less, how = 'changed' }) end
        end
    end)
end
local COMPARED = { ['framework'] = true, ['qb-inventory'] = true, ['ps-inventory'] = true, ['lj-inventory'] = true }
local comparing = false
local function startCompare()
    if Core.Alone or not COMPARED[Core.Pick('inventory')] then return false end
    if comparing then return true end
    comparing = true
    for _, p in ipairs(API.GetPlayers()) do pockets[p.source] = look(p.source) end
    AddEventHandler('QBCore:Player:SetPlayerData', function(d) if type(d) == 'table' then compare(d.source) end end)
    AddEventHandler('esx:onAddInventoryItem', compare)
    AddEventHandler('esx:onRemoveInventoryItem', compare)
    AddEventHandler('nayzeee-bridge:playerLoaded', function(src) pockets[src] = look(src) end)
    AddEventHandler('nayzeee-bridge:playerUnloaded', function(src) pockets[src] = nil end)
    return true
end

-- qb, ps and lj tell on the player that their inventory is open
local opened = {}
AddStateBagChangeHandler('inv_busy', '', function(bag, _, value)
    local src = tonumber(tostring(bag):match('^player:(%d+)$'))
    if not src or not next(W.closed) then return end
    if value == true then opened[src] = true
    elseif opened[src] then
        opened[src] = nil
        fire('closed', { source = src })
    end
end)

-- ═══════════════════════════════════════════════════════════
local hooked = {}      -- [inventory:kind] = true. One hook for all scripts, made when the first one asks.

local function hook(kind)
    local name = Core.Pick('inventory')
    local h = H[name]
    if not h then return false end
    if kind == 'used' and name == 'ox_inventory' then return true end      -- an event, see above
    local key = name .. ':' .. kind
    if hooked[key] then return true end
    if not h[kind] then return false end
    local ok, done = Core.Try(name .. ' item events', h[kind])
    hooked[key] = ok and done ~= false or nil
    return hooked[key] == true
end
local function hookFor(kind)
    -- received also means: taken from a stash, the ground or somebody else
    local name = Core.Pick('inventory')
    if kind == 'added' then return hook('added') and hook('move') or startCompare() end
    if kind == 'removed' then
        if name == 'ox_inventory' then return hook('move') end      -- it does not tell what a script takes
        return hook('removed') and hook('move') or startCompare()
    end
    if kind == 'create' and name == 'ox_inventory' then return hook('added') end      -- the same hook
    if kind == 'closed' then return name == 'ox_inventory' or name == 'qb-inventory' or name == 'ps-inventory' or name == 'lj-inventory' end
    return hook(kind)
end

-- Returns a number for RemoveItemWatch, or false when this inventory cannot tell. Stops by itself with the script.
local function watch(kind, items, fn)
    if fn == nil and Core.IsFunction(items) then items, fn = nil, items end
    if not Core.IsFunction(fn) then return false end
    local owner = GetInvokingResource() or Core.Name
    if not hookFor(kind) then return false end
    nextId = nextId + 1
    W[kind][nextId] = { owner = owner, items = wanted(items), fn = fn }
    return nextId
end
-- e = { source, item, count, from, how, by }    how: 'created' or 'moved'. by: the script that gave it. from: { type, id } when it was moved
Core.Expose('OnItemAdded', function(items, fn) return watch('added', items, fn) end)
-- It left their pockets. e = { source, item, count, to, how, by }    ox_inventory: only what the player moves, not what a script takes
Core.Expose('OnItemRemoved', function(items, fn) return watch('removed', items, fn) end)
-- Before an item is made, for pockets and stashes. e = { item, count, to, by }   return a table = its metadata
Core.Expose('OnItemCreate', function(items, fn) return watch('create', items, fn) end)
-- Before a stash, a boot or somebody else is opened. e = { source, inventory = { type, id } }   return false = it stays closed
Core.Expose('OnInventoryOpen', function(fn) return watch('open', nil, fn) end)
-- e = { source, inventory = { id } }   inventory only with ox_inventory
Core.Expose('OnInventoryClosed', function(fn) return watch('closed', nil, fn) end)
-- e = { source, item, count, from, to, swap, action }   type: player, stash, trunk, glovebox, drop ...   return false = it stays where it is
Core.Expose('OnItemMove', function(items, fn) return watch('move', items, fn) end)
-- e = { source, item }
Core.Expose('OnItemUsed', function(items, fn) return watch('used', items, fn) end)
-- e = { source, item, count, price, currency, shop, shopId }
Core.Expose('OnItemBought', function(items, fn) return watch('bought', items, fn) end)
-- e = { source, item, count, bench }   ox_inventory only
Core.Expose('OnItemCrafted', function(items, fn) return watch('crafted', items, fn) end)

Core.Expose('RemoveItemWatch', function(id)
    local owner = GetInvokingResource() or Core.Name
    for _, list in pairs(W) do if list[id] and list[id].owner == owner then list[id] = nil return true end end
    return false
end)

AddEventHandler('onResourceStop', function(res)
    for _, list in pairs(W) do for id, w in pairs(list) do if w.owner == res then list[id] = nil end end end
    if H[res] then for key in pairs(hooked) do if key:find(res, 1, true) == 1 then hooked[key] = nil end end end
end)
AddEventHandler('onResourceStart', function(res)      -- the inventory was restarted and forgot the hooks
    if not H[res] then return end
    SetTimeout(1000, function() for kind, list in pairs(W) do if next(list) then hookFor(kind) end end end)
end)
AddEventHandler('playerDropped', function()
    local src = tonumber(source) or 0
    viewing[src], opened[src], pockets[src] = nil, nil, nil
end)
