--[[
    ═══════════════════════════════════════════════════════════════════════════
    NAYZEEE TATTOO - Config
    ═══════════════════════════════════════════════════════════════════════════

    OPEN FILE (escrow_ignore). Everything a server owner tunes lives here:

      1. General / framework / UI
      2. Job & billing
      3. Items (ox_inventory names + what each step consumes)
      4. Stations (chairs, beds, thermal printer, spawned dressing props)
      5. Customer poses
      6. Body zones (bones, first-person camera framing, artist stand point)
      7. First-person camera
      8. Hand props (models, bones, offsets)
      9. Animations
     10. 3D audio
     11. Workflow tuning (prep, stencil, freehand, needle)
     12. Catalog (native GTA overlays + illenium clothing-pack tattoos)

    Vectors: vec3(x, y, z) / vec4(x, y, z, heading). Every station coordinate
    below is an EXAMPLE placed in the vanilla Vinewood tattoo parlour; move them
    to your MLO. With Config.Debug on, `/nzt_coords` prints your position as a
    ready-to-paste vec4 and `/nzt_prop <key>` lets you tune a hand prop live.
    ═══════════════════════════════════════════════════════════════════════════
]]

Config = {}

-- ═══════════════════════════════════════════════════════════════════════════
-- 1. GENERAL
-- ═══════════════════════════════════════════════════════════════════════════

Config.Debug = false            -- prints, zone outlines, dev commands

-- 'auto' detects qbx_core → qb-core → es_extended. Force with 'qbx' | 'qb' | 'esx' | 'standalone'.
Config.Framework = 'auto'

-- 'auto' prefers ox_target, then qb-target.
Config.Target = 'auto'

Config.UI = {
    -- NAYZEEE silhouette for every panel: cut · twin · mirror · bevel · crest · flip · step · blade · notch · round
    shape = 'blade',
    -- 'nui' = NAYZEEE toasts / progress bars, 'ox' = ox_lib notify / progressCircle
    notify = 'nui',
    progress = 'nui',
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 2. JOB & BILLING
-- ═══════════════════════════════════════════════════════════════════════════

Config.Job = {
    required = true,            -- false = anyone can be an artist (test servers)
    names = { 'tattoo' },       -- job names allowed to work
    requireDuty = true,         -- QB/QBX duty flag (ESX has none, always on duty)
    printerGrade = 0,           -- minimum grade to print stencils
    freehandGrade = 2,          -- minimum grade for freehand (high-tier) work
}

Config.Billing = {
    enabled = true,
    account = 'bank',           -- customer pays from 'bank' or 'cash'
    society = 'tattoo',         -- society / business account that receives the money
    artistCut = 0.20,           -- share paid straight to the artist (0 - 1)
    freehandMultiplier = 1.75,  -- freehand price = design price × this
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 3. ITEMS (ox_inventory) - see install/ox_inventory_items.lua
-- ═══════════════════════════════════════════════════════════════════════════

Config.Items = {
    soap        = 'green_soap',
    razor       = 'disposable_razor',
    gel         = 'stencil_gel',
    stencil     = 'tattoo_stencil',
    markerLight = 'skin_marker_light',
    markerDark  = 'skin_marker_dark',
    gloves      = 'nitrile_gloves',
    inkCaps     = 'ink_caps',
    needle      = 'tattoo_needle',
    vaseline    = 'vaseline',
    paper       = 'thermal_paper',  -- only used when Config.Printer.requirePaper = true
}

-- What each step needs. consume = how many are removed when the step STARTS
-- (0 = must be carried but is not used up, e.g. a reusable marker).
Config.StepItems = {
    prep        = { { item = 'soap', consume = 1 }, { item = 'razor', consume = 1 } },
    gel         = { { item = 'gel', consume = 1 } },
    sketchLight = { { item = 'markerLight', consume = 0 } },
    sketchDark  = { { item = 'markerDark', consume = 0 } },
    needle      = {
        { item = 'gloves', consume = 1 },
        { item = 'inkCaps', consume = 1 },
        { item = 'needle', consume = 1 },
        { item = 'vaseline', consume = 1 },
    },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 4. STATIONS
-- ═══════════════════════════════════════════════════════════════════════════
-- seats[n].type decides which poses are offered ('chair' or 'bed').
-- spawn = a model to place on the seat point (leave nil when your MLO already has furniture).
-- dressing = extra local props (ink caps, power supply...) for the look.

Config.Stations = {
    {
        id = 'vinewood',
        label = 'Blazing Tattoo · Vinewood',
        blip = { sprite = 75, color = 1, scale = 0.7, coords = vec3(322.1, 180.4, 103.6) },
        seats = {
            { label = 'Tattoo chair', type = 'chair', coords = vec4(324.32, 180.25, 103.59, 250.0),
              spawn = { model = 'm25_2_int_01_tattoo_chair', offset = vec3(0.0, 0.0, 0.0), heading = 0.0 } },
            { label = 'Tattoo bed', type = 'bed', coords = vec4(321.64, 183.27, 104.10, 160.0) },
        },
        printer = { coords = vec4(325.86, 182.62, 103.59, 70.0), spawn = 'prop_printer_01', zOffset = 0.95 },
        dressing = {
            { model = 'v_ret_ta_ink03', coords = vec4(325.70, 181.30, 104.54, 0.0) },
            { model = 'v_ret_ta_ink04', coords = vec4(325.78, 181.42, 104.54, 0.0) },
            { model = 'v_ret_ta_power', coords = vec4(325.60, 181.60, 104.54, 70.0) },
            { model = 'v_ret_ta_gloves', coords = vec4(325.90, 181.10, 104.54, 70.0) },
        },
    },
}

Config.Printer = {
    requirePaper = false,       -- consume Config.Items.paper per print
    printTime = 3500,           -- ms the thermal strip takes to feed out
    interactDistance = 1.6,
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 5. CUSTOMER POSES
-- ═══════════════════════════════════════════════════════════════════════════
-- Seat coords: x/y = the centre of the seat, z = the floor under it, w = the way a
-- seated customer faces (for beds: the way their head points).
-- zones  = which body zones the artist can reach in this pose.
-- offset = where the ped is placed relative to the seat point (seat-local x/y, z above the floor, heading added).

Config.Poses = {
    { id = 'upright', label = 'Sit upright', icon = 'sit', seat = 'chair',
      anim = { dict = 'amb@prop_human_seat_chair@male@generic@base', clip = 'base' },
      offset = vec4(0.0, 0.0, 0.5, 0.0),
      zones = { 'chest', 'neck', 'face', 'left_arm', 'right_arm', 'left_leg', 'right_leg' } },

    { id = 'lean', label = 'Lean forward', icon = 'user', seat = 'chair',
      anim = { dict = 'amb@prop_human_seat_chair@male@elbows_on_knees@base', clip = 'base' },
      offset = vec4(0.0, 0.0, 0.5, 0.0),
      zones = { 'back', 'neck' } },

    { id = 'arm_left', label = 'Arm extended (left)', icon = 'hand', seat = 'chair',
      anim = { dict = 'misstattoo_parlour@shop_ig_4bplayer', clip = 'left_arm_base' },
      offset = vec4(0.0, 0.0, 0.5, 0.0),
      zones = { 'left_arm' } },

    { id = 'arm_right', label = 'Arm extended (right)', icon = 'hand', seat = 'chair',
      anim = { dict = 'misstattoo_parlour@shop_ig_4bplayer', clip = 'right_arm_base' },
      offset = vec4(0.0, 0.0, 0.5, 0.0),
      zones = { 'right_arm' } },

    { id = 'stomach', label = 'Lie on stomach', icon = 'person', seat = 'bed',
      anim = { dict = 'amb@world_human_sunbathe@male@front@base', clip = 'base' },
      offset = vec4(0.0, 0.0, 0.0, 0.0),
      zones = { 'back', 'left_leg', 'right_leg' } },

    { id = 'back', label = 'Lie on back', icon = 'person', seat = 'bed',
      anim = { dict = 'amb@world_human_sunbathe@male@back@base', clip = 'base' },
      offset = vec4(0.0, 0.0, 0.0, 0.0),
      zones = { 'chest', 'left_arm', 'right_arm', 'left_leg', 'right_leg' } },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 6. BODY ZONES
-- ═══════════════════════════════════════════════════════════════════════════
-- gta     = the illenium / native tattoo zone this body zone maps to
-- bone    = ped bone id the first-person camera locks onto (GetPedBoneCoords)
-- offset  = bone-local offset of the exact focus point
-- stand   = where the artist stands, relative to the bone in the CUSTOMER's
--           heading frame (x = customer's right, y = customer's forward)
-- fov     = starting field of view for the close-up
-- addonComponent = default ped component used by clothing-pack tattoos on this zone

Config.Zones = {
    left_arm  = { label = 'Left arm',  icon = 'hand',   gta = 'ZONE_LEFT_ARM',  bone = 61163, offset = vec3(0.08, 0.0, 0.0),  stand = vec3(-0.75, 0.10, 0.0), fov = 38.0, addonComponent = 8 },
    right_arm = { label = 'Right arm', icon = 'hand',   gta = 'ZONE_RIGHT_ARM', bone = 28252, offset = vec3(0.08, 0.0, 0.0),  stand = vec3(0.75, 0.10, 0.0),  fov = 38.0, addonComponent = 8 },
    chest     = { label = 'Chest',     icon = 'shirt',  gta = 'ZONE_TORSO',     bone = 24818, offset = vec3(0.0, 0.12, 0.0),  stand = vec3(0.35, 0.80, 0.0),  fov = 44.0, addonComponent = 8 },
    back      = { label = 'Back',      icon = 'shirt',  gta = 'ZONE_TORSO',     bone = 24817, offset = vec3(0.0, -0.14, 0.0), stand = vec3(0.30, -0.85, 0.0), fov = 46.0, addonComponent = 8 },
    left_leg  = { label = 'Left leg',  icon = 'walk',   gta = 'ZONE_LEFT_LEG',  bone = 63931, offset = vec3(0.0, 0.0, 0.0),   stand = vec3(-0.80, 0.35, 0.0), fov = 40.0, addonComponent = 4 },
    right_leg = { label = 'Right leg', icon = 'walk',   gta = 'ZONE_RIGHT_LEG', bone = 36864, offset = vec3(0.0, 0.0, 0.0),   stand = vec3(0.80, 0.35, 0.0),  fov = 40.0, addonComponent = 4 },
    neck      = { label = 'Neck',      icon = 'user',   gta = 'ZONE_HEAD',      bone = 39317, offset = vec3(0.0, 0.05, 0.0),  stand = vec3(0.45, 0.70, 0.0),  fov = 34.0, addonComponent = 7 },
    face      = { label = 'Face',      icon = 'face',   gta = 'ZONE_HEAD',      bone = 31086, offset = vec3(0.06, 0.08, 0.0), stand = vec3(0.30, 0.75, 0.0),  fov = 30.0, addonComponent = 1 },
}

-- Order the zones are listed in menus
Config.ZoneOrder = { 'left_arm', 'right_arm', 'chest', 'back', 'neck', 'face', 'left_leg', 'right_leg' }

-- ═══════════════════════════════════════════════════════════════════════════
-- 7. FIRST-PERSON CAMERA (artist)
-- ═══════════════════════════════════════════════════════════════════════════

Config.Camera = {
    forceFirstPerson = true,    -- SetFollowPedCamViewMode(4) under the scripted close-up, restored after
    transition = 650,           -- ms blend in / out
    eyeBone = 31086,            -- artist head bone the eye sits on
    eyeForward = 0.14,          -- push the eye toward the work so the artist's own head never clips
    eyeUp = 0.03,
    follow = 0.16,              -- 0-1 smoothing toward the moving bone each frame
    look = { yaw = 14.0, pitch = 10.0, sensitivity = 7.0, recenter = 0.04 },
    zoom = { min = 16.0, max = 60.0, step = 3.0 },
    shake = { idle = 0.0, skin = 0.32, type = 'HAND_SHAKE' },
    padShake = { duration = 60, frequency = 90 },   -- controller rumble while the needle is on skin
}

-- Customer "mirror" view when approving stencil placement
Config.MirrorCamera = { distance = 0.85, height = 0.10, fov = 42.0, orbit = 25.0 }

-- ═══════════════════════════════════════════════════════════════════════════
-- 8. HAND PROPS
-- ═══════════════════════════════════════════════════════════════════════════
-- Default models are vanilla GTA. Point `model` at your own streamed .ydr for a
-- custom marker / stencil sheet / rotary pen. Tune offsets live with /nzt_prop <key>
-- (Config.Debug = true). bone 57005 = SKEL_R_Hand, 18905 = SKEL_L_Hand.

Config.Props = {
    spray   = { model = 'v_ret_ta_spray',         fallback = 'prop_blox_spray', bone = 57005, pos = vec3(0.13, 0.03, -0.03), rot = vec3(-90.0, 0.0, 0.0) },
    razor   = { model = 'prop_disp_razor_01',     bone = 57005, pos = vec3(0.12, 0.02, -0.02), rot = vec3(-80.0, 10.0, 0.0) },
    gel     = { model = 'prop_beach_lotion_01',   bone = 57005, pos = vec3(0.12, 0.03, -0.03), rot = vec3(-90.0, 0.0, 0.0) },
    stencil = { model = 'prop_cs_documents_01',   bone = 57005, pos = vec3(0.15, 0.04, -0.04), rot = vec3(-60.0, 0.0, 0.0) },
    marker  = { model = 'prop_cs_marker_01',      bone = 57005, pos = vec3(0.11, 0.03, -0.015), rot = vec3(-110.0, 0.0, 15.0) },
    machine = { model = 'v_ilev_ta_tatgun',       bone = 57005, pos = vec3(0.10, 0.02, -0.02), rot = vec3(-95.0, 0.0, 10.0),
                -- status LED glow on the machine (drawn every frame while the machine runs; false to disable)
                light = { color = { 8, 175, 162 }, range = 0.22, intensity = 2.0, offset = vec3(0.0, 0.0, 0.05) },
                -- optional looped particle at the needle tip while it touches skin, e.g.
                -- { asset = 'core', name = 'ent_sht_steam', offset = vec3(0.0, 0.0, -0.06), scale = 0.02 }
                ptfx = false },
    towel   = { model = 'prop_paper_ball',        bone = 18905, pos = vec3(0.10, 0.02, 0.02), rot = vec3(0.0, 0.0, 0.0) },
    jelly   = { model = 'v_ret_ta_jelly',         bone = 18905, pos = vec3(0.10, 0.03, 0.03), rot = vec3(-90.0, 0.0, 0.0) },
}

-- Placed next to the customer while tattooing (the "ink caps nearby" tray). Offset is from the customer, in their frame.
Config.InkTray = { model = 'v_ret_ta_ink05', offset = vec3(0.55, 0.45, -0.05) }

-- ═══════════════════════════════════════════════════════════════════════════
-- 9. ANIMATIONS (artist)
-- ═══════════════════════════════════════════════════════════════════════════

Config.Anims = {
    spray  = { dict = 'anim@amb@business@weed@weed_inspecting_lo_med_hi@', clip = 'weed_spraybottle_stand_spraying_01_inspector', flag = 49 },
    shave  = { dict = 'amb@world_human_maid_clean@', clip = 'base', flag = 49 },
    gel    = { dict = 'timetable@floyd@clean_kitchen@base', clip = 'base', flag = 49 },
    peel   = { dict = 'mp_common', clip = 'givetake1_a', flag = 48 },
    sketch = { dict = 'amb@medic@standing@timeofdeath@base', clip = 'base', flag = 49 },
    needle = { dict = 'misstattoo_parlour@shop_ig_4', clip = 'tattooist_loop', flag = 49 },
    wipe   = { dict = 'timetable@floyd@clean_kitchen@base', clip = 'base', flag = 49 },
    print  = { dict = 'anim@heists@prison_heiststation@cop_reactions', clip = 'cop_b_idle', flag = 49 },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 10. 3D AUDIO
-- ═══════════════════════════════════════════════════════════════════════════
-- backend 'nui'    = built-in WebAudio player (seamless loops, crossfaded machine pitch)
-- backend 'xsound' = xsound resource (PlayUrlPos)
-- Files live in nui/sounds. Replace them with your own recordings, same names.

Config.Audio = {
    backend = 'nui',
    range = 10.0,               -- metres until silent
    volume = 0.65,              -- master
    sounds = {
        spray        = { file = 'spray.ogg',             volume = 0.8,  loop = false },
        shave        = { file = 'shave.ogg',             volume = 0.7,  loop = true },
        marker       = { file = 'marker_draw.ogg',       volume = 0.55, loop = true },
        machine_idle = { file = 'machine_idle.ogg',      volume = 0.55, loop = true },
        machine_skin = { file = 'machine_buzz_skin.ogg', volume = 0.75, loop = true },
        gel          = { file = 'gel.ogg',               volume = 0.6,  loop = false },
        peel         = { file = 'peel.ogg',              volume = 0.7,  loop = false },
        wipe         = { file = 'wipe.ogg',              volume = 0.6,  loop = false },
        gloves       = { file = 'gloves.ogg',            volume = 0.7,  loop = false },
        printer      = { file = 'printer.ogg',           volume = 0.7,  loop = false },
        complete     = { file = 'complete.ogg',          volume = 0.6,  loop = false },
    },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 11. WORKFLOW TUNING
-- ═══════════════════════════════════════════════════════════════════════════

Config.Workflow = {
    interactDistance = 2.2,     -- artist ↔ customer distance for every step
    walkToZone = true,          -- artist walks to the zone's stand point before each step
    prep = { spray = 3500, shave = 5000 },
    gel = { duration = 3500 },
    stencil = {
        peelTime = 3000,
        previewOpacity = 0.1,       -- carbon transfer = one decoration pass
        returnOnReject = false,     -- give the stencil back if the customer rejects placement
        approvalTimeout = 60,       -- seconds the customer has to answer
    },
    freehand = {
        mode = 'trace',             -- 'trace' = guided Left-Click tracing, 'skillcheck' = ox_lib skill checks
        traceSeconds = 14,          -- seconds of on-line tracing per pass
        tolerance = 34,             -- px the cursor may drift from the guide before ink stops flowing
        skillcheck = { light = { 'easy', 'easy', 'medium' }, dark = { 'medium', 'medium', 'hard' }, keys = { 'w', 'a', 's', 'd' } },
        customerApproval = true,    -- show the inked sketch to the customer before the needle stage
    },
    needle = {
        seconds = 40,               -- seconds of held Left-Click for 100%
        minSeconds = 25,            -- server anti-cheat: a tattoo can never finish faster than this
        wipeEvery = 25,             -- % between automatic wipe / vaseline passes
        wipeTime = 2600,
        finalOpacity = 0.3,         -- illenium opacity (0.1 - 1.0) of the finished tattoo
        reportEvery = 5,            -- % steps reported to the server (live ink darkening)
        customerFlinch = true,      -- tiny camera shake for the customer while the needle is on skin
    },
}

-- illenium-appearance persistence
--   'database' = the server writes the finished tattoo straight into the saved skin
--                (playerskins for QB/QBX, users.skin for ESX) - authoritative, works
--                even if the customer crashes right after the needle stops.
--   'client'   = the customer's client applies it and calls illenium's own
--                saveAppearance event (use for custom illenium storage).
-- Every finished tattoo is also logged in the `nayzeee_tattoos` table.
Config.Appearance = {
    persist = 'database',
    addonGuardInterval = 4000,  -- ms between checks that re-apply `lock = true` clothing-pack tattoos
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 12. CATALOG
-- ═══════════════════════════════════════════════════════════════════════════
-- One catalog for both design types. The thermal printer lists it, stencils
-- carry it as item metadata, and the server re-checks every key.
--
-- NATIVE OVERLAYS
--   importIllenium = true loads every tattoo from illenium-appearance's own
--   shared/tattoos.lua (≈740 designs) at start. Entries in `native` below are
--   added on top, or override an imported design with the same `name`
--   (price, tier, glyph, freehand).
--
-- CLOTHING-PACK TATTOOS (illenium components)
--   Tattoos built as wearable drawables in a clothing pack. Each one maps a
--   ped component (8 undershirt, 11 torso, 10 decals, 4 legs, ...) to a
--   drawable / texture per gender. Optional `stencil` = a texture index that
--   looks like a purple carbon transfer (shown during placement preview).
--   lock = true re-applies the drawable if a clothing change removes it -
--   only use it when the component slot is dedicated to tattoos.
--
--   steps = { 3, 4 }   gradual darkening: texture indices from lightest to
--                      darkest, shown in turn while the needle works, before the
--                      finished `texture`. May sit inside male / female too.
--   tones = { ... }    the same piece drawn in several skin tones. The customer
--                      picks theirs when the design is chosen; each tone sets
--                      the texture (and optionally its own stencil / steps):
--                        { label = 'Medium', male = 2, female = 2 }
--                        { label = 'Dark', male = { texture = 4, stencil = 5, steps = { 6, 7 } }, female = 4 }
--
-- MULTI-AREA PIECES (both types)
--   areas = { 'back', 'left_arm', 'right_arm' }   Config.Zones ids. The piece
--   is offered on each of those zones; the needle stage splits its progress
--   between them and the artist moves round the chair from one to the next
--   (starting with the zone the session picked). If the customer's pose does
--   not expose the next area the needle pauses until they change pose (G).
--
-- glyph = the line-art sketch the NUI shows for the design (printer card,
--   tracing guide, needle overlay): rose · skull · dagger · heart · star ·
--   script · tribal · wave · eagle · koi · snake · sun · moon · anchor.
--   Leave it out and one is picked from the name.

Config.Catalog = {
    importIllenium = true,
    defaultPrice = { native = 350, addon = 600 },

    native = {
        { name = 'TAT_BI_020', label = 'Cranial Rose', collection = 'mpbiker_overlays', hashMale = 'MP_MP_Biker_Tat_020_M', hashFemale = 'MP_MP_Biker_Tat_020_F',
          zone = 'ZONE_LEFT_ARM', price = 450, glyph = 'rose', freehand = true },
        { name = 'TAT_BI_014', label = 'Lady Mortality', collection = 'mpbiker_overlays', hashMale = 'MP_MP_Biker_Tat_014_M', hashFemale = 'MP_MP_Biker_Tat_014_F',
          zone = 'ZONE_RIGHT_ARM', price = 500, glyph = 'skull', freehand = true },
        { name = 'TAT_X2_014', label = 'Floral Dagger', collection = 'mpchristmas2_overlays', hashMale = 'MP_Xmas2_M_Tat_014', hashFemale = 'MP_Xmas2_F_Tat_014',
          zone = 'ZONE_RIGHT_LEG', price = 420, glyph = 'dagger', freehand = true },
        { name = 'TAT_BI_009', label = 'Morbid Arachnid', collection = 'mpbiker_overlays', hashMale = 'MP_MP_Biker_Tat_009_M', hashFemale = 'MP_MP_Biker_Tat_009_F',
          zone = 'ZONE_HEAD', price = 380, glyph = 'star' },
    },

    -- Example clothing-pack tattoos. Drawable ids are placeholders: set them to your pack's numbers.
    addon = {
        { id = 'nz_koi_sleeve_l', label = 'Koi Sleeve', collection = 'NAYZEEE Ink Pack', zone = 'ZONE_LEFT_ARM', component = 8,
          male = { drawable = 200, texture = 0 }, female = { drawable = 240, texture = 0 }, stencil = 1,
          price = 1200, glyph = 'koi', freehand = true, lock = false },
        { id = 'nz_eagle_back', label = 'Eagle Back Piece', collection = 'NAYZEEE Ink Pack', zone = 'ZONE_TORSO', component = 8,
          male = { drawable = 201, texture = 0 }, female = { drawable = 241, texture = 0 }, stencil = 1,
          price = 1800, glyph = 'eagle', freehand = true, lock = false },
        -- full body suit: back + both sleeves on one drawable, three skin tones,
        -- two darkening passes per tone
        { id = 'nz_city_suit', label = 'City Suit', collection = 'NAYZEEE Ink Pack', zone = 'ZONE_TORSO', component = 8,
          areas = { 'back', 'left_arm', 'right_arm' },
          male = { drawable = 202, texture = 0 }, female = { drawable = 242, texture = 0 },
          tones = {
              { label = 'Light',  male = { texture = 0, stencil = 1, steps = { 2, 3 } },   female = { texture = 0, stencil = 1, steps = { 2, 3 } } },
              { label = 'Medium', male = { texture = 4, stencil = 5, steps = { 6, 7 } },   female = { texture = 4, stencil = 5, steps = { 6, 7 } } },
              { label = 'Dark',   male = { texture = 8, stencil = 9, steps = { 10, 11 } }, female = { texture = 8, stencil = 9, steps = { 10, 11 } } },
          },
          price = 6500, glyph = 'eagle', freehand = false, lock = true },
        { id = 'nz_snake_leg_r', label = 'Serpent Wrap', collection = 'NAYZEEE Ink Pack', zone = 'ZONE_RIGHT_LEG', component = 4,
          male = { drawable = 180, texture = 0 }, female = { drawable = 190, texture = 0 },
          price = 950, glyph = 'snake', lock = false },
    },
}
