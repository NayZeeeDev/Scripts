--[[ Uniforms are captured with natives and stored in one neutral shape:
       { gender, components = { { id, drawable, texture } }, props = { { id, drawable, texture } } }
     so they survive switching clothing scripts. Applying goes through the active script when it has a way to,
     which keeps that script aware of what the player wears; natives finish the job either way. ]]
Clothing = {}

Clothing.COMPONENTS = {
    { id = 11, label = 'Jacket' }, { id = 8, label = 'Shirt' }, { id = 3, label = 'Arms' }, { id = 4, label = 'Trousers' },
    { id = 6, label = 'Shoes' }, { id = 9, label = 'Vest' }, { id = 7, label = 'Accessory' }, { id = 5, label = 'Bag' },
    { id = 10, label = 'Decals' }, { id = 1, label = 'Mask' },
}
Clothing.PROPS = {
    { id = 0, label = 'Hat' }, { id = 1, label = 'Glasses' }, { id = 2, label = 'Earpiece' }, { id = 6, label = 'Watch' }, { id = 7, label = 'Bracelet' },
}

local SKINCHANGER_COMPONENTS = {
    [1] = 'mask', [3] = 'arms', [4] = 'pants', [5] = 'bags', [6] = 'shoes', [7] = 'chain', [8] = 'tshirt', [9] = 'bproof', [10] = 'decals', [11] = 'torso',
}
local SKINCHANGER_PROPS = { [0] = 'helmet', [1] = 'glasses', [2] = 'ears', [6] = 'watches', [7] = 'bracelets' }
local QB_COMPONENTS = {
    [1] = 'mask', [3] = 'arms', [4] = 'pants', [5] = 'bag', [6] = 'shoes', [7] = 'accessory', [8] = 't-shirt', [9] = 'vest', [10] = 'decals', [11] = 'torso2',
}
local QB_PROPS = { [0] = 'hat', [1] = 'glass', [2] = 'ear', [6] = 'watch', [7] = 'bracelet' }

function Clothing.gender()
    return GetEntityModel(PlayerPedId()) == GetHashKey('mp_f_freemode_01') and 'female' or 'male'
end

function Clothing.capture()
    local ped = PlayerPedId()
    local outfit = { gender = Clothing.gender(), components = {}, props = {} }
    for _, part in ipairs(Clothing.COMPONENTS) do
        outfit.components[#outfit.components + 1] = {
            id = part.id, drawable = GetPedDrawableVariation(ped, part.id), texture = GetPedTextureVariation(ped, part.id),
        }
    end
    for _, part in ipairs(Clothing.PROPS) do
        local drawable = GetPedPropIndex(ped, part.id)
        outfit.props[#outfit.props + 1] = {
            id = part.id, drawable = drawable, texture = drawable >= 0 and math.max(0, GetPedPropTextureIndex(ped, part.id)) or 0,
        }
    end
    return outfit
end

function Clothing.setComponent(id, drawable, texture)
    SetPedComponentVariation(PlayerPedId(), id, drawable, texture, 0)
end

function Clothing.setProp(id, drawable, texture)
    local ped = PlayerPedId()
    if drawable < 0 then return ClearPedProp(ped, id) end
    SetPedPropIndex(ped, id, drawable, texture, true)
end

local function applyNative(outfit)
    for _, part in ipairs(outfit.components or {}) do Clothing.setComponent(part.id, part.drawable, part.texture) end
    for _, part in ipairs(outfit.props or {}) do Clothing.setProp(part.id, part.drawable, part.texture) end
end

local function applyAppearance(resource)
    return function(outfit)
        local components, props = {}, {}
        for index, part in ipairs(outfit.components or {}) do components[index] = { component_id = part.id, drawable = part.drawable, texture = part.texture } end
        for index, part in ipairs(outfit.props or {}) do props[index] = { prop_id = part.id, drawable = part.drawable, texture = part.texture } end
        exports[resource]:setPedComponents(PlayerPedId(), components)
        exports[resource]:setPedProps(PlayerPedId(), props)
    end
end

local function applySkinchanger(outfit)
    local clothes = {}
    for _, part in ipairs(outfit.components or {}) do
        local name = SKINCHANGER_COMPONENTS[part.id]
        if name == 'arms' then
            clothes.arms, clothes.arms_2 = part.drawable, part.texture
        elseif name then
            clothes[name .. '_1'], clothes[name .. '_2'] = part.drawable, part.texture
        end
    end
    for _, part in ipairs(outfit.props or {}) do
        local name = SKINCHANGER_PROPS[part.id]
        if name then clothes[name .. '_1'], clothes[name .. '_2'] = part.drawable, part.texture end
    end
    TriggerEvent('skinchanger:getSkin', function(skin) TriggerEvent('skinchanger:loadClothes', skin, clothes) end)
end

local function applyQb(outfit)
    local data = {}
    for _, part in ipairs(outfit.components or {}) do data[QB_COMPONENTS[part.id] or ''] = { item = part.drawable, texture = part.texture } end
    for _, part in ipairs(outfit.props or {}) do data[QB_PROPS[part.id] or ''] = { item = part.drawable, texture = part.texture } end
    data[''] = nil
    TriggerEvent('qb-clothing:client:loadOutfit', { outfitData = data })
end

local ADAPTERS = {
    illenium = applyAppearance('illenium-appearance'),
    fivem = applyAppearance('fivem-appearance'),
    skinchanger = applySkinchanger,
    qb = applyQb,
}

--- For wearing a uniform. Previews use Clothing.preview so they never touch the clothing script's state.
function Clothing.wear(outfit)
    local adapter = ADAPTERS[Config.detect('clothing')]
    if adapter then
        local ok, message = pcall(adapter, outfit)
        if not ok then Utils.debug('clothing adapter failed, using natives: %s', message) end
        Wait(50)
    end
    applyNative(outfit)
end

Clothing.preview = applyNative

local function describe(part, isProp)
    local ped = PlayerPedId()
    local drawable, texture, maxDrawable, maxTexture
    if isProp then
        drawable = GetPedPropIndex(ped, part.id)
        texture = drawable >= 0 and math.max(0, GetPedPropTextureIndex(ped, part.id)) or 0
        maxDrawable = GetNumberOfPedPropDrawableVariations(ped, part.id) - 1
        maxTexture = drawable >= 0 and GetNumberOfPedPropTextureVariations(ped, part.id, drawable) - 1 or 0
    else
        drawable = GetPedDrawableVariation(ped, part.id)
        texture = GetPedTextureVariation(ped, part.id)
        maxDrawable = GetNumberOfPedDrawableVariations(ped, part.id) - 1
        maxTexture = GetNumberOfPedTextureVariations(ped, part.id, drawable) - 1
    end
    return {
        id = part.id, label = part.label, isProp = isProp, drawable = drawable, texture = texture,
        maxDrawable = math.max(drawable, maxDrawable), maxTexture = math.max(0, maxTexture),
    }
end

--- Current clothing plus the limits for every slot, for the outfit editor.
function Clothing.describe()
    local parts = {}
    for _, part in ipairs(Clothing.COMPONENTS) do parts[#parts + 1] = describe(part, false) end
    for _, part in ipairs(Clothing.PROPS) do parts[#parts + 1] = describe(part, true) end
    return { gender = Clothing.gender(), parts = parts }
end
