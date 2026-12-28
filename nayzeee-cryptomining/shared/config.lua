--[[
    nayzeee-cryptomining - configuration
    Everything a server owner tunes lives here. Hardware is in shared/catalog.lua,
    model sizes and mount seats are in shared/props.lua.
]]

Config = {}

Config.Debug = false
Config.LogDays = 14            -- how long the activity log of a facility is kept

-- ── Framework, inventory, target ────────────────────────────────────────────
-- 'auto' picks whatever is running. Set a value to force it.
Config.Framework = 'auto'       -- auto | qbx | qb | esx
Config.Inventory = 'auto'       -- auto | ox | framework
Config.Target    = 'auto'       -- auto | ox | qb | none   (none = [E] prompts)

Config.LoadWait = 5000          -- ms a request waits for a character that is just loading

Config.Money = {
    account = 'bank',           -- account used for buying, bills and coin sales
    fallback = 'cash',          -- used for purchases when the first account is short (false = off)
}

-- ── Admin ───────────────────────────────────────────────────────────────────
Config.Admin = {
    command = 'gridadmin',
    ace = 'nayzeee-cryptomining.admin',  -- add_ace group.admin nayzeee-cryptomining.admin allow
    groups = { 'god', 'admin', 'superadmin' },  -- framework groups that also count
}

-- Step by step help for new owners: on the screen, on the laptop, and the next thing to use glows
Config.Guide = { enabled = true, command = 'mininghelp' }

-- ── Interiors (companion map resource) ──────────────────────────────────────
-- Shells are spawned per player at `origin`; every facility has its own routing bucket.
-- All positions below are relative to the shell origin (floor centre).
Config.Interior = {
    origin = { x = 1200.0, y = 2700.0, z = -100.0 },     -- under the desert. Never below the sea: the game would let players swim in the room
    bucketBase = 48000,                                   -- facility id is added to this
}

-- rows      = rack circuits, counted from the left wall (floor letters A, B, C ...)
-- panels    = where a breaker panel hangs: x, y of the wall behind it
-- blocked   = floor that has to stay free: centre x, y, width, depth
-- cameras   = CCTV corners: x, y, z and the point they look at
-- clad      = wall cladding: how high it goes and how far it sticks out
-- solid     = things that stand in the shell itself: centre x, y, width, depth
-- avoid     = columns, boxes and pipes on each wall: position, half width, and from / to which height
-- high      = things that hang low over the floor: centre x, y, width, depth, and their underside
-- decor     = models of the game that make the room look used: model, x and y of its middle,
--             heading, true = may stand at the desk. The script measures every model and moves it until nothing touches a wall,
--             a column or your equipment. What does not fit is left out.
Config.Shells = {
    compact = {
        label = 'Compact Mining Room', minTier = 1,
        model = 'nz_shell_compact',                       -- from nayzeee-cryptomining-shells
        size = { w = 9.0, d = 7.0, h = 2.80 },            -- usable room: width x, depth y, height
        door = { x = 0.0, y = -3.0, z = 0.0, h = 0.0 },   -- where you stand after entering
        laptop = { x = 4.03, y = 0.6, z = 0.90, h = 270.0 },
        seat = { x = 3.23, y = 0.6 },                     -- where you stand to use the laptop
        rows = 2, panels = { { -3.0, 3.5 } },
        blocked = {
            { 0.0, -2.60, 1.80, 1.80 },                   -- door
            { 3.88, 0.6, 2.10, 1.80 },                    -- bench
            { -3.0, 3.38, 0.70, 0.24 },                   -- breaker panel
        },
        cameras = { { -4.2, -3.2, 2.7, 1.5, 1.2, 0.6 }, { 4.2, 3.2, 2.7, -1.5, -1.0, 0.6 } },
        clad = { 1.27, 0.045 }, solid = { { 4.08, 0.6, 0.75, 1.70 } },
        avoid = { n = { { -4.39, 0.13 }, { -3, 0.5 }, { 4.39, 0.13 } },
            s = { { -4.39, 0.13 }, { 0, 1.2 }, { 4.39, 0.13 } },
            e = { { 0.6, 0.95, 0, 1.6 } }, w = { { -2.62, 0.13, 1.42, 9 }, { 2.62, 0.13, 1.42, 9 } } },
        decor = {
            { 'prop_fire_exting_1a', 4.20, 3.25, 200.0 }, { 'prop_toolchest_01', 4.05, 2.55, 270.0 }, { 'v_corp_offchair', 3.30, 0.55, 285.0, true },
            { 'prop_cardbordbox_03a', -4.15, -3.15, 15.0 },
        },
    },
    industrial = {
        label = 'Industrial Mining Facility', minTier = 1,
        model = 'nz_shell_industrial',
        size = { w = 18.0, d = 13.0, h = 4.60 },
        door = { x = 0.0, y = -6.0, z = 0.0, h = 0.0 },
        laptop = { x = 8.53, y = 0.0, z = 0.90, h = 270.0 },
        seat = { x = 7.73, y = 0.0 },
        rows = 3, panels = { { -6.0, 6.5 } },
        blocked = {
            { 0.0, -5.60, 1.80, 1.80 },
            { 8.38, 0.0, 2.10, 1.80 },
            { -6.0, 6.38, 0.70, 0.24 },
        },
        cameras = { { -8.7, -6.2, 4.2, 2.5, 2.0, 0.6 }, { 8.7, 6.2, 4.2, -2.5, -2.0, 0.6 }, { -8.7, 6.2, 4.2, 2.0, -2.0, 0.6 } },
        clad = { 1.27, 0.045 }, solid = { { 8.58, 0.0, 0.75, 1.70 } },
        avoid = { n = { { -8.89, 0.13 }, { -6, 0.5 }, { -3, 0.13 }, { 0, 0.13 }, { 3, 0.13 }, { 6, 0.13 }, { 8.89, 0.13 } },
            s = { { -8.89, 0.13 }, { -6, 0.13 }, { -3, 0.13 }, { 0, 1.2 }, { 3, 0.13 }, { 6, 0.13 }, { 8.89, 0.13 } },
            e = { { 0, 0.95, 0, 1.6 } }, w = { { -4.88, 0.13, 1.42, 9 }, { -1.62, 0.13, 1.42, 9 }, { 1.62, 0.13, 1.42, 9 }, { 4.88, 0.13, 1.42, 9 } } },
        decor = {
            { 'prop_fire_exting_1a', 8.45, 6.10, 200.0 }, { 'prop_toolchest_03', 8.55, 2.20, 270.0 }, { 'v_corp_offchair', 7.80, -0.10, 285.0, true },
            { 'prop_pallettruck_01', -8.10, -5.30, 20.0 }, { 'prop_boxpile_07d', -8.0, -3.6, 90.0 }, { 'prop_cablespool_04', 8.2, -4.9, 10.0 },
            { 'prop_gascyl_01a', 8.55, 3.45, 0.0 }, { 'prop_tool_bench02', 8.45, -2.70, 270.0 },
        },
    },
    mega = {
        label = 'Tier 3 Warehouse', minTier = 3,
        model = 'nz_shell_mega',
        size = { w = 36.0, d = 24.0, h = 6.40 },
        door = { x = 0.0, y = -11.0, z = 0.0, h = 0.0 },
        laptop = { x = 17.53, y = -9.0, z = 0.90, h = 270.0 },
        seat = { x = 16.73, y = -9.0 },
        rows = 6, panels = { { -9.0, 12.0 }, { 9.0, 12.0 } },
        blocked = {
            { 0.0, -10.60, 1.80, 1.80 },                  -- door
            { 14.70, -9.10, 6.80, 5.90 },                 -- control room
            { 13.25, -5.55, 1.60, 1.20 },                 -- its doorway
            { 0.0, 11.0, 5.80, 2.00 },                    -- loading gate
            { -9.0, 11.55, 1.10, 0.90 }, { 9.0, 11.55, 1.10, 0.90 },
        },
        cameras = { { -17.6, -11.6, 5.8, 0.0, 2.0, 0.6 }, { 17.6, 11.6, 5.8, 0.0, -2.0, 0.6 }, { -17.6, 11.6, 5.8, 0.0, -2.0, 0.6 }, { 11.7, -11.7, 2.9, 17.0, -8.0, 0.8 } },
        clad = { 2.49, 0.045 }, solid = { { 17.58, -9.0, 0.75, 1.70 }, { 11.4, -9.1, 0.16, 5.8 }, { 12.0, -6.2, 1.3, 0.16 }, { 15.95, -6.2, 4.2, 0.16 }, { 15.56, -11.46, 2.05, 1.05 }, { -2.75, 11.45, 0.2, 0.2 }, { 2.75, 11.45, 0.2, 0.2 }, { 0.0, 11.85, 5.2, 0.5 } },
        avoid = { n = { { -17.89, 0.13 }, { -14, 0.13 }, { -10, 0.13 }, { -9, 0.5 }, { -6, 0.13 }, { -2, 0.13 }, { 0, 2.9 }, { 2, 0.13 }, { 6, 0.13 }, { 9, 0.5 }, { 10, 0.13 }, { 14, 0.13 }, { 17.89, 0.13 } },
            s = { { -17.89, 0.13 }, { -14, 0.13 }, { -10, 0.13 }, { -6, 0.13 }, { -2, 0.13 }, { 0, 1.2 }, { 2, 0.13 }, { 6, 0.13 }, { 10, 0.13 }, { 11.4, 0.12 }, { 14, 0.13 }, { 15.56, 1.05, 0, 2.1 }, { 17.89, 0.13 } },
            e = { { -9, 0.95, 0, 1.6 }, { -6.2, 0.12 } }, w = { { -9, 0.13, 2.64, 9 }, { -7.6, 0.5, 2.5, 9 }, { -6.43, 0.13, 2.64, 9 }, { -3.86, 0.13, 2.64, 9 }, { -3.6, 0.5, 2.5, 9 }, { -1.29, 0.13, 2.64, 9 }, { 0.4, 0.5, 2.5, 9 }, { 1.29, 0.13, 2.64, 9 }, { 3.86, 0.13, 2.64, 9 }, { 4.4, 0.5, 2.5, 9 }, { 6.43, 0.13, 2.64, 9 }, { 9, 0.13, 2.64, 9 } } },
        high = { { -17.7, -1.6, 0.8, 13.2, 2.5 } },
        decor = {
            { 'prop_fire_exting_1a', -14.6, 11.70, 180.0 }, { 'prop_fire_exting_1a', 1.35, -11.70, 0.0 }, { 'v_corp_offchair', 16.80, -9.10, 285.0, true },
            { 'prop_pallettruck_02', 4.3, 10.6, 150.0 }, { 'prop_boxpile_07d', 4.5, 9.0, 0.0 }, { 'prop_cratepile_07a', -4.6, 10.6, 0.0 },
            { 'prop_cablespool_01a', -17.0, -10.9, 0.0 }, { 'prop_cablespool_04', -15.8, -11.1, 40.0 }, { 'prop_toolchest_03', 17.4, -4.9, 270.0 },
            { 'prop_tool_bench02', 17.35, -3.2, 270.0 }, { 'prop_gascyl_01a', 17.6, -1.6, 0.0 }, { 'prop_barrel_02a', -17.4, 9.6, 0.0 },
            { 'prop_worklight_03b', 6.4, 11.3, 190.0 }, { 'v_corp_offshelf', 12.1, -11.6, 180.0 },
        },
    },
}

-- What the room looks like while somebody is inside. The modifiers switch off sunlight and sky, so
-- nothing of the outside can shine through.
Config.Room = {
    lit = 'int_extlight_none', dark = 'int_extlight_none_dark', strength = 1.0,
    stopWeather = true,             -- no rain and no thunder inside
}

-- Models of the game that stand in when a prop of this script is not streamed (or you removed it)
Config.Fallback = {
    nz_breaker_box = 'prop_elecbox_10', nz_repair_bench = 'prop_tool_bench02', nz_tool_chest = 'prop_toolchest_03', nz_parts_crate = 'prop_box_wood04a',
    nz_ups_bank = 'prop_elecbox_02a', nz_ups_bank_on = 'prop_elecbox_02a', nz_solar_inverter = 'prop_elecbox_01a', nz_solar_inverter_on = 'prop_elecbox_01a',
    nz_dry_cooler = 'prop_aircon_m_01', nz_dry_cooler_on = 'prop_aircon_m_01', nz_exhaust_fan = 'prop_wall_vent_01', nz_exhaust_fan_on = 'prop_wall_vent_01',
    nz_co2_canister = 'prop_gascyl_01a', nz_diag_tablet = 'prop_cs_tablet', nz_air_can = 'prop_cs_spray_can', nz_prop_screwdriver = 'prop_tool_screwdvr01',
    nz_control_laptop = 'prop_laptop_01a', nz_generator_3kw = 'prop_generator_01a', nz_generator_7kw = 'prop_generator_03b', nz_generator_12kw = 'prop_generator_03b',
    nz_aircon_portable = 'prop_aircon_s_03a', nz_aircon_portable_on = 'prop_aircon_s_03a', nz_aircon_industrial = 'prop_aircon_m_01', nz_aircon_industrial_on = 'prop_aircon_m_01',
    nz_beacon_off = 'prop_warninglight_01', nz_beacon_green = 'prop_warninglight_01', nz_beacon_amber = 'prop_warninglight_01', nz_beacon_red = 'prop_warninglight_01',
    nz_thermal_wand = 'prop_cs_tablet', nz_multimeter = 'prop_cs_tablet',
}

-- ── Distances checked by the server (metres) ────────────────────────────────
Config.Distance = {
    entranceRadius = { 2.0, 15.0 }, -- smallest and largest zone the sphere tool allows for a single facility
    entrance = 6.0,             -- from the configured door position, along the ground
    entranceHeight = 5.0,       -- and up or down
    retries = 6,                -- looks again this often (250 ms apart) before an entrance or exit is refused
    exit = 4.0,
    panel = 2.6,
    laptop = 2.6,
    equipment = 3.6,
    place = 7.0,
    invite = 10.0,              -- a new crew member has to stand this close to the entrance (or be inside)
}

-- ── Request limits (per player) ─────────────────────────────────────────────
-- Every client request is counted. Each callback also has its own limit in the server files.
Config.Limits = {
    burst = 30,                 -- requests allowed ...
    window = 5000,              -- ... in this many milliseconds, all callbacks together
    strikes = 25,               -- rejected requests before the player is logged as suspicious
    kick = false,               -- true = also drop the player at that point
}

-- ── Facility tiers and infrastructure ───────────────────────────────────────
Config.MaxTier = 5
-- racks a facility may hold per tier (racks that already stand stay where they are)
Config.TierRacks = { 6, 14, 26, 44, 60 }
Config.ShellPrice = { industrial = 160000, mega = 650000 } -- moving an existing facility into a larger building
Config.TierPrice = { [2] = 45000, [3] = 110000, [4] = 240000, [5] = 480000 }

-- An infrastructure level can never be higher than the facility tier.
Config.Infrastructure = {
    power      = { label = 'Power',      icon = 'bolt',          price = 9000, desc = 'Breaker capacity' },
    cooling    = { label = 'Cooling',    icon = 'snowflake',     price = 7500, desc = 'Built-in heat extraction' },
    workbench  = { label = 'Workbench',  icon = 'wrench',        price = 5000, desc = 'Faster assembly' },
    network    = { label = 'Network',    icon = 'network-wired', price = 8000, desc = 'Better hashrate' },
    storage    = { label = 'Storage',    icon = 'boxes-stacked', price = 4500, desc = 'More component space' },
    security   = { label = 'Security',   icon = 'shield-halved', price = 6000, desc = 'More crew seats' },
    automation = { label = 'Automation', icon = 'robot',         price = 9500, desc = 'Less wear, automatic protection' },
}
Config.InfraOrder = { 'power', 'cooling', 'workbench', 'network', 'storage', 'security', 'automation' }
Config.UpgradeFactor = 1.9      -- price x factor ^ (level - 1)

Config.Levels = {               -- value per level 1..5
    power      = { 4.0, 9.0, 18.0, 32.0, 52.0 },      -- kW the breaker allows from the grid
    cooling    = { 2.0, 5.0, 10.0, 18.0, 30.0 },      -- kW of heat removed
    workbench  = { 1.0, 0.88, 0.76, 0.64, 0.52 },     -- assembly time multiplier
    network    = { 1.0, 1.02, 1.04, 1.07, 1.10 },     -- hashrate multiplier
    storage    = { 40, 80, 140, 220, 320 },           -- components
    security   = { 2, 4, 6, 10, 15 },                 -- crew members
    automation = { 1.0, 0.92, 0.84, 0.76, 0.68 },     -- wear multiplier
}
Config.AutoEcoLevel = 2         -- automation level that drops rigs to Eco instead of letting them overheat
Config.AutoRestartLevel = 3     -- automation level that restarts rigs after the bill is paid or the breaker is reset

-- ── Placement ───────────────────────────────────────────────────────────────
Config.Placement = {
    grid = 0.10,                -- snap size (hold CTRL for free placement)
    rotateSnap = 15.0,
    rotateFree = 2.5,
    wall = 0.16,                -- gap to the walls: clears the steel columns
    gap = 0.03,                 -- gap between equipment
    maxStack = 3,
    maxEquipment = 90,          -- per facility
}

-- ── Assembly ────────────────────────────────────────────────────────────────
Config.Bench = {
    seconds = { mobo = 5.0, cpu = 3.5, ram = 3.0, m2 = 3.0, psu = 4.0, cooling = 4.0, gpu = 2.6 },
    screwSeconds = 1.3,         -- per screw
    actionSeconds = 0.9,        -- opening or closing the socket latch and the memory clips
    coolerSeconds = 2.0,        -- putting the processor cooler on
    pasteSeconds = 1.8,         -- thermal paste on the processor
    riserSeconds = 0.8,         -- plugging a riser in
    plugSeconds = 0.7,          -- plugging the power cable of a card in
    minCondition = 5.0,         -- parts below this will not pass the first boot check
    screwdriver = {             -- the prop that turns the screws, and what other players see you doing
        model = 'nz_prop_screwdriver',
        dict = 'mini@repair', anim = 'fixing_a_ped',
    },
}

-- ── Simulation ──────────────────────────────────────────────────────────────
Config.Sim = {
    tick = 60,                  -- seconds between simulation steps
    maxStep = 300,              -- a late step never counts for more than this
    ambient = 21.0,             -- °C
    degreesPerKw = 7.0,         -- room warms this much per kW of heat that is not removed (compact room)
    industrialFactor = 0.55,    -- a big hall warms up slower
    megaFactor = 0.30,
    inertia = 0.30,             -- share of the temperature difference covered per minute
    warn = 38.0,                -- amber status, extra wear above this
    throttle = 45.0,            -- hashrate drops above this
    fault = 58.0,               -- rigs shut down
    baseDraw = 0.15,            -- kW used by lights, laptop and network
}

-- Bands on the Cooling page. Hot starts at `warn`, critical at `throttle`.
Config.Sim.warm = 30.0
Config.Sim.historyPoints = 120  -- samples kept for the charts (one per simulation step)

-- Server-wide multipliers, also in the Server economy panel
Config.Balance = {
    output = 1.0,               -- coins mined
    wear = 1.0,                 -- wear of all hardware
    heat = 1.0,                 -- how much missing cooling warms the room
}

Config.Profiles = {
    eco         = { label = 'Eco',         hash = 0.82, watts = 0.68, wear = 0.60 },
    balanced    = { label = 'Balanced',    hash = 1.00, watts = 1.00, wear = 1.00 },
    performance = { label = 'Performance', hash = 1.14, watts = 1.32, wear = 1.85 },
    custom      = { label = 'Custom',      hash = 1.00, watts = 1.00, wear = 1.00 },   -- uses the clocks, voltage and fans set for the rig
}
Config.ProfileOrder = { 'eco', 'balanced', 'performance', 'custom' }

Config.Wear = {                 -- percent of condition per running hour at Balanced and normal temperature
    gpu = 0.45, psu = 0.20, cooling = 0.22, aircon = 0.20, exhaust = 0.20, drycooler = 0.18, ups = 0.08, solar = 0.05, mobo = 0.10, cpu = 0.10, ram = 0.06, m2 = 0.12, generator = 0.18,
    hot = 2.5,                  -- multiplier when the room is above Config.Sim.warn
}

-- ── Breaker panel ───────────────────────────────────────────────────────────
-- Every facility starts dark: the main lever has to be thrown at the panel once. Each circuit has
-- its own breaker. One that is overloaded drops alone and has to be reset at the panel.
Config.Circuits = {
    rowShare = { [2] = 0.80, [3] = 0.62, [6] = 0.40 },   -- what one rack row may draw, as a share of the total supply
    hvacShare = 0.50, hvacMin = 2.5,                     -- the same for coolers and fans, and the smallest rating in kW
    lighting = 0.10, aux = 0.05,                         -- kW
}

-- ── Parts: silicon, thermal paste, dust, wiring ─────────────────────────────
Config.Silicon = {
    hash = 0.050, watts = 0.055, therm = 0.09,           -- spread of one step of quality
    clock = 10.0, clockSpread = 4.0,                     -- overclocking headroom in percent
    golden = 2.05,                                       -- quality from which a chip counts as golden (about 1 in 50)
    goldenHash = 0.035, goldenWatts = 0.05, goldenClock = 6.0,
}
Config.Care = {
    paste = 0.55,                   -- percent dried out per running hour at normal temperature
    pasteHeat = 0.55,               -- how much hotter fully dried paste makes a card
    dust = 1.6,                     -- percent per running hour with fans at 70%
    dustAir = 0.50,                 -- airflow lost at 100% dust
    faults = 0.010,                 -- chance per hour that a worn part (below 60%) develops a fault, grows as it wears
    repairGain = 22, repairLoss = 6, -- condition won by a repair, and how much lower the ceiling gets each time
}
Config.Wiring = {                   -- watts per card the riser and cable set is made for
    riser = { basic = 300, shielded = 480 }, cable = { daisy = 300, dedicated = 520 },
    wear = 1.4,                     -- percent per hour at full load, four times as much when overloaded
}

-- ── Tuning ──────────────────────────────────────────────────────────────────
Config.Tuning = {
    core = { -20, 25 }, mem = { -20, 30 }, volt = { 80, 115 }, fan = { 30, 100 },
    -- how much of the hashrate follows the core and the memory clock
    weight = { CDR = { 0.85, 0.10 }, VNT = { 0.55, 0.40 }, MRD = { 0.35, 0.60 }, ATH = { 0.20, 0.75 } },
    curve = { 40, 65, 100 },        -- fan speed in percent at 45, 65 and 85 degrees
    throttle = 84.0, limit = 97.0,  -- card temperature at which it slows down, and at which it stops
    crash = 0.030,                  -- chance per hour for each percent beyond the stable range
}

-- ── Electricity market, own power, fire ─────────────────────────────────────
Config.Tariff = {
    enabled = true,
    -- in-game hours from .. to (exclusive), price factor
    bands = { { 'night', 22, 6, 0.62 }, { 'day', 6, 17, 1.00 }, { 'peak', 17, 22, 1.55 } },
    demand = 0.12,                  -- random move of the price with the demand
}
--- In-game hour on the server. Uses the clock of the weather script when there is one.
function Config.GetHour()
    local ok, h = pcall(function()
        local t = GlobalState and GlobalState.currentTime
        if type(t) == 'table' and t.hour then return t.hour end
        if GetResourceState('qb-weathersync') == 'started' then return (exports['qb-weathersync']:getTime()) end
    end)
    if ok and tonumber(h) then return math.floor(tonumber(h)) % 24 end
    return math.floor(os.time() / 120) % 24 -- 48 minutes a day, like the game
end
Config.GridEvents = {               -- trouble in the city grid, the same for everybody
    chance = 0.035,                 -- per hour
    minutes = { 4, 14 },
    level = { 0.0, 0.5 },           -- what is left of the grid supply
}
Config.Fuel = {
    enabled = true,                 -- false = generators never run dry and are billed with Config.Billing.generatorFactor
    litresPerKwh = 0.32,
    can = 20.0,                     -- litres in a jerry can
    warn = 0.20,
}
Config.Fire = {
    enabled = true,
    build = 26,                     -- percent of risk per minute at critical heat or with burning cables
    cool = 12,                      -- percent lost per minute otherwise
    damage = 1.1,                   -- condition lost per second in the burning rack
    seconds = 110,                  -- burns out by itself after this
    suppression = 9,                -- seconds until an automatic canister opens
}

-- ── Coins and pools (all fictional) ─────────────────────────────────────────
-- The key is what the database stores and must not change; `ticker` is what players see.
-- yield = coins per 1 000 MH/s per hour. With the default numbers every coin is worth the
-- same per MH/s at its base price, so the best coin is the one your cards mine fastest,
-- shifted by whatever the market is doing.
Config.Coins = {
    CDR = { ticker = 'CDN', name = 'Cinder',   price = 12.0,   yield = 208.0, min = 5.0,   max = 34.0,   swing = 0.045 },
    VNT = { ticker = 'VNT', name = 'Vanta',    price = 85.0,   yield = 29.4,  min = 34.0,  max = 230.0,  swing = 0.035 },
    MRD = { ticker = 'MRD', name = 'Meridian', price = 340.0,  yield = 7.35,  min = 150.0, max = 820.0,  swing = 0.028 },
    ATH = { ticker = 'AET', name = 'Aether',   price = 1250.0, yield = 2.0,   min = 610.0, max = 2900.0, swing = 0.022 },
}
Config.CoinOrder = { 'CDR', 'VNT', 'MRD', 'ATH' }

Config.Pools = {
    -- fee: share kept by the pool. luck: chance per payout step for `bonus` extra. steady pools have none.
    harbor  = { label = 'Harbor Pool',  fee = 0.010, luck = 0.0,  bonus = 0.0, desc = 'Lowest fee, steady payouts' },
    summit  = { label = 'Summit Pool',  fee = 0.020, luck = 0.10, bonus = 0.30, desc = 'Small fee, regular block bonuses' },
    outpost = { label = 'Outpost Pool', fee = 0.035, luck = 0.02, bonus = 2.60, desc = 'High fee, rare large blocks' },
    solo    = { label = 'Solo Mining',  fee = 0.0,   luck = 0.0,  bonus = 0.0, solo = true, desc = 'No pool: nothing for hours, then a whole block' },
}
Config.PoolOrder = { 'harbor', 'summit', 'outpost', 'solo' }
-- connection of each pool: the usual delay in ms and how much the payout sways with it
Config.PoolPing = { harbor = { 24, 0.02 }, summit = { 48, 0.05 }, outpost = { 130, 0.12 }, solo = { 12, 0.0 } }

Config.Market = {
    priceMinutes = 5,           -- minutes between coin price moves
    history = 288,              -- price points kept per coin (a day)
    candle = 6,                 -- points in one candle
    sellFee = 0.015,
    minPayout = 1,              -- dollars
}

-- ── Block chain: difficulty, halvings, news ─────────────────────────────────
Config.Chain = {
    epochMinutes = 60,              -- difficulty follows the hashrate of the whole server this often
    base = { CDR = 60000, VNT = 60000, MRD = 60000, ATH = 60000 }, -- MH/s that count as normal
    difficulty = 0.55,              -- how strongly more hashrate lowers the payout
    halving = true, halvingDays = 21,
    reward = 0.5, price = 1.75,     -- each halving: block reward x this, base price x this
    minReward = 0.125,
    soloHours = 7.0,                -- one solo block is worth what 1 GH/s mines in this many hours
}
-- price: change of the target price, yield: change of the payout. {coin} is replaced. All fictional.
Config.News = {
    every = { 35, 95 },             -- minutes between two events
    list = {
        { text = 'A shop chain starts accepting {coin}', price = 0.28, yield = 0, minutes = 70 },
        { text = '{coin} wallet update delayed, traders are nervous', price = -0.22, yield = 0, minutes = 60 },
        { text = 'Large {coin} farm goes offline, blocks get easier', price = 0.04, yield = 0.18, minutes = 80 },
        { text = 'New mining cards flood the {coin} network', price = -0.03, yield = -0.14, minutes = 80 },
        { text = 'Collectors rediscover {coin}', price = 0.40, yield = 0, minutes = 35 },
        { text = 'Rumours of a {coin} bug turn out to be false', price = 0.15, yield = 0, minutes = 50 },
        { text = 'Early {coin} holders are selling', price = -0.32, yield = 0, minutes = 40 },
        { text = '{coin} developers announce a faster network', price = 0.18, yield = 0.06, minutes = 90 },
    },
}

-- ── Trade between players ───────────────────────────────────────────────────
Config.Trade = {
    maxOrders = 8,                  -- open coin orders per facility
    maxListings = 10, listingFee = 0.05, minPrice = 1, maxPrice = 5000000,
}
Config.Colo = { tier = 3, maxFee = 200, maxCut = 0.60 }
Config.Contracts = {
    offers = 4, renewMinutes = 120, active = 2, bonus = 0.30,
    size = { 1.5, 14.0 }, hours = { 3, 24 },                     -- GH/s hours, real hours to deliver
    clients = { 'Pacific Render House', 'Paleto Weather Office', 'Vinewood Post', 'Harmony Freight', 'Sandy Shores Observatory', 'Rockford Archive' },
}
Config.MaxPlans = 12

-- ── Self pickup ─────────────────────────────────────────────────────────────
Config.Freight = {
    discount = 0.12, readySeconds = 45,
    depot = { x = 1218.6, y = -3233.4, z = 5.5, h = 0.0 },        -- where the crates wait
    van = { x = 1211.6, y = -3233.6, z = 5.4, h = 0.0 },          -- where the van appears
    model = 'burrito3', perCrate = 8, maxCrates = 6,
    seconds = 3.0,                  -- between two crates
    reach = 6.0, vanReach = 14.0,
}
--- Runs on the client that drives: hand over the keys of your key script here
function Config.OnVehicle(vehicle, plate)
    TriggerEvent('vehiclekeys:client:SetOwner', plate)
end

-- ── Access ──────────────────────────────────────────────────────────────────
Config.Access = { tries = 3, lockMinutes = 5, visitMinutes = 60, maxPasses = 10 }
--- Runs on the server for fires, break-in attempts and motion alerts. Add your phone here.
function Config.Phone(src, title, msg)
    if GetResourceState('lb-phone') == 'started' then exports['lb-phone']:SendNotification(src, { title = title, content = msg })
    elseif GetResourceState('qb-phone') == 'started' then TriggerClientEvent('qb-phone:client:CustomNotification', src, title, msg, 'fas fa-warehouse', '#08AFA2', 8000) end
end

-- ── Hardware market and deliveries ──────────────────────────────────────────
Config.Delivery = {
    baseSeconds = 120,
    perItemSeconds = 6,
    maxSeconds = 900,
    maxActive = 5,              -- open orders per facility
    maxItems = 60,              -- components per order
}
Config.ResellRate = 0.55        -- share of the new price at 100% condition

-- ── Electricity ─────────────────────────────────────────────────────────────
Config.Billing = {
    rate = 45.0,                -- $ per kWh from the grid
    generatorFactor = 0.60,     -- generator power is billed at this share (fuel is included)
    reviewHours = 6,            -- hours between bill reviews
    floor = 5000,               -- open amount at which an unpaid review cuts the supply
}

-- ── Blips at the entrances ──────────────────────────────────────────────────
Config.Blips = {
    enabled = true,
    forSale = { sprite = 354, colour = 0, scale = 0.7, label = 'Mining Facility (for sale)' },
    owned   = { sprite = 354, colour = 25, scale = 0.7, label = 'Mining Facility' },
    showForSale = true,
}

-- Runs on the client after entering (true) or leaving (false) an interior: switch your
-- weather/time sync script off and on here.
function Config.OnInterior(inside)
    TriggerEvent('nayzeee-cryptomining:interior', inside)
    TriggerEvent('nz_grid:interior', inside) -- the name before version 2
end

-- ── Detection (shared by both bridges) ──────────────────────────────────────
Bridge = Bridge or {}

local function started(res)
    local s = GetResourceState(res)
    return s == 'started' or s == 'starting'
end

function Bridge.Detect()
    local fw = Config.Framework
    if fw == 'auto' then
        fw = started('qbx_core') and 'qbx' or started('qb-core') and 'qb' or started('es_extended') and 'esx' or 'none'
    end
    local inv = Config.Inventory
    if inv == 'auto' then inv = started('ox_inventory') and 'ox' or 'framework' end
    local tgt = Config.Target
    if tgt == 'auto' then tgt = started('ox_target') and 'ox' or started('qb-target') and 'qb' or 'none' end
    return fw, inv, tgt
end
