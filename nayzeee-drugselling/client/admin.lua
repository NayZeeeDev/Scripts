-- Boss Panel (NUI). The server checks permission on every call; this just relays.
local open = false
local Fns = {}
for name in ([[set reset refresh player playerAction dealerAction items itemSave itemRemove itemReset zones zoneSave zoneAdd zoneRemove goto
    fronts frontAction drops dropSpotAdd dropSpotRemove dropCancel logs
    analytics search dealer dealerText orders orderAdd orderAction bags bagDelete payouts payoutAction police stakeoutEnd coolAll
    eventStart eventStop itemScale resetMany changes export import sim health]]):gmatch('%S+') do Fns[name] = true end

local function close()
    if not open then return end
    open = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'adminClose' })
end

RegisterNetEvent('cs_drugselling:client:adminOpen', function()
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

AddEventHandler('onResourceStop', function(res) if res == CS.res then close() end end)
