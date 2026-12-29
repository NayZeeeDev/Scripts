-- Stash access: register, add, count, open. Every adapter works on a plain string stash id.
Inventory = {}

local call = Banking.call
local registered = {}
local ADAPTERS = {}

ADAPTERS.ox = {
    imagePath = 'nui://ox_inventory/web/images/%s.png',
    register = function(id, stash)
        exports.ox_inventory:RegisterStash(id, stash.label, stash.slots, stash.weight, false, { [stash.job] = stash.minGrade }, stash.coords)
    end,
    add = function(id, item, count)
        if call('ox_inventory', 'CanCarryItem', id, item, count) ~= true then return false end
        return call('ox_inventory', 'AddItem', id, item, count) == true
    end,
    count = function(id, item) return tonumber(call('ox_inventory', 'GetItemCount', id, item)) or 0 end,
    open = function(src, id) call('ox_inventory', 'forceOpenInventory', src, 'stash', id) end,
    items = function()
        local items = {}
        for name, item in pairs(call('ox_inventory', 'Items') or {}) do items[name] = item.label or name end
        return items
    end,
}

--- qb-inventory 2.x API, shared by forks that kept it.
local function qbStyle(resource)
    local function definition(stash)
        return { label = stash.label, slots = stash.slots, maxweight = stash.weight }
    end
    return {
        imagePath = 'nui://' .. resource .. '/html/images/%s.png',
        register = function(id, stash) call(resource, 'CreateInventory', id, definition(stash)) end,
        add = function(id, item, count)
            if call(resource, 'CanAddItem', id, item, count) == false then return false end
            return call(resource, 'AddItem', id, item, count, false, false, 'bossmenu delivery') == true
        end,
        count = function(id, item)
            local inventory = call(resource, 'GetInventory', id)
            local total = 0
            for _, slot in pairs(inventory and inventory.items or {}) do
                if slot.name == item then total = total + (tonumber(slot.amount) or 0) end
            end
            return total
        end,
        open = function(src, id, stash) call(resource, 'OpenInventory', src, id, definition(stash)) end,
        items = function() return Bridge.getItems() end,
    }
end
ADAPTERS.qb = qbStyle('qb-inventory')
ADAPTERS.ps = qbStyle('ps-inventory')

ADAPTERS.qs = {
    imagePath = 'nui://qs-inventory/html/images/%s.png',
    register = function() end,
    add = function(id, item, count, stash)
        return call('qs-inventory', 'AddItemIntoStash', id, item, count, nil, nil, stash.slots, stash.weight) ~= false
    end,
    count = function(id, item)
        local total = 0
        for _, slot in pairs(call('qs-inventory', 'GetStashItems', id) or {}) do
            if slot.name == item then total = total + (tonumber(slot.amount) or 0) end
        end
        return total
    end,
    open = function(src, id, stash)
        call('qs-inventory', 'RegisterStash', src, id, stash.slots, stash.weight)
        TriggerClientEvent('bossmenu:openEventStash', src, id, stash.slots, stash.weight)
    end,
    items = function()
        local items = {}
        for name, item in pairs(call('qs-inventory', 'GetItemList') or {}) do items[name] = item.label or name end
        return items
    end,
}

local function addonInventory(id)
    local inventory
    TriggerEvent('esx_addoninventory:getSharedInventory', id, function(result) inventory = result end)
    return inventory
end

ADAPTERS.esx_addoninventory = {
    imagePath = '',
    register = function(id, stash)
        DB.query('INSERT IGNORE INTO addon_inventory (name, label, shared) VALUES (?, ?, 1)', { id, stash.label })
    end,
    add = function(id, item, count)
        local inventory = addonInventory(id)
        if not inventory then return false end
        inventory.addItem(item, count)
        return true
    end,
    count = function(id, item)
        local inventory = addonInventory(id)
        local entry = inventory and inventory.getItem(item)
        return entry and tonumber(entry.count) or 0
    end,
    items = function() return Bridge.getItems() end,
}

function Inventory.init()
    local name = Config.detect('inventory')
    Inventory.adapter = ADAPTERS[name]
    Inventory.name = ADAPTERS[name] and name or 'none'
    Inventory.imagePath = Inventory.adapter and Inventory.adapter.imagePath or ''
end

--- Stable id: it uses the point's own number, so renaming a stash never loses its contents.
function Inventory.stashId(point)
    return ('bossmenu_%s_%d'):format(point.job, point.id)
end

local function describe(point)
    return {
        job = point.job, label = point.label, slots = point.slots, weight = point.weight,
        minGrade = point.minGrade, coords = vector3(point.x, point.y, point.z),
    }
end

function Inventory.register(point)
    if not Inventory.adapter then return end
    local id = Inventory.stashId(point)
    registered[id] = true
    local ok, message = pcall(Inventory.adapter.register, id, describe(point))
    if not ok then print(('^3[bossmenu] could not register stash %s: %s^0'):format(id, message)) end
end

local function ready(point)
    if not Inventory.adapter then return false end
    if not registered[Inventory.stashId(point)] then Inventory.register(point) end
    return true
end

function Inventory.add(point, item, count)
    if not ready(point) then return false end
    local ok, added = pcall(Inventory.adapter.add, Inventory.stashId(point), item, count, describe(point))
    return ok and added == true
end

function Inventory.count(point, item)
    if not ready(point) then return nil end
    local ok, total = pcall(Inventory.adapter.count, Inventory.stashId(point), item)
    return ok and total or nil
end

function Inventory.open(src, point)
    if not ready(point) or not Inventory.adapter.open then return false end
    Inventory.adapter.open(src, Inventory.stashId(point), describe(point))
    return true
end

function Inventory.items()
    if not Inventory.adapter then return Bridge.getItems() end
    local ok, items = pcall(Inventory.adapter.items)
    return ok and items or {}
end
