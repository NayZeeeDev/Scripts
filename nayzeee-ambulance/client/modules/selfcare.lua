--[[ Animations for items used on yourself (server/modules/selfcare.lua). ]]

RegisterNetEvent('ems:selfcare', function(id, inj, treatment, item)
    if EMS.IsUp() and not IsPedInAnyVehicle(PlayerPedId(), false) then EMS.Treat.Start(id, inj, treatment, item) end
end)

lib.callback.register('ems:selfcare:use', function(key, ms)
    if not EMS.IsUp() or EMS.UI.Busy() then return false end
    local ped = PlayerPedId()
    if key == 'painkillers' then EMS.Anim.Play(ped, 'mp_suicide', 'pill', { flag = 49 })
    else EMS.Anim.Play(ped, 'anim@amb@business@weed@weed_inspecting_lo_med_hi@', 'weed_crouch_checkingleaves_idle_01_inspector', { flag = 1 }) end
    local ok = EMS.UI.Progress(EMS.L('selfcare.using', Bridge.Inv.Label(Config.Items[key] or key)), ms, { freeze = key ~= 'painkillers' })
    EMS.Anim.Stop(ped)
    return ok
end)

RegisterNetEvent('ems:painkillers', function(seconds)
    EMS.Bus.Emit('painkillers', seconds)
    EMS.UI.Toast({ type = 'success', message = EMS.L('selfcare.painkillers') })
end)
