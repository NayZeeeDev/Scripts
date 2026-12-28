-- Your own systems (client). Add one here, then put its name in Config.Systems.
-- The name has to be the resource name.
--[[
Adapters.notify['my_notify'] = function(n)          -- n.kind, n.message, n.title, n.duration
    exports['my_notify']:Send(n.title, n.message, n.kind, n.duration)
end

Adapters.fuel['my_fuel'] = {
    get = function(vehicle) return exports['my_fuel']:GetFuel(vehicle) end,
    set = function(vehicle, value) exports['my_fuel']:SetFuel(vehicle, value) end
}

Adapters.keys['my_keys'] = {
    give   = function(vehicle, plate) exports['my_keys']:Give(plate) end,
    remove = function(vehicle, plate) exports['my_keys']:Remove(plate) end
}
]]
