Config = {}

Config.Debug = false
Config.Framework = 'auto'          -- 'auto' | 'qbx' | 'qb' | 'esx' | 'standalone'
Config.AutoInstallSQL = true       -- creates the tables from sql/install.sql on start
Config.AdminAce = 'nzsalon.admin'  -- add_ace group.admin nzsalon.admin allow

Config.Name = 'Salon'              -- map blip and key-binding names only; the interface shows no name

Config.Blip = { enabled = true, sprite = 71, colour = 30, scale = 0.8 }

-- Default keys. Players can rebind them in GTA settings > Key Bindings > FiveM.
Config.Keys = { use = 'E', alt = 'G', back = 'F' }

--[[ THE INTERIOR ------------------------------------------------------------
    The attached nail studio, reworked in place: its own walls, floor, ceiling,
    slat screens, cabinets, desks, couches, collision and portals, with new
    materials and lighting and three added rooms behind its back wall.
    x, y, z is the middle of the shop door at floor level, w the heading of the
    room's own Y axis. The shopfront is cut into the map here, so these stay put.

    To use another MLO: set enabled = false, delete stream/mlo and
    stream/attached, then run /salonsetup inside your interior.
--------------------------------------------------------------------------- ]]
Config.MLO = {
    enabled = true,
    x = 225.0167, y = -1539.9755, z = 28.2885, w = 127.98322631,
}

--[[ LAYOUT ------------------------------------------------------------------
    World position and heading of every station, shelf slot and camera. z is
    floor height. Anything saved with /salonsetup replaces these; /salonreset
    goes back to them.
--------------------------------------------------------------------------- ]]
-- >>> written by art/compile.py
Config.Layout = {
    entrance = { x = 224.977, y = -1540.006, z = 28.288, w = 307.98 },
    door = { x = 223.501, y = -1538.685, z = 29.909, w = 307.98 },
    hall = {
        { x = 221.522, y = -1542.324, z = 28.288, w = 127.98 },
        { x = 217.633, y = -1544.980, z = 28.288, w = 127.98 },
        { x = 213.926, y = -1546.732, z = 28.288, w = 127.98 },
    },
    reception = { x = 224.484, y = -1546.037, z = 28.288, w = 217.98 },
    retail = { x = 225.453, y = -1545.978, z = 28.288, w = 37.98 },
    chairs = {
        { x = 216.492, y = -1542.382, z = 28.288, w = 37.98 },
        { x = 214.915, y = -1543.612, z = 28.288, w = 37.98 },
        { x = 213.339, y = -1544.843, z = 28.288, w = 37.98 },
    },
    basins = {
        { x = 210.251, y = -1549.094, z = 28.288, w = 307.98 },
        { x = 209.389, y = -1547.991, z = 28.288, w = 307.98 },
    },
    desks = {
        { x = 219.801, y = -1546.084, z = 28.288, w = 127.98 },
        { x = 216.960, y = -1548.303, z = 28.288, w = 127.98 },
    },
    beds = {
        { x = 213.349, y = -1552.575, z = 28.288, w = 307.98 },
        { x = 212.026, y = -1550.880, z = 28.288, w = 307.98 },
    },
    suiteDoor = { x = 214.439, y = -1549.681, z = 28.288, w = 127.98 },
    colourShelf = { x = 213.570, y = -1548.405, z = 28.288, w = 307.98 },
    polishWall = { x = 219.023, y = -1547.979, z = 28.288, w = 37.98 },
    kiosk = { x = 221.649, y = -1545.574, z = 28.288, w = 37.98 },
    booth = { x = 217.660, y = -1540.709, z = 28.288, w = 217.98 },
    rack = { x = 205.970, y = -1545.967, z = 28.288, w = 307.98 },
    bin = { x = 205.209, y = -1544.911, z = 28.288, w = 307.98 },
    dock = { x = 206.603, y = -1547.249, z = 28.288, w = 307.98 },
    waiting = {
        { x = 218.755, y = -1538.115, z = 28.288, w = 217.98 },
        { x = 219.354, y = -1537.647, z = 28.288, w = 217.98 },
        { x = 221.802, y = -1537.207, z = 28.288, w = 127.98 },
        { x = 222.270, y = -1537.806, z = 28.288, w = 127.98 },
    },
    dropBox = { x = 224.230, y = -1536.530, z = 28.328, w = 127.98 },
    clientSpawn = { x = 240.775, y = -1538.709, z = 28.288, w = 92.98 },
    clientExit = { x = 244.866, y = -1536.149, z = 28.238, w = 272.98 },
    truckSpawn = { x = 249.135, y = -1502.620, z = 28.139, w = 127.98 },
    truckStop = { x = 225.957, y = -1522.494, z = 28.159, w = 127.98 },
    truckExit = { x = 250.712, y = -1501.389, z = 28.139, w = 307.98 },
    -- where each bottle stands, in the order of Config.Dyes, Config.Polishes and Config.Retail
    slots = {
        dye = {
            { x = 213.881, y = -1548.658, z = 29.709, w = 307.98 },
            { x = 213.801, y = -1548.555, z = 29.709, w = 307.98 },
            { x = 213.721, y = -1548.453, z = 29.709, w = 307.98 },
            { x = 213.641, y = -1548.350, z = 29.709, w = 307.98 },
            { x = 213.561, y = -1548.248, z = 29.709, w = 307.98 },
            { x = 213.481, y = -1548.145, z = 29.709, w = 307.98 },
            { x = 213.401, y = -1548.043, z = 29.709, w = 307.98 },
            { x = 213.841, y = -1548.606, z = 29.389, w = 307.98 },
            { x = 213.761, y = -1548.504, z = 29.389, w = 307.98 },
            { x = 213.681, y = -1548.401, z = 29.389, w = 307.98 },
            { x = 213.601, y = -1548.299, z = 29.389, w = 307.98 },
            { x = 213.521, y = -1548.196, z = 29.389, w = 307.98 },
            { x = 213.441, y = -1548.094, z = 29.389, w = 307.98 },
        },
        polish = {
            { x = 219.224, y = -1547.709, z = 29.709, w = 37.98 },
            { x = 219.121, y = -1547.789, z = 29.709, w = 37.98 },
            { x = 219.019, y = -1547.869, z = 29.709, w = 37.98 },
            { x = 218.916, y = -1547.949, z = 29.709, w = 37.98 },
            { x = 218.814, y = -1548.029, z = 29.709, w = 37.98 },
            { x = 218.712, y = -1548.109, z = 29.709, w = 37.98 },
            { x = 219.224, y = -1547.709, z = 29.389, w = 37.98 },
            { x = 219.121, y = -1547.789, z = 29.389, w = 37.98 },
            { x = 219.019, y = -1547.869, z = 29.389, w = 37.98 },
            { x = 218.916, y = -1547.949, z = 29.389, w = 37.98 },
            { x = 218.814, y = -1548.029, z = 29.389, w = 37.98 },
            { x = 218.712, y = -1548.109, z = 29.389, w = 37.98 },
        },
        retail = {
            { x = 226.000, y = -1545.996, z = 29.960, w = 37.98 },
            { x = 225.669, y = -1546.254, z = 29.960, w = 37.98 },
            { x = 225.338, y = -1546.512, z = 29.960, w = 37.98 },
            { x = 226.000, y = -1545.996, z = 29.421, w = 37.98 },
            { x = 225.669, y = -1546.254, z = 29.421, w = 37.98 },
            { x = 225.338, y = -1546.512, z = 29.421, w = 37.98 },
        },
    },
    cameras = {
        colour = { pos = { x = 214.559, y = -1547.316, z = 29.838 }, look = { x = 213.570, y = -1548.405, z = 29.468 } },
        booth = { pos = { x = 218.657, y = -1541.985, z = 29.808 }, look = { x = 217.660, y = -1540.709, z = 29.738 } },
        kiosk = { pos = { x = 221.590, y = -1544.605, z = 29.889 }, look = { x = 221.495, y = -1545.377, z = 29.288 } },
    },
}
-- Rooms of the interior, measured from the door
Config.MLO.rooms = {
    { name = 'salon_wash', x0 = 0.65, y0 = 14.31, x1 = 4.65, y1 = 19 },
    { name = 'salon_stock', x0 = 4.65, y0 = 14.31, x1 = 9.4, y1 = 19 },
    { name = 'salon_suite', x0 = -4.2, y0 = 14.31, x1 = 0.65, y1 = 19 },
    { name = 'salon_floor', x0 = -5.58, y0 = 0, x1 = 5.87, y1 = 14.31 },
}
-- <<< end of generated layout

-- With another MLO the script places the furniture itself. Set a piece to false if
-- that MLO already has it built in, e.g. styling_chair = false.
-- Names: styling_chair, basin, nail_desk, nail_chair, stool, reception, bed, rack,
-- bin, dock, kiosk, lounge_seat, ring_light, colour_shelf, polish_shelf, retail_shelf.
Config.Furniture = {}

Config.Radius = { props = 45.0, salon = 30.0, draw = 14.0, use = 1.6 }

--[[ PROPS -------------------------------------------------------------------
    Furniture is the game's own. Hand tools, bottles and the few pieces the game
    has no loose version of (basin, nail machine, ring light, vacuum) are custom.
    model    : prop to use; nz_salon_* are in stream/. Coloured props have one model per colour,
               numbered from 00 in the order of Config.Dyes, Polishes or Hair.natural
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
    retail_shelf   = { model = 'nz_salon_shelf' },
    bed            = { model = 'v_med_emptybed',        fallback = { 'v_med_bed1' } },
    ring_light     = { model = 'nz_salon_ring_light',   fallback = { 'prop_kino_light_02', 'prop_worklight_03b' } },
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
    polish_brush   = { model = 'nz_salon_polish_brush', fallback = { 'prop_paint_brush05', 'prop_pencil_01' } },
    nail_file      = { model = 'nz_salon_nail_file',    fallback = { 'prop_pencil_01' } },

    sprayer        = { model = 'nz_salon_sprayer',      fallback = { 'prop_cs_spray_can' } },
    dye_bottle     = { model = 'nz_salon_dye_%d_%02d',  levels = 5, colours = 13, fallback = { 'prop_cs_script_bottle_01', 'prop_cs_script_bottle' } },
    bowl           = { model = 'nz_salon_bowl',         fallback = { 'prop_cs_bowl_01b', 'prop_cs_bowl_01' } },
    whisk          = { model = 'nz_salon_whisk',        fallback = { 'prop_whisk', 'prop_paint_brush01' } },
    tint_brush     = { model = 'nz_salon_tint_brush',   fallback = { 'prop_paint_brush03', 'prop_paint_brush01' } },
    scissors       = { model = 'nz_salon_scissors',     fallback = { 'p_cs_scissors_s', 'v_serv_bs_scissors' } },
    thinning_shears = { model = 'nz_salon_thinning_shears', fallback = { 'v_serv_bs_scissors', 'p_cs_scissors_s' } },

    blow_dryer     = { model = 'nz_salon_blow_dryer',   fallback = { 'prop_tool_drill' } },
    round_brush    = { model = 'nz_salon_round_brush',  fallback = { 'prop_paint_brush01' } },
    flat_iron      = { model = 'nz_salon_flat_iron',    fallback = { 'prop_tool_pliers' } },
    curl_wand      = { model = 'nz_salon_curl_wand',    fallback = { 'prop_pencil_01' } },
    foil           = { model = 'nz_salon_foil' },       -- drawn in code when missing
    scale          = { model = 'nz_salon_scale' },
    cuticle_oil    = { model = 'nz_salon_cuticle_oil',  fallback = { 'prop_cs_pills' } },
    steamer        = { model = 'nz_salon_steamer',      fallback = { 'prop_cs_spray_can' } },
    mask_brush     = { model = 'nz_salon_mask_brush',   fallback = { 'prop_paint_brush03', 'prop_paint_brush01' } },
    retail_product = { model = 'nz_salon_retail_%02d',  colours = 6, fallback = { 'v_ret_hd_prod2_', 'v_ret_hd_prod4_' } },
    file_kit       = { model = 'nz_salon_file_kit',     fallback = { 'prop_cs_nail_file' } },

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
    blow_dryer    = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 } },
    round_brush   = { bone = 60309, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, 0.0, 90.0, 0.0, 0.0 } },
    flat_iron     = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, 0.0, 90.0, 0.0, 0.0 } },
    curl_wand     = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, 0.0, 90.0, 0.0, 0.0 } },
    foil          = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 } },
    cuticle_oil   = { bone = 28422, custom = { 0.0, 0.0, 0.0,   180.0, 0.0, 0.0 },    native = { 0.0, 0.0, -0.02, 0.0, 0.0, 0.0 } },
    steamer       = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, -0.05, 0.0, 0.0, 0.0 } },
    mask_brush    = { bone = 28422, custom = { 0.0, 0.0, 0.0,   0.0, 0.0, 0.0 },      native = { 0.0, 0.0, 0.0, 90.0, 0.0, 0.0 } },
    retail_product = { bone = 28422, custom = { 0.0, 0.0, -0.07, 0.0, 0.0, 0.0 },     native = { 0.0, 0.0, -0.08, 0.0, 0.0, 0.0 } },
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
    pose      = { 'anim@amb@nightclub@lazlow@hi_podium@', 'danceidle_hi_11_buttwiggle_f_laz', 1, -1 },
    portrait  = { 'anim@heists@heist_corona@single_team', 'single_team_loop_boss', 49, -1 },
}

-- Nudges for poses played directly as animations: right, forward, up, heading.
-- Adjust these if a body floats or sinks at your stations.
Config.Pose = {
    hands = { 0.0, 0.0, 0.50, 0.0 },   -- client at the nail table
    work  = { 0.0, 0.0, 0.50, 0.0 },   -- stylist at the nail table
    lie   = { 0.0, 0.0, 0.62, 180.0 }, -- client at the wash basin, head over the bowl
    bed   = { 0.0, 0.0, 0.06, 180.0 }, -- client on a treatment bed, head at the stylist's end; height above the mattress, which is measured
}

Config.SeatScenario = 'PROP_HUMAN_SEAT_CHAIR_MP_PLAYER'
Config.SeatHeight = { chairs = 0.50, waiting = 0.50, desks = 0.50 }

--[[ SHIFT ------------------------------------------------------------------- ]]
Config.Shift = {
    maxClients = 4,                 -- never more than the number of waiting seats
    spawnEvery = { 45, 90 },        -- seconds between walk-ins, before rating and cleanliness
    patienceWaiting = 0.45,         -- points of 100 lost per second in the lounge
    patienceService = 0.10,         -- and in the chair
    walkOutRating = 1.0,            -- stars recorded when someone gives up waiting
    femaleChance = 0.85,
    weights = { cut = 28, dye = 24, nails = 26, lash = 11, facial = 11 },
    addonChance = 0.35,             -- a walk-in also asks for an add-on
    bundleChance = 0.15,            -- or wants a whole bundle
}

Config.Moods = {                    -- first entry whose min is reached
    { id = 'Excited', min = 80 },
    { id = 'Happy',   min = 60 },
    { id = 'Normal',  min = 40 },
    { id = 'Annoyed', min = 20 },
    { id = 'Angry',   min = 0 },
}

--[[ MONEY ------------------------------------------------------------------- ]]
Config.Pay = {
    minShare = 0.60,                -- score 0 pays 60% of the price, score 100 pays 100%
    tipFrom = 75,                   -- lowest score that earns a tip
    tipMax = 0.35,                  -- of the price at score 100 with full patience
    levelTip = 0.03,                -- extra tip per skill level above 1
    customerTips = { 25, 50, 100 }, -- buttons a real player gets after a booking
    finishTip = 0.15,               -- extra tip for a perfect blow-dry, silk press or waves
    maskTip = 0.05,                 -- extra tip for a conditioning mask nobody asked for
}
Config.Grades = { { 'A', 90 }, { 'B', 75 }, { 'C', 60 }, { 'D', 45 }, { 'F', 0 } }

--[[ PRODUCTS: 13 dyes + 12 polishes, 5 uses each --------------------------- ]]
Config.Uses = 5
Config.Dyes = {
    { id = 'black',        code = '1.0', name = 'Black',        rgb = { 24, 21, 22 },    strength = 1.4 },
    { id = 'dark_natural', code = '2N',  name = 'Dark Natural', rgb = { 58, 41, 33 },    strength = 1.1 },
    { id = 'natural',      code = 'N',   name = 'Natural',      rgb = { 112, 79, 54 },   strength = 1.0 },
    { id = 'ash',          code = '.1',  name = 'Ash',          rgb = { 122, 117, 116 }, strength = 1.0 },
    { id = 'violet',       code = '.2',  name = 'Violet',       rgb = { 104, 62, 132 },  strength = 1.0 },
    { id = 'red',          code = '.6',  name = 'Red',          rgb = { 186, 30, 36 },   strength = 1.0 },
    { id = 'dark_red',     code = '3.6', name = 'Dark Red',     rgb = { 98, 24, 28 },    strength = 1.1 },
    { id = 'mahogany',     code = '.5',  name = 'Mahogany',     rgb = { 122, 46, 40 },   strength = 1.0 },
    { id = 'copper',       code = '.4',  name = 'Copper',       rgb = { 190, 92, 40 },   strength = 1.0 },
    { id = 'gold',         code = '.3',  name = 'Gold',         rgb = { 214, 162, 74 },  strength = 1.0 },
    { id = 'silver',       code = '.12', name = 'Silver Toner', rgb = { 190, 192, 200 }, strength = 1.0 },
    { id = 'clear',        code = '0.0', name = 'Clear',        rgb = { 214, 198, 176 }, strength = 0.5 },
    { id = 'lightener',    code = 'B',   name = 'Lightener',    rgb = { 246, 230, 194 }, strength = 1.3 },
}
Config.Polishes = {
    { id = 'classic_red', name = 'Classic Red', rgb = { 196, 22, 38 } },
    { id = 'wine',        name = 'Wine',        rgb = { 104, 20, 40 } },
    { id = 'coral',       name = 'Coral',       rgb = { 244, 108, 92 } },
    { id = 'hot_pink',    name = 'Hot Pink',    rgb = { 236, 36, 122 } },
    { id = 'baby_pink',   name = 'Baby Pink',   rgb = { 244, 172, 196 } },
    { id = 'nude',        name = 'Nude',        rgb = { 214, 166, 140 } },
    { id = 'milk_white',  name = 'Milk White',  rgb = { 244, 238, 230 } },
    { id = 'jet_black',   name = 'Jet Black',   rgb = { 22, 21, 24 } },
    { id = 'navy',        name = 'Navy',        rgb = { 26, 42, 92 } },
    { id = 'violet_pop',  name = 'Violet',      rgb = { 134, 76, 178 } },
    { id = 'sky_blue',    name = 'Sky Blue',    rgb = { 118, 182, 224 } },
    { id = 'mint',        name = 'Mint',        rgb = { 150, 214, 190 } },
}
-- Take-home shelf by the door. Players get `item` in their inventory: add the
-- items to ox_inventory, qb-core or ESX first (see the README). Walk-ins buy too.
Config.Retail = {
    { id = 'shampoo',     name = 'Gloss Shampoo',  rgb = { 36, 128, 122 }, cost = 14, price = 38, item = 'salon_shampoo' },
    { id = 'conditioner', name = 'Repair Mask',    rgb = { 214, 160, 120 }, cost = 16, price = 42, item = 'salon_mask' },
    { id = 'hair_oil',    name = 'Argan Hair Oil', rgb = { 226, 190, 96 }, cost = 20, price = 55, item = 'salon_hair_oil' },
    { id = 'cuticle_serum', name = 'Cuticle Serum', rgb = { 190, 92, 110 }, cost = 9, price = 24, item = 'salon_cuticle_serum' },
    { id = 'lash_serum',  name = 'Lash Serum',     rgb = { 88, 96, 150 }, cost = 24, price = 68, item = 'salon_lash_serum' },
    { id = 'file_kit',    name = 'Nail File Kit',  rgb = { 8, 175, 162 }, cost = 12, price = 32, item = 'salon_file_kit', prop = 'file_kit' },
}
Config.RetailSale = { stylistShare = 0.10, npcChance = 0.35, npcFrom = 75 }  -- a walk-in buys after a score of npcFrom or more

Config.Stock = {
    dyePrice = 45, polishPrice = 25,
    emergencyMultiplier = 2.0,      -- mid-service bottle, straight onto the shelf
    startRack = 1,                  -- spare bottles of each on a new database
    maxOrder = 60,                  -- products per order
    lowAt = 1,                      -- warn staff at this many uses left when the stock room has no spare
    truck = 'benson', courier = 's_m_m_postal_01',
    plate = 'SALON', livery = 0,
    travelTimeout = 120,            -- box is on the kerb after this long, whatever the truck did
}

--[[ HAIR --------------------------------------------------------------------
    Lengths are centimetres measured down from ear level: { left, middle, right }.
    f / m are the hair drawables shown on female and male freemode peds once the
    cut is finished. They use base-game hair; point them at your own hair pack
    for a closer match. `photo` may name a file in web/img/looks/ to replace the
    drawn preview with a screenshot.
--------------------------------------------------------------------------- ]]
Config.Cuts = {
    { id = 'short_bob',  name = 'Short Bob',             size = 'short',  price = 220, len = { 12, 12, 12 }, f = 7,  m = 11 },
    { id = 'daphne',     name = 'Daphne',                size = 'medium', price = 240, len = { 30, 34, 30 }, f = 15, m = 12 },
    { id = 'medium',     name = 'Medium Length',         size = 'medium', price = 230, len = { 26, 26, 26 }, f = 10, m = 8 },
    { id = 'alana',      name = 'Alana',                 size = 'long',   price = 260, len = { 42, 46, 42 }, f = 11, m = 14 },
    { id = 'metsi',      name = 'Metsi',                 size = 'long',   price = 260, len = { 52, 52, 52 }, f = 4,  m = 7 },
    { id = 'fluffy',     name = 'Short Fluffy Ponytail', size = 'short',  price = 250, len = { 8, 18, 8 },   f = 14, m = 15 },
    { id = 'sienna',     name = 'Sienna',                size = 'medium', price = 245, len = { 34, 30, 26 }, f = 2,  m = 9 },
}
Config.Hair = {
    startLength = { 58, 66 },       -- walk-ins arrive with uncut hair in this range
    minLength = 4,
    tolerance = 1.0,                -- cm off target that still scores 100
    pointsPerCm = 9,
    base = { f = 12, m = 2 },       -- short hair worn under the drawn sections while cutting
    metresPerCm = 0.0062,           -- 60 cm of hair reaches the shoulder blades
    natural = { { 38, 28, 24 }, { 74, 50, 36 }, { 112, 74, 48 }, { 156, 104, 62 }, { 150, 72, 38 }, { 196, 158, 104 } },
}

-- Colour Studio: 13 shades. The recipe is the formula shown to the stylist and
-- the target the server grades against.
Config.Shades = {
    { id = 'jet',       name = 'Jet Black',  price = 340, recipe = { black = 3, clear = 1 } },
    { id = 'espresso',  name = 'Espresso',   price = 350, recipe = { dark_natural = 3, ash = 1 } },
    { id = 'mocha',     name = 'Mocha',      price = 370, recipe = { dark_natural = 1, dark_red = 1, gold = 1, clear = 1 } },
    { id = 'chestnut',  name = 'Chestnut',   price = 370, recipe = { natural = 2, mahogany = 1, gold = 1 } },
    { id = 'mahogany',  name = 'Mahogany',   price = 380, recipe = { mahogany = 3, dark_red = 1 } },
    { id = 'copper',    name = 'Copper',     price = 420, recipe = { copper = 3, gold = 1, clear = 1 } },
    { id = 'cherry',    name = 'Cherry',     price = 420, recipe = { red = 3, dark_red = 1 } },
    { id = 'burgundy',  name = 'Burgundy',   price = 420, recipe = { dark_red = 2, violet = 1, red = 1 } },
    { id = 'honey',     name = 'Honey',      price = 400, recipe = { gold = 3, natural = 1, clear = 1 } },
    { id = 'champagne', name = 'Champagne',  price = 440, recipe = { lightener = 2, gold = 1, clear = 1 } },
    { id = 'platinum',  name = 'Platinum',   price = 480, recipe = { lightener = 3, silver = 2 } },
    { id = 'smoke',     name = 'Smoke',      price = 460, recipe = { ash = 2, silver = 2 } },
    { id = 'lilac',     name = 'Lilac',      price = 480, recipe = { violet = 1, silver = 2, lightener = 1 } },
}
Config.Dye = { maxMeasures = 6, strandTests = 3, colourWeight = 0.8, washCells = 12, forgiving = 2.0, pointsPerDelta = 2.2 }

--[[ NAILS -------------------------------------------------------------------
    angle is the file angle that produces each shape.
--------------------------------------------------------------------------- ]]
Config.Shapes = {
    { id = 'square',   name = 'Square',   note = 'Clean, straight edges', angle = 0,  price = 160 },
    { id = 'round',    name = 'Round',    note = 'Soft and natural',      angle = 18, price = 165 },
    { id = 'almond',   name = 'Almond',   note = 'Slender and tapered',   angle = 36, price = 180 },
    { id = 'coffin',   name = 'Coffin',   note = 'Sculpted, flat tips',   angle = 54, price = 190 },
    { id = 'stiletto', name = 'Stiletto', note = 'Sharp and dramatic',    angle = 72, price = 200 },
}
Config.Nails = {
    length = { 12, 22 },            -- mm a client may ask for, measured from the cuticle
    tip = { 24, 30 },               -- mm of a fresh, uncut tip
    minLength = 8,
    lengthTolerance = 1.0, pointsPerMm = 14,
    angleTolerance = 4.0, pointsPerDegree = 4,
    wrongShade = 0.6,               -- multiplies the final score
    holdPrep = 0.8, holdGlue = 0.7, holdPaint = 1.0, holdFile = 1.0, cure = 5.0,  -- seconds
    lift = 0.0065, setback = 0.010, -- metres from the finger joint to the nail bed
    drawDistance = 7.0,
}
Config.NailSteps = {
    { 'Prep the nails',         'Hold left click on each nail with the e-file' },
    { 'Coat with glue',         'Hold left click and brush glue over each nail' },
    { 'Press the tips on',      'Click a tip in the tray, then click a glued nail' },
    { 'Cure under the lamp',    'Hold left click and pull the lamp over both hands' },
    { 'Cut the tips to length', 'Move along a tip to read its length, click to cut there' },
    { 'Grab the shade',         'Walk to the polish wall and take the right bottle' },
    { 'Paint every nail',       'Hold left click and brush each nail' },
    { 'File to shape',          'Scroll to set the file angle, hold left click to file' },
}

Config.Designs = {
    { id = 'none',         name = 'Just polish' },
    { id = 'french',       name = 'French Tip' },
    { id = 'glitter',      name = 'Gold Glitter' },
    { id = 'hearts',       name = 'Love Hearts' },
    { id = 'starry',       name = 'Starry' },
    { id = 'daisies',      name = 'Daisies' },
    { id = 'butterfly',    name = 'Butterfly' },
    { id = 'cherries',     name = 'Cherries' },
    { id = 'smiley',       name = 'Smiley' },
    { id = 'polka',        name = 'Polka Dots' },
    { id = 'leopard',      name = 'Leopard' },
    { id = 'checkerboard', name = 'Checkerboard' },
    { id = 'swirl',        name = 'Swirl' },
}
Config.Kiosk = { plain = 150, design = 250, ownerShare = 0.5, length = 16, secondsPerNail = 0.8 }

--[[ LASH, BROW AND FACIAL ---------------------------------------------------
    Brow points are millimetres from the bridge of the nose: { out, up } for the
    head, arch and tail. The other side is always the mirror image.
--------------------------------------------------------------------------- ]]
Config.Brows = {
    { id = 'soft',     name = 'Soft and natural', price = 160, points = { { 13, 24 }, { 35, 30 }, { 52, 24 } } },
    { id = 'arched',   name = 'High arch',        price = 180, points = { { 13, 23 }, { 37, 34 }, { 53, 24 } } },
    { id = 'straight', name = 'Straight',         price = 170, points = { { 12, 26 }, { 34, 28 }, { 53, 25 } } },
}
-- GTA eyebrow overlay each shape leaves on a real player
Config.BrowOverlay = { soft = 1, arched = 6, straight = 12 }
Config.Lash = {
    tolerance = 1.2, pointsPerMm = 12,             -- each brow point
    symmetryTolerance = 1.0, symmetryPerMm = 14,   -- left against right
    liftTolerance = 4, liftPer = 3,                -- percent off the middle of the curl gauge
    mmToMetre = 0.00105, forward = 0.095,          -- size of the face guide, and how far it sits off the head bone
}
Config.Facials = {
    { id = 'glow', name = 'Express glow',  price = 170 },
    { id = 'deep', name = 'Deep cleanse',  price = 210 },
    { id = 'calm', name = 'Calm and cool', price = 190 },
}
Config.FacialSteps = {
    { id = 'steam',      name = 'Open the pores',  hint = 'Hold left click and keep the steam moving. It gets too hot in one place', tool = 'steamer' },
    { id = 'cleanse',    name = 'Cleanse',         hint = 'Hold left click and make small circles over each area', tool = 'mask_brush' },
    { id = 'mask',       name = 'Brush on the mask', hint = 'Hold left click and cover the whole face', tool = 'mask_brush' },
    { id = 'peel',       name = 'Peel it off',     hint = 'Hold left click at the chin and pull up at a steady pace' },
    { id = 'moisturise', name = 'Moisturise',      hint = 'Hold left click and smooth it in', tool = false },
}
-- What a real player gets from a facial. nz-salon:boost is also triggered on
-- their client with the minutes, for your own HUD or stress script.
Config.FacialBoost = { minutes = 10, heal = 40, stress = 25, moodForWalkIns = 25 }

--[[ ADD-ONS, BUNDLES, LOYALTY ----------------------------------------------- ]]
Config.Addons = {
    { id = 'mask',   kind = 'dye',   name = 'Conditioning mask', price = 35 },
    { id = 'foils',  kind = 'dye',   name = 'Foil highlights',   price = 95 },
    { id = 'finish', kind = 'cut',   name = 'Styled finish',     price = 40 },
    { id = 'oil',    kind = 'nails', name = 'Cuticle oil',       price = 15 },
}
Config.Finishes = {
    { id = 'blowdry', name = 'Blow-dry',    note = 'Round brush, soft volume', tool = 'blow_dryer' },
    { id = 'silk',    name = 'Silk press',  note = 'Flat iron, mirror shine',  tool = 'flat_iron' },
    { id = 'waves',   name = 'Loose waves', note = 'Curling wand, movement',   tool = 'curl_wand' },
}
Config.Foils = 8
Config.Bundles = {
    { id = 'new_look', name = 'New look',      kinds = { 'cut', 'dye' },                    off = 0.10 },
    { id = 'glow_up',  name = 'Glow up',       kinds = { 'facial', 'lash' },                off = 0.10 },
    { id = 'polished', name = 'Polished',      kinds = { 'nails', 'lash' },                 off = 0.10 },
    { id = 'full_day', name = 'The full day',  kinds = { 'cut', 'dye', 'nails', 'facial' }, off = 0.15 },
}
Config.OwnVisit = { name = 'Your visit', off = 0.10 }  -- two or more services put together by the customer
Config.Loyalty = { every = 5, off = 0.20 }  -- every 5th visit costs 20% less

Config.Gallery = { keep = 60, perPage = 6, revealMinutes = 10, maxBytes = 90000 }

--[[ STAFF ------------------------------------------------------------------- ]]
Config.Staff = {
    minPercent = 10, maxPercent = 90,
    noteLength = 300,
    maxLevel = 10, xpBase = 100,    -- level n needs xpBase * (n-1)^2
    xpPerService = 40,              -- at score 100
    levelSpeed = 0.04,              -- tool speed per level above 1
    portraitMaxBytes = 120000,
}

Config.Mess = { perPile = 2.5, maxPiles = 40, cleanGap = 350 }  -- % per pile, ms between piles

-- Shortest believable time per stage, in seconds. Faster submissions are refused.
Config.MinTime = {
    nails = { 4, 4, 5, 4, 3, 1, 5, 5 },
    cut = 4,
    wash = 3, paint = 4, mask = 2, finish = 4, oil = 2,
    lash = { 5, 2, 3 }, facial = { 4, 4, 4, 2, 3 },
}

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
Config.Quotes = {
    'I have a wedding on Saturday.', 'First date tonight, no pressure.', 'New job, new me.',
    'My sister swears by this place.', 'I saw this look online and had to have it.', 'Just treating myself today.',
}
