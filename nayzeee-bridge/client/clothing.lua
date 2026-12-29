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
C['qb-clothing'] = C['native']      -- it has no function for this, and it does not mind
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

-- What the player wears now becomes what they log in with. Call it after a haircut or when something was taken off for good.
-- part = 'hair', 'chain', 'mask' ... saves only that on esx_skin. The others always save the whole look.
local KEYS = { [0] = { tshirt = 8, torso = 11, decals = 10, arms = 3, pants = 4, shoes = 6, mask = 1, bproof = 9, chain = 7, bags = 5, hair = 2 },
    { helmet = 0, glasses = 1, ears = 2, watches = 6, bracelets = 7 } }
-- the names of qb-clothing for the same parts: [ours] = { theirs, component or prop }
local QB = { [0] = { tshirt = 't-shirt', torso = 'torso2', decals = 'decals', arms = 'arms', pants = 'pants', shoes = 'shoes', mask = 'mask', bproof = 'vest', chain = 'accessory', bags = 'bag', hair = 'hair' },
    { helmet = 'hat', glasses = 'glass', ears = 'ear', watches = 'watch', bracelets = 'bracelet' } }
local SAVE = {
    ['qb-clothing'] = function(ped, part)
        local parts = {}
        for name, i in pairs(KEYS[0]) do
            if not part or part == name then parts[QB[0][name]] = { GetPedDrawableVariation(ped, i), name == 'hair' and GetPedHairColor(ped) or GetPedTextureVariation(ped, i) } end
        end
        for name, i in pairs(KEYS[1]) do
            if not part or part == name then parts[QB[1][name]] = { GetPedPropIndex(ped, i), math.max(0, GetPedPropTextureIndex(ped, i)) } end
        end
        if not next(parts) then return false end
        TriggerServerEvent('nayzeee-bridge:saveLook', parts)      -- server/services.lua
    end,
    ['illenium-appearance'] = function(ped) TriggerServerEvent('illenium-appearance:server:saveAppearance', exports['illenium-appearance']:getPedAppearance(ped)) end,
    ['fivem-appearance'] = function(ped) TriggerServerEvent('fivem-appearance:save', exports['fivem-appearance']:getPedAppearance(ped)) end,
    ['esx_skin'] = function(ped, part)        -- skinchanger keeps its own list, so tell it what is different
        local skin = C['esx_skin'].get()
        if not skin then return false end
        local function put(key, value)
            if (not part or key:find('^' .. part .. '_')) and skin[key] ~= nil and skin[key] ~= value then TriggerEvent('skinchanger:change', key, value) end
        end
        for name, i in pairs(KEYS[0]) do
            local style = GetPedDrawableVariation(ped, i)
            put(name == 'arms' and 'arms' or name .. '_1', style)
            put(name .. '_2', GetPedTextureVariation(ped, i))
        end
        for name, i in pairs(KEYS[1]) do
            local style = GetPedPropIndex(ped, i)
            put(name .. '_1', style)
            put(name .. '_2', math.max(0, GetPedPropTextureIndex(ped, i)))
        end
        put('hair_color_1', GetPedHairColor(ped))
        put('hair_color_2', GetPedHairHighlightColor(ped))
        TriggerEvent('skinchanger:getSkin', function(now) TriggerServerEvent('esx_skin:save', now) end)
    end
}
Core.Expose('SaveOutfit', function(part)
    local name = Core.Pick('clothing')
    if not SAVE[name] then return false end
    local ok, done = Core.Try(name .. ' save outfit', SAVE[name], PlayerPedId(), type(part) == 'string' and part or nil)
    return ok and done ~= false
end)

-- ═══════════════════════════════════════════════════════════
--  CLOTHES ONLY   for uniforms: face, hair and tattoos stay
--  o = { components = { { 11, 5, 0 }, ... }, props = { { 0, 3, 0 }, ... } }      { number, style, texture }, style -1 takes a prop off
--  Also as { component_id = 11, drawable = 5, texture = 0 }, or by number: { ['11'] = { 5, 0 } }
-- ═══════════════════════════════════════════════════════════
local function pieces(list, key)
    local out = {}
    for k, v in pairs(type(list) == 'table' and list or {}) do
        if type(v) == 'table' then
            local id, style, texture = tonumber(v[key] or v.id), v.drawable, v.texture
            if not id and type(k) == 'string' then id, style, texture = tonumber(k), style or v[1], texture or v[2]
            elseif not id then id, style, texture = tonumber(v[1]), v[2], v[3] end
            if id and tonumber(style) then out[#out + 1] = { math.floor(id), math.floor(tonumber(style)), math.floor(tonumber(texture) or 0) } end
        end
    end
    return out
end
local SKIP = { [0] = true, [2] = true }      -- face and hair

Core.Expose('SetClothes', function(o)
    if type(o) ~= 'table' then return false end
    local ped, name = PlayerPedId(), Core.Pick('clothing')
    local wear, props = pieces(o.components, 'component_id'), pieces(o.props, 'prop_id')
    for i = #wear, 1, -1 do if SKIP[wear[i][1]] or wear[i][1] > 11 then table.remove(wear, i) end end
    if #wear + #props == 0 then return false end
    if name == 'illenium-appearance' or name == 'fivem-appearance' then
        local c, p = {}, {}
        for i, w in ipairs(wear) do c[i] = { component_id = w[1], drawable = w[2], texture = w[3] } end
        for i, w in ipairs(props) do p[i] = { prop_id = w[1], drawable = w[2], texture = w[3] } end
        if Core.Try(name .. ' clothes', function()
            exports[name]:setPedComponents(ped, c)
            exports[name]:setPedProps(ped, p)
        end) then return true end
    elseif name == 'esx_skin' then
        local skin = C['esx_skin'].get()
        if skin then
            local clothes, byId = {}, { [0] = {}, {} }
            for group, keys in pairs(KEYS) do for key, id in pairs(keys) do byId[group][id] = key end end
            for group, list in pairs({ [0] = wear, props }) do
                for _, w in ipairs(list) do
                    local key = byId[group][w[1]]
                    if key then clothes[key == 'arms' and 'arms' or key .. '_1'], clothes[key .. '_2'] = w[2], w[3] end
                end
            end
            TriggerEvent('skinchanger:loadClothes', skin, clothes)
            return true
        end
    end
    for _, w in ipairs(wear) do SetPedComponentVariation(ped, w[1], w[2], w[3], 0) end
    for _, w in ipairs(props) do
        if w[2] < 0 then ClearPedProp(ped, w[1]) else SetPedPropIndex(ped, w[1], w[2], w[3], true) end
    end
    return true
end)
