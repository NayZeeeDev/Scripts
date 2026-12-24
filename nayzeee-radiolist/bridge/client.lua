--[[
    NAYZEEE RADIO LIST · client bridge (notifications)
    Config.Notify = 'nui' (default) shows every message in the radio list's own
    notification design (top centre, same stack as its alerts).
    'auto' picks ox_lib, then the framework, then the GTA feed.
    'custom': put your own call in the custom branch below.
]]

Bridge = {}

local function started(res) return GetResourceState(res) == 'started' end

Bridge.Framework = (Config.Framework ~= 'auto' and Config.Framework)
    or (started('qbx_core') and 'qbox') or (started('qb-core') and 'qb') or (started('es_extended') and 'esx') or 'standalone'

local kinds = { success = 'success', error = 'error', inform = 'inform', warning = 'warning' }
local nuiType = { success = 'success', error = 'error', inform = 'info', warning = 'warning' }

function Bridge.Notify(msg, kind)
    kind = kinds[kind] or 'inform'
    local mode = Config.Notify
    if mode == 'auto' then
        if started('ox_lib') then mode = 'ox'
        elseif started('qbx_core') or started('qb-core') then mode = 'qb'
        elseif started('es_extended') then mode = 'esx'
        else mode = 'gta' end
    end

    if mode == 'nui' then
        SendNUIMessage({ a = 'notify', type = nuiType[kind], msg = msg, life = 5000 })
    elseif mode == 'ox' then
        TriggerEvent('ox_lib:notify', { title = 'Radio', description = msg, type = kind, duration = 5000 })
    elseif mode == 'qb' then
        TriggerEvent('QBCore:Notify', msg, kind == 'inform' and 'primary' or kind, 5000)
    elseif mode == 'esx' then
        TriggerEvent('esx:showNotification', msg, kind == 'inform' and 'info' or kind, 5000)
    elseif mode == 'custom' then
        -- exports['your-notify']:Notify(msg, kind)
        print(msg)
    else
        BeginTextCommandThefeedPost('STRING')
        AddTextComponentSubstringPlayerName(msg)
        EndTextCommandThefeedPostTicker(false, false)
    end
end

RegisterNetEvent('nzrl:c:notify', function(msg, kind)
    if type(msg) == 'string' then Bridge.Notify(msg, kind) end
end)
