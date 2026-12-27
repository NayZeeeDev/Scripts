-- Client half of the bridge: when a character is ready, and how a finished cut
-- is written into whichever clothing resource the server uses.
ClientBridge = {}

local function running(name) return GetResourceState(name) == 'started' end

--- Calls fn once now if a character is already loaded, and again on every load.
function ClientBridge.onReady(fn)
    RegisterNetEvent('QBCore:Client:OnPlayerLoaded', fn)
    RegisterNetEvent('esx:playerLoaded', fn)
    CreateThread(function()
        while not NetworkIsSessionStarted() do Wait(500) end
        fn()
    end)
end

--- Persist the ped's current hair through the clothing resource, so it is still
--- there after the wardrobe is next opened. nz_salon_looks restores it anyway.
function ClientBridge.saveHair(ped, drawable, colour)
    if running('illenium-appearance') then
        local look = exports['illenium-appearance']:getPedAppearance(ped)
        TriggerServerEvent('illenium-appearance:server:saveAppearance', look)
    elseif running('skinchanger') then
        TriggerEvent('skinchanger:change', 'hair_1', drawable)
        TriggerEvent('skinchanger:change', 'hair_color_1', colour)
        TriggerEvent('skinchanger:getSkin', function(skin) TriggerServerEvent('esx_skin:save', skin) end)
    end
end
