--[[ Items you use on yourself. Quick treatments run through the normal treatment session (server/core/sessions.lua). ]]

local P = EMS.Patients
local using = {}

for key, what in pairs(Config.SelfCare) do
    local name = Config.Items[key] or key
    Bridge.Inv.RegisterUsable(name, function(src)
        local p = P.OfSource(src)
        if not p or p.state ~= EMS.Const.HEALTHY or using[src] then return end
        if type(what) == 'string' then
            for _, inj in ipairs(p.injuries) do
                if EMS.NextStep(inj, false) == what and (key ~= 'tourniquet' or EMS.Const.Limb[inj.region]) then
                    TriggerClientEvent('ems:selfcare', src, p.id, inj, what, key)
                    return
                end
            end
            return EMS.Notify(src, 'err.not_needed', 'error')
        end
        using[src] = GetGameTimer()
        local ok = lib.callback.await('ems:selfcare:use', src, key, what.time)
        local spent = GetGameTimer() - (using[src] or 0)
        using[src] = nil
        if not ok or spent < what.time - 500 or not Bridge.Inv.RemoveItem(src, name, 1) then return end
        if what.heal then
            for i = #p.injuries, 1, -1 do if p.injuries[i].severity <= what.heal then table.remove(p.injuries, i) end end
            P.Sync(p)
        end
        if what.noLimp then TriggerClientEvent('ems:painkillers', src, what.noLimp) end
    end)
end

AddEventHandler('playerDropped', function() using[source] = nil end)
