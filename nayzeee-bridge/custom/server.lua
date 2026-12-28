-- Your own systems (server). Add one here, then put its name in Config.Systems.
-- The name has to be the resource name.
--[[
Adapters.inventory['my_inventory'] = {
    items  = function(src) return exports.my_inventory:GetItems(src) end,          -- { { name, count, slot, metadata } }
    add    = function(src, item, count, metadata) return exports.my_inventory:Add(src, item, count, metadata) end,
    remove = function(src, item, count, slot) return exports.my_inventory:Remove(src, item, count, slot) end,
    carry  = function(src, item, count) return true end
}

Adapters.society['my_banking'] = {
    get    = function(name) return exports.my_banking:Get(name) end,
    add    = function(name, amount, reason) return exports.my_banking:Add(name, amount) end,
    remove = function(name, amount, reason) return exports.my_banking:Remove(name, amount) end
}

Adapters.dispatch['my_dispatch'] = function(a)      -- a.title, a.message, a.code, a.coords, a.jobs, a.priority, a.blip
    exports.my_dispatch:Alert(a.title, a.message, a.coords, a.jobs)
    return true
end
]]
