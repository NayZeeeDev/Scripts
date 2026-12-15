-- Server inventory bridge: ox_inventory, qb-inventory (and forks), qs-inventory.
-- Chains are one item with metadata { chain, variant, label, image, ... }. The framework default
-- inventory (plain ESX) has no metadata, so it isn't supported.

Inv = {}

local INV, ox, qs, qbinv

local function up(res)
    local st = GetResourceState(res)
    return st == 'started' or st == 'starting'
end

-- Which inventory, worked out again on use until it's found: when this resource starts before ox_inventory
-- (or qs / qb), deciding once at load would leave chains with no inventory for the whole session
local function detect()
    INV = Config.Inventory
    if INV == 'auto' then
        if up('ox_inventory') then INV = 'ox_inventory'
        elseif up('qs-inventory') then INV = 'qs-inventory'
        elseif up('qb-inventory') or up('ps-inventory') or up('lj-inventory') or Bridge.Name == 'qb' or Bridge.Name == 'qbx' then INV = 'qb-inventory'
        else INV = 'framework' end
    end
    Inv.Name = INV
    ox = INV == 'ox_inventory' and exports.ox_inventory or nil
    qs = INV == 'qs-inventory' and exports['qs-inventory'] or nil
    -- qb-inventory 2.x moved AddItem / RemoveItem out of the player object: use its exports when they exist
    qbinv = INV == 'qb-inventory' and up('qb-inventory') and exports['qb-inventory'] or nil
end
detect()

local function ensure()
    if Config.Inventory ~= 'auto' then return end
    -- found nothing yet, settled on a fallback, or ox_inventory came up after we picked something else
    if INV == 'framework' or (INV == 'qb-inventory' and not qbinv and up('qb-inventory'))
        or (INV ~= 'ox_inventory' and up('ox_inventory')) then detect() end
end
Inv.Detect = detect

local function qbAdd(p, src, item, count, slot, info)
    if qbinv then
        local ok, res = pcall(function() return qbinv:AddItem(src, item, count, slot, info, 'nayzeee-chains') end)
        if ok and res ~= nil then return res ~= false end
    end
    return p and p.Functions.AddItem and p.Functions.AddItem(item, count, slot, info) ~= false or false
end
local function qbRemove(p, src, item, count, slot)
    if qbinv then
        local ok, res = pcall(function() return qbinv:RemoveItem(src, item, count, slot, 'nayzeee-chains') end)
        if ok and res ~= nil then return res ~= false end
    end
    return p and p.Functions.RemoveItem and p.Functions.RemoveItem(item, count, slot) ~= false or false
end

local function qbItemBox(src, item, kind, count)
    if GetResourceState('qb-core') ~= 'started' then return end
    local def = exports['qb-core']:GetCoreObject().Shared.Items[item]
    if def then TriggerClientEvent('inventory:client:ItemBox', src, def, kind, count) end
end

function Inv.CanCarry(src, meta)
    ensure()
    local item = Config.Item
    if ox then return ox:CanCarryItem(src, item, 1, meta) == true end
    if qs then
        local ok, res = pcall(function() return qs:CanCarryItem(src, item, 1) end)
        return not ok or res ~= false
    end
    if INV == 'qb-inventory' and GetResourceState('qb-inventory') == 'started' then
        local ok, res = pcall(function() return exports['qb-inventory']:CanAddItem(src, item, 1) end)
        if ok and res ~= nil then return res ~= false end
    end
    return true
end

--- Is the chain item set up in the inventory? true / false, or nil when we can't tell
function Inv.ItemExists()
    ensure()
    local item = Config.Item
    if ox then
        local ok, it = pcall(function() return ox:Items(item) end)
        if ok then return it ~= nil end
        return nil
    end
    if INV == 'qb-inventory' and GetResourceState('qb-core') == 'started' then
        local ok, core = pcall(function() return exports['qb-core']:GetCoreObject() end)
        if ok and core and core.Shared and core.Shared.Items then return core.Shared.Items[item] ~= nil end
    end
    return nil
end

--- Why a chain doesn't fit: 'no_item' (not installed) | 'too_heavy' | 'no_room' (no free slot)
function Inv.WhyNot(src)
    ensure()
    if Inv.ItemExists() == false then return 'no_item' end
    if ox then
        local ok, why = pcall(function()
            local it = ox:Items(Config.Item)
            local inv = ox:GetInventory(src, false)
            if it and inv and tonumber(inv.weight) and tonumber(inv.maxWeight) and inv.weight + (it.weight or 0) > inv.maxWeight then return 'too_heavy' end
        end)
        if ok and why then return why end
    end
    return 'no_room'
end

function Inv.Add(src, meta)
    ensure()
    local item = Config.Item
    if ox then return (ox:AddItem(src, item, 1, meta)) == true end
    if qs then return qs:AddItem(src, item, 1, nil, meta) ~= false end
    if INV == 'qb-inventory' then
        local p = Bridge.GetPlayer(src)
        if not p then return false end
        local ok = qbAdd(p, src, item, 1, nil, meta)
        if ok then qbItemBox(src, item, 'add', 1) end
        return ok
    end
    return false
end

--- Take the chain in `slot` out of the player's inventory. Returns its metadata, or nil.
function Inv.TakeSlot(src, slot)
    ensure()
    local item = Config.Item
    slot = tonumber(slot)
    if not slot then return nil end
    if ox then
        local it = ox:GetSlot(src, slot)
        if not it or it.name ~= item then return nil end
        local meta = it.metadata or {}
        if not ox:RemoveItem(src, item, 1, nil, slot) then return nil end
        return meta
    end
    if qs then
        local inv = qs:GetInventory(src) or {}
        local it = inv[slot] or inv[tostring(slot)]
        if not it or it.name ~= item then return nil end
        if qs:RemoveItem(src, item, 1, slot) == false then return nil end
        return it.info or {}
    end
    if INV == 'qb-inventory' then
        local p = Bridge.GetPlayer(src)
        if not p then return nil end
        local it = p.PlayerData.items[slot]
        if not it or it.name ~= item then return nil end
        local meta = it.info or {}
        if not qbRemove(p, src, item, 1, slot) then return nil end
        qbItemBox(src, item, 'remove', 1)
        return meta
    end
    return nil
end

--- Every chain the player carries: { slot, meta }
function Inv.Chains(src)
    ensure()
    local item, out = Config.Item, {}
    if ox then
        for _, it in pairs(ox:Search(src, 'slots', item) or {}) do out[#out + 1] = { slot = it.slot, meta = it.metadata or {} } end
    elseif qs then
        for _, it in pairs(qs:GetInventory(src) or {}) do
            if it.name == item then out[#out + 1] = { slot = it.slot, meta = it.info or {} } end
        end
    elseif INV == 'qb-inventory' then
        local p = Bridge.GetPlayer(src)
        for _, it in pairs(p and p.PlayerData.items or {}) do
            if it.name == item then out[#out + 1] = { slot = it.slot, meta = it.info or {} } end
        end
    end
    table.sort(out, function(a, b) return (a.slot or 0) < (b.slot or 0) end)
    return out
end

--- ox_inventory: using the item calls this export (item server = { export = 'nayzeee-chains.nz_chain' })
--- Using an item calls cb(src, slot). ox_inventory: item server = { export = 'nayzeee-chains.<item>' }
function Inv.HookUseItem(name, cb)
    ensure()
    -- always defined (only ox_inventory ever calls it), so it works even when ox_inventory started after us
    exports(name, function(event, item, inventory, slot)
        if event == 'usingItem' then
            cb(inventory.id, slot)
            return false -- we handle it ourselves, nothing is used up
        end
    end)
    -- QBCore / Qbox / ESX usable items (also how qb-inventory and qs-inventory use items)
    Bridge.RegisterUsable(name, function(src, data)
        if ox then return end
        cb(src, data and data.slot)
    end)
end

function Inv.HookUse(cb) return Inv.HookUseItem(Config.Item, cb) end

--- How many of an item (materials for crafting)
function Inv.Count(src, item)
    ensure()
    if ox then return ox:GetItemCount(src, item) or 0 end
    if qs then
        local ok, n = pcall(function() return qs:GetItemTotalAmount(src, item) end)
        return ok and (n or 0) or 0
    end
    if INV == 'qb-inventory' then
        local p = Bridge.GetPlayer(src)
        local n = 0
        for _, it in pairs(p and p.PlayerData.items or {}) do if it.name == item then n = n + (it.amount or 0) end end
        return n
    end
    return 0
end

function Inv.RemoveItem(src, item, count)
    ensure()
    if ox then return ox:RemoveItem(src, item, count) == true end
    if qs then return qs:RemoveItem(src, item, count) ~= false end
    if INV == 'qb-inventory' then
        local p = Bridge.GetPlayer(src)
        if not p then return false end
        local ok = qbRemove(p, src, item, count)
        if ok then qbItemBox(src, item, 'remove', count) end
        return ok
    end
    return false
end

--- Change a chain's metadata where it is (repairs). Falls back to taking it out and putting it back.
function Inv.SetMeta(src, slot, meta)
    ensure()
    if ox then
        local it = ox:GetSlot(src, slot)
        if not it or it.name ~= Config.Item then return false end
        ox:SetMetadata(src, slot, meta)
        return true
    end
    if Inv.TakeSlot(src, slot) then
        if Inv.Add(src, meta) then return true end
        return false, true -- out of the slot but couldn't go back in: the caller has to put it somewhere
    end
    return false
end

--- Give back a plain item (crafting materials)
function Inv.AddItem(src, item, count)
    ensure()
    if ox then return ox:AddItem(src, item, count) == true end
    if qs then return qs:AddItem(src, item, count) ~= false end
    if INV == 'qb-inventory' then
        local p = Bridge.GetPlayer(src)
        return qbAdd(p, src, item, count)
    end
    return false
end

--- The chain in a slot without taking it
function Inv.Peek(src, slot)
    ensure()
    slot = tonumber(slot)
    for _, it in ipairs(Inv.Chains(src)) do
        if it.slot == slot then return it.meta end
    end
    return nil
end

-- the most common setup slip: the item was never added, so every chain "doesn't fit"


Console.wait('inventory')
CreateThread(function()
    Wait(3000) -- the inventory may start after this script
    ensure()
    if INV == 'framework' then
        Console.check('inventory', 'error', 'Inventory', 'none with item metadata: chains need ox_inventory, qb-inventory or qs-inventory')
    else
        Console.check('inventory', 'ok', 'Inventory', INV)
        local has = Inv.ItemExists()
        if has == false then
            Console.check('item', 'error', 'Item', ('"%s" is missing: paste %s into %s and restart'):format(Config.Item,
                ox and 'install/ox_inventory.lua' or 'install/qb-core.lua', ox and 'ox_inventory/data/items.lua' or 'qb-core/shared/items.lua'))
        elseif has then
            Console.check('item', 'ok', 'Item', ('%s registered'):format(Config.Item))
        end
    end
    Console.done('inventory')
end)
