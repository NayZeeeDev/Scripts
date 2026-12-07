-- ██╗  ██╗ ██████╗ ██╗     ██╗██████╗  █████╗ ██╗   ██╗███████╗
-- ██║  ██║██╔═══██╗██║     ██║██╔══██╗██╔══██╗╚██╗ ██╔╝██╔════╝
-- ███████║██║   ██║██║     ██║██║  ██║███████║ ╚████╔╝ ███████╗
-- ██╔══██║██║   ██║██║     ██║██║  ██║██╔══██║  ╚██╔╝  ╚════██║
-- ██║  ██║╚██████╔╝███████╗██║██████╔╝██║  ██║   ██║   ███████║
-- ╚═╝  ╚═╝ ╚═════╝ ╚══════╝╚═╝╚═════╝ ╚═╝  ╚═╝   ╚═╝   ╚══════╝

--[[
    HOLIDAY LOBBIES — one for every month, January to December. They are normal lobby themes (same fields as
    config/themes.lua) plus:
      holiday     { month = 1-12, from = 'MM-DD', to = 'MM-DD' }   in-season window (default: the whole month)
      decor       UI overlay + card art: snow | fireworks | hearts | clover | petals | confetti | rainbow |
                  sparks | embers | leaves | bats | harvest
      couplePose  default couple animation for a linked partner who never picked one
      fx          ambient particle effects, e.g. fireworks bursting over the skyline (performance mode skips them)
    In season, characters without a saved lobby open here automatically (Config.Seasonal in config.lua).

    Heights (offset z): props and fx are measured from the floor; lights.extra from the character's root,
    which stands Config.Scene.footHeight (1.0) above the floor, so a glow inside a pumpkin is around z = -0.6.

    Locations come from verified script configs (qb-spawn, Rockstar's own vehicle spawns, public scene
    scripts). Walk each one with /mc_lobby <id> and fine-tune with /mc_coords.
]]

local SQUAD = {
    [2] = { offset = vec3( 0.95,  0.15, 0.0), heading = -8.0 },
    [3] = { offset = vec3(-1.10,  0.45, 0.0), heading =  10.0 },
    [4] = { offset = vec3( 2.00,  0.60, 0.0), heading = -14.0 },
}
local PET = { offset = vec3(-0.55, 0.95, 0.0), heading = 15.0 }

-- Firework bursts used by New Year + Fourth of July (scr_indep_fireworks, verified in the game files)
local BURSTS = { 'scr_indep_firework_starburst', 'scr_indep_firework_trailburst', 'scr_indep_firework_shotburst' }

-- Walk-out departure shared by the on-foot holidays
local function walkOut(to, partner)
    local steps = {
        { at = 0,    ['do'] = 'goodbye' },
        { at = 0,    ['do'] = 'holster' },
        { at = 200,  ['do'] = 'anim', target = 'main', pose = 'phone', time = 1600 },
        { at = 1900, ['do'] = 'walkTo', to = to, speed = 1.0 },
        { at = 2100, ['do'] = 'petFollow' },
    }
    if partner then   -- a linked partner leaves with you
        steps[#steps + 1] = { at = 2000, ['do'] = 'walkTo', target = 'partner', to = vec3(to.x + 0.8, to.y + 0.4, to.z), speed = 1.0 }
    end
    return {
        duration = 8000, fadeAt = 6400,
        camera = {
            { offset = vec3(0.4, 4.2, 0.8), lookAt = vec3(0.0, 0.0, 0.6), fov = 40.0, time = 0 },
            { offset = vec3(-2.4, 3.0, 1.3), lookAt = vec3(to.x * 0.5, to.y * 0.5, 0.6), fov = 42.0, time = 3600 },
        },
        steps = steps,
    }
end

-- ── JANUARY · New Year ─────────────────────────────────────────────────────────────────────────────
Config.LobbyThemes.newyear = {
    order = 10, label = "New Year's Countdown", icon = 'party-popper', category = 'holiday',
    description = 'Midnight at the observatory, champagne up, the whole city lighting the sky.',
    palette = { '#ffd86b', '#7b5cff', '#07081a' },
    holiday = { month = 1 }, decor = 'fireworks',
    main = vec4(-404.18, 1218.09, 326.26, 10.0),             -- Galileo Observatory lot, skyline behind (SSE)
    weather = 'CLEAR', hour = 0, minute = 5,
    mood = 'midnight_neon',
    slots = SQUAD, pet = PET,
    poses = { [1] = 'toast', [2] = 'toast', [3] = 'cheer', [4] = 'watch' },
    couplePose = 'side_by_side',
    vehicles = {
        { model = 'zentorno', offset = vec3(3.1, -1.4, 0.0), heading = 250.0, color = { 12, 89 }, mods = true, lights = true, showcase = true },
    },
    props = {
        { model = 'prop_champ_cool', offset = vec3(-1.9, -0.6, 0.0), heading = 30.0 },
    },
    lights = {
        tint = { 255, 236, 210 },
        extra = {
            { type = 'point', offset = vec3(-1.6, 1.2, 1.4), color = { 255, 210, 120 }, range = 4.0, intensity = 2.2, flicker = 0.08 },
            { type = 'point', offset = vec3( 1.8, -2.0, 2.6), color = { 140, 120, 255 }, range = 6.0, intensity = 2.6, pulse = 3.0 },
        },
    },
    fx = {
        { asset = 'scr_indep_fireworks', names = BURSTS, offset = vec3(0.0, -130.0, 70.0), jitter = vec3(80.0, 30.0, 25.0),
          scale = 1.6, every = { 450, 1300 },
          colors = { { 255, 214, 107 }, { 255, 255, 255 }, { 150, 120, 255 }, { 255, 90, 150 } } },
    },
    cameras = {
        start = { offset = vec3(-5.0, 9.0, 2.6), lookAt = vec3(0.3, -6.0, 4.0), fov = 52.0 },
        squad = { offset = vec3( 0.6, 5.8, 0.6), lookAt = vec3(0.45, 0.0, 0.5), fov = 48.0 },
    },
    ambience = { preset = 'rooftop' },
    departure = {
        duration = 9000, fadeAt = 7400,
        camera = {
            { offset = vec3( 1.8, 4.6, 0.9), lookAt = vec3(2.6, -1.0, 0.4), fov = 42.0, time = 0 },
            { offset = vec3(-1.5, 3.6, 1.4), lookAt = vec3(3.1, -1.4, 0.5), fov = 38.0, time = 3400 },
            { offset = vec3(-3.0, 3.6, 2.2), lookAt = vec3(12.0, 2.0, 0.5), fov = 34.0, time = 3200, follow = 'vehicle1' },
        },
        steps = {
            { at = 0,    ['do'] = 'goodbye' },
            { at = 0,    ['do'] = 'holster' },
            { at = 350,  ['do'] = 'enterVehicle', vehicle = 1, seat = -1, speed = 1.2 },
            { at = 350,  ['do'] = 'petEnter',     vehicle = 1, seat = 0 },
            { at = 3700, ['do'] = 'lights',       vehicle = 1 },
            { at = 3900, ['do'] = 'engine',       vehicle = 1 },
            { at = 4700, ['do'] = 'drive',        vehicle = 1, to = vec3(30.0, 10.0, 0.0), speed = 8.0 },
        },
    },
}

-- ── FEBRUARY · Valentine's ─────────────────────────────────────────────────────────────────────────
Config.LobbyThemes.valentine = {
    order = 11, label = "Valentine's on the Pier", icon = 'heart', category = 'holiday',
    description = 'Candlelight at the end of Del Perro Pier, the ocean dark behind you.',
    palette = { '#ff7aa8', '#c2185b', '#1a0710' },
    holiday = { month = 2 }, decor = 'hearts',
    main = vec4(-1850.13, -1231.75, 13.02, 292.8),           -- Del Perro Pier end, facing inland
    weather = 'CLEAR', hour = 21, minute = 30,
    mood = 'midnight_neon', moods = { 'midnight_neon', 'golden_hour', 'moody_dusk' },
    slots = SQUAD, pet = PET,
    poses = { [1] = 'rose', [2] = 'relaxed', [3] = 'toast', [4] = 'photo' },
    couplePose = 'embrace',
    props = {
        { model = 'prop_champ_cool',  offset = vec3( 1.8, -0.4, 0.0), heading = 0.0 },
        { model = 'prop_single_rose', offset = vec3( 1.6, -0.2, 0.85), heading = 90.0 },
    },
    lights = {
        tint = { 255, 200, 215 },
        extra = {
            { type = 'point', offset = vec3( 1.8, -0.4, 0.0), color = { 255, 170, 90 },  range = 2.5, intensity = 2.4, flicker = 0.18 },  -- candle glow
            { type = 'point', offset = vec3(-1.6, -1.2, 1.9), color = { 255, 80, 150 },  range = 4.5, intensity = 3.6, pulse = 4.0 },
            { type = 'point', offset = vec3( 1.5, -1.6, 2.1), color = { 200, 40, 90 },   range = 4.5, intensity = 3.0, pulse = 5.0 },
        },
    },
    cameras = {
        start = { offset = vec3(-4.0, 8.5, 2.0), lookAt = vec3(0.3, -2.0, 1.0), fov = 50.0 },
        squad = { offset = vec3( 0.5, 5.2, 0.5), lookAt = vec3(0.45, 0.0, 0.25), fov = 46.0 },
        duo   = { offset = vec3( 0.6, 2.8, 0.7), lookAt = vec3(0.45, 0.1, 0.55), fov = 36.0 },
    },
    ambience = { preset = 'ocean' },
    departure = walkOut(vec3(1.2, 9.0, 0.0), true),
}

-- ── MARCH · St. Patrick's ──────────────────────────────────────────────────────────────────────────
Config.LobbyThemes.stpatricks = {
    order = 12, label = "St. Patrick's at the Yellow Jack", icon = 'clover', category = 'holiday',
    description = 'Green neon, cold ones and a long night outside the Yellow Jack Inn.',
    palette = { '#3ddc84', '#0f6b3a', '#06120b' },
    holiday = { month = 3 }, decor = 'clover',
    main = vec4(2013.03, 3055.63, 48.91, 337.9),             -- Yellow Jack Inn lot, Sandy Shores (bar behind)
    weather = 'CLEAR', hour = 22, minute = 0,
    mood = 'moody_dusk',
    slots = SQUAD, pet = PET,
    poses = { [1] = 'beer', [2] = 'beer', [3] = 'cheer', [4] = 'relaxed' },
    couplePose = 'side_by_side',
    vehicles = {
        { model = 'rebel2', offset = vec3(-3.4, -1.0, 0.0), heading = 80.0, color = { 53, 53 }, lights = true },
    },
    lights = {
        tint = { 200, 255, 210 },
        extra = {
            { type = 'point', offset = vec3(-1.4, -1.6, 2.2), color = { 40, 230, 110 }, range = 5.5, intensity = 4.5, pulse = 2.4 },
            { type = 'point', offset = vec3( 1.9, -1.4, 2.0), color = { 255, 190, 60 }, range = 4.0, intensity = 2.0, flicker = 0.06 },
            { type = 'point', offset = vec3( 0.4, -3.0, 3.2), color = { 20, 180, 80 },  range = 7.0, intensity = 2.5 },
        },
    },
    cameras = {
        start = { offset = vec3(-5.0, 8.0, 2.2), lookAt = vec3(0.4, -1.0, 1.2), fov = 50.0 },
        squad = { offset = vec3( 0.6, 5.4, 0.5), lookAt = vec3(0.45, 0.0, 0.2), fov = 46.0 },
    },
    ambience = { preset = 'street' },
    departure = {
        duration = 9000, fadeAt = 7400,
        camera = {
            { offset = vec3( 1.6, 4.4, 0.9), lookAt = vec3(-1.6, -0.6, 0.6), fov = 42.0, time = 0 },
            { offset = vec3( 1.2, 3.0, 1.2), lookAt = vec3(-3.4, -1.0, 0.6), fov = 40.0, time = 3400 },
            { offset = vec3( 1.2, 3.0, 1.6), lookAt = vec3(-20.0, 4.0, 0.6), fov = 36.0, time = 3200, follow = 'vehicle1' },
        },
        steps = {
            { at = 0,    ['do'] = 'goodbye' },
            { at = 0,    ['do'] = 'holster' },
            { at = 350,  ['do'] = 'enterVehicle', vehicle = 1, seat = -1, speed = 1.2 },
            { at = 350,  ['do'] = 'petEnter',     vehicle = 1, seat = 0 },
            { at = 3700, ['do'] = 'lights',       vehicle = 1 },
            { at = 3900, ['do'] = 'engine',       vehicle = 1 },
            { at = 4700, ['do'] = 'drive',        vehicle = 1, to = vec3(-30.0, 8.0, 0.0), speed = 8.0 },
        },
    },
}

-- ── APRIL · Spring / Easter ────────────────────────────────────────────────────────────────────────
Config.LobbyThemes.spring = {
    order = 13, label = 'Spring Bloom · Mirror Park', icon = 'flower', category = 'holiday',
    description = 'Golden-hour picnic by the Mirror Park lake, blossoms drifting past.',
    palette = { '#ffd1e8', '#9ad7a0', '#18221a' },
    holiday = { month = 4 }, decor = 'petals',
    main = vec4(1070.21, -711.96, 58.48, 180.0),             -- Mirror Park, south end of the lake (lake behind)
    weather = 'EXTRASUNNY', hour = 18, minute = 15,
    mood = 'golden_hour', moods = { 'golden_hour', 'clean_studio', 'moody_dusk' },
    slots = SQUAD, pet = PET,
    poses = { [1] = 'photo', [2] = 'coffee', [3] = 'sit', [4] = 'relaxed' },
    couplePose = 'side_by_side',
    lights = {
        tint = { 255, 236, 230 },
        extra = {
            { type = 'point', offset = vec3(-1.8, 1.0, 1.6), color = { 255, 205, 225 }, range = 4.0, intensity = 1.8 },
            { type = 'point', offset = vec3( 1.6, -1.6, 2.2), color = { 200, 255, 210 }, range = 4.5, intensity = 1.5 },
        },
    },
    cameras = {
        start = { offset = vec3(-5.0, 9.0, 2.2), lookAt = vec3(0.3, -3.0, 0.8), fov = 52.0 },
        squad = { offset = vec3( 0.6, 5.6, 0.5), lookAt = vec3(0.45, 0.0, 0.2), fov = 46.0 },
    },
    ambience = { preset = 'city' },
    departure = walkOut(vec3(-2.0, 9.0, 0.0), true),
}

-- ── MAY · Cinco de Mayo ────────────────────────────────────────────────────────────────────────────
Config.LobbyThemes.fiesta = {
    order = 14, label = 'Fiesta on the Pleasure Pier', icon = 'party-popper', category = 'holiday',
    description = 'Ferris wheel lights, music and confetti on Del Perro Pier.',
    palette = { '#ff6b3d', '#ffd23f', '#13a89e' },
    holiday = { month = 5 }, decor = 'confetti',
    main = vec4(-1679.70, -1121.00, 13.15, 70.0),            -- Del Perro Pier, beside the Ferris wheel (wheel behind)
    weather = 'CLEAR', hour = 20, minute = 30,
    mood = 'midnight_neon', moods = { 'midnight_neon', 'golden_hour', 'moody_dusk' },
    slots = SQUAD, pet = PET,
    poses = { [1] = 'cheer', [2] = 'beer', [3] = 'photo', [4] = 'relaxed' },
    couplePose = 'side_by_side',
    lights = {
        tint = { 255, 235, 210 },
        extra = {
            { type = 'point', offset = vec3(-1.6, -1.2, 2.4), color = { 255, 90, 60 },   range = 4.5, intensity = 3.2, pulse = 1.6 },
            { type = 'point', offset = vec3( 0.0, -1.8, 2.8), color = { 255, 215, 60 },  range = 4.5, intensity = 3.0, pulse = 2.1 },
            { type = 'point', offset = vec3( 1.7, -1.2, 2.4), color = { 20, 190, 170 },  range = 4.5, intensity = 3.2, pulse = 1.8 },
        },
    },
    cameras = {
        start = { offset = vec3(-6.0, 9.5, 2.4), lookAt = vec3(0.3, -6.0, 6.0), fov = 54.0 },
        squad = { offset = vec3( 0.6, 5.6, 0.5), lookAt = vec3(0.45, 0.0, 0.4), fov = 48.0 },
    },
    ambience = { preset = 'club' },
    departure = walkOut(vec3(1.5, 9.0, 0.0), true),
}

-- ── JUNE · Pride / Summer kick-off ─────────────────────────────────────────────────────────────────
Config.LobbyThemes.pride = {
    order = 15, label = 'Summer Pride · Vespucci', icon = 'rainbow', category = 'holiday',
    description = 'Sunset on Vespucci Beach under a full rainbow of light.',
    palette = { '#ff5f5f', '#ffd23f', '#5b8cff' },
    holiday = { month = 6 }, decor = 'rainbow',
    main = vec4(-1176.78, -1760.76, 4.64, 302.8),            -- Vespucci Beach sand, ocean behind (SW)
    weather = 'EXTRASUNNY', hour = 19, minute = 45,
    mood = 'golden_hour',
    slots = SQUAD, pet = PET,
    poses = { [1] = 'cheer', [2] = 'relaxed', [3] = 'photo', [4] = 'beer' },
    couplePose = 'embrace',
    lights = {
        extra = {
            { type = 'point', offset = vec3(-2.5, -1.6, 1.6), color = { 255, 60, 60 },   range = 3.5, intensity = 2.6 },
            { type = 'point', offset = vec3(-1.5, -1.9, 2.1), color = { 255, 150, 40 },  range = 3.5, intensity = 2.6 },
            { type = 'point', offset = vec3(-0.5, -2.1, 2.4), color = { 255, 230, 60 },  range = 3.5, intensity = 2.6 },
            { type = 'point', offset = vec3( 0.5, -2.1, 2.4), color = { 60, 220, 110 },  range = 3.5, intensity = 2.6 },
            { type = 'point', offset = vec3( 1.5, -1.9, 2.1), color = { 70, 140, 255 },  range = 3.5, intensity = 2.6 },
            { type = 'point', offset = vec3( 2.5, -1.6, 1.6), color = { 170, 80, 255 },  range = 3.5, intensity = 2.6 },
        },
    },
    cameras = {
        start = { offset = vec3(-4.5, 9.0, 2.0), lookAt = vec3(0.3, -3.0, 1.0), fov = 50.0 },
        squad = { offset = vec3( 0.6, 5.6, 0.5), lookAt = vec3(0.45, 0.0, 0.3), fov = 46.0 },
    },
    ambience = { preset = 'ocean' },
    departure = walkOut(vec3(-1.0, 9.0, 0.0), true),
}

-- ── JULY · Fourth of July ──────────────────────────────────────────────────────────────────────────
Config.LobbyThemes.july4 = {
    order = 16, label = 'Fourth of July · Fireworks', icon = 'flag', category = 'holiday',
    description = 'Red, white and blue bursting over the Pacific from Vespucci Beach.',
    palette = { '#ff4d5e', '#f4f6fb', '#2b59ff' },
    holiday = { month = 7 }, decor = 'fireworks',
    main = vec4(-1212.99, -1794.82, 5.38, 305.0),            -- Vespucci Beach sand, ocean behind
    weather = 'CLEAR', hour = 22, minute = 10,
    mood = 'midnight_neon', moods = { 'midnight_neon', 'moody_dusk', 'golden_hour' },
    slots = SQUAD, pet = PET,
    poses = { [1] = 'watch', [2] = 'cheer', [3] = 'beer', [4] = 'photo' },
    couplePose = 'side_by_side',
    props = {
        { model = 'prop_flag_us', offset = vec3(-2.6, -1.6, 0.0), heading = 0.0 },
        { model = 'prop_bbq_1',   offset = vec3( 2.6, -0.6, 0.0), heading = 90.0 },
    },
    lights = {
        extra = {
            { type = 'point', offset = vec3( 2.6, -0.6, 0.1), color = { 255, 140, 60 }, range = 3.0, intensity = 2.2, flicker = 0.2 },   -- grill glow
            { type = 'point', offset = vec3(-1.8, -1.4, 2.4), color = { 255, 70, 80 },  range = 4.5, intensity = 2.6, pulse = 2.5 },
            { type = 'point', offset = vec3( 1.2, -1.8, 2.6), color = { 70, 110, 255 }, range = 4.5, intensity = 2.6, pulse = 3.1 },
        },
    },
    fx = {
        { asset = 'scr_indep_fireworks', names = BURSTS, offset = vec3(0.0, -110.0, 55.0), jitter = vec3(90.0, 25.0, 20.0),
          scale = 1.8, every = { 400, 1100 },
          colors = { { 255, 60, 70 }, { 255, 255, 255 }, { 60, 100, 255 } } },
        { asset = 'scr_indep_fireworks', name = 'scr_indep_firework_fountain', offset = vec3(-6.0, -12.0, 0.0), jitter = vec3(2.0, 1.0, 0.0),
          scale = 0.8, every = { 2600, 4200 }, colors = { { 255, 255, 255 } } },
    },
    cameras = {
        start = { offset = vec3(-5.0, 9.0, 2.4), lookAt = vec3(0.3, -6.0, 4.0), fov = 52.0 },
        squad = { offset = vec3( 0.6, 5.6, 0.6), lookAt = vec3(0.45, 0.0, 0.4), fov = 48.0 },
    },
    ambience = { preset = 'ocean' },
    departure = walkOut(vec3(1.0, 9.0, 0.0), true),
}

-- ── AUGUST · Summer nights bonfire ─────────────────────────────────────────────────────────────────
Config.LobbyThemes.bonfire = {
    order = 17, label = 'Summer Nights · Bonfire', icon = 'flame', category = 'holiday',
    description = 'A crackling beach fire on the Paleto shore, embers drifting into the dark.',
    palette = { '#ff9f43', '#c0392b', '#0d0a08' },
    holiday = { month = 8 }, decor = 'embers',
    main = vec4(66.0174, 7188.3491, 1.4332, 59.7735),        -- Paleto Bay shore (from your v1 scene)
    weather = 'CLEAR', hour = 23, minute = 20,
    mood = 'moody_dusk', moods = { 'moody_dusk', 'midnight_neon', 'golden_hour' },
    slots = SQUAD, pet = PET,
    poses = { [1] = 'warm_hands', [2] = 'beer', [3] = 'sit', [4] = 'relaxed' },
    couplePose = 'side_by_side',
    props = {
        { model = 'prop_beach_fire', offset = vec3(1.9, 1.7, 0.0), heading = 0.0 },
    },
    lights = {
        tint = { 255, 220, 190 },
        extra = {
            { type = 'point', offset = vec3(1.9, 1.7, -0.5), color = { 255, 130, 40 }, range = 6.5, intensity = 6.0, flicker = 0.35 },
            { type = 'point', offset = vec3(1.9, 1.7, 0.4), color = { 255, 80, 20 },  range = 4.0, intensity = 2.5, flicker = 0.5 },
        },
    },
    fx = {
        { asset = 'core', name = 'ent_amb_beach_campfire', offset = vec3(1.9, 1.7, 0.1), scale = 1.0, looped = true },
    },
    cameras = {
        start = { offset = vec3(-4.0, 8.0, 1.8), lookAt = vec3(0.6, 0.0, 0.6), fov = 50.0 },
        squad = { offset = vec3( 0.6, 5.4, 0.4), lookAt = vec3(0.45, 0.0, 0.2), fov = 46.0 },
    },
    ambience = { preset = 'ocean' },
    departure = walkOut(vec3(-1.5, 9.0, 0.0), true),
}

-- ── SEPTEMBER · Harvest moon ───────────────────────────────────────────────────────────────────────
Config.LobbyThemes.harvest = {
    order = 18, label = 'Harvest Moon · Grapeseed', icon = 'wheat', category = 'holiday',
    description = 'Hay bales, pumpkins and a huge orange moon over the Grapeseed fields.',
    palette = { '#e8a33d', '#8a5a2b', '#140d07' },
    holiday = { month = 9 }, decor = 'harvest',
    main = vec4(2826.18, 4576.68, 47.69, 284.7),             -- Grapeseed farm fields
    weather = 'CLEAR', hour = 19, minute = 50,
    mood = 'golden_hour',
    slots = SQUAD, pet = PET,
    poses = { [1] = 'relaxed', [2] = 'beer', [3] = 'crossed', [4] = 'sit' },
    couplePose = 'lean_together',
    vehicles = {
        { model = 'tractor2', offset = vec3(-4.2, -3.0, 0.0), heading = 120.0, lights = true },
    },
    props = {
        { model = 'prop_haybale_01',       offset = vec3(-2.6, -1.4, 0.0), heading = 20.0 },
        { model = 'prop_haybale_01',       offset = vec3( 2.9, -1.9, 0.0), heading = -15.0 },
        { model = 'prop_haybale_01',       offset = vec3( 0.4, -3.2, 0.0), heading = 70.0 },
        { model = 'prop_veg_crop_03_pump', offset = vec3( 1.6,  1.1, 0.0), heading = 0.0 },
        { model = 'prop_veg_crop_03_pump', offset = vec3( 2.1,  0.7, 0.0), heading = 40.0 },
        { model = 'prop_veg_crop_03_pump', offset = vec3(-1.7,  1.0, 0.0), heading = 110.0 },
    },
    lights = {
        tint = { 255, 220, 170 },
        extra = {
            { type = 'point', offset = vec3( 0.0, -6.0, 6.0), color = { 255, 170, 80 },  range = 12.0, intensity = 2.2 },   -- moon glow
            { type = 'point', offset = vec3(-2.6, -1.4, 0.2), color = { 255, 190, 110 }, range = 3.0, intensity = 1.6, flicker = 0.1 },
        },
    },
    cameras = {
        start = { offset = vec3(-6.0, 10.0, 2.6), lookAt = vec3(0.3, -4.0, 1.2), fov = 52.0 },
        squad = { offset = vec3( 0.6, 5.8, 0.6), lookAt = vec3(0.45, 0.0, 0.3), fov = 48.0 },
    },
    ambience = { preset = 'rooftop' },
    departure = walkOut(vec3(2.0, 9.0, 0.0), true),
}

-- ── OCTOBER · Halloween ────────────────────────────────────────────────────────────────────────────
Config.LobbyThemes.halloween = {
    order = 19, label = 'Halloween · Hill Valley', icon = 'ghost', category = 'holiday',
    description = 'Jack-o-lanterns and fog between the graves of Hill Valley Church.',
    palette = { '#ff7a1a', '#7b2ff7', '#0a0710' },
    holiday = { month = 10 }, decor = 'bats',
    main = vec4(-1757.22, -204.32, 56.78, 225.31),           -- Hill Valley Church cemetery, Pacific Bluffs
    weather = 'HALLOWEEN', hour = 23, minute = 40,
    mood = 'moody_dusk', moods = { 'moody_dusk', 'midnight_neon' },
    timecycle = { name = 'MP_Arena_theme_night', strength = 0.35 },
    slots = SQUAD, pet = PET,
    poses = { [1] = 'crossed', [2] = 'relaxed', [3] = 'photo', [4] = 'guard' },
    couplePose = 'back_to_back',
    props = {
        { model = 'prop_gravestones_01a',  offset = vec3(-2.4, -2.6, 0.0), heading = 0.0 },
        { model = 'prop_veg_crop_03_pump', offset = vec3(-1.6, 1.0, 0.0),  heading = 20.0 },
        { model = 'prop_veg_crop_03_pump', offset = vec3( 2.2, 0.8, 0.0),  heading = 300.0 },
        { model = 'prop_veg_crop_03_pump', offset = vec3( 2.7, 0.4, 0.0),  heading = 80.0 },
    },
    lights = {
        tint = { 230, 200, 255 },
        extra = {
            { type = 'point', offset = vec3(-1.6, 1.0, -0.6), color = { 255, 120, 20 }, range = 2.2, intensity = 3.0, flicker = 0.4 },   -- lantern inside the pumpkin
            { type = 'point', offset = vec3( 2.2, 0.8, -0.6), color = { 255, 120, 20 }, range = 2.2, intensity = 3.0, flicker = 0.4 },
            { type = 'point', offset = vec3( 0.0, -3.2, 2.6), color = { 140, 60, 255 }, range = 7.0, intensity = 3.2, pulse = 6.0 },
        },
    },
    cameras = {
        start = { offset = vec3(-5.0, 8.0, 1.6), lookAt = vec3(0.3, -2.0, 0.6), fov = 50.0 },
        squad = { offset = vec3( 0.6, 5.4, 0.4), lookAt = vec3(0.45, 0.0, 0.2), fov = 46.0 },
    },
    ambience = { preset = 'rooftop' },
    departure = walkOut(vec3(-1.0, -10.0, 0.0), true),        -- walk off into the fog between the graves
}

-- ── NOVEMBER · Thanksgiving ────────────────────────────────────────────────────────────────────────
Config.LobbyThemes.thanksgiving = {
    order = 20, label = 'Thanksgiving · Forest Cabin', icon = 'utensils', category = 'holiday',
    description = 'Golden leaves, a fire going and supper at the cabin in Paleto Forest.',
    palette = { '#d9822b', '#7a3e1c', '#140b06' },
    holiday = { month = 11 }, decor = 'leaves',
    main = vec4(-679.30, 5834.31, 17.33, 127.51),            -- Paleto Forest cabin area
    weather = 'CLOUDS', hour = 17, minute = 40,
    mood = 'golden_hour', moods = { 'golden_hour', 'moody_dusk' },
    slots = SQUAD, pet = PET,
    poses = { [1] = 'warm_hands', [2] = 'toast', [3] = 'sit', [4] = 'relaxed' },
    couplePose = 'side_by_side',
    props = {
        { model = 'prop_beach_fire',       offset = vec3( 2.0, 1.6, 0.0), heading = 0.0 },
        { model = 'prop_haybale_01',       offset = vec3(-2.4, -1.2, 0.0), heading = 30.0 },
        { model = 'prop_veg_crop_03_pump', offset = vec3(-1.8, 1.0, 0.0), heading = 0.0 },
    },
    lights = {
        tint = { 255, 225, 190 },
        extra = {
            { type = 'point', offset = vec3(2.0, 1.6, -0.4), color = { 255, 140, 50 }, range = 6.0, intensity = 5.0, flicker = 0.3 },
            { type = 'point', offset = vec3(0.0, -3.0, 2.4), color = { 255, 190, 120 }, range = 6.0, intensity = 1.6 },
        },
    },
    fx = {
        { asset = 'core', name = 'ent_amb_beach_campfire', offset = vec3(2.0, 1.6, 0.1), scale = 0.9, looped = true },
    },
    cameras = {
        start = { offset = vec3(-5.0, 8.5, 2.0), lookAt = vec3(0.4, -1.0, 1.0), fov = 50.0 },
        squad = { offset = vec3( 0.6, 5.4, 0.5), lookAt = vec3(0.45, 0.0, 0.2), fov = 46.0 },
    },
    ambience = { preset = 'rooftop' },
    departure = walkOut(vec3(-2.0, 9.0, 0.0), true),
}

-- ── DECEMBER · Christmas ───────────────────────────────────────────────────────────────────────────
Config.LobbyThemes.christmas = {
    order = 21, label = 'Christmas · Legion Square', icon = 'tree-pine', category = 'holiday',
    description = 'Fresh snow, the giant tree lit up and the city all in red and green.',
    palette = { '#e53935', '#2e7d32', '#f1f5f9' },
    holiday = { month = 12 }, decor = 'snow',
    main = vec4(168.09, -974.74, 29.70, 326.5),              -- Legion Square, the tree right behind you
    weather = 'XMAS', hour = 19, minute = 30,
    mood = 'moody_dusk', moods = { 'moody_dusk', 'golden_hour', 'midnight_neon' },
    slots = SQUAD, pet = PET,
    poses = { [1] = 'warm_hands', [2] = 'toast', [3] = 'photo', [4] = 'cheer' },
    couplePose = 'embrace',
    props = {
        { model = 'prop_xmas_ext', coords = vec4(163.69, -981.38, 28.00, 0.0) },    -- the big Legion Square tree
    },
    lights = {
        tint = { 255, 238, 220 },
        extra = {
            { type = 'point', offset = vec3( 0.0, -7.5, 4.0), color = { 255, 214, 150 }, range = 10.0, intensity = 4.0, pulse = 5.0 },  -- tree glow
            { type = 'point', offset = vec3(-2.0, -2.0, 2.2), color = { 255, 50, 60 },   range = 4.5, intensity = 2.8, pulse = 2.2 },
            { type = 'point', offset = vec3( 2.0, -2.0, 2.2), color = { 50, 220, 100 },  range = 4.5, intensity = 2.8, pulse = 2.6 },
        },
    },
    cameras = {
        start = { offset = vec3(-5.0, 9.0, 2.4), lookAt = vec3(0.0, -6.0, 3.5), fov = 54.0 },
        squad = { offset = vec3( 0.6, 5.8, 0.6), lookAt = vec3(0.45, 0.0, 0.5), fov = 48.0 },
    },
    ambience = { preset = 'city' },
    departure = walkOut(vec3(2.0, 9.0, 0.0), true),
}
