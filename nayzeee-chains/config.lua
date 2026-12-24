--[[
    ███╗   ██╗ █████╗ ██╗   ██╗███████╗███████╗███████╗███████╗
    ████╗  ██║██╔══██╗╚██╗ ██╔╝╚══███╔╝██╔════╝██╔════╝██╔════╝
    ██╔██╗ ██║███████║ ╚████╔╝   ███╔╝ █████╗  █████╗  █████╗
    ██║╚██╗██║██╔══██║  ╚██╔╝   ███╔╝  ██╔══╝  ██╔══╝  ██╔══╝
    ██║ ╚████║██║  ██║   ██║   ███████╗███████╗███████╗███████╗
    ╚═╝  ╚═══╝╚═╝  ╚═╝   ╚═╝   ╚══════╝╚══════╝╚══════╝╚══════╝

    ██████╗ ███████╗██╗   ██╗███████╗██╗      ██████╗ ██████╗ ███╗   ███╗███████╗███╗   ██╗████████╗
    ██╔══██╗██╔════╝██║   ██║██╔════╝██║     ██╔═══██╗██╔══██╗████╗ ████║██╔════╝████╗  ██║╚══██╔══╝
    ██║  ██║█████╗  ██║   ██║█████╗  ██║     ██║   ██║██████╔╝██╔████╔██║█████╗  ██╔██╗ ██║   ██║
    ██║  ██║██╔══╝  ╚██╗ ██╔╝██╔══╝  ██║     ██║   ██║██╔═══╝ ██║╚██╔╝██║██╔══╝  ██║╚██╗██║   ██║
    ██████╔╝███████╗ ╚████╔╝ ███████╗███████╗╚██████╔╝██║     ██║ ╚═╝ ██║███████╗██║ ╚████║   ██║
    ╚═════╝ ╚══════╝  ╚═══╝  ╚══════╝╚══════╝ ╚═════╝ ╚═╝     ╚═╝     ╚═╝╚══════╝╚═╝  ╚═══╝   ╚═╝

    CHAIN SNATCH - 1.0.0
    Discord: discord.gg/nayzeeedev

]]

Config = {}

--  ██████╗ ███████╗███╗   ██╗███████╗██████╗  █████╗ ██╗
-- ██╔════╝ ██╔════╝████╗  ██║██╔════╝██╔══██╗██╔══██╗██║
-- ██║  ███╗█████╗  ██╔██╗ ██║█████╗  ██████╔╝███████║██║
-- ██║   ██║██╔══╝  ██║╚██╗██║██╔══╝  ██╔══██╗██╔══██║██║
-- ╚██████╔╝███████╗██║ ╚████║███████╗██║  ██║██║  ██║███████╗
--  ╚═════╝ ╚══════╝╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝╚═╝  ╚═╝╚══════╝

Config.Debug      = false        -- Prints extra info to the F8 / server console
Config.Framework  = 'auto'       -- 'auto' | 'esx' | 'qb' | 'qbx' | 'none'
Config.Inventory  = 'auto'       -- 'auto' | 'ox_inventory' | 'qb-inventory' | 'qs-inventory' | 'framework'
Config.Target     = 'auto'       -- 'auto' | 'ox_target' | 'qb-target' | 'none' (none = [E] prompts + commands)

-- Every chain is ONE inventory item. Which chain it is (and its texture) lives in the item's metadata,
-- so converting new chains never needs new items. See install/ox_inventory.lua.
Config.Item = 'nz_chain'

-- The resource chainkit writes the converted props into (it's created for you).
Config.PropsResource = 'nayzeee-chainprops'

Config.UI = {
    Scale    = 1.0,              -- Zoom for the whole NUI
}

-- Notifications: 'ox_lib' | 'esx' | 'qb' | 'qbx' | 'okok' | 'custom' (uses Config.Notify below)
Config.NotifySystem = 'ox_lib'
Config.NotifyPosition = 'top'    -- ox_lib only: 'top' | 'top-right' | 'top-left' | 'bottom' | 'bottom-right' | 'bottom-left' | 'center-right' | 'center-left'

-- only used with NotifySystem = 'custom'. kind = 'success' | 'error' | 'warning' | 'info'
Config.Notify = function(msg, kind, duration)
    lib.notify({ description = msg, type = kind == 'info' and 'inform' or kind, duration = duration })
end

--  ██████╗██╗  ██╗ █████╗ ██╗███╗   ██╗███████╗
-- ██╔════╝██║  ██║██╔══██╗██║████╗  ██║██╔════╝
-- ██║     ███████║███████║██║██╔██╗ ██║███████╗
-- ██║     ██╔══██║██╔══██║██║██║╚██╗██║╚════██║
-- ╚██████╗██║  ██║██║  ██║██║██║ ╚████║███████║
--  ╚═════╝╚═╝  ╚═╝╚═╝  ╚═╝╚═╝╚═╝  ╚═══╝╚══════╝

-- Chains come from two places:
--   1. chainkit (the studio's Convert tab). Put downloaded chain clothing in this resource's chains/ folder
--      (one folder per chain, its name becomes the label) and press Build. Done, nothing to add here.
--   2. This table, for chain PROPS you already have. Only the model is required.
--
-- Fit them in the studio (/chainstudio). Saved fits go to data/overrides.json and win over these values.
Config.Chains = {
    -- ['my_gold_rope'] = {
    --     label    = 'Gold Rope Chain',
    --     variants = {                               -- one entry per model (texture)
    --         { prop = 'my_gold_rope_prop',   label = 'Gold' },
    --         { prop = 'my_silver_rope_prop', label = 'Silver' },
    --     },
    --     worn = { bone = 39317, pos = { x = 0.0, y = 0.0, z = 0.0 }, rot = { x = 0.0, y = 0.0, z = 0.0 } },
    --     hold = { bone = 18905, pos = { x = 0.12, y = 0.0, z = 0.1 }, rot = { x = 0.0, y = 0.0, z = 0.0 } },
    --     price = 2500,                                -- jewelry store price (Config.Store.DefaultPrice if left out)
    -- },
}

-- Where a chain goes before anyone fits it in the studio.
Config.DefaultFit = {
    worn = { bone = 39317, pos = { x = 0.03, y = 0.06, z = 0.0 }, rot = { x = 0.0, y = 90.0, z = 180.0 } },
    hold = { bone = 18905, pos = { x = 0.10, y = 0.02, z = 0.08 }, rot = { x = 0.0, y = 0.0, z = 0.0 } },   -- left hand: the hold poses raise the left hand
}


-- ██╗    ██╗███████╗ █████╗ ██████╗ ██╗███╗   ██╗ ██████╗
-- ██║    ██║██╔════╝██╔══██╗██╔══██╗██║████╗  ██║██╔════╝
-- ██║ █╗ ██║█████╗  ███████║██████╔╝██║██╔██╗ ██║██║  ███╗
-- ██║███╗██║██╔══╝  ██╔══██║██╔══██╗██║██║╚██╗██║██║   ██║
-- ╚███╔███╔╝███████╗██║  ██║██║  ██║██║██║ ╚████║╚██████╔╝
--  ╚══╝╚══╝ ╚══════╝╚═╝  ╚═╝╚═╝  ╚═╝╚═╝╚═╝  ╚═══╝ ╚═════╝

Config.Wear = {
    Command      = 'chain',        -- Opens the chain menu (take off, hold up, throw, set down ...)
    Keybind      = 'K',            -- Rebindable in Settings > Key Bindings > FiveM. false = command only
    RenderDistance = 120.0,        -- Other players' chains are only drawn within this range
    Anim         = { dict = 'clothingtie', clip = 'try_tie_positive_a', duration = 1600 },  -- putting on / taking off
    KeepOnRelog  = true,           -- A worn chain stays on through relogs and restarts
}

-- ██╗  ██╗ ██████╗ ██╗     ██████╗ ██╗███╗   ██╗ ██████╗
-- ██║  ██║██╔═══██╗██║     ██╔══██╗██║████╗  ██║██╔════╝
-- ███████║██║   ██║██║     ██║  ██║██║██╔██╗ ██║██║  ███╗
-- ██╔══██║██║   ██║██║     ██║  ██║██║██║╚██╗██║██║   ██║
-- ██║  ██║╚██████╔╝███████╗██████╔╝██║██║ ╚████║╚██████╔╝
-- ╚═╝  ╚═╝ ╚═════╝ ╚══════╝╚═════╝ ╚═╝╚═╝  ╚═══╝ ╚═════╝

-- Hold your chain up for everyone to see. While holding: [G] throw it, [E] set it down, [BACKSPACE] put it back on.
Config.Hold = {
    Command = 'chainhold',         -- Toggle holding your chain up. false to disable the command
    Physics = true,                -- the chain swings from the hand (walk, turn, stop). Off = stuck to the hand
    Damping = 0.985,               -- how long it keeps swinging: 0.95 settles fast, 0.99 swings on and on
    Keybind = false,               -- e.g. 'J'
    -- The pose while holding. The studio's Hold tab previews them; pick the one that suits your fits.
    Anim    = 'show',
    Anims   = {
        show   = { label = 'Show off',    dict = 'anim@heists@humane_labs@finale@keycards', clip = 'ped_a_enter_loop', flag = 49 },
        dangle = { label = 'Dangle',      dict = 'amb@world_human_tourist_map@male@base',   clip = 'base',             flag = 49 },
        peace  = { label = 'Peace',       dict = 'mp_player_int_upperpeace_sign',           clip = 'mp_player_int_peace_sign', flag = 49 },
    },
}

-- ████████╗██╗  ██╗██████╗  ██████╗ ██╗    ██╗██╗███╗   ██╗ ██████╗
-- ╚══██╔══╝██║  ██║██╔══██╗██╔═══██╗██║    ██║██║████╗  ██║██╔════╝
--    ██║   ███████║██████╔╝██║   ██║██║ █╗ ██║██║██╔██╗ ██║██║  ███╗
--    ██║   ██╔══██║██╔══██╗██║   ██║██║███╗██║██║██║╚██╗██║██║   ██║
--    ██║   ██║  ██║██║  ██║╚██████╔╝╚███╔███╔╝██║██║ ╚████║╚██████╔╝
--    ╚═╝   ╚═╝  ╚═╝╚═╝  ╚═╝ ╚═════╝  ╚══╝╚══╝ ╚═╝╚═╝  ╚═══╝ ╚═════╝

Config.Throw = {
    Enabled     = true,
    Speed       = 11.0,            -- m/s out of the hand
    Lift        = 2.2,             -- extra upward speed, gives the arc
    MaxDistance = 30.0,            -- server refuses throws that land further than this
    Anim        = { dict = 'weapons@projectile@', clip = 'throw_m_fb_stand', release = 380 },  -- release = ms into the anim
    Catch       = true,            -- a player standing where it lands catches it
    CatchRadius = 1.6,
}

-- ██████╗ ██╗      █████╗  ██████╗██╗███╗   ██╗ ██████╗
-- ██╔══██╗██║     ██╔══██╗██╔════╝██║████╗  ██║██╔════╝
-- ██████╔╝██║     ███████║██║     ██║██╔██╗ ██║██║  ███╗
-- ██╔═══╝ ██║     ██╔══██║██║     ██║██║╚██╗██║██║   ██║
-- ██║     ███████╗██║  ██║╚██████╗██║██║ ╚████║╚██████╔╝
-- ╚═╝     ╚══════╝╚═╝  ╚═╝ ╚═════╝╚═╝╚═╝  ╚═══╝ ╚═════╝

-- Set a chain down anywhere you look: a table, the bar, the floor.
-- [E] place  [SCROLL] turn (hold SHIFT for fine)  [ARROW UP/DOWN] tilt  [BACKSPACE] cancel
Config.Place = {
    Enabled     = true,
    MaxDistance = 3.5,             -- reach from the player
    MaxSlope    = 0.55,            -- surface normal z; lower lets you place on steeper surfaces (walls are refused)
    RotateStep  = 10.0,
    TiltStep    = 10.0,
}

-- ██████╗ ██████╗  ██████╗ ██████╗ ███████╗
-- ██╔══██╗██╔══██╗██╔═══██╗██╔══██╗██╔════╝
-- ██║  ██║██████╔╝██║   ██║██████╔╝███████╗
-- ██║  ██║██╔══██╗██║   ██║██╔═══╝ ╚════██║
-- ██████╔╝██║  ██║╚██████╔╝██║     ███████║
-- ╚═════╝ ╚═╝  ╚═╝ ╚═════╝ ╚═╝     ╚══════╝

-- Chains on the ground (thrown, set down, or dropped in a snatch). Anyone can pick them up.
Config.Drops = {
    Persist        = true,         -- survive restarts (data/drops.json)
    ExpireMinutes  = 0,            -- 0 = never. After this long a chain on the ground is gone for good
    RenderDistance = 60.0,
    PickupDistance = 2.0,
    PickupAnim     = { dict = 'random@domestic', clip = 'pickup_low', duration = 1100 },
    OwnerOnly      = false,        -- true = only the person who put it down can pick it up (thrown chains are always free)
}

-- ███████╗███╗   ██╗ █████╗ ████████╗ ██████╗██╗  ██╗██╗███╗   ██╗ ██████╗
-- ██╔════╝████╗  ██║██╔══██╗╚══██╔══╝██╔════╝██║  ██║██║████╗  ██║██╔════╝
-- ███████╗██╔██╗ ██║███████║   ██║   ██║     ███████║██║██╔██╗ ██║██║  ███╗
-- ╚════██║██║╚██╗██║██╔══██║   ██║   ██║     ██╔══██║██║██║╚██╗██║██║   ██║
-- ███████║██║ ╚████║██║  ██║   ██║   ╚██████╗██║  ██║██║██║ ╚████║╚██████╔╝
-- ╚══════╝╚═╝  ╚═══╝╚═╝  ╚═╝   ╚═╝    ╚═════╝╚═╝  ╚═╝╚═╝╚═╝  ╚═══╝ ╚═════╝

Config.Snatch = {
    Enabled      = true,
    Distance     = 1.8,            -- metres
    Cooldown     = 60,             -- seconds between attempts (win or lose)
    Command      = 'snatch',       -- snatch the closest player in front of you. false = target / keybind only
    Keybind      = false,          -- e.g. 'H'
    TargetLabel  = 'Snatch Chain',
    AllowInVehicle = false,
    Clothing     = false,          -- true = chains worn as CLOTHING can be snatched too (only ones chainkit converted
                                   -- from a clothing resource). Careful: players get those free at the clothing store,
                                   -- so every snatch makes a new chain item. Each one can only be ripped once per 6h.
    ClothingNone = 0,              -- what's left in the accessory slot after a clothing chain is ripped off
    SnapChance   = 0.15,           -- chance the chain snaps and lands on the ground instead of in the snatcher's hand
    FailRagdoll  = 1200,           -- ms the snatcher hits the floor after losing the tug of war. 0 = off
    ProtectedJobs = { 'police', 'ambulance' },  -- on duty, these can't be snatched
    Anim         = { dict = 'melee@unarmed@streamed_variations', clip = 'plyr_takedown_front_slap', duration = 900 },
    Reaction     = { dict = 'anim@mp_player_intcelebrationfemale@face_palm', clip = 'face_palm', duration = 2400 },
    Dispatch     = 0.35,           -- chance police get an alert (see Config.Dispatch). 0 = never
}

-- ████████╗██╗   ██╗ ██████╗      ██████╗ ███████╗    ██╗    ██╗ █████╗ ██████╗
-- ╚══██╔══╝██║   ██║██╔════╝     ██╔═══██╗██╔════╝    ██║    ██║██╔══██╗██╔══██╗
--    ██║   ██║   ██║██║  ███╗    ██║   ██║█████╗      ██║ █╗ ██║███████║██████╔╝
--    ██║   ██║   ██║██║   ██║    ██║   ██║██╔══╝      ██║███╗██║██╔══██║██╔══██╗
--    ██║   ╚██████╔╝╚██████╔╝    ╚██████╔╝██║         ╚███╔███╔╝██║  ██║██║  ██║
--    ╚═╝    ╚═════╝  ╚═════╝      ╚═════╝ ╚═╝          ╚══╝╚══╝ ╚═╝  ╚═╝╚═╝  ╚═╝

-- A snatch is a fight: both players mash the same key, the server moves the rope.
-- Restrained, hands up and downed players can't fight back, the chain just comes off.
Config.Tug = {
    Enabled    = true,
    Duration   = 5000,             -- ms
    Key        = 22,               -- control id (22 = SPACE). Shown on screen as Config.Tug.KeyLabel
    KeyLabel   = 'SPACE',
    Push       = { snatcher = 7.0, victim = 7.5 },   -- rope per press
    MinHitInterval = 85,           -- ms. Server-side rate limit, macros do nothing
    WinAt      = 100,
    Blindside  = { Enabled = true, Angle = 70, Start = 25 },  -- grab from behind = head start
    TieGoesTo  = 'victim',
}

-- Statebag keys checked on the victim (covers most police / ambulance scripts)
Config.RestrainedStates = { 'isCuffed', 'cuffed', 'handcuffed', 'isHandcuffed', 'ziptied', 'isTied' }
Config.DownedStates     = { 'isDead', 'dead', 'down', 'isDown', 'inLastStand', 'laststand' }
Config.HandsUpAnim      = { dict = 'random@mugging3', clip = 'handsup_standing_base' }

--      ██╗███████╗██╗    ██╗███████╗██╗     ██████╗ ██╗   ██╗    ███████╗████████╗ ██████╗ ██████╗ ███████╗
--      ██║██╔════╝██║    ██║██╔════╝██║     ██╔══██╗╚██╗ ██╔╝    ██╔════╝╚══██╔══╝██╔═══██╗██╔══██╗██╔════╝
--      ██║█████╗  ██║ █╗ ██║█████╗  ██║     ██████╔╝ ╚████╔╝     ███████╗   ██║   ██║   ██║██████╔╝█████╗
-- ██   ██║██╔══╝  ██║███╗██║██╔══╝  ██║     ██╔══██╗  ╚██╔╝      ╚════██║   ██║   ██║   ██║██╔══██╗██╔══╝
-- ╚█████╔╝███████╗╚███╔███╔╝███████╗███████╗██║  ██║   ██║       ███████║   ██║   ╚██████╔╝██║  ██║███████╗
--  ╚════╝ ╚══════╝ ╚══╝╚══╝ ╚══════╝╚══════╝╚═╝  ╚═╝   ╚═╝       ╚══════╝   ╚═╝    ╚═════╝ ╚═╝  ╚═╝╚══════╝

-- Walk up to the jeweller: the camera moves over the counter and the chains float above it.
-- [A]/[D] or wheel  browse      drag  spin      [T] try it on      [ENTER] buy      [ESC] leave
-- Tabs: Buy (cash / bank), Craft (materials instead of money), Repair (chains that snapped in a snatch).
--
-- WHO CAN BUY WHAT
--   Every chain is for sale to everyone unless the studio makes it EXCLUSIVE (Look tab > Owners):
--   an exclusive chain is tied to one or more game licenses. Only those licenses see it in the store
--   and only they can buy it. Anyone else can only get one by snatching it, or being given it.
Config.Store = {
    Enabled       = true,
    Currency      = 'cash',        -- 'cash' | 'bank'
    SellAll       = true,          -- every chain is in the store unless the studio takes it out
    DefaultPrice  = 2500,          -- price of a chain the studio didn't price. The value shown on items too
    OpenMode      = 'both',        -- 'ped' = walk up to the jeweller, 'command' = /chainstore from anywhere (no store),
                                   -- 'both' = the jeweller, or /chainstore while you're standing in the store
    Command       = 'chainstore',

    Locations = {
        {
            label   = 'Vangelico',
            -- The jeweller stands here, behind the counter, facing the way heading says; the chains float in
            -- front of her (display.forward), toward the customers. Stand where the jeweller should be, facing
            -- the customers, and use /chainstorehere (admin) to print your spot.
            coords  = vector3(-623.4660, -230.3607, 38.0571),
            heading = 309.1874,
            ped     = 'u_f_y_jewelass_01',   -- the Vangelico assistant. false = no ped (an [E] prompt instead)
            blip    = { sprite = 617, color = 46, scale = 0.75, label = 'Jewelry Store' },
            display = { forward = 0.70, height = 0.30, camDistance = 0.85, camHeight = 0.12 },
        },
    },

    -- Counter display
    SpinSpeed      = 18.0,
    TransitionTime = 420,
    SideChains     = true,         -- the previous / next chain either side of the featured one, like the backpack shop
    DepthOfField   = true,
    HideProps      = { Enabled = true, Radius = 1.4, MaxSize = 1.2,
                       Models = { 'prop_till_01', 'prop_till_02', 'prop_till_03', 'prop_cash_register_01', 'prop_monitor_01a', 'prop_keyboard_01a' } },

    -- Craft: pay in materials instead of money. One recipe for every chain, or per chain key.
    Craft = {
        Enabled = true,
        Default = { { item = 'gold_bar', label = 'Gold bar', count = 2 }, { item = 'diamond', label = 'Diamond', count = 3 } },
        PerChain = {
            -- ['drop|diamond_cuban_chain|teef_000'] = { { item = 'gold_bar', label = 'Gold bar', count = 4 }, { item = 'diamond', label = 'Diamond', count = 12 } },
        },
        Time = 4000,               -- ms the jeweller works on it
    },

    -- Repair: chains that snap in a snatch come off BROKEN and can't be worn until they're fixed here
    Repair = {
        Rate    = 0.15,            -- of the chain's price
        Minimum = 150,
        Time    = 3000,
    },
}

--  ██████╗ ██╗██╗   ██╗██╗███╗   ██╗ ██████╗
-- ██╔════╝ ██║██║   ██║██║████╗  ██║██╔════╝
-- ██║  ███╗██║██║   ██║██║██╔██╗ ██║██║  ███╗
-- ██║   ██║██║╚██╗ ██╔╝██║██║╚██╗██║██║   ██║
-- ╚██████╔╝██║ ╚████╔╝ ██║██║ ╚████║╚██████╔╝
--  ╚═════╝ ╚═╝  ╚═══╝  ╚═╝╚═╝  ╚═══╝ ╚═════╝

-- Hand your chain to someone, put it straight on their neck, or swap chains with them (couples).
-- They get a prompt: [Y] accept  [X] decline  (rebindable in Settings > Key Bindings > FiveM)
-- ██████╗ ██╗ █████╗ ███╗   ███╗ ██████╗ ███╗   ██╗██████╗     ████████╗███████╗███████╗████████╗███████╗██████╗
-- The diamond tester: a first-person mini game. Use the tester item (or "Test the stones" in a chain's menu), put
-- the probe on each marked stone and hold it steady. Real diamonds fill the bar, moissanite lights the red MOISS
-- light, fakes stall low. The chain item then says what it is. What each chain's stones are: the studio's Look tab
-- (Stones), or /givefakechain for a fake one.
Config.Tester = {
    Enabled       = true,
    Item          = 'nz_diamond_tester',  -- install/ox_inventory.lua has it
    RequireItem   = true,                 -- false: anyone can test from the chain menu without the item
    Stones        = 3,                    -- stones to probe per test
    HoldTime      = 1400,                 -- ms the probe has to stay on a stone
    Jitter        = 1.0,                  -- hand shake (0 = rock steady, 2 = after three coffees)
    DefaultStones = 'diamond',            -- chains the studio didn't set: 'diamond' | 'moissanite' | 'fake' | 'none'
}

-- third-eye a player wearing a chain > Inspect chain (value, made for, snatched from, diamond test)
Config.Inspect = {
    Enabled     = true,
    Distance    = 3.0,
    TargetLabel = 'Inspect chain',
    Command     = 'inspectchain',   -- the same for the player in front of you. false = off
}

Config.Give = {
    Enabled  = true,
    Distance = 2.5,
    Timeout  = 15,                 -- seconds to answer
    Anim     = { dict = 'mp_common', clip = 'givetake1_a', duration = 1400 },
    TakeAnim = { dict = 'mp_common', clip = 'givetake1_b', duration = 1400 },
}

--  █████╗ ██████╗ ██████╗ ███████╗ █████╗ ██████╗  █████╗ ███╗   ██╗ ██████╗███████╗
-- ██╔══██╗██╔══██╗██╔══██╗██╔════╝██╔══██╗██╔══██╗██╔══██╗████╗  ██║██╔════╝██╔════╝
-- ███████║██████╔╝██████╔╝█████╗  ███████║██████╔╝███████║██╔██╗ ██║██║     █████╗
-- ██╔══██║██╔═══╝ ██╔═══╝ ██╔══╝  ██╔══██║██╔══██╗██╔══██║██║╚██╗██║██║     ██╔══╝
-- ██║  ██║██║     ██║     ███████╗██║  ██║██║  ██║██║  ██║██║ ╚████║╚██████╗███████╗
-- ╚═╝  ╚═╝╚═╝     ╚═╝     ╚══════╝╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═══╝ ╚═════╝╚══════╝

-- Chains you sell at the jewelry store can't be picked in the clothing store too. ONLY what you list in
-- Block is blocked, nothing else from your clothing packs is touched. Trying one shows
-- "This chain must be purchased at the jewelry store."
--   illenium-appearance: install the addon in install/illenium-appearance (one file + one line)
--   any other clothing script: Enforce takes a blocked chain back off within a couple of seconds
--
-- Three ways to list a chain (mix them freely):
--   'm|mp_m_mychains|3'                                    one chain: its key from /chainlist or the studio (Look tab)
--   { collection = 'mp_m_mychains', drawables = { 0, 4 } } chains 0 and 4 of that pack (their number inside the pack)
--   { collection = 'mp_f_mychains' }                       every chain in that pack
-- The collection is the clothing file's name after mp_m_freemode_01_ (mp_m_freemode_01_mp_m_mychains^teef_003_u.ydd
-- = collection mp_m_mychains, number 3). Male and female packs are listed separately.

-- Chains your server already streams as CLOTHING (mp_m_freemode_01_pack^teef_###_u.ydd) can be converted too, so
-- they can be snatched and sold at the jewelry store. The accessory slot (teef) also holds ties and scarves, so list
-- the clothing resources that are chains:   Config.ScanResources = { 'my_chain_pack' }   (or 'all')
Config.ScanResources = {}

-- the clothing store rules for the chains listed above
Config.Appearance = {
    Enforce = true,
    Block = {
        -- 'm|mp_m_mychains|3',
        -- { collection = 'mp_m_mychains', drawables = { 0, 1, 4 } },
        -- { collection = 'mp_f_mychains' },
    },
}

-- ███████╗████████╗██╗   ██╗██████╗ ██╗ ██████╗
-- ██╔════╝╚══██╔══╝██║   ██║██╔══██╗██║██╔═══██╗
-- ███████╗   ██║   ██║   ██║██║  ██║██║██║   ██║
-- ╚════██║   ██║   ██║   ██║██║  ██║██║██║   ██║
-- ███████║   ██║   ╚██████╔╝██████╔╝██║╚██████╔╝
-- ╚══════╝   ╚═╝    ╚═════╝ ╚═════╝ ╚═╝ ╚═════╝

-- /chainstudio  - fit chains on the neck and in the hand, name them, take their icons, convert new ones.
-- Who can open it: anyone with the ace below, or an admin in your framework.
--   add_ace group.admin nayzeee.chains allow
Config.Studio = {
    Command = 'chainstudio',
    Ace     = 'nayzeee.chains',
}

Config.Icons = {
    Size            = 512,
    Padding         = 0.08,
    Chroma          = 'green',     -- 'green' | 'magenta' | 'blue'  (pick one the chain doesn't use)
    Coords          = vector3(0.0, 0.0, -150.0),  -- under the map, nothing else renders there
    Fov             = 30.0,
    TextureWait     = 700,         -- ms to let textures stream in before a shot
    SaveToInventory = true,        -- also write into ox_inventory/web/images (see INSTALL)
    Lights = {
        { offset = vector3(-1.2, -1.6, 1.6), intensity = 3.0, range = 6.0 },
        { offset = vector3(1.4, -1.2, 0.8),  intensity = 1.6, range = 6.0 },
        { offset = vector3(0.0, 1.5, 1.2),   intensity = 1.2, range = 5.0 },
    },
}

-- ████████╗███████╗██╗  ██╗████████╗
-- ╚══██╔══╝██╔════╝╚██╗██╔╝╚══██╔══╝
--    ██║   █████╗   ╚███╔╝    ██║
--    ██║   ██╔══╝   ██╔██╗    ██║
--    ██║   ███████╗██╔╝ ██╗   ██║
--    ╚═╝   ╚══════╝╚═╝  ╚═╝   ╚═╝

Config.Text = {
    menu_title      = 'Chain',
    no_chain        = 'You\'re not wearing a chain.',

    -- the chain's menu (use the item, or /chain)
    menu_title      = 'Chains',
    menu_wearing    = 'Wearing',
    menu_wear       = 'Put on',          menu_wear_d    = 'Wear it',
    menu_takeoff    = 'Take off',        menu_takeoff_d = 'It stays in your pockets',
    menu_hold       = 'Hold up',         menu_hold_d    = 'Show it off: throw it or set it down from your hand',
    menu_place      = 'Set down',        menu_place_d   = 'Set it down anywhere you look',
    menu_give       = 'Hand to someone', menu_give_d    = 'Give it to the person in front of you',
    menu_puton      = 'Put it on them',  menu_puton_d   = 'Straight on their neck, theirs goes in their pockets',
    menu_swap       = 'Swap chains',     menu_swap_d    = 'You both wear the other one\'s chain',
    menu_test       = 'Test the stones', menu_test_d    = 'Diamond tester: real, moissanite or fake?',

    -- the diamond tester
    tester_title    = 'Diamond tester',
    tester_pick     = 'Test which chain?',
    tester_aim      = 'Put the probe on a marked stone and hold it steady',
    tester_none     = 'You need a diamond tester.',
    tester_already  = 'Tested: %s',
    tester_diamond  = 'Real diamonds',
    tester_moiss    = 'Moissanite',
    tester_fake     = 'Fake stones',
    tester_none_stones = 'No stones in it',
    tester_slip     = 'Keep it on the stone',
    tester_next     = 'Next',
    tester_r_diamond = 'Diamond',
    tester_r_moiss  = 'Moissanite',
    tester_r_low    = 'Low',
    tester_r_none   = 'None',
    tester_say_full = 'Full bar',
    tester_say_moiss = 'Full bar… and the MOISS light',
    tester_say_low  = 'The bar stalls low',
    tester_say_none = 'Nothing at all',
    tester_sub_ok   = 'Every stone conducts like diamond.',
    tester_sub_bad  = 'Not what it looks like.',
    tester_sub_none = 'There’s nothing in it to test.',
    hint_tester     = '<kc>Mouse</kc> Aim  <kc>LMB</kc> Hold on a stone  <kc>Scroll</kc> Lean in  <kc>Backspace</kc> Stop',
    put_on          = 'Put on',
    take_off        = 'Take off',
    hold_up         = 'Hold up',
    stop_holding    = 'Put it back on',
    throw           = 'Throw',
    set_down        = 'Set down',
    in_pockets      = 'In your pockets',
    pick_up         = 'Pick up',
    pick_up_wear    = 'Pick up & wear',
    wearing         = 'You put on your %s.',
    took_off        = 'You took off your %s.',
    no_room         = 'No room in your pockets.',
    too_heavy       = 'You are carrying too much for this chain.',
    no_item         = 'The chain item is not installed on this server yet (an admin has to add nz_chain to the inventory).',
    already_wearing = 'Take your chain off first.',
    too_far         = 'Too far away.',
    bad_spot        = 'You can\'t put it there.',
    cooldown        = 'Wait %ss before trying again.',
    no_target       = 'No one close enough.',
    nothing_to_take = 'They aren\'t wearing a chain.',
    protected       = 'You can\'t snatch from them.',
    snatched        = 'You snatched a %s!',
    got_snatched    = '%s snatched your %s!',
    held_on         = 'You held on to your chain.',
    lost_tug        = 'They held on to it.',
    snapped         = 'The chain snapped and hit the floor!',
    caught          = 'You caught a %s!',
    thrown          = 'You threw your %s.',
    no_admin        = 'You can\'t use the chain studio.',
    busy            = 'You\'re busy.',
    hint_hold       = '<kc>G</kc> Throw  <kc>E</kc> Set down  <kc>Backspace</kc> Put it back on',
    hint_place      = '<kc>E</kc> Place  <kc>Scroll</kc> Rotate  <kc>↑ ↓</kc> Tilt  <kc>Backspace</kc> Cancel',
    hint_pickup     = '<kc>E</kc> Pick up %s',
    tug_you         = 'Snatching',
    tug_them        = 'Holding on',
    broken          = 'This chain is broken. Get it repaired at the jewelry store.',
    jewellery_only  = 'This chain must be purchased at the jewelry store.',
    store_title     = 'Jewelry Store',
    bought          = 'You bought a %s.',
    crafted         = 'The jeweller made you a %s.',
    repaired        = 'Your %s is good as new.',
    no_money        = 'You can\'t afford that.',
    no_materials    = 'You don\'t have the materials.',
    not_yours       = 'That chain is made for someone else.',
    give            = 'Give',
    put_on_them     = 'Put it on them',
    swap            = 'Swap chains',
    offer_give      = '%s wants to give you their %s',
    offer_puton     = '%s wants to put their %s on you',
    offer_swap      = '%s wants to swap chains with you',
    offer_sent      = 'Waiting for them to answer...',
    offer_declined  = 'They said no.',
    offer_expired   = 'They didn\'t answer.',
    gave            = 'You gave them your %s.',
    got_given       = 'You got a %s.',
    swapped         = 'You swapped chains.',
    hint_offer      = '<kc>Y</kc> Accept  <kc>X</kc> Decline',
}

-- Police alert when a snatch happens (runs on the VICTIM's client, Config.Snatch.Dispatch = chance). Examples below.
Config.Dispatch = function(coords, snatcherSrc)
    -- ps-dispatch:
    -- exports['ps-dispatch']:CustomAlert({ coords = coords, message = 'Chain Snatching', dispatchCode = '10-31',
    --     description = 'Someone had their chain snatched', radius = 0, sprite = 156, color = 1, scale = 1.0, length = 3 })
    -- cd_dispatch / qs-dispatch / core_dispatch: send your own alert here.
end

-- Return true to block snatching at a spot (client side, for UX). Safezones, hospitals, your own zones ...
Config.IsInNoSnatchZone = function(coords)
    return false
end

-- A clothing chain was ripped off this player (runs on the VICTIM's client). Save their outfit here so it
-- doesn't come back on relog. Examples:
Config.OnClothingChainRemoved = function(ped)
    -- illenium-appearance:
    -- if GetResourceState('illenium-appearance') == 'started' then
    --     TriggerServerEvent('illenium-appearance:server:saveAppearance', exports['illenium-appearance']:getPedAppearance(ped))
    -- end
end
