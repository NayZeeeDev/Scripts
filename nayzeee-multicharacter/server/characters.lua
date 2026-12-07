if not NAYZEEE_LOCK_OK then return end

--[[
    Character list for the lobby (CONTRACT §4.1): framework rows + our meta/prefs + resolved weapon + resolved pet.
    prefs.theme / prefs.mood are always concrete ids (saved -> holiday / job auto theme -> default), the rest stay raw.
]]

Characters = {}

local S = Config.Scene

-- ── theme / mood resolution ───────────────────────────────────────────────
-- saved (if in season) -> active holiday (Config.Seasonal.autoTheme; before autoByJob when overrideJob)
-- -> autoByJob -> defaultTheme. Config.Seasonal.force = the active holiday always wins.
-- An out-of-season saved holiday theme just falls through (the pref stays saved for next year).
local function usable(id) return id and NZ.Theme(id) and Seasons.Available(id) and id or nil end

function Characters.Theme(saved, jobName)
    local sc = Config.Seasonal or {}
    local active = Seasons.Active()
    local holiday = active and NZ.Theme(active) and active or nil
    if holiday and sc.force then return holiday end
    if saved and S.playerPick and usable(saved) then return saved end

    local auto = jobName and S.autoByJob and usable(S.autoByJob[jobName])
    local seasonal = sc.autoTheme and holiday or nil
    if seasonal and sc.overrideJob then return seasonal end
    if auto then return auto end
    if seasonal then return seasonal end
    if usable(S.defaultTheme) then return S.defaultTheme end
    for _, id in ipairs(NZ.ThemeIds()) do
        if Seasons.Available(id) then return id end
    end
    return NZ.Theme(S.defaultTheme) and S.defaultTheme or NZ.ThemeIds()[1]
end

function Characters.MoodAllowed(themeId, mood)
    if not NZ.MoodById(mood) then return false end
    local th = NZ.Theme(themeId)
    if th and th.moods then
        for _, id in ipairs(th.moods) do if id == mood then return true end end
        return false
    end
    return true
end

function Characters.Mood(themeId, saved)
    if saved and S.playerPick and Characters.MoodAllowed(themeId, saved) then return saved end
    local th = NZ.Theme(themeId)
    if th and th.mood and NZ.MoodById(th.mood) then return th.mood end
    return Config.Moods[1] and Config.Moods[1].id
end

-- ── helpers ───────────────────────────────────────────────────────────────
local function ageOf(iso)
    local y, m, d = (iso or ''):match('^(%d+)-(%d+)-(%d+)')
    if not y then return nil end
    return Validate.Age(tonumber(y), tonumber(m), tonumber(d))
end

-- True on the character's birthday (server date). Feb 29 celebrates on Feb 28 in non-leap years.
local function birthdayOf(iso)
    if not (Config.Birthday and Config.Birthday.enabled) then return nil end
    local _, m, d = (iso or ''):match('^(%d+)-(%d+)-(%d+)')
    m, d = tonumber(m), tonumber(d)
    if not m then return nil end
    local now = os.date('*t')
    if m == 2 and d == 29 then
        local y = now.year
        local leap = (y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0
        if not leap then d = 28 end
    end
    return (now.month == m and now.day == d) or nil
end

-- Last saved position, rounded (only the owner sees it: the lobby shows it as "last seen" street + area)
local function lastPos(p)
    if not (Config.CharacterCard and Config.CharacterCard.enabled and Config.CharacterCard.showLocation) then return nil end
    if type(p) ~= 'table' and type(p) ~= 'vector3' and type(p) ~= 'vector4' then return nil end
    local x, y, z = tonumber(p.x), tonumber(p.y), tonumber(p.z)
    if not (x and y and z) then return nil end
    return { x = math.floor(x + 0.5), y = math.floor(y + 0.5), z = math.floor(z + 0.5) }
end

local function valid(fn, id) return (id and fn(id)) and id or nil end

-- Raw prefs from a meta row (ids that no longer exist in config are dropped)
function Characters.Prefs(m)
    m = m or {}
    return {
        theme      = m.theme,
        mood       = m.mood,
        pose       = valid(NZ.PoseById, m.pose),
        couplePose = (m.couple_pose == 'none') and 'none' or valid(NZ.CoupleById, m.couple_pose),
        outfit     = (type(m.outfit) == 'string' and m.outfit ~= '') and m.outfit or nil,
        vehicle    = (type(m.vehicle) == 'string' and m.vehicle ~= '') and m.vehicle or nil,
        weapon     = m.weapon,
        pet        = valid(NZ.PetById, m.pet),
        petName    = m.pet_name,
    }
end

function Characters.Name(c) return c and ((c.firstname or '') .. ' ' .. (c.lastname or '')) or '?' end

-- Resolved pet for a character (or nil)
local function resolvePet(prefs, allowed)
    if not Config.Pets.enabled or not prefs.pet then return nil end
    local ok = false
    for _, id in ipairs(allowed) do if id == prefs.pet then ok = true break end end
    if not ok then return nil end
    local p = NZ.PetById(prefs.pet)
    local name = Config.Pets.names and prefs.petName or nil
    return { id = p.id, model = p.model, name = name or p.label }
end

-- Unix time the character may be renamed again (Config.Characters.rename.cooldownDays), nil = now
function Characters.RenameAvailableAt(m)
    local rc = Config.Characters.rename or {}
    local at = m and tonumber(m.renamed_at)
    local days = tonumber(rc.cooldownDays) or 0
    if not at or days <= 0 then return nil end
    local t = math.floor(at + days * 86400)
    return t > os.time() and t or nil
end

-- c = normalised framework character, m = multichar_characters row, src = owner (ace pets), total = unlocked slots
function Characters.Build(c, m, src, total)
    m = m or {}
    local prefs = Characters.Prefs(m)
    prefs.theme = Characters.Theme(m.theme, c.job and c.job.name)
    prefs.mood = Characters.Mood(prefs.theme, m.mood)

    local pets = PetBridge.Allowed(src, c.id)
    local outfits = Outfits.Usable(c.outfits, c.model)
    if prefs.outfit and not Outfits.Find(outfits, prefs.outfit) then prefs.outfit = nil end
    local vehicles = c.vehicles
    if prefs.vehicle and prefs.vehicle ~= 'theme' and not Vehicles.Find(vehicles, prefs.vehicle) then prefs.vehicle = nil end
    return {
        id          = c.id,
        slot        = c.slot,
        firstname   = c.firstname,
        lastname    = c.lastname,
        name        = Characters.Name(c),
        dob         = c.dob,
        age         = ageOf(c.dob),
        gender      = c.gender,
        nationality = m.nationality or c.nationality,
        height      = c.height,
        backstory   = m.backstory,
        phone       = c.phone,
        job         = c.job,
        cash        = c.cash,
        bank        = c.bank,
        lastPlayed  = tonumber(m.last_played),
        playtime    = tonumber(m.playtime) or 0,
        createdAt   = tonumber(m.created_at),
        birthday    = birthdayOf(c.dob),
        lastPos     = lastPos(c.position),
        favorite    = NZ.Truthy(m.favorite),
        disabled    = NZ.Truthy(m.disabled),
        locked      = (c.slot or 1) > (total or 0),
        model       = c.model,
        skin        = c.skin,
        prefs       = prefs,
        weapon      = Weapons.Resolve(c.id, prefs.weapon, c.raw),
        weapons     = Weapons.List(c.id, c.raw),
        pet         = resolvePet(prefs, pets),
        pets        = pets,
        renameAvailableAt = Characters.RenameAvailableAt(m),
        outfits     = outfits,                                  -- §22 (skins stripped before the NUI)
        vehicles    = vehicles,                                 -- §23 (props stripped before the NUI)
        avatar      = Profiles.Avatar(m.owner or c.owner),     -- owner's Discord avatar (CONTRACT §18)
    }
end

-- Build the lobby list for a player. Returns list (sorted by slot), raw map[id] = normalised framework char
function Characters.List(src, owner, total)
    local rows = Bridge.Fetch(src, owner)
    local ids, raw = {}, {}
    for i = 1, #rows do
        ids[#ids + 1] = rows[i].id
        raw[rows[i].id] = rows[i]
    end
    local meta = DB.Prefs(ids)
    Profiles.Preload({ owner })
    local okO, outfits = pcall(Outfits.For, ids)
    if not okO then print(('^1[nzm] outfits: %s^0'):format(outfits)) outfits = {} end
    local okV, vehicles = pcall(Vehicles.For, ids)
    if not okV then print(('^1[nzm] vehicles: %s^0'):format(vehicles)) vehicles = {} end
    for i = 1, #rows do rows[i].outfits, rows[i].vehicles = outfits[rows[i].id], vehicles[rows[i].id] end

    local out = {}
    for i = 1, #rows do
        local c = rows[i]
        local m = meta[c.id]
        if not m then
            DB.Ensure(c.id, owner)
            m = { owner = owner }
        end
        out[#out + 1] = Characters.Build(c, m, src, total)
    end
    table.sort(out, function(a, b) return a.slot < b.slot end)
    return out, raw
end

-- Owner of a character id from our table (admin commands / exports)
function Characters.OwnerOf(charId)
    return MySQL.scalar.await('SELECT owner FROM `multichar_characters` WHERE charid = ?', { charId })
end
