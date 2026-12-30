--[[
    NAYZEEE BILLING - Inventory (server)
    Items go through nayzeee-bridge: ox, qb, ps, lj, qs, codem, tgiann, origen, core, jaksam, or the framework's own.
    Invoice and receipt papers find each other by metadata.reference, so they need an inventory that keeps metadata.
]]

NZBridge.Require('1.0.0', 'GetSystem', 'AddItem', 'RemoveItem', 'GetItemCount', 'GetItemInfo', 'GetItemList')

Inventory = {}

function Inventory.Name() return NZBridge.GetSystem('inventory') or 'framework' end

-- Plain ESX without an inventory script keeps no metadata: the papers cannot be told apart there
function Inventory.HasMetadata()
    local fw = NZBridge.GetFramework()
    return Inventory.Name() ~= 'framework' or (fw ~= 'esx' and fw ~= 'standalone' and fw ~= 'none')
end

-- true when the item exists in the inventory, false when it doesn't, nil when the inventory can't say
function Inventory.ItemExists(item)
    if NZBridge.GetItemInfo(item) then return true end
    if next(NZBridge.GetItemList() or {}) then return false end
    return nil
end

-- false when the player can't carry it or the item doesn't exist.
-- A paper without its reference would be unreadable, so none is handed out where metadata is lost.
function Inventory.AddItem(source, item, count, metadata)
    if metadata and not Inventory.HasMetadata() then return false end
    return NZBridge.AddItem(source, item, count or 1, metadata) == true
end

-- Removes one paper carrying this reference
function Inventory.RemoveByReference(source, item, reference)
    if not Inventory.HasMetadata() then return false end
    return NZBridge.RemoveItem(source, item, 1, { reference = reference }) == true
end

function Inventory.HasReference(source, item, reference)
    if not Inventory.HasMetadata() then return false end
    return (tonumber(NZBridge.GetItemCount(source, item, { reference = reference })) or 0) > 0
end
