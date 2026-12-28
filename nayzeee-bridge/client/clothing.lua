-- Remember what the player wears and put it back (client)
--   local outfit = NZBridge.GetOutfit()     ... uniform on ...     NZBridge.SetOutfit(outfit)
local C = Adapters.clothing

local function snapshot(ped)
    local d = { model = GetEntityModel(ped), components = {}, props = {} }
    for i = 0, 11 do d.components[#d.components + 1] = { i, GetPedDrawableVariation(ped, i), GetPedTextureVariation(ped, i), GetPedPaletteVariation(ped, i) } end
    for _, i in ipairs({ 0, 1, 2, 6, 7 }) do d.props[#d.props + 1] = { i, GetPedPropIndex(ped, i), GetPedPropTextureIndex(ped, i) } end
    return d
end
C['native'] = {
    get = snapshot,
    set = function(ped, d)
        if GetEntityModel(ped) ~= d.model then return false end
        for _, c in ipairs(d.components) do SetPedComponentVariation(ped, c[1], c[2], c[3], c[4]) end
        for _, p in ipairs(d.props) do
            if p[2] == -1 then ClearPedProp(ped, p[1]) else SetPedPropIndex(ped, p[1], p[2], p[3], true) end
        end
        return true
    end
}
for _, res in ipairs({ 'illenium-appearance', 'fivem-appearance' }) do
    C[res] = {
        get = function(ped) return exports[res]:getPedAppearance(ped) end,
        set = function(ped, d) exports[res]:setPedAppearance(ped, d) return true end
    }
end
C['esx_skin'] = {
    get = function()
        local p = promise.new()
        TriggerEvent('skinchanger:getSkin', function(skin) p:resolve(skin or false) end)
        SetTimeout(2000, function() if p.state == 0 then p:resolve(false) end end)
        return Citizen.Await(p)
    end,
    set = function(_, d) TriggerEvent('skinchanger:loadSkin', d) return true end
}

Core.Expose('GetOutfit', function()
    local name, a = Core.Pick('clothing')
    if a then
        local ok, d = Core.Try(name .. ' get outfit', a.get, PlayerPedId())
        if ok and d then return { system = name, data = d } end
    end
    return { system = 'native', data = snapshot(PlayerPedId()) }
end)
Core.Expose('SetOutfit', function(outfit)
    local a = type(outfit) == 'table' and C[outfit.system]
    if not a then return false end
    local ok, done = Core.Try(outfit.system .. ' set outfit', a.set, PlayerPedId(), outfit.data)
    return ok and done ~= false
end)
