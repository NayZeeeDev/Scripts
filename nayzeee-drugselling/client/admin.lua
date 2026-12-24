-- Boss Panel (NUI). The server checks permission on every call; this just relays.
local open, minimized = false, false
local Fns = {}
for name in ([[set reset refresh player playerAction dealerAction items itemSave itemRemove itemReset zones zoneSave zoneAdd zoneRemove goto
    fronts frontAction drops dropSpotAdd dropSpotRemove dropCancel logs
    analytics search dealer dealerText orders orderAdd orderAction bags bagDelete payouts payoutAction police stakeoutEnd coolAll
    eventStart eventStop itemScale resetMany changes export import sim health zoneDraw zoneGoto]]):gmatch('%S+') do Fns[name] = true end

local function close()
    if not open then return end
    open, minimized = false, false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'adminClose' })
end

RegisterNetEvent('cs_drugselling:client:adminOpen', function()
    if minimized then return ExecuteCommand('+drugpanel_back') end
    local data = lib.callback.await('cs_drugselling:admin:open', false)
    if not data then return CS.notify('error', 'No permission.') end
    open = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'admin', data = data })
end)

-- GPS to a dealer, a bag or a drop without teleporting
RegisterNUICallback('adminWaypoint', function(data, cb)
    cb(1)
    if open and tonumber(data.x) and tonumber(data.y) then SetNewWaypoint(data.x + 0.0, data.y + 0.0) end
end)

RegisterNUICallback('adminClose', function(_, cb) cb(1) close() end)

RegisterNUICallback('adminCall', function(data, cb)
    if not open then return cb({ ok = false }) end
    -- the server checks permission on every one of these; this list only stops typos from reaching it
    local name = Fns[data.fn] and ('admin:' .. data.fn) or nil
    if not name then return cb({ ok = false }) end
    local a = data.args or {}
    local r1, r2 = lib.callback.await('cs_drugselling:' .. name, false, a[1], a[2], a[3], a[4])
    cb({ ok = r1 ~= false and r1 ~= nil, a = r1, b = r2 })
end)

-- step out of the panel without closing it (Right Shift both ways), so you can walk while drawing a zone
RegisterNUICallback('adminMinimize', function(_, cb)
    cb(1)
    if not open then return end
    minimized = true
    SetNuiFocus(false, false)
end)
RegisterCommand('+drugpanel_back', function()
    if not open or not minimized then return end
    minimized = false
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'adminRestore' })
end, false)
RegisterCommand('-drugpanel_back', function() end, false)
RegisterKeyMapping('+drugpanel_back', 'Drug panel: come back after minimizing', 'keyboard', 'RSHIFT')

-- where the player is standing (the marker on the zone map)
RegisterNUICallback('adminPos', function(_, cb)
    local c = GetEntityCoords(PlayerPedId())
    cb({ x = c.x, y = c.y, h = GetEntityHeading(PlayerPedId()) })
end)

-- teleport to a spot on the map with no known height: load it, then feel for the ground from the top down
RegisterNetEvent('cs_drugselling:client:groundTeleport', function(x, y)
    local ped = PlayerPedId()
    local back = GetEntityCoords(ped)
    DoScreenFadeOut(300)
    Wait(350)
    FreezeEntityPosition(ped, true)
    local ground
    for h = 900.0, 0.0, -25.0 do
        SetEntityCoordsNoOffset(ped, x, y, h, false, false, false)
        RequestCollisionAtCoord(x, y, h)
        local t = GetGameTimer()
        while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() - t < 700 do Wait(0) end
        local found, z = GetGroundZFor_3dCoord(x, y, h, false)
        if found then ground = z break end
        Wait(0)
    end
    if ground then SetEntityCoordsNoOffset(ped, x, y, ground + 1.0, false, false, false)
    else SetEntityCoordsNoOffset(ped, back.x, back.y, back.z, false, false, false) end
    FreezeEntityPosition(ped, false)
    DoScreenFadeIn(300)
    if not ground then CS.notify('error', 'Could not find the ground there.') end
end)

-- "Show in game": walls along the edge of one zone for a minute, only for the staff member who asked
local outline = 0
RegisterNUICallback('adminOutline', function(d, cb)
    cb(1)
    if not open or type(d.points) ~= 'table' or #d.points < 3 then return end
    outline = outline + 1
    local mine, stopAt = outline, GetGameTimer() + 60000
    CreateThread(function()
        while mine == outline and GetGameTimer() < stopAt do
            local z = GetEntityCoords(PlayerPedId()).z
            for i = 1, #d.points do
                local a, b = d.points[i], d.points[i % #d.points + 1]
                local ax, ay, bx, by = a.x + 0.0, a.y + 0.0, b.x + 0.0, b.y + 0.0
                DrawPoly(ax, ay, z - 30.0, ax, ay, z + 40.0, bx, by, z - 30.0, 8, 175, 162, 70)
                DrawPoly(ax, ay, z + 40.0, bx, by, z + 40.0, bx, by, z - 30.0, 8, 175, 162, 70)
                DrawPoly(bx, by, z - 30.0, ax, ay, z + 40.0, ax, ay, z - 30.0, 8, 175, 162, 70)
                DrawPoly(bx, by, z - 30.0, bx, by, z + 40.0, ax, ay, z + 40.0, 8, 175, 162, 70)
                DrawLine(ax, ay, z - 30.0, ax, ay, z + 40.0, 255, 255, 255, 200)
            end
            Wait(0)
        end
    end)
end)

AddEventHandler('onResourceStop', function(res) if res == CS.res then close() end end)
