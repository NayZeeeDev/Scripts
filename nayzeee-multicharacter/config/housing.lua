-- ██╗  ██╗ ██████╗ ██╗   ██╗███████╗██╗███╗   ██╗ ██████╗
-- ██║  ██║██╔═══██╗██║   ██║██╔════╝██║████╗  ██║██╔════╝
-- ███████║██║   ██║██║   ██║███████╗██║██╔██╗ ██║██║  ███╗
-- ██╔══██║██║   ██║██║   ██║╚════██║██║██║╚██╗██║██║   ██║
-- ██║  ██║╚██████╔╝╚██████╔╝███████║██║██║ ╚████║╚██████╔╝
-- ╚═╝  ╚═╝ ╚═════╝  ╚═════╝ ╚══════╝╚═╝╚═╝  ╚═══╝ ╚═════╝

--[[
    HOUSING SPAWNS — owned houses / apartments show up in the spawn selector ("Wake up at home").
    Built in: qb-houses, qs-housing, ps-housing, qbx_properties, qb-apartments.
    Any other script: fill Housing.Custom in bridge/server/housing.lua (returns the player's homes).

    How the player gets INSIDE: we teleport them to the door, then fire your housing script's own
    "enter" event so it builds the shell / loads the interior exactly like it normally does.
    `enter` below says which event each script uses — check it against your version and edit if needed.
        side  'client' = TriggerEvent on the player   |   'server' = TriggerServerEvent
        args  list of fields from the home entry: 'ref' (house / property id), 'extra' (apartment type), 'label'
]]

Config.Housing = {
    enabled      = true,
    systems      = { ['qb-houses'] = true, ['qs-housing'] = true, ['ps-housing'] = true, ['qbx_properties'] = true, ['qb-apartments'] = true },
    enterTimeout = 8000,                   -- ms to wait for the housing script to move the player inside

    enter = {
        ['qb-houses']      = { side = 'client', event = 'qb-houses:client:enterOwnedHouse', args = { 'ref' } },
        ['qs-housing']     = { side = 'client', event = 'qb-houses:client:enterOwnedHouse', args = { 'ref' } },
        ['qb-apartments']  = { side = 'client', event = 'apartments:client:SpawnInApartment', args = { 'ref', 'extra' } },
        ['ps-housing']     = { side = 'server', event = 'ps-housing:server:enterProperty', args = { 'ref' } },
        ['qbx_properties'] = { side = 'server', event = 'qbx_properties:server:enterProperty', args = { 'ref' } },
    },

    -- qb-apartments: apartment type -> label + entrance (matches qb-apartments' default config)
    apartments = {
        apartment1 = { label = 'South Rockford Drive', coords = vec4(-667.02, -1105.24, 14.63, 242.32) },
        apartment2 = { label = 'Morningwood Blvd',     coords = vec4(-1288.52, -430.51, 35.15, 124.81) },
        apartment3 = { label = 'Integrity Way',        coords = vec4(269.73, -640.75, 42.02, 249.07) },
        apartment4 = { label = 'Tinsel Towers',        coords = vec4(-619.29, 37.69, 43.59, 181.03) },
        apartment5 = { label = 'Fantastic Plaza',      coords = vec4(291.517, -1078.674, 29.405, 270.75) },
    },
}

-- ██╗    ██╗ █████╗ ██╗  ██╗███████╗    ██╗   ██╗██████╗
-- ██║    ██║██╔══██╗██║ ██╔╝██╔════╝    ██║   ██║██╔══██╗
-- ██║ █╗ ██║███████║█████╔╝ █████╗      ██║   ██║██████╔╝
-- ██║███╗██║██╔══██║██╔═██╗ ██╔══╝      ██║   ██║██╔═══╝
-- ╚███╔███╔╝██║  ██║██║  ██╗███████╗    ╚██████╔╝██║
--  ╚══╝╚══╝ ╚═╝  ╚═╝╚═╝  ╚═╝╚══════╝     ╚═════╝ ╚═╝

--[[
    WAKE UP AT HOME — picking your home in the spawn selector plays a first-person wake-up:
    eyes blink open through a blur, you're lying in bed, you sit up and get out of bed.

    Where's the bed? Checked in this order:
      1. the housing script's own data (if your Housing.Custom returns `bed = vec4`)
      2. `beds` below — fixed interiors (MLOs / IPL apartments): the first entry whose `near` is within `radius`
      3. `shells` below — shell model name -> bed offset from the shell's origin (shell-based housing)
      4. no bed known -> you wake up standing where the housing script put you (a stretch + yawn)
    Stand on a bed in game and run /mc_bed (admin): it copies a ready-made entry for 2. or 3.
]]

Config.WakeUp = {
    enabled          = true,
    replaceDeparture = true,               -- waking up at home skips the lobby departure cutscene
    firstPerson      = true,               -- first-person camera for the whole wake-up
    skippable        = true,               -- any key skips it after 1.5 s
    blur             = true,               -- blurry vision that clears as the eyes open

    sleep    = { dict = 'switch@franklin@bed', clip = 'sleep_loop' },                      -- lying in bed
    getUp    = { dict = 'switch@franklin@bed', clip = 'sleep_getup_rubeyes', time = 8500 }, -- sit up, rub eyes, stand
    standing = { dict = 'mini@triathlon', clip = 'idle_e', time = 4200 },                    -- no bed: stretch on the spot
    sounds   = true,                       -- soft breath + bed creak (GTA frontend sounds)

    beds = {
        -- { near = vec3(-781.7, 326.5, 211.9), radius = 25.0, bed = vec4(-794.53, 337.72, 210.8, 90.0) },   -- example
    },
    shells = {
        -- ['shell_v16mid'] = vec4(1.85, -4.12, 0.55, 270.0),   -- offset from the shell origin, heading relative to the shell
    },
}
