Config = {}

-- ═══════════════════════════════════════════════════════════════
-- GENERAL
-- ═══════════════════════════════════════════════════════════════

Config.Framework = 'auto'    -- 'auto' | 'esx' | 'qb' | 'qbx' | 'standalone'
Config.Inventory = 'auto'    -- 'auto' | 'ox' | 'qb' | 'framework'
Config.Target    = 'auto'    -- 'auto' | 'ox' | 'qb' | 'none'
Config.Notify    = 'ui'      -- 'ui' (built-in cards) | 'ox' (ox_lib)

Config.Ui = {
    version = '5.3.0',
    accent  = '#08afa2',
    danger  = '#e5484d',
}

-- Players sign up with a username and PIN before they can trade. They stay signed in
-- until they sign out, shut the laptop down or leave the server.
Config.Account = {
    nameMin = 3, nameMax = 20,
    pinMin = 4, pinMax = 6,
    maxAttempts = 5, lockSeconds = 60,
}

Config.Command = 'trading'            -- opens the tablet; false to disable
Config.CommandRequiresItem = true

-- ═══════════════════════════════════════════════════════════════
-- DEVICES
-- ═══════════════════════════════════════════════════════════════

Config.Laptop = {
    item            = 'trading_laptop',
    model           = 'prop_trading_laptop_01',  -- custom asset (see docs/blender-export.md)
    fallbackModel   = 'prop_laptop_01a',         -- used until the custom asset is streamed
    maxPerPlayer    = 2,
    placeDistance   = 3.0,
    maxSlope        = 0.7,      -- surface normal z; 1.0 = perfectly flat only
    rotateStep      = 7.5,      -- degrees per scroll notch (SHIFT = 1 degree)
    streamDistance  = 60.0,
    interactRange   = 1.6,
    reuseRange      = 2.5,      -- using the item next to your own laptop opens it instead
    anyoneCanUse    = true,
    anyoneCanPickup = false,
    standOffset     = vec3(0.0, -0.62, 0.0),
    walkTimeout     = 1500,
    lidTime         = 650,      -- ms to open or close the lid
    anim = { dict = 'anim@heists@prison_heiststation@cop_reactions', clip = 'cop_b_idle' },
}

-- Screen geometry, in model space (metres). The camera, the live screen preview and
-- the terminal frame are all derived from these numbers, so a new model only needs a new entry.
Config.LaptopModels = {
    prop_trading_laptop_01 = {
        screenCenterOffset = vec3(0.0, 0.1572, 0.1365),
        screenNormal       = vec3(0.0, -0.9397, 0.3420),
        screenWidth        = 0.344,
        screenHeight       = 0.215,
        hingeAngle         = 110.0,
        screenTexture      = { txd = 'prop_trading_laptop_01', txn = 'screen_display' },
        -- separate lid model with its origin on the hinge, and the switched-off look of both parts
        off = 'prop_trading_laptop_01_off',
        lid = { model = 'prop_trading_laptop_01_lid', off = 'prop_trading_laptop_01_lid_off', hinge = vec3(0.0, 0.1175, 0.0201) },
    },
    prop_laptop_01a = {
        screenCenterOffset = vec3(0.0, 0.110, 0.125),
        screenNormal       = vec3(0.0, -0.9397, 0.3420),
        screenWidth        = 0.320,
        screenHeight       = 0.200,
        hingeAngle         = 110.0,
        screenTexture      = nil,    -- no known screen texture: preview is drawn on the screen plane
    },
}

Config.Camera = {
    fov      = 42.0,
    margin   = 1.06,     -- 1.0 = screen touches the viewport edges
    duration = 550,      -- ms
    ease     = 3,        -- camera graph type: 3 = decelerate (ease-out)
    sway     = true,     -- default for the per-player toggle
    swayAmount = 0.06,
    glow     = { r = 120, g = 190, b = 200, range = 1.1, intensity = 0.9 },
}

Config.ScreenPreview = {
    enabled  = true,
    range    = 8.0,
    width    = 1024,
    height   = 640,
    interval = 1000,     -- ms between ticker refreshes for people nearby
    symbols  = { 'GLB', 'FRUT', 'MAZE', 'SHRK', 'CRUDE', 'LSDLCD', 'BKC', 'ETRM' },
}

Config.Tablet = {
    item  = 'trading_tablet',
    model = 'prop_cs_tablet',
    bone  = 28422,
    pos   = vec3(0.0, -0.03, 0.0),
    rot   = vec3(20.0, -90.0, 0.0),
    anim  = { dict = 'amb@world_human_tourist_map@male@base', clip = 'base' },
}

Config.Terminals = {
    {
        coords = vec3(-1298.67, -835.32, 16.95), radius = 1.2, label = 'Trading Terminal',
        blip = { sprite = 431, color = 2, scale = 0.8, label = 'Stock Exchange' },
    },
}

-- Terminal hotkeys (KeyboardEvent.key, lower case; 'shift+' prefix allowed)
Config.Keys = {
    buyAsk     = 'b',
    sellBid    = 's',
    joinBid    = 'shift+b',
    joinAsk    = 'shift+s',
    reverse    = 'r',
    scale25    = 'q',
    scale50    = 'w',
    cancelAll  = 'c',
    panic      = 'x',
    fullscreen = 'f',
}

-- ═══════════════════════════════════════════════════════════════
-- SESSIONS (real server clock; hours may wrap past midnight)
-- ═══════════════════════════════════════════════════════════════

Config.Sessions = {
    enabled   = true,
    utcOffset = -5,
    dayStart  = 6,      -- trading day rollover hour (day P&L, prev close, swaps)
    pre       = 8,
    open      = 11,
    close     = 2,
    post      = 4,      -- closed from here until the next pre-market
    weekends  = true,   -- true = equities also trade on weekends
    thin      = 0.25,   -- pre-market / after-hours liquidity
}

-- ═══════════════════════════════════════════════════════════════
-- ASSET CLASSES
-- ═══════════════════════════════════════════════════════════════
-- leverage     initial margin = notional / leverage
-- maintenance  fraction of notional that must be covered by equity
-- depth        average dollars resting on each book level
-- volume       average dollars traded per hour
-- taker/maker  see Config.Fees units: 'share', 'contract' or 'bps'

Config.Classes = {
    equity = {
        label = 'Equities', exchange = 'BAWSAQ', always = false, halts = true, short = true,
        leverage = 4,  maintenance = 0.15, qtyStep = 1,    spreadBps = 3.0, depth = 60000,  volume = 60e6,
        fees = { unit = 'share', taker = 0.0040, maker = -0.0015, min = 0.0 },
    },
    future = {
        label = 'Index futures', exchange = 'LSX', always = true, halts = false, short = true,
        leverage = 20, maintenance = 0.035, qtyStep = 1,   spreadBps = 0.0, depth = 2500000, volume = 900e6,
        fees = { unit = 'contract', taker = 1.40, maker = 0.70, min = 0.0 },
    },
    fx = {
        label = 'FX pairs', exchange = 'FX', always = true, halts = false, short = true,
        leverage = 20, maintenance = 0.03, qtyStep = 1000, spreadBps = 0.6, depth = 2000000, volume = 1200e6,
        fees = { unit = 'bps', taker = 0.20, maker = 0.10, min = 0.0 },
    },
    commodity = {
        label = 'Commodities', exchange = 'LSX', always = true, halts = false, short = true,
        leverage = 10, maintenance = 0.06, qtyStep = 1,    spreadBps = 1.5, depth = 700000, volume = 300e6,
        fees = { unit = 'contract', taker = 1.80, maker = 0.90, min = 0.0 },
    },
    coin = {
        label = 'Coins', exchange = 'COINX', always = true, halts = false, short = true,
        leverage = 5,  maintenance = 0.10, qtyStep = 0.0001, spreadBps = 4.0, depth = 120000, volume = 140e6,
        fees = { unit = 'bps', taker = 7.5, maker = -1.0, min = 0.0 },
    },
}

-- ═══════════════════════════════════════════════════════════════
-- INSTRUMENTS
-- ═══════════════════════════════════════════════════════════════
-- vol = daily volatility, beta = sensitivity to its market factor
-- tick / multiplier override class defaults; inverse = quoted in a foreign
-- currency, so P&L is converted back at the last price (e.g. LSDYEN).

Config.Instruments = {
    -- equities
    { symbol = 'FRUT', name = 'Fruit Computers',   class = 'equity', sector = 'tech',      price = 251.49, vol = 0.024, beta = 1.15 },
    { symbol = 'WHIZ', name = 'Whiz Wireless',     class = 'equity', sector = 'tech',      price = 341.82, vol = 0.035, beta = 1.30 },
    { symbol = 'BNKU', name = 'BetterNet Corp',    class = 'equity', sector = 'tech',      price = 425.50, vol = 0.026, beta = 1.10 },
    { symbol = 'FACI', name = 'Facade Social',     class = 'equity', sector = 'tech',      price = 580.20, vol = 0.032, beta = 1.25 },
    { symbol = 'TNK',  name = 'Tinkle Mobile',     class = 'equity', sector = 'tech',      price = 48.20,  vol = 0.045, beta = 1.40 },
    { symbol = 'MAZE', name = 'Maze Bank',         class = 'equity', sector = 'finance',   price = 245.00, vol = 0.020, beta = 1.00 },
    { symbol = 'FLEE', name = 'Fleeca',            class = 'equity', sector = 'finance',   price = 112.50, vol = 0.022, beta = 1.05 },
    { symbol = 'BOL',  name = 'Bank of Liberty',   class = 'equity', sector = 'finance',   price = 89.30,  vol = 0.019, beta = 0.95 },
    { symbol = 'LIFE', name = 'LifeInvader',       class = 'equity', sector = 'media',     price = 12.75,  vol = 0.070, beta = 1.60 },
    { symbol = 'WZL',  name = 'Weazel Media',      class = 'equity', sector = 'media',     price = 67.80,  vol = 0.034, beta = 0.95 },
    { symbol = 'FLY',  name = 'FlyUS Airlines',    class = 'equity', sector = 'transport', price = 28.50,  vol = 0.040, beta = 1.30 },
    { symbol = 'VAPD', name = 'Vapid Motors',      class = 'equity', sector = 'transport', price = 89.30,  vol = 0.030, beta = 1.10 },
    { symbol = 'PFST', name = 'Pfister AG',        class = 'equity', sector = 'transport', price = 320.00, vol = 0.028, beta = 1.05 },
    { symbol = 'RON',  name = 'RON Oil',           class = 'equity', sector = 'energy',    price = 78.90,  vol = 0.030, beta = 0.80 },
    { symbol = 'ECLA', name = 'eCola',             class = 'equity', sector = 'consumer',  price = 52.30,  vol = 0.017, beta = 0.60 },
    { symbol = 'BURG', name = 'Burger Shot',       class = 'equity', sector = 'consumer',  price = 41.20,  vol = 0.024, beta = 0.75 },
    { symbol = 'CLCK', name = 'Cluckin\' Bell',    class = 'equity', sector = 'consumer',  price = 38.90,  vol = 0.026, beta = 0.80 },
    { symbol = 'AMMU', name = 'Ammu-Nation',       class = 'equity', sector = 'retail',    price = 156.00, vol = 0.030, beta = 0.90 },
    { symbol = 'PONS', name = 'Ponsonbys',         class = 'equity', sector = 'retail',    price = 118.40, vol = 0.025, beta = 1.00 },
    { symbol = 'SHRK', name = 'Shark Cards Ltd',   class = 'equity', sector = 'speculative', price = 42.69, vol = 0.090, beta = 1.80, volume = 90e6, depth = 20000 },
    { symbol = 'MNDO', name = 'Mundo Dinero',      class = 'equity', sector = 'speculative', price = 18.88, vol = 0.080, beta = 1.70, depth = 20000 },

    -- index futures
    { symbol = 'GLB',  name = 'Global 500 Future',   class = 'future', sector = 'index', price = 6581.25, vol = 0.010, beta = 1.00, tick = 0.25, multiplier = 5 },
    { symbol = 'TEK',  name = 'Tech 100 Future',     class = 'future', sector = 'index', price = 24015.25, vol = 0.014, beta = 1.25, tick = 0.25, multiplier = 2 },
    { symbol = 'IND',  name = 'Industrials Future',  class = 'future', sector = 'index', price = 46416.00, vol = 0.009, beta = 0.90, tick = 1.0, multiplier = 0.5 },

    -- FX (1 unit = 1 unit of base currency)
    { symbol = 'EURLSD', name = 'Euro / LS Dollar',          class = 'fx', sector = 'fx', price = 1.08420, vol = 0.0055, beta = 0.20, tick = 0.00001, pip = 0.0001 },
    { symbol = 'LSDLCD', name = 'LS Dollar / LC Dollar',     class = 'fx', sector = 'fx', price = 1.01250, vol = 0.0060, beta = 0.10, tick = 0.00001, pip = 0.0001, inverse = true },
    { symbol = 'LSDYEN', name = 'LS Dollar / Yen',           class = 'fx', sector = 'fx', price = 148.250, vol = 0.0070, beta = 0.35, tick = 0.001,   pip = 0.01,   inverse = true },
    { symbol = 'CPDLSD', name = 'Cayo Dollar / LS Dollar',   class = 'fx', sector = 'fx', price = 0.23150, vol = 0.0140, beta = 0.30, tick = 0.00001, pip = 0.0001, depth = 400000 },

    -- commodities
    { symbol = 'CRUDE',  name = 'Alamo Crude',      class = 'commodity', sector = 'energy', price = 74.20,   vol = 0.026, beta = 0.40, tick = 0.01,  multiplier = 100 },
    { symbol = 'NGAS',   name = 'Natural Gas',      class = 'commodity', sector = 'energy', price = 2.845,   vol = 0.045, beta = 0.10, tick = 0.001, multiplier = 2500 },
    { symbol = 'GOLD',   name = 'Gold',             class = 'commodity', sector = 'metals', price = 2415.30, vol = 0.012, beta = -0.20, tick = 0.10, multiplier = 10 },
    { symbol = 'SILVER', name = 'Silver',           class = 'commodity', sector = 'metals', price = 29.450,  vol = 0.024, beta = -0.10, tick = 0.005, multiplier = 500 },
    { symbol = 'COPPER', name = 'Davis Copper',     class = 'commodity', sector = 'metals', price = 4.3150,  vol = 0.018, beta = 0.50, tick = 0.0005, multiplier = 5000 },

    -- coins
    { symbol = 'BKC',  name = 'BlockCoin',        class = 'coin', sector = 'coin', price = 68421.50, vol = 0.035, beta = 1.00, tick = 0.5,    volume = 600e6, depth = 400000 },
    { symbol = 'ETRM', name = 'Etherium Max',     class = 'coin', sector = 'coin', price = 3845.20,  vol = 0.045, beta = 1.20, tick = 0.05,   volume = 300e6 },
    { symbol = 'LSC',  name = 'LS Chain',         class = 'coin', sector = 'coin', price = 142.80,   vol = 0.060, beta = 1.40, tick = 0.01 },
    { symbol = 'VNTR', name = 'VentureCoin',      class = 'coin', sector = 'coin', price = 12.350,   vol = 0.075, beta = 1.50, tick = 0.001 },
    { symbol = 'DGEN', name = 'DegenCoin',        class = 'coin', sector = 'coin', price = 0.42000,  vol = 0.120, beta = 2.00, tick = 0.00001, depth = 40000 },
}

-- ═══════════════════════════════════════════════════════════════
-- MARKET ENGINE
-- ═══════════════════════════════════════════════════════════════

Config.Market = {
    tickMs            = 250,   -- engine tick (matching, stops, book)
    pushMs            = 250,   -- quote pushes to open terminals (diffs only)
    volHorizonMinutes = 180,   -- a symbol's daily volatility plays out over this many minutes
    meanReversion     = 0.06,  -- pull back toward the anchor per horizon
    jumpsPerHour      = 0.5,   -- random price jumps per symbol
    jumpSize          = 0.35,  -- jump size as a fraction of daily volatility
    bookLevels        = 15,
    impact            = { permanent = 0.15, halfLife = 8.0 },  -- seconds
    halt              = { threshold = 0.08, window = 300, duration = 120 },
    ring              = 500,   -- candles kept in memory per timeframe
    retentionDays     = { ['1m'] = 4, ['5m'] = 14, ['15m'] = 30, ['1h'] = 120, ['4h'] = 365, ['1d'] = 1500 },
    fundingHours      = 4,     -- coin funding interval
    fundingMax        = 0.0008,
    swapAnnual        = { default = 0.025, CPDLSD = 0.09 },  -- FX overnight cost (per year)
}

-- Regimes switch on a random clock. drift is in daily volatilities per horizon.
Config.Regimes = {
    TREND_UP             = { weight = 24, minutes = { 12, 45 }, drift =  1.6, vol = 0.85, volume = 1.10 },
    TREND_DOWN           = { weight = 24, minutes = { 12, 45 }, drift = -1.6, vol = 0.90, volume = 1.15 },
    RANGE_CHOP           = { weight = 32, minutes = { 15, 60 }, drift =  0.0, vol = 0.65, volume = 0.75 },
    VOLATILITY_EXPANSION = { weight = 10, minutes = { 5, 18 },  drift =  0.0, vol = 2.10, volume = 2.20 },
    LIQUIDITY_SWEEP      = { weight = 10, minutes = { 4, 9 },   drift =  0.0, vol = 0.90, volume = 1.80 },
}

-- ═══════════════════════════════════════════════════════════════
-- ACCOUNTS
-- ═══════════════════════════════════════════════════════════════

Config.Bank = {
    account       = 'bank',
    minDeposit    = 100,
    maxDeposit    = 250000,     -- per transfer
    -- Per character and real-life day, over all accounts together. false = no limit.
    dailyDeposit  = 500000,
    dailyWithdraw = 250000,     -- includes challenge payouts
    resetHour     = 6,          -- hour of the server's clock at which the day starts over
    profitTax     = 0.10,       -- share of the profit held back on withdrawal; 0 = no tax
}

Config.Accounts = {
    paper  = { label = 'Paper',  startingBalance = 100000, resetCooldown = 30 },   -- minutes
    cash   = { label = 'Cash', classes = { equity = true, coin = true }, settlementGameDays = 1, maxViolations = 3, restrictGameDays = 5 },
    margin = { label = 'Margin', minEquity = 2000 },    -- equity needed to open leveraged trades
}

Config.GameDayMinutes = 48      -- real minutes per in-game day (settlement, wash sales)
Config.WashSaleGameDays = 30

Config.Margin = {
    warnRatio      = 1.25,   -- UI warning when equity < maintenance × this
    callSeconds    = 45,     -- time to fix a margin call before forced liquidation
    instantRatio   = 0.60,   -- below maintenance × this, liquidate immediately
}

Config.Evaluations = {
    { id = 'eval25',  label = '25K Challenge',  fee = 2500,  size = 25000,  target = 1500, maxDaily = 600,  trailing = 1000, consistency = 0.50, minDays = 2, split = 0.80 },
    { id = 'eval50',  label = '50K Challenge',  fee = 4500,  size = 50000,  target = 3000, maxDaily = 1200, trailing = 2000, consistency = 0.50, minDays = 2, split = 0.85 },
    { id = 'eval150', label = '150K Challenge', fee = 11000, size = 150000, target = 9000, maxDaily = 3500, trailing = 5000, consistency = 0.40, minDays = 3, split = 0.90 },
}
Config.EvaluationMinPayout = 250

Config.Trading = {
    maxWorking   = 40,
    maxNotional  = 5000000,
    maxTargets   = 3,
    marketSlipCap = 0.03,    -- a market order never walks further than this from the touch
}

Config.MaxAlerts = 20
Config.MaxWatchlists = 6
Config.MaxDrawings = 60      -- per symbol

-- ═══════════════════════════════════════════════════════════════
-- CATALYSTS
-- ═══════════════════════════════════════════════════════════════

Config.News = {
    interval = { 100, 260 },  -- seconds between random headlines
    templates = {
        { text = '%s beats revenue expectations on strong demand',        impact =  0.045, sectors = { 'tech', 'consumer', 'retail', 'finance' } },
        { text = '%s announces multi-year partnership deal',              impact =  0.035, sectors = { 'tech', 'transport', 'media' } },
        { text = 'Analysts upgrade %s to Strong Buy, raise price target', impact =  0.030, sectors = { 'tech', 'finance', 'transport', 'retail' } },
        { text = '%s wins state contract worth $2B',                      impact =  0.050, sectors = { 'tech', 'transport' } },
        { text = 'Retail traders pile into %s, shares squeeze higher',    impact =  0.085, sectors = { 'speculative', 'media' } },
        { text = '%s launches flagship product to rave reviews',          impact =  0.040, sectors = { 'tech', 'consumer', 'retail' } },
        { text = '%s cuts full-year outlook',                             impact = -0.055, sectors = { 'tech', 'consumer', 'retail', 'finance' } },
        { text = 'Regulators open investigation into %s accounting',      impact = -0.070, sectors = { 'finance', 'tech', 'speculative' } },
        { text = 'Data breach exposes millions of %s customers',          impact = -0.055, sectors = { 'tech', 'finance', 'media' } },
        { text = '%s chief executive resigns unexpectedly',               impact = -0.060, sectors = { 'tech', 'finance', 'media', 'speculative' } },
        { text = 'Short seller report targets %s',                        impact = -0.080, sectors = { 'speculative', 'tech', 'media' } },
        { text = 'Pipeline outage tightens %s supply',                    impact =  0.040, sectors = { 'energy' } },
        { text = 'Inventories build; %s slides',                          impact = -0.035, sectors = { 'energy' } },
        { text = 'Safe-haven demand lifts %s',                            impact =  0.018, sectors = { 'metals' } },
        { text = 'Mine reopens, %s supply outlook improves',              impact = -0.020, sectors = { 'metals' } },
        { text = 'Major exchange lists %s',                               impact =  0.070, sectors = { 'coin' } },
        { text = 'Whale wallet dumps %s on the open market',              impact = -0.080, sectors = { 'coin' } },
        { text = 'Contract exploit drains %s liquidity pool',             impact = -0.100, sectors = { 'coin' } },
    },
}

Config.Earnings = { schedule = { 300, 700 }, lead = { 420, 1200 }, move = { 0.03, 0.11 }, beatChance = 0.55, maxPending = 4 }

-- impact is per standard surprise. sign = effect of a higher-than-expected number.
Config.Macro = {
    schedule = { 900, 2100 },
    lead     = { 600, 1500 },
    events = {
        { id = 'rates', title = 'Central Bank Rate Decision', unit = '%', base = 4.50, step = 0.25, rating = 3, sign = -1, impact = 0.012 },
        { id = 'jobs',  title = 'San Andreas Jobs Report',    unit = 'K', base = 180,  step = 35,   rating = 3, sign =  1, impact = 0.008 },
        { id = 'cpi',   title = 'Consumer Price Index',       unit = '%', base = 3.1,  step = 0.15, rating = 3, sign = -1, impact = 0.010 },
        { id = 'retail', title = 'Retail Sales',              unit = '%', base = 0.4,  step = 0.25, rating = 2, sign =  1, impact = 0.005 },
        { id = 'claims', title = 'Unemployment Claims',       unit = 'K', base = 220,  step = 12,   rating = 1, sign = -1, impact = 0.003 },
        { id = 'oil',   title = 'Crude Inventories',          unit = 'M', base = -1.2, step = 1.8,  rating = 2, sign = -1, impact = 0.014, sector = 'energy' },
    },
}

-- ═══════════════════════════════════════════════════════════════
-- HOOKS
-- ═══════════════════════════════════════════════════════════════
-- Runs on the server when a price/indicator alert, stop-out or margin call fires.
-- Return true to suppress the built-in on-screen card.

Config.PhoneHook = function(src, title, message)
    if GetResourceState('lb-phone') ~= 'started' then return false end
    pcall(function()
        exports['lb-phone']:SendNotification(src, { app = 'Trading', title = title, content = message })
    end)
    return false
end
