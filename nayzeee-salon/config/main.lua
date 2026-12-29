-- General settings, props and animations. The menu and its prices are in
-- services.lua, the salons themselves in salons.lua.
Config = {}

Config.Framework = 'auto'          -- 'auto' | 'qbx' | 'qb' | 'esx' | 'standalone'
Config.AutoInstallSQL = true       -- creates the tables from sql/salon.sql on start
Config.AdminAce = 'nzsalon.admin'  -- add_ace group.admin nzsalon.admin allow

-- Default keys. Players can rebind them in GTA settings > Key Bindings > FiveM.
Config.Keys = { use = 'E', alt = 'G' }

-- Metres: salon = prompts and shift bar, props = shelves are filled, find = how
-- far from a door the server still counts you as being at that salon.
Config.Radius = { props = 45.0, salon = 30.0, draw = 14.0, use = 1.6, find = 90.0 }

-- Only used in an interior without its own furniture (a salon with no `mlo`).
-- Set a piece to false if it is already built in, e.g. styling_chair = false.
-- Names: styling_chair, basin, nail_desk, nail_chair, stool, reception, rack,
-- bin, dock, kiosk, lounge_seat, colour_shelf, polish_shelf.
Config.Furniture = {}

--[[ PROPS -------------------------------------------------------------------
    Furniture is the game's own. Hand tools, bottles and the few pieces the game
    has no loose version of (basin, nail machine, vacuum) are custom.
    model    : prop to use; nz_salon_* are in nayzeee-salon-map. Coloured props have one model per colour,
               numbered from 00 in the order of Config.Dyes, Config.Polishes or Config.Hair.natural
    fallback : native models tried in order until one exists on the client
    Run /salonprops in game to see which model each entry resolves to.
--------------------------------------------------------------------------- ]]
Config.Props = {
    door_sign      = { model = 'nz_salon_sign' },       -- drawn with a texture when the prop is missing
    styling_chair  = { model = 'v_ilev_hd_chair',       fallback = { 'v_serv_bs_barbchair5', 'prop_off_chair_01' } },   -- the Bob Mulet salon chair
    basin          = { model = 'nz_salon_basin',        fallback = { 'v_serv_bs_barbchair3', 'v_serv_bs_barbchair', 'prop_off_chair_01' } },
    nail_desk      = { model = 'prop_table_04',         fallback = { 'prop_table_03' } },
    nail_chair     = { model = 'apa_mp_h_din_chair_04', fallback = { 'prop_off_chair_01', 'prop_chair_01a' } },
    stool          = { model = 'v_ret_ta_stool',        fallback = { 'prop_off_chair_01', 'prop_chair_01a' } },
    reception      = { model = 'prop_table_04',         fallback = { 'prop_table_03' } },
    colour_shelf   = { model = 'nz_salon_shelf' },      -- fallback bottles hang at the same heights
    polish_shelf   = { model = 'nz_salon_shelf' },
    rack           = { model = 'prop_shelves_02',       fallback = { 'prop_shelves_01', 'prop_toolchest_05' } },
    bin            = { model = 'prop_cs_bin_02',        fallback = { 'prop_bin_10a' } },
    dock           = { model = 'nz_salon_vac_dock' },
    kiosk          = { model = 'nz_salon_kiosk',        fallback = { 'prop_atm_01' } },
    lounge_seat    = { model = 'apa_mp_h_din_chair_04', fallback = { 'prop_off_chair_01', 'prop_chair_01a' } },

    efile          = { model = 'nz_salon_efile',        fallback = { 'v_serv_bs_clippers', 'prop_pencil_01' } },
    glue           = { model = 'nz_salon_glue',         fallback = { 'prop_cs_pills' } },
    tip_tray       = { model = 'nz_salon_tip_tray',     fallback = { 'prop_cs_bowl_01b' } },
    uv_lamp        = { model = 'nz_salon_uv_lamp',      fallback = { 'prop_toaster_01', 'prop_micro_01' } },
    nail_clipper   = { model = 'nz_salon_nail_clipper', fallback = { 'prop_tool_pliers' } },
    polish_bottle  = { model = 'nz_salon_polish_%02d',  colours = 12, fallback = { 'prop_cs_pills' } },
    polish_brush   = { model = 'nz_salon_polish_brush_%02d', colours = 12, fallback = { 'prop_paint_brush05', 'prop_pencil_01' } },
    nail_file      = { model = 'nz_salon_nail_file',    fallback = { 'prop_pencil_01' } },

    sprayer        = { model = 'nz_salon_sprayer',      fallback = { 'prop_cs_spray_can' } },
    dye_bottle     = { model = 'nz_salon_dye_%d_%02d',  levels = 5, colours = 13, fallback = { 'prop_cs_script_bottle_01', 'prop_cs_script_bottle' } },
    bowl           = { model = 'nz_salon_bowl',         fallback = { 'prop_cs_bowl_01b', 'prop_cs_bowl_01' } },
    whisk          = { model = 'nz_salon_whisk',        fallback = { 'prop_whisk', 'prop_paint_brush01' } },
    tint_brush     = { model = 'nz_salon_tint_brush_%02d', colours = 13,   fallback = { 'prop_paint_brush03', 'prop_paint_brush01' } },
    scissors       = { model = 'nz_salon_scissors',     fallback = { 'p_cs_scissors_s', 'v_serv_bs_scissors' } },
    thinning_shears = { model = 'nz_salon_thinning_shears', fallback = { 'v_serv_bs_scissors', 'p_cs_scissors_s' } },


    hair_floor     = { model = 'nz_salon_hair_floor_%02d', colours = 6 }, -- drawn as tinted decals when missing
    hair_seat      = { model = 'nz_salon_hair_seat_%02d', colours = 6 },
    vac_body       = { model = 'nz_salon_vac_body',     fallback = { 'prop_tool_drill', 'prop_cs_spray_can' } },
    vac_extension  = { model = 'nz_salon_vac_ext',      fallback = { 'prop_tool_broom', 'prop_cs_mop_s' } },
    supply_box     = { model = 'nz_salon_box',          fallback = { 'prop_cs_cardbox_01', 'hei_prop_heist_box' } },
}

--[[ HAND ATTACHMENTS --------------------------------------------------------
    Bones: 28422 PH_R_Hand and 60309 PH_L_Hand (palm helper bones, no offset
    needed for a prop whose origin is its grip point), 24818 SKEL_Spine3.
    pos is metres, rot is degrees, rotation order 2.
      custom : for the nz_salon_* props, whose origin is modelled at the grip
      native : for the fallback models, which have their own origins
    /salonattach <prop> tunes a value live and prints the finished line.
--------------------------------------------------------------------------- ]]
Config.Attach = {
    efile         = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.02, 0.0, -0.02, 90.0, 0.0, 0.0 } },
    glue          = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, -0.02, 0.0, 0.0, 0.0 } },
    nail_clipper  = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, -0.02, 90.0, 0.0, 0.0 } },
    polish_bottle = { bone = 60309, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, -0.02, 0.0, 0.0, 0.0 } },
    polish_brush  = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, -0.02, 90.0, 0.0, 0.0 } },
    nail_file     = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, -0.02, 90.0, 0.0, 0.0 } },
    sprayer       = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, -0.05, 0.0, 0.0, 0.0 } },
    dye_bottle    = { bone = 28422, custom = { 0.0, 0.0, -0.07, 0.0, 0.0, 0.0 },      native = { 0.0, 0.0, -0.08, 0.0, 0.0, 0.0 } },
    bowl          = { bone = 60309, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.02, -0.02, 0.0, 0.0, 0.0 } },
    whisk         = { bone = 28422, custom = { 0.0, 0.0, 0.0,   180.0, 0.0, 0.0 },    native = { 0.0, 0.0, 0.0, 180.0, 0.0, 0.0 } },
    tint_brush    = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, 0.0, 90.0, 0.0, 0.0 } },
    scissors      = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, 0.0, 90.0, 0.0, 0.0 } },
    thinning_shears = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, 0.0, 90.0, 0.0, 0.0 } },
    vac_body      = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.06, 0.0, 0.0, 0.0, 0.0, -90.0 } },
    vac_extension = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, -0.05, 25.0, 0.0, 0.0 } },
    supply_box    = { bone = 24818, custom = { -0.12, 0.42, 0.0, 0.0, 90.0, 0.0 },    native = { -0.12, 0.42, 0.0, 0.0, 90.0, 0.0 } },
}

-- Standing/working animations. A missing dictionary is skipped, never waited on.
Config.Anims = {
    flip      = { 'anim@heists@keycard@', 'exit', 48, 1200 },
    pickup    = { 'pickup_object', 'pickup_low', 48, 1100 },
    putdown   = { 'pickup_object', 'putdown_low', 48, 1000 },
    throw     = { 'anim@heists@narcotics@trash', 'throw_b', 48, 1200 },
    carry     = { 'anim@heists@box_carry@', 'idle', 49, -1 },
    vacuum    = { 'amb@world_human_janitor@male@idle_a', 'idle_a', 49, -1 },
    hands     = { 'amb@prop_human_seat_computer@male@base', 'base', 1, -1 }, -- both hands flat over a table
    work      = { 'amb@prop_human_seat_computer@male@base', 'base', 1, -1 },
    cut       = { 'misshair_shop@hair_dressers', 'keeper_idle_b', 49, -1 },
    pour      = { 'mp_common', 'givetake1_a', 48, 900 },
    lie       = { 'anim@gangops@morgue@table@', 'ko_front', 1, -1 },
    print     = { 'amb@prop_human_atm@male@idle_a', 'idle_a', 49, -1 },
    show      = { 'random@mugging3', 'handsup_standing_base', 49, -1 },
}

-- Nudges for poses played directly as animations: right, forward, up, heading.
-- Adjust these if a body floats or sinks at your stations.
Config.Pose = {
    hands = { 0.0, 0.0, 0.50, 0.0 },   -- client at the nail table
    work  = { 0.0, 0.0, 0.50, 0.0 },   -- stylist at the nail table
    lie   = { 0.0, 0.0, 0.62, 180.0 }, -- client at the wash basin, head over the bowl
}

Config.SeatScenario = 'PROP_HUMAN_SEAT_CHAIR_MP_PLAYER'
Config.SeatHeight = { chairs = 0.50, waiting = 0.50, desks = 0.50 }

-- Outfits for walk-ins on freemode peds: { component, drawable, texture }
Config.Outfits = {
    f = {
        { { 3, 14, 0 }, { 4, 27, 0 }, { 6, 5, 0 },  { 8, 14, 0 }, { 11, 73, 0 } },
        { { 3, 15, 0 }, { 4, 9, 4 },  { 6, 13, 0 }, { 8, 14, 0 }, { 11, 4, 13 } },
        { { 3, 0, 0 },  { 4, 0, 8 },  { 6, 3, 1 },  { 8, 14, 0 }, { 11, 0, 1 } },
        { { 3, 14, 0 }, { 4, 1, 0 },  { 6, 1, 0 },  { 8, 14, 0 }, { 11, 14, 3 } },
    },
    m = {
        { { 3, 0, 0 },  { 4, 1, 0 },  { 6, 1, 0 },  { 8, 15, 0 }, { 11, 0, 1 } },
        { { 3, 0, 0 },  { 4, 4, 0 },  { 6, 7, 0 },  { 8, 15, 0 }, { 11, 9, 2 } },
    },
}
Config.Names = {
    f = { 'Leila Moreau', 'Ana Ruiz', 'Priya Shah', 'Tessa Boone', 'Mei Tanaka', 'Imani Cole', 'Freya Lind', 'Carla Nunez', 'Naomi Reed', 'Jade Osei' },
    m = { 'Marcus Bell', 'Theo Grant', 'Luis Ortega', 'Kenji Mori' },
}
