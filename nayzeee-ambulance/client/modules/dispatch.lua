--[[ Calls for medics: a card, a blip, and one key to respond. ]]

local cfg = Config.Dispatch
local calls, newest = {}, nil

RegisterNetEvent('ems:call', function(call)
    local blip = AddBlipForCoord(call.x, call.y, call.z)
    SetBlipSprite(blip, cfg.blip.sprite)
    SetBlipColour(blip, cfg.blip.colour)
    SetBlipScale(blip, cfg.blip.scale)
    SetBlipFlashes(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(EMS.L('call.title'))
    EndTextCommandSetBlipName(blip)
    calls[call.id] = { blip = blip, call = call }
    newest = call.id
    local street = GetStreetNameFromHashKey(GetStreetNameAtCoord(call.x, call.y, call.z))
    call.street = street ~= '' and street or nil
    call.distance = math.floor(#(GetEntityCoords(PlayerPedId()) - vector3(call.x, call.y, call.z)))
    call.key = cfg.respondKey
    if not EMS.UI.IsOpen('call') then EMS.UI.Open('call', {}, { focus = false }) end
    EMS.UI.Send('call', 'show', call)
    SetTimeout(cfg.showFor * 1000, function()
        if newest == call.id then newest = nil EMS.UI.Close('call') end
        if calls[call.id] and not calls[call.id].going then SetBlipFlashes(blip, false) end
    end)
end)

RegisterNetEvent('ems:call:close', function(id)
    local c = calls[id]
    if not c then return end
    calls[id] = nil
    RemoveBlip(c.blip)
    if newest == id then newest = nil EMS.UI.Close('call') end
end)

lib.addKeybind({ name = 'ems_respond', description = 'EMS: respond to the newest call', defaultKey = cfg.respondKey, onPressed = function()
    local c = newest and calls[newest]
    if not c then return end
    newest, c.going = nil, true
    SetNewWaypoint(c.call.x, c.call.y)
    SetBlipFlashes(c.blip, false)
    TriggerServerEvent('ems:call:respond', c.call.id)
    EMS.UI.Close('call')
    EMS.UI.Toast({ type = 'success', message = EMS.L('call.responding') })
end })
