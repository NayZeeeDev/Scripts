--[[
    NAYZEEE TATTOO - Unified catalog (NZT.Catalog)

    Merges native GTA overlays and illenium clothing-pack tattoos into one list
    with a stable key per design:
        native  → 'n:<name>'      e.g. n:TAT_BI_020
        addon   → 'a:<id>'        e.g. a:nz_koi_sleeve_l

      NZT.Catalog.list            array of normalised entries (sorted by zone, label)
      NZT.Catalog.Get(key)        entry or nil
      NZT.Catalog.ForGender(e, g) true when the design exists for 'm' / 'f'
      NZT.Catalog.Price(e, workflow)
      NZT.Catalog.Compact()       light rows for the NUI printer / pickers
      NZT.Catalog.Metadata(e)     ox_inventory metadata for a printed stencil

    Built once on both sides at start, so the server never trusts a design the
    client describes: it re-reads it from here by key.
]]

NZT.Catalog = { list = {}, byKey = {} }
local Catalog = NZT.Catalog

local GLYPHS = { 'rose', 'skull', 'dagger', 'heart', 'star', 'script', 'tribal', 'wave', 'eagle', 'koi', 'snake', 'sun', 'moon', 'anchor' }
local KEYWORDS = {
    { 'rose', 'rose' }, { 'flower', 'rose' }, { 'floral', 'rose' },
    { 'skull', 'skull' }, { 'death', 'skull' }, { 'grim', 'skull' }, { 'bone', 'skull' }, { 'mortal', 'skull' },
    { 'dagger', 'dagger' }, { 'knife', 'dagger' }, { 'blade', 'dagger' }, { 'sword', 'dagger' },
    { 'heart', 'heart' }, { 'love', 'heart' }, { 'mum', 'heart' }, { 'mom', 'heart' },
    { 'star', 'star' }, { 'spider', 'star' },
    { 'eagle', 'eagle' }, { 'wing', 'eagle' }, { 'bird', 'eagle' }, { 'parrot', 'eagle' }, { 'angel', 'eagle' },
    { 'koi', 'koi' }, { 'fish', 'koi' }, { 'shark', 'koi' }, { 'mermaid', 'koi' },
    { 'snake', 'snake' }, { 'serpent', 'snake' }, { 'dragon', 'snake' },
    { 'sun', 'sun' }, { 'moon', 'moon' }, { 'night', 'moon' },
    { 'anchor', 'anchor' }, { 'ship', 'anchor' }, { 'sail', 'anchor' },
    { 'wave', 'wave' }, { 'surf', 'wave' }, { 'sea', 'wave' }, { 'ocean', 'wave' },
    { 'tribal', 'tribal' }, { 'tiki', 'tribal' },
}

local function pickGlyph(label, name)
    local l = tostring(label or ''):lower()
    for _, kw in ipairs(KEYWORDS) do
        if l:find(kw[1], 1, true) then return kw[2] end
    end
    local h = 0
    local s = tostring(name or label or '')
    for i = 1, #s do h = (h * 31 + s:byte(i)) % 2147483647 end
    return GLYPHS[(h % #GLYPHS) + 1]
end

local function nonEmpty(s) return type(s) == 'string' and s ~= '' end

local function add(entry)
    if Catalog.byKey[entry.key] then
        -- curated entries override the imported one with the same key, field by field
        local cur = Catalog.byKey[entry.key]
        for k, v in pairs(entry) do cur[k] = v end
        return
    end
    Catalog.byKey[entry.key] = entry
    Catalog.list[#Catalog.list + 1] = entry
end

local function addNative(t, source)
    if not (t and nonEmpty(t.name) and nonEmpty(t.collection) and nonEmpty(t.zone)) then return end
    if t.zone == 'ZONE_HAIR' then return end -- hair fades are not tattoos
    if not (nonEmpty(t.hashMale) or nonEmpty(t.hashFemale)) then return end
    add({
        key = 'n:' .. t.name,
        type = 'native',
        name = t.name,
        label = t.label or t.name,
        collection = t.collection,
        zone = t.zone,
        hashMale = t.hashMale or '',
        hashFemale = t.hashFemale or '',
        price = t.price,
        glyph = t.glyph,
        freehand = t.freehand == true,
        source = source,
    })
end

local function addAddon(t)
    if not (t and nonEmpty(t.id) and nonEmpty(t.zone) and tonumber(t.component)) then return end
    add({
        key = 'a:' .. t.id,
        type = 'addon',
        name = t.id,
        label = t.label or t.id,
        collection = t.collection or 'Clothing pack',
        zone = t.zone,
        component = math.floor(tonumber(t.component)),
        male = t.male,
        female = t.female,
        stencil = t.stencil,
        lock = t.lock == true,
        price = t.price,
        glyph = t.glyph,
        freehand = t.freehand == true,
        source = 'config',
    })
end

-- ── illenium-appearance import ──────────────────────────────────────────────
local function importIllenium()
    local src = LoadResourceFile('illenium-appearance', 'shared/tattoos.lua')
    if not src then
        NZT.Warn('illenium-appearance/shared/tattoos.lua not found - only Config.Catalog.native is used')
        return 0
    end
    local env = { Config = {} }
    local chunk, err = load(src, '@illenium-appearance/shared/tattoos.lua', 't', env)
    if not chunk then NZT.Warn('could not read illenium tattoos: ' .. tostring(err)) return 0 end
    local ok, runErr = pcall(chunk)
    if not ok or type(env.Config.Tattoos) ~= 'table' then
        NZT.Warn('could not load illenium tattoos: ' .. tostring(runErr))
        return 0
    end
    local n = 0
    for _, list in pairs(env.Config.Tattoos) do
        for _, t in ipairs(list) do
            addNative(t, 'illenium')
            n = n + 1
        end
    end
    return n
end

-- ── build ───────────────────────────────────────────────────────────────────
local function build()
    local imported = Config.Catalog.importIllenium and importIllenium() or 0
    for _, t in ipairs(Config.Catalog.native or {}) do addNative(t, 'config') end
    for _, t in ipairs(Config.Catalog.addon or {}) do addAddon(t) end

    for _, e in ipairs(Catalog.list) do
        e.glyph = e.glyph or pickGlyph(e.label, e.name)
        e.price = math.floor(tonumber(e.price) or Config.Catalog.defaultPrice[e.type] or 0)
        e.bodyZones = NZT.ZonesForGta(e.zone)
    end

    local order = {}
    for i, z in ipairs({ 'ZONE_LEFT_ARM', 'ZONE_RIGHT_ARM', 'ZONE_TORSO', 'ZONE_HEAD', 'ZONE_LEFT_LEG', 'ZONE_RIGHT_LEG' }) do order[z] = i end
    table.sort(Catalog.list, function(a, b)
        local za, zb = order[a.zone] or 99, order[b.zone] or 99
        if za ~= zb then return za < zb end
        if a.type ~= b.type then return a.type == 'addon' end
        return a.label < b.label
    end)

    NZT.Debug(('catalog: %d designs (%d read from illenium)'):format(#Catalog.list, imported))
end

-- ═══════════════════════════════════════════════════════════════════════════
-- API
-- ═══════════════════════════════════════════════════════════════════════════

function Catalog.Get(key)
    return type(key) == 'string' and Catalog.byKey[key] or nil
end

function Catalog.ForGender(e, g)
    if not e then return false end
    if e.type == 'native' then
        return nonEmpty(g == 'f' and e.hashFemale or e.hashMale)
    end
    local v = g == 'f' and e.female or e.male
    return type(v) == 'table' and tonumber(v.drawable) ~= nil
end

function Catalog.Price(e, workflow)
    if not e then return 0 end
    local p = e.price or 0
    if workflow == 'freehand' then p = math.floor(p * (Config.Billing.freehandMultiplier or 1.0)) end
    return p
end

-- Rows the NUI needs (no hashes)
function Catalog.Compact(filter)
    local rows = {}
    for _, e in ipairs(Catalog.list) do
        if not filter or filter(e) then
            rows[#rows + 1] = {
                key = e.key, label = e.label, collection = e.collection, type = e.type,
                zone = e.zone, bodyZones = e.bodyZones, price = e.price, glyph = e.glyph,
                freehand = e.freehand, m = Catalog.ForGender(e, 'm'), f = Catalog.ForGender(e, 'f'),
            }
        end
    end
    return rows
end

-- ox_inventory metadata for a printed stencil:
-- { label, type, collection, hash, drawable, texture, zone } + key / description / image
function Catalog.Metadata(e, printedBy)
    local md = {
        key = e.key,
        label = ('Stencil · %s'):format(e.label),
        design = e.label,
        type = e.type,
        collection = e.collection,
        zone = e.zone,
        glyph = e.glyph,
        printedBy = printedBy,
        description = ('%s · %s'):format(e.collection, e.zone:gsub('ZONE_', ''):gsub('_', ' '):lower()),
    }
    if e.type == 'native' then
        md.hash = { male = e.hashMale, female = e.hashFemale }
    else
        md.component = e.component
        md.drawable = { male = e.male and e.male.drawable, female = e.female and e.female.drawable }
        md.texture = { male = e.male and e.male.texture or 0, female = e.female and e.female.texture or 0 }
    end
    return md
end

build()
