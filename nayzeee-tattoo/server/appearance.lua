--[[
    NAYZEEE TATTOO - Server: illenium-appearance persistence (NZT.Appearance)

    Writes a finished tattoo into the customer's saved illenium skin, so it is
    there after a relog, and logs it in `nayzeee_tattoos`.

      NZT.Appearance.TattooEntry(design)        → illenium tattoo row (native)
      NZT.Appearance.Persist(src, design, opts) → ok, how ('database' | 'client')
          opts = { gender, opacity, workflow, artist, bodyZone }
      NZT.Appearance.OwnedAddons(identifier)    → { { key, tone }, ... } clothing-pack tattoos owned

    illenium stores skins as JSON:
      QB / QBX  playerskins (citizenid, model, skin, active)
      ESX       users.skin (identifier)
    skin.tattoos  = { ZONE_X = { { name, label, hashMale, hashFemale, zone, collection, opacity } } }
    skin.components = { { component_id, drawable, texture } }
]]

NZT.Appearance = {}
local Appearance = NZT.Appearance

MySQL.ready(function()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `nayzeee_tattoos` (
            `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
            `owner` VARCHAR(64) NOT NULL,
            `design` VARCHAR(96) NOT NULL,
            `label` VARCHAR(96) NOT NULL,
            `type` VARCHAR(10) NOT NULL,
            `zone` VARCHAR(24) NOT NULL,
            `body_zone` VARCHAR(16) NULL,
            `workflow` VARCHAR(10) NOT NULL,
            `artist` VARCHAR(64) NULL,
            `data` LONGTEXT NULL,
            `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (`id`),
            KEY `owner` (`owner`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- SKIN STORAGE
-- ═══════════════════════════════════════════════════════════════════════════

local function loadSkin(identifier)
    if Bridge.Framework == 'qb' or Bridge.Framework == 'qbx' then
        local raw = MySQL.scalar.await('SELECT skin FROM playerskins WHERE citizenid = ? AND active = 1 LIMIT 1', { identifier })
        return raw and json.decode(raw) or nil
    elseif Bridge.Framework == 'esx' then
        local raw = MySQL.scalar.await('SELECT skin FROM users WHERE identifier = ? LIMIT 1', { identifier })
        return raw and json.decode(raw) or nil
    end
    return nil
end

local function saveSkin(identifier, skin)
    local encoded = json.encode(skin)
    if Bridge.Framework == 'qb' or Bridge.Framework == 'qbx' then
        return (MySQL.update.await('UPDATE playerskins SET skin = ? WHERE citizenid = ? AND active = 1', { encoded, identifier }) or 0) > 0
    elseif Bridge.Framework == 'esx' then
        return (MySQL.update.await('UPDATE users SET skin = ? WHERE identifier = ?', { encoded, identifier }) or 0) > 0
    end
    return false
end

-- ═══════════════════════════════════════════════════════════════════════════
-- BUILDERS
-- ═══════════════════════════════════════════════════════════════════════════

function Appearance.TattooEntry(design, opacity)
    return {
        name = design.name,
        label = design.label,
        hashMale = design.hashMale,
        hashFemale = design.hashFemale,
        zone = design.zone,
        collection = design.collection,
        opacity = opacity or Config.Workflow.needle.finalOpacity,
    }
end

function Appearance.AddonVariant(design, gender, tone)
    local tx = NZT.Catalog.Textures(design, gender, tone)
    if not tx then return nil end
    return { component_id = design.component, drawable = tx.drawable, texture = tx.texture }
end

local function genderOfSkin(skin)
    if type(skin) ~= 'table' then return nil end
    if skin.model == 'mp_f_freemode_01' or skin.model == joaat('mp_f_freemode_01') then return 'f' end
    if skin.model == 'mp_m_freemode_01' or skin.model == joaat('mp_m_freemode_01') then return 'm' end
    return nil
end

local function mergeTattoo(skin, row)
    skin.tattoos = type(skin.tattoos) == 'table' and skin.tattoos or {}
    local list = skin.tattoos[row.zone]
    if type(list) ~= 'table' then list = {} skin.tattoos[row.zone] = list end
    for i = 1, #list do
        if list[i].name == row.name then list[i] = row return end -- re-inked: replace (new opacity)
    end
    list[#list + 1] = row
end

local function mergeComponent(skin, comp)
    skin.components = type(skin.components) == 'table' and skin.components or {}
    for _, c in ipairs(skin.components) do
        if tonumber(c.component_id) == comp.component_id then
            c.drawable, c.texture = comp.drawable, comp.texture
            return
        end
    end
    skin.components[#skin.components + 1] = comp
end

-- ═══════════════════════════════════════════════════════════════════════════
-- PERSIST
-- ═══════════════════════════════════════════════════════════════════════════

function Appearance.Persist(src, design, opts)
    opts = opts or {}
    local identifier = Bridge.GetIdentifier(src)
    if not identifier then return false, 'no identifier' end

    local how = 'client'
    if Config.Appearance.persist == 'database' then
        local skin = loadSkin(identifier)
        if skin then
            local gender = genderOfSkin(skin) or opts.gender or 'm'
            if design.type == 'native' then
                mergeTattoo(skin, Appearance.TattooEntry(design, opts.opacity))
            else
                local comp = Appearance.AddonVariant(design, gender, opts.tone)
                if comp then mergeComponent(skin, comp) end
            end
            if saveSkin(identifier, skin) then how = 'database' end
        end
        if how ~= 'database' then
            NZT.Warn(('no saved illenium skin for %s - falling back to a client save'):format(identifier))
        end
    end

    MySQL.insert('INSERT INTO nayzeee_tattoos (owner, design, label, type, zone, body_zone, workflow, artist, data) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)', {
        identifier, design.key, design.label, design.type, design.zone, opts.bodyZone, opts.workflow or 'stencil', opts.artist,
        json.encode({ opacity = opts.opacity, component = design.component, tone = opts.tone, areas = opts.areas }),
    })
    return true, how
end

-- { { key, tone } } - the latest session per clothing-pack design wins
function Appearance.OwnedAddons(identifier)
    local rows = MySQL.query.await('SELECT design, data FROM nayzeee_tattoos WHERE owner = ? AND type = ? ORDER BY id', { identifier, 'addon' }) or {}
    local latest, order = {}, {}
    for _, r in ipairs(rows) do
        local ok, data = pcall(json.decode, r.data or '')
        if not latest[r.design] then order[#order + 1] = r.design end
        latest[r.design] = { key = r.design, tone = ok and type(data) == 'table' and data.tone or nil }
    end
    local out = {}
    for _, k in ipairs(order) do out[#out + 1] = latest[k] end
    return out
end

lib.callback.register(NZT.Event('addon:owned'), function(src)
    local identifier = Bridge.GetIdentifier(src)
    return identifier and Appearance.OwnedAddons(identifier) or {}
end)
