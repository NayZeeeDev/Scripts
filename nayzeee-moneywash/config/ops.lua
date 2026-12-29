--[[ Facilities: everything a server owner tunes. Prices, methods, skills and roles are in shared/catalog.lua. ]]

Config.Ops = {
    enabled   = true,
    account   = 'bank',             -- clean money that goes INTO the facility wallet comes from here
    payout    = 'cash',             -- clean cash collected at storage is paid out here
    maxOwned  = 1,                  -- facilities one player can own
    resell    = 0.5,                -- share of the price an owner gets back when selling the facility
    walletMax = 5000000,

    commands  = { tutorial = 'mwtutorial', computer = 'mwcomputer', admin = 'mwadmin', creator = 'mwcreator' },
    adminAce  = 'command.mwadmin',  -- also: framework group admin / god / superadmin
    adminGroups = { 'admin', 'god', 'superadmin' },

    -- Interiors are spawned for the player at `origin`; every facility is its own routing bucket.
    origin     = vec3(1200.0, 2500.0, -100.0),
    bucketBase = 52000,
    badges     = true,                          -- temperature and power at the top of the screen while inside
    timer      = true,                          -- countdown of the next washer that finishes
    lit        = 'int_extlight_none',           -- timecycle inside (no daylight through the shell)
    ledgerItem = 'nzmw_ledger',                 -- opens the laptop pages read-only, anywhere
    laptopItem = 'nzmw_laptop',
    brickItem  = 'nzmw_cash_brick',
    partsItem  = 'nzmw_parts_kit',

    -- Created on the first start so there is something to test. Move, add or delete them with /mwadmin and /mwcreator.
    starters = {
        { label = 'Canal Workshop', shell = 'small', price = 250000, entrance = vec4(887.65, -1037.26, 34.25, 90.0) },
        { label = 'Foundry Complex', shell = 'large', price = 900000, entrance = vec4(1087.2, -2002.5, 30.88, 140.0) },
    },
    blip = { enabled = true, owned = { sprite = 500, colour = 25, scale = 0.7 }, sale = { sprite = 374, colour = 25, scale = 0.6 } },

    distance = { door = 3.0, laptop = 2.6, machine = 3.6, place = 6.5, dock = 6.0 },

    -- Supply orders
    delivery = {
        mode    = 'pickup',         -- 'pickup' (drive to the dock) | 'instant' (crates land in your inventory)
        prepare = 90,               -- seconds an order is packed before it can be collected
        load    = 7000,             -- ms at the dock worker
        maxLines = 12, maxPerItem = 6,
        dock    = vec4(1218.6, -3233.4, 5.5, 0.0),
        worker  = 's_m_y_dockwork_01',
    },

    -- Room
    ambient = 22.0, maxTemp = 82.0, hotTemp = 55.0, faultTemp = 75.0, queueTemp = 48.0,
    naturalLoss = 0.035,            -- share of the extra heat that leaves on its own per minute
    tick = 5,                       -- seconds between simulation steps

    -- Noise → police. Above `quiet` dB somebody outside may call it in.
    noise = { quiet = 66.0, perDb = 0.0035, checkEvery = 60, baffle = 4.0, muffler = 9.0, flagMinutes = 30 },
    -- Evidence builds with washing, fades with time, makes calls more likely. The purge clears it.
    evidence = { per10k = 0.8, fadePerMinute = 0.25, purgeLoss = 0.35, purgeCooldown = 1800 },
    breach   = { time = 10000 },

    minLoad = 5000, maxLoad = 625000, yieldCap = 0.98,
    lockout = 20,                   -- % condition below which a machine refuses to start
    repair  = { gain = 35, bench = 10, minStep = 0.35, session = 300 }, -- minStep = least seconds per step
    refund  = { min = 0.20, max = 0.65 },   -- selling a machine, by condition
    dose    = 5,                    -- wash cycles in one drum of detergent

    -- Dirty bills: what a deposit is made of (share), by cash source key; anything else uses default
    bills = {
        default     = { dyed = 0.15, torn = 0.08 },
        markedbills = { dyed = 0.40, torn = 0.10 },
    },
    dyePenalty = 0.14, clogPerTorn = 0.35, screenLoss = 0.02,

    -- Cash counter. Bad notes that nobody sorts out leave a trail; worn rollers and damp cash jam.
    counter   = { badShare = 0.25, evidencePer1k = 0.6, wear = 0.8, damp = 60, jam = { base = 0.05, damp = 0.15, worn = 0.55 }, minMs = 4000, maxMs = 14000 },
    packBase  = 50000,              -- cash handled at a time without any packing upgrade
    maxPresets = 8, maxOrders = 6,
    bricks    = { 25000, 100000 },
    contracts = {
        refresh = 1800,             -- seconds a set of offers stays up
        offers  = {
            { amount = 50000,  minutes = 45,  fee = 0.05, rep = 2, minRep = 0,  label = 'Corner store till' },
            { amount = 120000, minutes = 70,  fee = 0.06, rep = 4, minRep = 5,  label = 'Taxi depot takings' },
            { amount = 250000, minutes = 100, fee = 0.07, rep = 7, minRep = 15, label = 'Nightclub weekend' },
            { amount = 500000, minutes = 160, fee = 0.08, rep = 12, minRep = 40, label = 'Casino back room' },
        },
        failRep = 4,
    },
}

--[[
    Interiors. All positions are relative to the shell origin (floor centre).
    size     usable room             door    where you stand after entering
    desk     table top the laptop may stand on: centre x, y, height, half width, half depth, heading of the laptop
    blocked  floor that stays free: centre x, y, width, depth
    high     things overhead: centre x, y, width, depth, underside
]]
Config.Shells = {
    small = {
        label = 'Compact workshop', model = 'nzmw_shell_small',
        size = { w = 12.0, d = 9.0, h = 3.4 },
        door = { x = -1.5, y = -3.9, z = 0.0, h = 0.0 },
        desk = { x = 4.45, y = 4.02, z = 0.76, hw = 0.72, hd = 0.26, h = 0.0 },
        blocked = { { -1.5, -3.75, 1.8, 1.5 }, { 4.35, 2.95, 3.3, 3.1 }, { 3.3, 0.85, 1.3, 1.2 } },
        high = {},
    },
    large = {
        label = 'Industrial complex', model = 'nzmw_shell_large',
        size = { w = 22.0, d = 16.0, h = 7.0 },
        door = { x = 0.0, y = -7.3, z = 0.0, h = 0.0 },
        desk = { x = 8.4, y = 7.52, z = 4.06, hw = 0.72, hd = 0.26, h = 0.0 },
        blocked = { { 0.0, -7.2, 1.8, 1.6 }, { -6.9, 4.3, 7.0, 1.6 }, { -3.9, 3.6, 0.3, 0.3 }, { 1.0, 3.6, 0.3, 0.3 }, { 6.0, 3.6, 0.3, 0.3 }, { 10.85, 3.6, 0.3, 0.3 } },
        high = { { 3.55, 5.75, 14.9, 4.5, 3.0 } },
    },
}

--- Give the player keys for the dock van, hook your phone, weather, … (client side)
function Config.Ops.onInterior(inside) TriggerEvent('nayzeee-moneywash:interior', inside) end
