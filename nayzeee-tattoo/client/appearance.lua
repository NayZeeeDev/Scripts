--[[
    NAYZEEE TATTOO - Client: illenium-appearance preview & apply (NZT.Look)

    Runs on the CUSTOMER's client: a ped's decorations and components are
    synced from its owner, so changing them here is what everyone (the artist
    included) sees.

      Look.Gender()                       'm' | 'f'
      Look.Preview(design, stacks, progress?)
                                          native: tattoos re-applied by illenium, then the design added `stacks` times
                                          addon : the drawable with its stencil texture (no progress) or,
                                                  once the needle runs, the ink texture for that progress
      Look.Ink(stacks, progress)          darken: more native stacks / the next addon `steps` texture
      Look.Clear()                        back to the saved look
      Look.Final(design, opacity, save)   make it permanent in illenium's own state (+ save event when save = true)

    illenium's native tattoo strength is stacking: opacity 0.3 = the decoration
    applied 3 times. The needle stage walks the preview from 1 stack to the
    final count, so the ink visibly darkens as the artist works.
]]

NZT.Look = {}
local Look = NZT.Look
local IA = 'illenium-appearance'

local preview = nil   -- { design, stacks, original = { component, drawable, texture, palette } }

local function ia() return exports[IA] end

function Look.Gender()
    local model = GetEntityModel(PlayerPedId())
    if model == joaat('mp_f_freemode_01') then return 'f' end
    if model == joaat('mp_m_freemode_01') then return 'm' end
    return IsPedMale(PlayerPedId()) and 'm' or 'f'
end

local function currentTattoos()
    local ok, app = pcall(function() return ia():getPedAppearance(PlayerPedId()) end)
    return ok and app and app.tattoos or {}
end

local function decorate(design, times)
    local hash = Look.Gender() == 'f' and design.hashFemale or design.hashMale
    if not hash or hash == '' then return end
    local ped = PlayerPedId()
    local coll, over = joaat(design.collection), joaat(hash)
    for _ = 1, times do AddPedDecorationFromHashes(ped, coll, over) end
end

-- clothing-pack textures for this ped (gender + the skin tone picked in the session)
local function textures(design)
    local e = NZT.Catalog.Get(design.key) or design
    return NZT.Catalog.Textures(e, Look.Gender(), design.tone)
end

local function variant(design)
    local tx = textures(design)
    if not tx then return nil end
    return tx.drawable, tx.texture
end

-- ═══════════════════════════════════════════════════════════════════════════

function Look.Preview(design, stacks, progress)
    stacks = math.max(1, stacks or 1)
    local ped = PlayerPedId()
    if preview and preview.design.key ~= design.key then Look.Clear() end

    if design.type == 'native' then
        -- restore exactly what illenium has (incl. hair fades), then layer the preview on top
        pcall(function() ia():setPedTattoos(ped, currentTattoos()) end)
        decorate(design, stacks)
        preview = { design = design, stacks = stacks }
    else
        local comp = design.component
        local original = preview and preview.original or {
            component = comp,
            drawable = GetPedDrawableVariation(ped, comp),
            texture = GetPedTextureVariation(ped, comp),
            palette = GetPedPaletteVariation(ped, comp),
        }
        local tx = textures(design)
        if not tx then return end
        local tex = NZT.Catalog.InkTexture(tx, progress)
        SetPedComponentVariation(ped, comp, tx.drawable, tex, 0)
        preview = { design = design, stacks = stacks, original = original, tx = tx, tex = tex }
    end
end

function Look.Ink(stacks, progress)
    if not preview then return end
    local d = preview.design
    if d.type == 'native' then
        if stacks > preview.stacks then
            decorate(d, stacks - preview.stacks) -- each extra pass darkens it
            preview.stacks = stacks
        end
    elseif preview.tx then
        -- clothing packs darken by swapping through their `steps` textures
        local tex = NZT.Catalog.InkTexture(preview.tx, progress or 0)
        if tex ~= preview.tex then
            preview.tex = tex
            SetPedComponentVariation(PlayerPedId(), d.component, preview.tx.drawable, tex, 0)
        end
        preview.stacks = stacks
    end
end

function Look.Clear()
    if not preview then return end
    local p = preview
    preview = nil
    local ped = PlayerPedId()
    if p.design.type == 'native' then
        pcall(function() ia():setPedTattoos(ped, currentTattoos()) end)
    elseif p.original then
        local o = p.original
        SetPedComponentVariation(ped, o.component, o.drawable, o.texture, o.palette or 0)
    end
end

function Look.Final(design, opacity, save)
    local ped = PlayerPedId()
    preview = nil
    if design.type == 'native' then
        local tattoos = NZT.Copy(currentTattoos())
        local list = tattoos[design.zone] or {}
        local found = false
        local row = {
            name = design.name, label = design.label, hashMale = design.hashMale, hashFemale = design.hashFemale,
            zone = design.zone, collection = design.collection, opacity = opacity,
        }
        for i = 1, #list do if list[i].name == design.name then list[i] = row found = true end end
        if not found then list[#list + 1] = row end
        tattoos[design.zone] = list
        pcall(function() ia():setPedTattoos(ped, tattoos) end)
    else
        local drawable, texture = variant(design)
        if drawable then
            pcall(function() ia():setPedComponent(ped, { component_id = design.component, drawable = drawable, texture = texture }) end)
            SetPedComponentVariation(ped, design.component, drawable, texture, 0)
            if design.lock then Look.Own(design.key, design.tone) end
        end
    end
    if save then
        local ok, app = pcall(function() return ia():getPedAppearance(ped) end)
        if ok and app then TriggerServerEvent('illenium-appearance:server:saveAppearance', app) end
    end
end

function Look.Previewing() return preview ~= nil end

-- ═══════════════════════════════════════════════════════════════════════════
-- CLOTHING-PACK GUARD (lock = true designs survive clothing changes)
-- ═══════════════════════════════════════════════════════════════════════════

local owned = {}

function Look.Own(key, tone)
    local d = NZT.Catalog.Get(key)
    if d and d.type == 'addon' and d.lock then owned[key] = { key = key, component = d.component, tone = tone } end
end

local function loadOwned()
    local list = lib.callback.await(NZT.Event('addon:owned'), false) or {}
    owned = {}
    for _, o in ipairs(list) do
        if type(o) == 'table' then Look.Own(o.key, o.tone) else Look.Own(o) end
    end
end

CreateThread(function()
    Wait(5000)
    if Config.Catalog.addon and #Config.Catalog.addon > 0 then loadOwned() end
    while true do
        Wait(Config.Appearance.addonGuardInterval or 4000)
        if next(owned) and not preview and not IsPedInAnyVehicle(PlayerPedId(), false) then
            local ped = PlayerPedId()
            for _, d in pairs(owned) do
                local drawable, texture = variant(d)
                if drawable and (GetPedDrawableVariation(ped, d.component) ~= drawable or GetPedTextureVariation(ped, d.component) ~= texture) then
                    SetPedComponentVariation(ped, d.component, drawable, texture, 0)
                    pcall(function() ia():setPedComponent(ped, { component_id = d.component, drawable = drawable, texture = texture }) end)
                end
            end
        end
    end
end)

for _, ev in ipairs({ 'QBCore:Client:OnPlayerLoaded', 'esx:playerLoaded' }) do
    RegisterNetEvent(ev, function() SetTimeout(4000, loadOwned) end)
end
