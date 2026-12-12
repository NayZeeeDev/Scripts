--[[
    NAYZEEE TATTOO - Client: bootstrap

    Wires session updates to the artist / customer views, sets up stations and
    targets once the NUI is ready, and cleans everything up on stop.

    Dev (Config.Debug): /nzt_coords prints your position as a vec4.
]]

NZT.ArtistSession = nil
NZT.CustomerSession = nil

local function myId() return GetPlayerServerId(PlayerId()) end

RegisterNetEvent(NZT.Event('session:update'), function(view)
    if view.artist == myId() then
        NZT.ArtistSession = view
        NZT.ArtistHud(view)
    elseif view.customer == myId() then
        NZT.CustomerSession = view
        NZT.CustomerHud(view)
    end
end)

RegisterNetEvent(NZT.Event('session:ended'), function(id, reason)
    local wasCustomer = NZT.CustomerSession and NZT.CustomerSession.id == id
    if NZT.ArtistSession and NZT.ArtistSession.id == id then NZT.ArtistSession = nil end
    if wasCustomer then
        NZT.CustomerSession = nil
        TriggerEvent(NZT.Event('internal:customerEnded'))
    end
    NZT.UI.Hud(false)
    NZT.Debug('session ended', id, reason)
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- START / STOP
-- ═══════════════════════════════════════════════════════════════════════════

CreateThread(function()
    local deadline = GetGameTimer() + 10000
    while not NZT.UI.Ready() and GetGameTimer() < deadline do Wait(100) end
    NZT.UI.Send('shape', { shape = Config.UI.shape })
    NZT.StationC.Setup()
    NZT.Artist.Targets()
    -- restore after a resource restart mid-session
    local view = lib.callback.await(NZT.Event('session:get'), false)
    if view then TriggerEvent(NZT.Event('session:update'), view) end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= NZT.Resource then return end
    NZT.Cam.Stop()
    NZT.Props.DropAll()
    NZT.StationC.Teardown()
    NZT.Look.Clear()
    NZT.Chair.Stand(true)
    NZT.UI.Reset()
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, false)
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- DEV
-- ═══════════════════════════════════════════════════════════════════════════

if Config.Debug then
    RegisterCommand('nzt_coords', function()
        local ped = PlayerPedId()
        local c = GetEntityCoords(ped)
        local line = ('vec4(%.2f, %.2f, %.2f, %.1f)'):format(c.x, c.y, c.z - 1.0, GetEntityHeading(ped))
        print(line)
        lib.setClipboard(line)
        NZT.UI.Notify('info', 'Coords copied', line)
    end, false)
end
