--[[
    nayzeee-cryptominig - configuration
    Everything a server owner tunes lives here. Hardware is in shared/catalog.lua,
    model sizes and mount seats are in shared/props.lua.
]]

Config = {}

Config.Debug = false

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
    ace = 'nayzeee-cryptominig.admin',  -- add_ace group.admin nayzeee-cryptominig.admin allow
    groups = { 'god', 'admin', 'superadmin' },  -- framework groups that also count
}

-- ── Interiors (companion map resource) ──────────────────────────────────────
-- Shells are spawned per player at `origin`; every facility has its own routing bucket.
-- All positions below are relative to the shell origin (floor centre).
Config.Interior = {
    origin = { x = 1200.0, y = 2700.0, z = -100.0 },     -- under the desert. Never below the sea: the game would let players swim in the room
    bucketBase = 48000,                                   -- facility id is added to this
}

Config.Shells = {
    compact = {
        label = 'Compact Mining Room',
        model = 'nz_shell_compact',                       -- from the nayzeee-cryptominig-shells resource
        size = { w = 9.0, d = 7.0, h = 2.95 },            -- usable room: width x, depth y, height
        door = { x = 0.0, y = -3.0, z = 0.0, h = 0.0 },   -- where you stand after entering
        laptop = { x = 4.03, y = 0.6, z = 0.90, h = 270.0 },
        seat = { x = 3.23, y = 0.6 },                     -- where you stand to use the laptop
        blocked = {                                       -- floor that has to stay free: centre x, y, width, depth
            { 0.0, -2.60, 1.80, 1.80 },                   -- door
            { 3.88, 0.6, 2.10, 1.80 },                    -- bench
            { -3.0, 3.38, 0.70, 0.24 },                   -- breaker panel
        },
    },
    industrial = {
        label = 'Industrial Mining Facility',
        model = 'nz_shell_industrial',
        size = { w = 18.0, d = 13.0, h = 5.10 },
        door = { x = 0.0, y = -6.0, z = 0.0, h = 0.0 },
        laptop = { x = 8.53, y = 0.0, z = 0.90, h = 270.0 },
        seat = { x = 7.73, y = 0.0 },
        blocked = {
            { 0.0, -5.60, 1.80, 1.80 },
            { 8.38, 0.0, 2.10, 1.80 },
            { -6.0, 6.38, 0.70, 0.24 },
        },
    },
}

-- ── Distances checked by the server (metres) ────────────────────────────────
Config.Distance = {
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
    wall = 0.05,                -- gap to the walls
    gap = 0.03,                 -- gap between equipment
    maxStack = 3,
    maxEquipment = 60,          -- per facility
}

-- ── Assembly ────────────────────────────────────────────────────────────────
Config.Bench = {
    seconds = { mobo = 5.0, cpu = 3.5, ram = 3.0, m2 = 3.0, psu = 4.0, cooling = 4.0, gpu = 2.6 },
    screwSeconds = 1.3,         -- per screw
    actionSeconds = 0.9,        -- opening or closing the socket latch and the memory clips
    coolerSeconds = 2.0,        -- putting the processor cooler on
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
}
Config.ProfileOrder = { 'eco', 'balanced', 'performance' }

Config.Wear = {                 -- percent of condition per running hour at Balanced and normal temperature
    gpu = 0.45, psu = 0.20, cooling = 0.22, aircon = 0.20, mobo = 0.10, cpu = 0.10, ram = 0.06, m2 = 0.12, generator = 0.18,
    hot = 2.5,                  -- multiplier when the room is above Config.Sim.warn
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
}
Config.PoolOrder = { 'harbor', 'summit', 'outpost' }

Config.Market = {
    priceMinutes = 5,           -- minutes between coin price moves
    history = 48,               -- price points kept per coin
    sellFee = 0.015,
    minPayout = 1,              -- dollars
}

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
    TriggerEvent('nayzeee-cryptominig:interior', inside)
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
