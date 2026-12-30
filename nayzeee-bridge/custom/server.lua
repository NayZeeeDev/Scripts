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

Adapters.housing['my_housing'] = {
    -- raw = your house id, role = 'owner' or 'tenant'
    homes = function(identifier) return { { raw = 1, label = 'House 1', address = 'Grove Street', coords = { x = 0.0, y = 0.0, z = 0.0 }, role = 'owner' } } end,
    key   = function(raw, identifier, src) return exports.my_housing:HasKey(raw, identifier) end
}

Adapters.phone['my_phone'] = {          -- to = { id = identifier, src = source or nil when offline, number }
    number  = function(to) return exports.my_phone:GetNumber(to.src or to.id) end,
    source  = function(number) return exports.my_phone:GetSource(number) end,
    message = function(to, title, message) return exports.my_phone:Notify(to.src, title, message) end,
    mail    = function(to, sender, subject, message) return exports.my_phone:Mail(to.src, sender, subject, message) end
}

Adapters.medical['my_ambulance'] = function(src) return exports.my_ambulance:IsDown(src) end      -- true, false, or nil for "no idea"
Adapters.police['my_police'] = function(src) return exports.my_police:IsCuffed(src) end

Adapters.dispatch['my_dispatch'] = function(a)      -- a.title, a.message, a.code, a.coords, a.jobs, a.priority, a.blip
    exports.my_dispatch:Alert(a.title, a.message, a.coords, a.jobs)
    return true
end
]]
