Config = {}

Config.Debug = false
Config.Framework = 'auto'          -- 'auto' | 'qbx' | 'qb' | 'esx' | 'standalone'
Config.AutoInstallSQL = true       -- creates the tables from sql/install.sql on start
Config.AdminAce = 'nzsalon.admin'  -- add_ace group.admin nzsalon.admin allow

Config.Brand = {
    name = 'NZ Salon',
    tagline = 'Hair, colour, nails',
    kiosk = 'Nail Art Studio',
}

Config.Blip = { enabled = true, sprite = 71, colour = 30, scale = 0.8 }

-- Default keys. Players can rebind them in GTA settings > Key Bindings > FiveM.
Config.Keys = { use = 'E', alt = 'G', back = 'F' }

--[[ LAYOUT ------------------------------------------------------------------
    Every station in the salon as { x, y, z, w = heading }; z is floor height.

    The defaults lay the stations out on open tarmac at LSIA, so every feature
    can be tried before an interior is chosen. They are NOT the coordinates of
    an MLO. Stand in your interior and run /salonsetup to place each station;
    it saves to the database, which then replaces this table. /salonexport
    prints a finished block you can paste back here.
--------------------------------------------------------------------------- ]]
local ox, oy, oz = -1336.0, -3044.0, 12.94
local function at(x, y, h, z) return { x = ox + x, y = oy + y, z = oz + (z or 0.0), w = (h or 0.0) + 0.0 } end

Config.Layout = {
    door         = at(0.0, 0.0, 0.0, 1.55),             -- centre of the hanging sign (eye height)
    reception    = at(0.0, 5.0, 180.0),                 -- where people stand to use the desk
    chairs       = { at(-6.0, 4.0, 90.0), at(-6.0, 6.5, 90.0), at(-6.0, 9.0, 90.0) },
    basins       = { at(-6.0, 13.0, 90.0), at(-6.0, 15.5, 90.0) },
    desks        = { at(6.0, 10.0, 270.0), at(6.0, 13.0, 270.0) },  -- centre of the nail table, facing the client
    colourShelf  = at(-2.0, 16.0, 180.0),               -- front face of the dye shelf
    polishWall   = at(2.0, 16.0, 180.0),                -- front face of the polish shelf
    rack         = at(-2.5, 20.0, 180.0),
    bin          = at(0.0, 20.0, 180.0),
    dock         = at(2.5, 20.0, 180.0),                -- vacuum charging dock
    waiting      = { at(5.0, 2.0, 90.0), at(5.0, 3.2, 90.0), at(5.0, 4.4, 90.0), at(5.0, 5.6, 90.0) },
    kiosk        = at(4.0, 16.5, 180.0),
    dropBox      = at(2.0, -3.0, 0.0),                  -- kerb, outside the door
    clientSpawn  = at(-16.0, -6.0, 270.0),
    clientExit   = at(16.0, -6.0, 90.0),
    truckSpawn   = at(-70.0, -12.0, 270.0),
    truckStop    = at(-2.0, -10.0, 270.0),
    truckExit    = at(80.0, -12.0, 270.0),
}

-- Set a piece to false if your MLO already has it built in, e.g. styling_chair = false.
-- Names: styling_chair, basin, nail_desk, nail_chair, reception, rack, bin, dock,
-- kiosk, lounge_seat, colour_shelf, polish_shelf.
Config.Furniture = {}

Config.Radius = { props = 45.0, salon = 30.0, draw = 14.0, use = 1.6 }

--[[ PROPS -------------------------------------------------------------------
    model    : custom prop in stream/. Coloured props have one model per colour,
               numbered from 00 in the order of Config.Dyes, Polishes or Hair.natural
    fallback : native models tried in order until one exists on the client
    Run /salonprops in game to see which model each entry resolves to.
--------------------------------------------------------------------------- ]]
Config.Props = {
    door_sign      = { model = 'nz_salon_sign' },       -- drawn with a texture when the prop is missing
    styling_chair  = { model = 'nz_salon_chair',        fallback = { 'v_serv_bs_barbchair5', 'v_serv_bs_barbchair', 'prop_off_chair_01' } },
    basin          = { model = 'nz_salon_basin',        fallback = { 'v_serv_bs_barbchair3', 'v_serv_bs_barbchair', 'prop_off_chair_01' } },
    nail_desk      = { model = 'nz_salon_nail_desk',    fallback = { 'prop_table_04', 'prop_table_03' } },
    nail_chair     = { model = 'nz_salon_stool',        fallback = { 'prop_off_chair_01', 'prop_chair_01a' } },
    reception      = { model = 'nz_salon_reception',    fallback = { 'prop_table_04', 'prop_table_03' } },
    colour_shelf   = { model = 'nz_salon_shelf' },      -- fallback bottles hang at the same heights
    polish_shelf   = { model = 'nz_salon_shelf' },
    rack           = { model = 'nz_salon_rack',         fallback = { 'prop_shelves_02', 'prop_shelves_01', 'prop_toolchest_05' } },
    bin            = { model = 'nz_salon_bin',          fallback = { 'prop_cs_bin_02', 'prop_bin_10a' } },
    dock           = { model = 'nz_salon_vac_dock' },
    kiosk          = { model = 'nz_salon_kiosk',        fallback = { 'prop_atm_01' } },
    lounge_seat    = { model = 'nz_salon_lounge',       fallback = { 'prop_off_chair_01', 'prop_chair_01a' } },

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
    portrait  = { 'anim@heists@heist_corona@single_team', 'single_team_loop_boss', 49, -1 },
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

--[[ SHIFT ------------------------------------------------------------------- ]]
Config.Shift = {
    maxClients = 4,                 -- never more than the number of waiting seats
    spawnEvery = { 45, 90 },        -- seconds between walk-ins, before rating and cleanliness
    patienceWaiting = 0.45,         -- points of 100 lost per second in the lounge
    patienceService = 0.10,         -- and in the chair
    walkOutRating = 1.0,            -- stars recorded when someone gives up waiting
    femaleChance = 0.85,
    weights = { cut = 35, dye = 30, nails = 35 },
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
Config.Stock = {
    dyePrice = 45, polishPrice = 25,
    emergencyMultiplier = 2.0,      -- mid-service bottle, straight onto the shelf
    startRack = 1,                  -- spare bottles of each on a new database
    maxOrder = 60,                  -- bottles per order
    truck = 'benson', courier = 's_m_m_postal_01',
    plate = 'NZSALON', livery = 0,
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
    wash = 3, paint = 4,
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
