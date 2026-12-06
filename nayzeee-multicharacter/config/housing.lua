-- ██╗  ██╗ ██████╗ ██╗   ██╗███████╗██╗███╗   ██╗ ██████╗
-- ██║  ██║██╔═══██╗██║   ██║██╔════╝██║████╗  ██║██╔════╝
-- ███████║██║   ██║██║   ██║███████╗██║██╔██╗ ██║██║  ███╗
-- ██╔══██║██║   ██║██║   ██║╚════██║██║██║╚██╗██║██║   ██║
-- ██║  ██║╚██████╔╝╚██████╔╝███████║██║██║ ╚████║╚██████╔╝
-- ╚═╝  ╚═╝ ╚═════╝  ╚═════╝ ╚══════╝╚═╝╚═╝  ╚═══╝ ╚═════╝

--[[
    HOUSING SPAWNS — owned houses / apartments show up in the spawn selector ("Wake up at home").
    Built in: qb-houses, qs-housing, ps-housing, qbx_properties, qb-apartments, vms_housing, rtx_housing,
    bcs_housing, ak47_housing (ESX) / ak47_qb_housing (QB), nolag_properties.
    Any other script: fill Housing.Custom in bridge/server/housing.lua (returns the player's homes).

    IMPORTANT — several housing scripts teleport players into their last property on login by themselves.
    Turn that off so the spawn selector is in charge:
        vms_housing   Config.TeleportToLastPropertyOnJoin = false
        rtx_housing   Config.LastPropertyTeleport = false
        bcs_housing   Config.EnableLastProperty = false

    How the player gets INSIDE: we teleport them to the door, then fire your housing script's own
    "enter" event so it builds the shell / loads the interior exactly like it normally does.
    `enter` below says which event each script uses — check it against your version and edit if needed.
        side  'client' = TriggerEvent  |  'server' = TriggerServerEvent  |  'export' = client exports[resource][fn](...)
              'serverExport' = server exports[resource][fn](playerId, ...) (called by our server, ownership checked)
        args  what to pass, in order:  'ref' / 'extra' / 'label' = that field of the home entry,
              '=text' = the literal string "text", true / false / numbers = literally that,
              a table = a table built the same way, e.g. { id = 'ref', isSpawn = true }
]]

Config.Housing = {
    enabled      = true,
    systems      = {
        ['qb-houses'] = true, ['qs-housing'] = true, ['ps-housing'] = true, ['qbx_properties'] = true, ['qb-apartments'] = true,
        ['vms_housing'] = true, ['rtx_housing'] = true, ['bcs_housing'] = true, ['ak47_housing'] = true, ['ak47_qb_housing'] = true,
        ['nolag_properties'] = true,
    },
    enterTimeout = 8000,                   -- ms to wait for the housing script to move the player inside

    enter = {
        ['qb-houses']      = { side = 'client', event = 'qb-houses:client:enterOwnedHouse', args = { 'ref' } },
        ['qs-housing']     = { side = 'export', resource = 'qs-housing', fn = 'enterHouse', args = { 'ref', false } },
        ['qb-apartments']  = { side = 'client', event = 'apartments:client:SpawnInApartment', args = { 'ref', 'extra' } },
        ['ps-housing']     = { side = 'server', event = 'ps-housing:server:enterProperty', args = { 'ref', '=spawn' } },
        ['qbx_properties'] = { side = 'server', event = 'qbx_properties:server:enterProperty', args = { { id = 'ref', isSpawn = true } } },
        ['vms_housing']    = { side = 'serverExport', resource = 'vms_housing', fn = 'EnterProperty', args = { 'ref' } },
        ['rtx_housing']    = { side = 'serverExport', resource = 'rtx_housing', fn = 'EnterPropertyPlayer', args = { 'ref' } },
        ['bcs_housing']    = { side = 'client', event = 'Housing:client:EnterHome', args = { 'ref', false, 'extra' } },
        ['ak47_housing']   = { side = 'client', event = 'ak47_housing:enterhouse', args = { 'ref' } },
        ['ak47_qb_housing'] = { side = 'client', event = 'ak47_qb_housing:enterhouse', args = { 'ref' } },
        ['nolag_properties'] = { side = 'export', resource = 'nolag_properties', fn = 'WrapIntoProperty', args = { 'ref' } },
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
    eyes blink open through a blur, you're lying in bed, you look around, sit up and get out of bed.

    BEDS ARE FOUND BY PROP. Once the housing script has put the player inside, we look for the nearest bed
    prop (any model in `bedProps`) within `searchRadius` — furniture placed by the housing script, the
    shell's own bed or a vanilla interior bed — and lay the player on it, lined up with the mattress.
      offset   lie position from the bed's origin, in the bed's own space (right, forward, up); nil = automatic
               (centre of the mattress, worked out from the model's size)
      heading  degrees added to the bed's heading; nil = automatic (along the bed's long side)
    Add your furniture script's beds here. Lie on one in game and run /mc_bed (admin): it copies a tuned
    entry for the nearest bed prop.
    No bed found -> you wake up standing where the housing script put you (stretch + yawn).
]]

Config.WakeUp = {
    enabled          = true,
    replaceDeparture = true,               -- waking up at home skips the lobby departure cutscene
    firstPerson      = true,               -- first-person camera for the whole wake-up
    skippable        = true,               -- any key skips it after 1.5 s
    blur             = true,               -- blurry vision that clears as the eyes open
    searchRadius     = 30.0,               -- metres around the player to look for a bed prop
    mattress         = 0.6,                -- automatic placement: mattress height above the bed's lowest point
    getUp            = 'blink',            -- 'blink' = blink and you're standing beside the bed (works on every bed)
                                           -- 'anim'  = full sit-up animation (lines up best on double beds)

    lie      = { dict = 'timetable@tracy@sleep@', clip = 'idle_c' },                      -- lying in bed
    getUpAnim = { dict = 'switch@franklin@bed', clip = 'sleep_getup_rubeyes', time = 8500 }, -- getUp = 'anim'
    standing = { dict = 'mini@triathlon', clip = 'idle_e', time = 4200 },                    -- stretch after getting up / no bed
    sounds   = true,                       -- soft breath + bed creak

    bedProps = {
        -- vanilla GTA beds (offset / heading nil = automatic)
        ['v_res_d_bed']            = {}, ['v_res_mbbed']        = {}, ['v_res_mbbed_mess'] = {},
        ['v_res_mdbed']            = {}, ['v_res_msonbed']      = {}, ['v_res_msonbed_s']  = {},
        ['v_res_tre_bed1']         = {}, ['v_res_tre_bed1_messy'] = {}, ['v_res_tre_bed2'] = {},
        ['v_res_tt_bed']           = {}, ['p_v_res_tt_bed_s']   = {}, ['v_res_lestersbed'] = {},
        ['p_lestersbed_s']         = {}, ['p_mbbed_s']          = {},
        ['apa_mp_h_bed_double_08'] = {}, ['apa_mp_h_bed_double_09'] = {}, ['apa_mp_h_bed_wide_05'] = {},
        ['apa_mp_h_bed_with_table_02'] = {}, ['hei_heist_bed_double_08'] = {},
        ['apa_mp_h_yacht_bed_01']  = {}, ['apa_mp_h_yacht_bed_02'] = {},
        ['h4_mp_h_yacht_bed_01']   = {}, ['h4_mp_h_yacht_bed_02'] = {},
        ['sf_mp_h_yacht_bed_01']   = {}, ['sf_mp_h_yacht_bed_02'] = {},
        ['sum_mp_h_yacht_bed_01']  = {}, ['sum_mp_h_yacht_bed_02'] = {},
        ['ex_prop_exec_bed_01']    = {}, ['gr_prop_bunker_bed_01'] = {},
        ['gr_prop_gr_campbed_01']  = {}, ['bkr_prop_biker_campbed_01'] = {}, ['imp_prop_impexp_campbed_01'] = {},
        ['m25_1_prop_m51_bed_01a'] = {}, ['m25_1_prop_m51_bed_02a'] = {},
        ['imp_prop_impexp_sofabed_01a'] = {}, ['m24_2_prop_m42_bunkerbed_01a'] = {}, ['m25_1_prop_m51_bunkerbed_01a'] = {},
        ['m23_2_int4_m232_int_sub_bed'] = {},
        -- your furniture script's beds:
        -- ['my_custom_bed'] = { offset = vec3(0.0, 0.2, 0.62), heading = 180.0 },
    },
}
