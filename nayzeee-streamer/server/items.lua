-- Usable items and the inventory.devices handler.
-- ESX / QBCore: every item registers as usable and fires the client event useItem.
-- ox_inventory (and Qbox): items use client.export instead, the bridge skips registration.

local EVENT_USE = 'nayzeee-streamer:client:useItem'
local RETRIES = 10
local RETRY_MS = 2000

---------------------------------------------------------------------------------------------------
-- Usable items

local function registerItem(name)
    return Bridge.RegisterUsableItem(name, function(src)
        src = tonumber(src)
        if not src or src <= 0 then return end
        TriggerClientEvent(EVENT_USE, src, name)
    end) == true
end

CreateThread(function()
    while not (Bridge and Bridge.RegisterUsableItem and Bridge.Inventory) do Wait(100) end

    local pending = Utils.AllItems()
    for attempt = 1, RETRIES do
        local failed = {}
        for _, name in ipairs(pending) do
            local ok, registered = pcall(registerItem, name)
            if not ok or not registered then failed[#failed + 1] = name end
        end
        pending = failed
        if #pending == 0 then break end
        if attempt < RETRIES then Wait(RETRY_MS) end
    end

    if #pending > 0 then
        Utils.Print('warn', ('Could not register usable items: %s'):format(table.concat(pending, ', ')))
    else
        DebugPrint('usable items registered')
    end
end)

---------------------------------------------------------------------------------------------------
-- inventory.devices

local function ownedOfKind(src, kind)
    local list = {}
    for _, name in ipairs(Utils.ItemsOfKind(kind)) do
        if Bridge.GetItemCount(src, name) > 0 then
            local info = Utils.GetItemConfig(name)
            list[#list + 1] = { item = name, label = Utils.ItemLabel(name), tier = tonumber(info and info.tier) or 0 }
        end
    end
    table.sort(list, function(a, b)
        if a.tier ~= b.tier then return a.tier > b.tier end
        return a.item < b.item
    end)
    return list
end

local function hasAny(src, kind)
    for _, name in ipairs(Utils.ItemsOfKind(kind)) do
        if Bridge.GetItemCount(src, name) > 0 then return true end
    end
    return false
end

local function sparkCards(src)
    local list = {}
    for _, name in ipairs(Utils.ItemsOfKind('sparkcard')) do
        local count = Bridge.GetItemCount(src, name)
        if count > 0 then
            local info = Utils.GetItemConfig(name)
            list[#list + 1] = { item = name, label = Utils.ItemLabel(name), sparks = tonumber(info and info.sparks) or 0, count = count }
        end
    end
    table.sort(list, function(a, b) return a.sparks > b.sparks end)
    return list
end

CreateThread(function()
    while not (Handlers and Handlers.Register) do Wait(0) end

    Handlers.Register('inventory.devices', function(src)
        return Handlers.Ok({
            cameras = ownedOfKind(src, 'camera'),
            mics = ownedOfKind(src, 'mic'),
            laptop = hasAny(src, 'laptop'),
            tablet = hasAny(src, 'tablet'),
            sparkCards = sparkCards(src),
        })
    end)
end)
