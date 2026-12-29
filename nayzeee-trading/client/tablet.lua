-- Handheld tablet: same terminal, no camera move.

local TABLET = Config.Tablet
local MODEL = joaat(TABLET.model)
local prop

local function putAway()
    StopAnimTask(PlayerPedId(), TABLET.anim.dict, TABLET.anim.clip, 2.0)
    RemoveAnimDict(TABLET.anim.dict)
    if prop then DeleteEntity(prop) end
    prop, Terminal.busy = nil, false
end

local function useTablet()
    if Terminal.busy then return end
    Terminal.busy = true
    local boot, why = Terminal.prepare('tablet')
    if not boot then
        Terminal.busy = false
        return Terminal.notify(why, 'error')
    end

    local ped = PlayerPedId()
    lib.requestAnimDict(TABLET.anim.dict)
    lib.requestModel(MODEL)
    prop = CreateObject(MODEL, GetEntityCoords(ped), true, true, false)
    AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, TABLET.bone), TABLET.pos.x, TABLET.pos.y, TABLET.pos.z, TABLET.rot.x, TABLET.rot.y, TABLET.rot.z, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(MODEL)
    TaskPlayAnim(ped, TABLET.anim.dict, TABLET.anim.clip, 3.0, 3.0, -1, 49, 0, false, false, false)
    Terminal.show('tablet', boot, nil, putAway)
end

RegisterNetEvent('trading:useTablet', useTablet)
exports('useTablet', useTablet)

if Config.Command then
    RegisterCommand(Config.Command, function()
        if Terminal.isOpen then return Terminal.requestClose() end
        useTablet()
    end, false)
end

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and prop then DeleteEntity(prop) end
end)
