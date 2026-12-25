--[[ What the client may show (the server still checks every action itself with EMS.Can). ]]

lib.callback.register('ems:access', function(src)
    EMS.DB.Ready()
    local perms = {}
    for _, p in ipairs(Config.Permissions) do if EMS.Can(src, p) then perms[#perms + 1] = p end end
    local dept, rank = EMS.Dept.Of(src)
    return { medic = EMS.IsMedic(src), admin = Bridge.IsAdmin(src), perms = perms,
        dept = dept and { id = dept.id, label = dept.label } or nil, rank = rank and rank.name or nil }
end)

EMS.Bus.On('bridge:jobChanged', function(src) if src then TriggerClientEvent('ems:access:refresh', src) end end)
EMS.Bus.On('departments:changed', function() TriggerClientEvent('ems:access:refresh', -1) end)

function EMS.Notify(src, key, kind, ...)
    TriggerClientEvent('nza:ui:toast', src, { message = EMS.L(key, ...), type = kind or 'info' })
end
