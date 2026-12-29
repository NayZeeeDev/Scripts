Config = {}

Config.Debug = false
Config.Framework = 'esx'          -- 'esx' or 'qb'
Config.Locale = { currency = '$' }
Config.NotifyTime = 3000          -- ms a notification stays on screen

-- on/off switches for whole parts of the script (Boss Panel > Events & Switches changes them live)
Config.Access = { street = true, dealers = true, launder = true }

--[[ ------------------------------------------------------------------------
    STOLEN CONTRABAND
    Anything on this list that a player receives (from any robbery script, looting a
    player, a stash...) goes straight into the stash bag they carry until it is full.
    category : 'narcotics' | 'jewelry' | 'marked'
    value    : base value of ONE item (fences multiply this)
    units    : space one item takes in a stash bag
    Items that are also in Config.DrugList (street baggies) are never stashed.
--------------------------------------------------------------------------- ]]
Config.Categories = {
    narcotics = { label = 'Narcotics',    icon = 'cannabis' },
    jewelry   = { label = 'Jewelry',      icon = 'gem' },
    marked    = { label = 'Marked Bills', icon = 'money-bill-wave' },
}

Config.Contraband = {
    coke_brick       = { label = 'Cocaine Brick',    category = 'narcotics', value = 3500, units = 5 },
    weed_brick       = { label = 'Weed Brick',       category = 'narcotics', value = 1500, units = 5 },
    meth_brick       = { label = 'Meth Brick',       category = 'narcotics', value = 3000, units = 5 },
    weed_jar         = { label = 'Jar of Weed',      category = 'narcotics', value = 350,  units = 2 },
    lean_jar         = { label = 'Jar of Lean',      category = 'narcotics', value = 400,  units = 2 },
    rolex            = { label = 'Stolen Watch',     category = 'jewelry',   value = 1200, units = 1 },
    gold_chain       = { label = 'Gold Chain',       category = 'jewelry',   value = 800,  units = 1 },
    diamond_ring     = { label = 'Diamond Ring',     category = 'jewelry',   value = 1500, units = 1 },
    diamond          = { label = 'Loose Diamond',    category = 'jewelry',   value = 2500, units = 1 },
    marked_bills     = { label = 'Marked Bills',     category = 'marked',    value = 1000, units = 2 },
    vault_cash_stack = { label = 'Vault Cash Stack', category = 'marked',    value = 2500, units = 3 },
}

--[[ ------------------------------------------------------------------------
    STASH BAG  (one on your back; full bags go in a trunk so you can start another)
--------------------------------------------------------------------------- ]]
Config.Bags = {
    item            = 'stash_bag',
    emptyItem       = 'empty_stash_bag',
    requireEmptyBag = false,          -- true = loot only gets stashed if you carry an empty duffel
    capacity        = 20,             -- space per bag (see Contraband.units)
    command         = 'stashbag',     -- inspect the bag on your back (and skim bricks)
    radial          = true,
    bar             = true,           -- bag fill bar on screen while you carry a bag

    -- on your back: MP characters wear GTA's own heist duffel in the bag clothing slot, so it sits on the
    -- back properly and everyone sees it. Whatever bag/backpack they had on comes back when the stash bag is gone.
    clothing        = { component = 5, male = { 45, 0 }, female = { 45, 0 } },   -- false = always use the prop
    -- fallback for non-MP ped models (and if clothing = false)
    prop            = { model = `hei_p_m_bag_var22_arm_s`, bone = 24818, pos = vec3(-0.07, -0.18, 0.0), rot = vec3(0.0, 90.0, 175.0) },
    heavyClipset    = 'move_m@bag',   -- walk style once the bag is full (false = off)
    renderDistance  = 80.0,

    blockOxContainers = true,         -- keep stash bags out of ox trunks/gloveboxes/stashes (use the boot option)

    trunk = {
        requireFull    = true,        -- only full bags can be loaded
        default        = 6,
        classes        = { [2] = 8, [12] = 10, [20] = 10 },   -- SUVs 8, vans 10, commercial 10
        blockedClasses = { [8] = true, [13] = true, [14] = true, [15] = true, [16] = true, [21] = true },
        distance       = 2.5,
        loadTime       = 2000,
        sellRange      = 15.0,        -- parked this close to a fence to sell straight from the trunk
    },

    drop = {
        onDeath     = true,
        onCuffed    = true,
        model       = `hei_p_m_bag_var22_arm_s`,
        expireMins  = 60,
        pickupTime  = 2500,
        seizeTime   = 3500,
        policeJobs  = { police = true, sheriff = true, state = true, sasp = true, lssd = true },
        seizeReward = 0,
    },
}

-- How the client decides the player is downed / restrained. Point these at your scripts.
Config.IsDowned = function()
    local ped = PlayerPedId()
    return IsEntityDead(ped) or IsPedDeadOrDying(ped, true) or LocalPlayer.state.isDead == true or LocalPlayer.state.dead == true
end
Config.IsRestrained = function()
    local ped = PlayerPedId()
    return IsPedCuffed(ped) or LocalPlayer.state.handcuffed == true or LocalPlayer.state.isCuffed == true or LocalPlayer.state.cuffed == true
end

--[[ ------------------------------------------------------------------------
    BRICK SKIMMING  (cut a brick in your bag into baggies for the street corner)
    'give' should be a street item from Config.DrugList.
--------------------------------------------------------------------------- ]]
Config.Skim = {
    coke_brick = { give = 'cokebaggy',  amount = 8,  valueLoss = 0.10, maxPerBrick = 1, time = 6000 },
    weed_brick = { give = 'weed_baggy', amount = 10, valueLoss = 0.10, maxPerBrick = 1, time = 6000 },
    meth_brick = { give = 'meth_baggy', amount = 8,  valueLoss = 0.10, maxPerBrick = 1, time = 6000 },
}

--[[ ------------------------------------------------------------------------
    DYE PACKS
--------------------------------------------------------------------------- ]]
Config.DyePack = {
    jammerItem    = 'dyepack_jammer',
    consumeJammer = true,
    allowDisarm   = true,
    disarmTime    = 8000,
    disarmFail    = 0.30,
    noJammer      = 'reject',         -- 'reject' = fence refuses the bag, 'ruin' = the bills are destroyed
}

--[[ ------------------------------------------------------------------------
    LIVE MARKET
--------------------------------------------------------------------------- ]]
Config.Market = { enabled = true, interval = 30, swing = 0.10 }
Config.Tiers = {
    { min = 0.95, label = 'Highest' },
    { min = 0.80, label = 'High' },
    { min = 0.62, label = 'Medium' },
    { min = 0.45, label = 'Low' },
    { min = 0.00, label = 'Very Low' },
}

--[[ ------------------------------------------------------------------------
    BURNER PHONE  (NaySung UI - contacts, texts, quick replies)
--------------------------------------------------------------------------- ]]
Config.Burner = {
    command     = 'burner',
    item        = 'burner_phone',
    requireItem = true,               -- the command also needs the item
    keepTexts   = 40,                 -- messages kept per contact
    ledgerSize  = 40,                 -- entries shown in the Ledger tab
    -- Every burner gets its own SIM the first time it's used. Texts live on the SIM:
    -- burn it and they're gone; get searched and whoever holds the phone can read it (read-only).
    burnTime    = 4000,
    calls       = true,               -- players can call each other's burner numbers. Voice needs pma-voice.
    -- another voice script: a server function that puts a player on a call channel (0 = off the call) and returns true
    setCall     = nil,                -- function(src, channel) exports['your-voice']:SetCall(src, channel) return true end
}

--[[ ------------------------------------------------------------------------
    VOICES  (Fish Audio - fish.audio)
    Every fence line is turned into an MP3 ahead of time, so nothing calls the
    API while people play and no key ever sits on the server.
      1. On fish.audio open a voice and copy the id from its link
         (fish.audio/m/<id>) into that fence's  voice = { id = '...' }
      2. In a terminal inside this folder (Node 18+):
           PowerShell:  $env:FISH_API_KEY="your key"; node tools/fish-voices.js
         The key stays in that terminal only - never put it in this file.
      3. Restart the resource.
    Change a line later and run the tool again - it only makes what's missing
    and removes the old files.  style = emotion tags sent to Fish only (not shown).
--------------------------------------------------------------------------- ]]
Config.Voices = {
    enabled = true,
    volume  = 0.85,           -- 0.0 - 1.0
    model   = 's3-pro',       -- Fish model: 's3-pro' (paid), 's3-pro-free' (for testing, don't sell clips made with it), 's2-pro'
    speed   = 1.0,            -- 0.5 - 2.0
}

--[[ ------------------------------------------------------------------------
    PAYOUTS  every dealer pays in dirty money (black_money), with a burner-phone text.
    OG Tre washes dirty money into the bank for a cut.
--------------------------------------------------------------------------- ]]
Config.Payout = {
    delay = { min = 3, max = 8 },   -- seconds after you hand the bag over (direct fences)
}

--[[ ------------------------------------------------------------------------
    REPUTATION  (per dealer, shown on the burner's Rep tab)
    bonus    = extra on top of the dealer's price
    cooldown = multiplier on the dealer's wait between sales
--------------------------------------------------------------------------- ]]
Config.Rep = {
    perDeal     = 10,                 -- points per bag deal
    perThousand = 4,                  -- + points per $1,000 paid
    tiers = {
        { name = 'Stranger', points = 0,    bonus = 0.00, cooldown = 1.00 },
        { name = 'Known',    points = 100,  bonus = 0.03, cooldown = 0.85 },
        { name = 'Trusted',  points = 350,  bonus = 0.06, cooldown = 0.70 },
        { name = 'Plug',     points = 900,  bonus = 0.10, cooldown = 0.50 },
    },
    requestTier = 2,                  -- Known+ get job requests from that dealer
    launderTier = 2,                  -- Known+ can get bills washed (dealers with `launder`)
    pickupTier  = 3,                  -- Trusted+ unlocks Kenji's garage pickup
}

--[[ ------------------------------------------------------------------------
    HEAT  (yours, 0-100, decays over time) and dealer heat (a dealer goes dark)
--------------------------------------------------------------------------- ]]
Config.Heat = {
    max          = 100,
    decayPerMin  = 1.5,
    fenceSale    = 4,                 -- per bag sold to a dealer
    streetSale   = 2,
    snitched     = 15,                -- a buyer or witness called it in
    dealer = {
        perSale        = 6,           -- dealer heat per deal
        perAlert       = 30,          -- a police alert at his spot
        decayPerMin    = 2,
        threshold      = 100,         -- at this heat he goes dark
        offlineMinutes = { min = 8, max = 15 },
        randomPerHour  = 0.15,        -- chance per hour he goes dark on his own (cops sitting on the block)
    },
}

--[[ ------------------------------------------------------------------------
    POLICE ALERTS  (sent through your dispatch script, auto-detected)
    dispatch: 'auto' | 'wasabi_mdt' | 'cd_dispatch' | 'rcore_dispatch' | 'ps-dispatch'
              | 'qs-dispatch' | 'core_dispatch' | 'custom' | false
    'auto' picks wasabi_mdt first when it's running. Its calls are made on the server and
    show up in the MDT dispatch board, HUD and blips (see install/wasabi_mdt.md).
--------------------------------------------------------------------------- ]]
Config.Police = {
    dispatch  = 'auto',
    -- jobs that count as police (minCops, tips, seizing, searching drops, /stakeout).
    -- Add any extra wasabi_mdt departments here too so the target options show for them.
    jobs      = { 'police', 'sheriff', 'state', 'sasp', 'lssd' },
    mdtOfficers = true,       -- also count anyone wasabi_mdt says is an officer (its departments + staff override)
    mdt = {                   -- wasabi_mdt calls
        type     = 'drugs',              -- falls back to 'disturbance' if wasabi_mdt's config doesn't have it
        priority = 2,                    -- street sales; dealer sales send 3, dead drop tips 3, stakeout hits 4
        sender   = 'Anonymous Caller',
    },
    code      = '10-15',
    blip      = { sprite = 51, colour = 1, scale = 1.0, time = 5 },
    fenceSale = { base = 0.04, perBag = 0.02, perHeat = 0.003, perWitness = 0.01, max = 0.6 },
    streetSale= { base = 0.03, perHeat = 0.003, perWitness = 0.01, max = 0.6 },
    -- 'custom': called on the seller's client with { coords, title, message, code, jobs, blip }
    custom    = function(data) end,
}

--[[ ------------------------------------------------------------------------
    SUPPLY & DEMAND  (flooding one dealer with one category drops his price; it recovers)
--------------------------------------------------------------------------- ]]
Config.Saturation = {
    enabled       = true,
    perThousand   = 1.0,              -- points added per $1,000 of value sold in a category
    dropPerPoint  = 0.015,            -- price drop per point (20 points = -30%)
    floor         = 0.60,             -- never below 60% of his price
    recoverPerMin = 0.5,              -- points that wear off each minute
}

--[[ ------------------------------------------------------------------------
    DRUG QUALITY  (narcotics only; robbery scripts can set metadata.quality 0-100)
--------------------------------------------------------------------------- ]]
Config.Quality = {
    default  = 100,
    skimHit  = 40,                    -- quality lost by a brick stack that got fully skimmed
    tiers = {
        { min = 90, label = 'Pure',  mult = 1.00 },
        { min = 70, label = 'Good',  mult = 0.90 },
        { min = 45, label = 'Cut',   mult = 0.75 },
        { min = 0,  label = 'Trash', mult = 0.50 },
    },
}

--[[ ------------------------------------------------------------------------
    DEALER REQUESTS  ("Need 3 watches in 30, paying 1.3x" - texted to Known+ players)
--------------------------------------------------------------------------- ]]
Config.Requests = {
    enabled   = true,
    every     = 10,                   -- minutes between rolls
    chance    = 0.35,                 -- per roll, per player with a burner
    maxActive = 2,
    minutes   = { min = 20, max = 45 },
    bonus     = { min = 1.20, max = 1.50 },
    repBonus  = 25,
}

--[[ ------------------------------------------------------------------------
    BOSS PANEL  (/drugpanel - live economy + player management, saved as DB overrides)
--------------------------------------------------------------------------- ]]
Config.Admin = {
    command = 'drugpanel',
    ace     = 'cs_drugselling.admin',             -- add_ace group.admin cs_drugselling.admin allow
    groups  = { admin = true, superadmin = true, god = true },
}

--[[ ------------------------------------------------------------------------
    FENCES
    mode    'direct'  = hand the bag over; the dirty money lands a few
                        seconds later and a text lands on the burner phone
            'dropbox' = leave bags in a drop box, wired after a short count
    rates   multiplier per category (1.0 = full base value)
    demand  (optional) the fence switches what he wants every few minutes:
            the wanted category pays `want`, everything else pays `other`
    account where the money goes ('black_money' by default | 'money' | 'bank')
    front   (optional) product he fronts you once you're Trusted (see Config.Credit)
    model / components            -> the ped (base-game peds only; components = { {slot, drawable, texture}, ... } is optional)
    animDict+animName | scenario  -> what he's doing
    prop   = { model, bone, pos, rot }   something in his hand
    weapon = 'WEAPON_X'                  a weapon in his hand (actionMode = ready stance)
    lines  what he says in the face-to-face conversation (random pick, all voiced)
    texts  the burner-phone text when the money is sent (%s = amount)
    No map blips: players get the location from the burner phone ("Where you at?").
--------------------------------------------------------------------------- ]]
Config.FencePedDefaults = {
    pedType       = 4,
    fallbackModel = `a_m_m_og_boss_01`,
    loadTimeout   = 5000,
    spawnDistance = 80.0,
    snapToGround  = true,
    interactDistance = 2.5,
}

Config.Fences = {
    jessyp = {
        label   = 'Dusty',
        place   = 'Sandy Shores Trailer Park',
        enabled = true,
        mode    = 'dropbox',
        model   = `a_m_y_methhead_01`,   -- trailer park meth cook (White American)
        coords  = vec4(1985.20, 3812.40, 32.20, 300.0),
        animDict = 'anim@safehouse@bong', animName = 'bong_stage3',             -- hitting the bong
        prop    = { model = `hei_heist_sh_bong_01`, bone = 18905, pos = vec3(0.10, -0.25, 0.0), rot = vec3(95.0, 190.0, 180.0) },
        rates   = { narcotics = 1.00, jewelry = 0.50, marked = 0.40 },          -- 2nd best for drugs
        account = 'black_money',
        risk    = 0.8,                                                           -- police alert multiplier at his spot
        cooldown = 60,
        front   = { { item = 'weed_baggy', qty = 30, price = 30 }, { item = 'meth_baggy', qty = 15, price = 55 } },   -- what he fronts you (Trusted+)
        contact = { number = '(555) 013-3865', about = 'Drugs pay good. Leaves the money by wire once it is counted.' },
        dropbox = {
            model  = `prop_box_wood05a`,
            coords = vec4(1988.10, 3815.30, 32.20, 30.0),
            delay  = { min = 15, max = 30 },   -- seconds to "count it" before the wire
            payout = 'wire',                   -- 'wire' = paid straight to you (dirty money), 'stash' = collect at the drop box
            trunk  = true,
        },
        voice   = { id = 'ecef5efd79bb49c7bcbf3511fff8d20c', style = '[nervous, fast, slightly paranoid]' },
        lines = {
            greet    = { 'Yo, yo. You got something for me or what?', "Keep it down, man. What'd you bring?", 'Okay, okay, okay. Talk to me. Fast.',
                         "Yo, you weren't followed, right? Right?", "Dude, you're making me nervous just standing there. Show me.", 'Alright, what are we working with, yo?' },
            noBag    = { "You're empty-handed, yo. Come back with a bag.", 'No bag? Then why are you even here, man?', 'Dude. Bag first. Then we talk.' },
            done     = { "Box it and bounce. I'll hit your phone when it's counted.", 'Cool, cool. Text comes when the money moves.', "Alright, it's in. Money hits you in a few, yo.",
                         "That's legit. Watch your phone.", "Nice. Like, actually nice. I'll send it.", 'Done and done. Now get out of here.' },
            hot      = { "Those bills are hot, man. I'm not touching dye packs.", "Yo, that's dye pack money. No way. Jam it first.", 'Are you trying to get me caught? That cash is marked.' },
            rates    = { 'Product, I pay real good. Everything else, I\'m just being nice.', "Drugs, yeah, I'm your guy. Watches and cash, not so much.",
                         "I'm all about the product, yo. The rest I barely want." },
            bye      = { 'Later.', 'Stay out of sight, yo.', 'Go, go, go.', "Don't call me, I'll text you.", 'Peace, man.' },
            cooldown = { 'Whoa, slow down. Give me a minute, yo.', "Dude, I'm still counting the last one.", 'Too fast, man. Come back in a bit.' },
            cancel   = { 'Changed your mind? Whatever, yo.', 'Okay, cool. Forget it then.' },
            cut      = { "Dude, this is stepped on. I'll take it, but it's worth less.", "Yo, somebody cut this. Price goes down, man." },
            request  = { "Yo! That's exactly what I asked for. Bonus is coming.", "Nice, you actually came through. Extra's on the way." },
            front    = { "Okay, okay. Take it. But I need my money back in an hour, yo.", "I'm fronting you, man. Don't make me regret it." },
            owe      = { "Dude. You owe me. Pay me first.", "Yo, where's my money? We're not doing anything till I get paid." },
            paid     = { "Okay, cool. We're square, yo.", "Nice. Debt's clear. Thank you." },
            drop     = { "Don't come to the trailer, man. I'll text you a spot.", "Too hot here. I'll send you a drop." },
        },
        texts = {
            paid = { "Counted. Sent %s. We're good yo", "%s dropped. Don't spend it dumb", 'All there. %s sent. Peace' },
            heat = { "Yo cops are all over the park. Don't come by for a while", "Somebody's watching the trailer. Stay away yo" },
            back = { "Okay it's chill again. Box is open", "Cops left. Come through" },
            request = { "Yo I need %d %s in %d min. Paying %.1fx", "Can you get me %d %s? %d min. I'll do %.1fx" },
        },
    },

    vonny = {
        label   = 'Big Purp',
        place   = 'Grove Street',
        enabled = true,
        mode    = 'direct',
        model   = `g_m_y_ballaorig_01`,   -- Ballas OG, hood dealer (Black American)
        coords  = vec4(118.0357, -1951.0557, 20.7459, 46.0275),
        weapon  = 'WEAPON_COMPACTRIFLE', actionMode = true,                     -- holding the rifle at the ready
        rates   = { narcotics = 1.00, jewelry = 1.00, marked = 1.00 },
        demand  = { every = 20, want = 1.05, other = 0.45 },                    -- what he pays changes every 20 min
        account = 'black_money',
        risk    = 1.2,                                                           -- police alert multiplier at his spot
        cooldown = 45,
        front   = { { item = 'cokebaggy', qty = 15, price = 65 }, { item = 'cokebaggy', qty = 40, price = 60 } },
        contact = { number = '(555) 019-8812', about = 'Buys whatever he needs right now. Ask him what he wants.' },
        trunkSell = true,
        voice   = { id = 'fd1d6c53cacf45ef9edfa6fb920a2e49', style = '[low, calm, street]' },
        lines = {
            greet    = { "What's good? Show me what you working with.", 'You pulling up heavy or what?', "Talk to me. I ain't got all day.",
                         'Slide in, let me see it.', 'You came to the right spot. What you got?', "Ayy, what's the move?" },
            noBag    = { "You ain't carrying nothing. Don't waste my time.", 'Where the bag at? Come back when you right.', 'Empty handed? Nah, bro.' },
            done     = { "Bet. Check your phone, it's sent.", 'Pleasure doing business. Money on the way.', "That's solid. Paper on the way in a second.",
                         'Good look. Check your phone.', 'We locked in. Sent it already.', "Clean. Keep 'em coming." },
            hot      = { 'Them bills got dye in them. Get a jammer or keep it.', "That paper hot, bro. I ain't touching it like that.", 'Jam them packs first, then we talk.' },
            want_narcotics = { "Right now I need product. Bring me work and I'll pay top.", "Product moving crazy right now. That's what I'm buying." },
            want_jewelry   = { "I'm on jewelry right now. Watches, rocks, chains. I pay up.", "Shine is what I want today. Everything else, I'm cheap." },
            want_marked    = { "I'm taking paper right now. Marked bills, I got a way to clean it.", "Bring me that hot cash. Today I'm paying good for it." },
            bye      = { 'Aight, slide.', 'Keep your head on a swivel.', 'Stay solid.', 'Move smart.', "I'm out. Hit my line." },
            cooldown = { 'Slow down, bro. Give me a minute.', 'Let that last one settle first.', 'Too quick. Come back in a few.' },
            cancel   = { 'Changed your mind? Cool.', 'Aight, forget it.' },
            cut      = { "This work been stepped on. I'm paying less for it.", "Cut product. I'll take it, but the number drops." },
            request  = { "That's what I needed. Extra's in there.", "You came through. Bonus on the way." },
            front    = { "Take this work. I want my bread in an hour.", "I'm fronting you. Don't play with my money." },
            owe      = { "You owe me, bro. Pay up before we talk.", "Where my money at? Square up first." },
            paid     = { "Bet. We even now.", "That's love. Debt cleared." },
            drop     = { "Don't pull up on me. I'll text you a spot.", "Block got eyes. I'll mark you a drop." },
        },
        texts = {
            paid = { 'Sent %s. We good.', '%s dropped. Stay solid.', 'Sent %s. Good look.' },
            heat = { "Opps and cops on the block. Don't pull up", "Block hot right now. Fall back for a minute" },
            back = { "Block cool again. Slide", "We back open" },
            request = { "Need %d %s in the next %d. Paying %.1fx", "Bring me %d %s. %d min. %.1fx on it" },
        },
    },

    bhjeffy = {
        label   = 'Kenji',
        place   = 'Smoke on the Water - Back Room',
        enabled = true,
        mode    = 'direct',
        model   = `g_m_m_chiboss_01`,   -- jewelry + hot cash fence, speaks Japanese
        coords  = vec4(-1164.9958, -1566.7197, 4.4508, 305.7137),
        weapon  = 'WEAPON_COMBATSHOTGUN', actionMode = true,                    -- holding the combat shotgun at the ready
        rates   = { narcotics = 0.50, jewelry = 0.95, marked = 1.00 },          -- best for jewelry, 2nd for marked
        account = 'black_money',
        risk    = 1.0,                                                           -- police alert multiplier at his spot
        cooldown = 45,
        contact = { number = '(555) 017-4420', about = 'Jewelry and hot cash. Do enough business and he sends his driver.' },
        trunkSell = true,
        -- speaks Japanese (the voice files), the dialog box shows the English line as subtitles
        voice   = { id = '2a60cae2b39e435e9521c66a03671282', style = '[calm, low, confident]', say = {
                ["Back room, quick. What you got for me?"] = "奥の部屋だ、早くしろ。何を持ってきた？",
                ["Shine and paper, that's what I like."] = "宝石と札束、それが俺の好みだ。",
                ["Talk to me, I'm listening."] = "話せ。聞いてやる。",
                ["You bring me something nice?"] = "何かいい物を持ってきたか？",
                ["Pull up, let me see that."] = "こっちへ来い、見せてみろ。",
                ["My guy. What we doing today?"] = "よう、兄弟。今日は何の用だ？",
                ["No bag, no business, my guy."] = "バッグがないなら、商売もない。",
                ["You came empty? Come on now."] = "手ぶらで来たのか？ふざけるな。",
                ["Bring me something, then we talk."] = "何か持ってこい。話はそれからだ。",
                ["Clean. Check your phone."] = "綺麗な仕事だ。携帯を見ろ。",
                ["Good doing business. Money's on the way."] = "いい取引だった。金はすぐに届く。",
                ["That's sent, my guy. Phone's gon' light up."] = "送ったぞ。すぐに携帯が鳴る。",
                ["Smooth. Keep it coming."] = "スムーズだな。この調子で頼む。",
                ["We good. Wire's going through now."] = "問題ない。今、金を動かしている。",
                ["That's what I like. Paid."] = "それでいい。支払いは済んだ。",
                ["Dye packs still live. Jam 'em first or walk."] = "染料パックがまだ生きてる。先に止めるか、帰れ。",
                ["That cash is booby trapped. Jammer first."] = "その金には罠が仕掛けてある。まずはジャマーだ。",
                ["I'll take marked bills all day, just not with the packs live."] = "印付きの札ならいくらでも買う。だがパックが生きてるなら断る。",
                ["Jewelry and marked cash, I pay the best in the city. Product, not so much."] = "宝石と印付きの金なら、この街で一番高く買う。ヤクはそれほどでもない。",
                ["Shine and dirty paper, that's my lane. Drugs, I'm low."] = "宝石と汚れた金が俺の専門だ。ヤクは安くしか買わない。",
                ["Bring me watches and hot money. That's where I pay up."] = "時計とヤバい金を持ってこい。それなら高く払う。",
                ["Out the back door."] = "裏口から出ろ。",
                ["Stay low."] = "目立つなよ。",
                ["Be easy."] = "気をつけろ。",
                ["Back door, my guy."] = "裏口だ、兄弟。",
                ["Hit me later."] = "また連絡しろ。",
                ["Hold up, I'm still moving the last one."] = "待て、前のブツをまだ捌いている。",
                ["Give me a minute, my guy."] = "少し待て、兄弟。",
                ["Too fast. Come back in a bit."] = "早すぎる。少ししてから来い。",
                ["Changed your mind? No problem."] = "気が変わったか？構わない。",
                ["All good, another time."] = "いいさ、また今度だ。",
                ["This product's been cut, my guy. I'm paying less."] = "このブツは混ぜ物入りだ。安くしか払わない。",
                ["Stepped on. Price goes down."] = "薄められてる。値段は下がる。",
                ["That's the order. Bonus is going through."] = "注文通りだ。ボーナスも送る。",
                ["Exactly what I asked for. Extra on top."] = "頼んだ通りだ。上乗せしてやる。",
                ["I'll front you, my guy. One hour, then I want mine."] = "前貸ししてやる。一時間後に俺の分を返せ。",
                ["Take it and move it. My money comes back to me."] = "持っていって捌け。俺の金は必ず返せよ。",
                ["You still owe me, my guy. Pay first."] = "まだ借りがあるだろう。先に払え。",
                ["We ain't doing business till I'm paid."] = "払うまでは取引しない。",
                ["Appreciate that. We good."] = "助かる。これで貸し借りなしだ。",
                ["Debt's clear, my guy."] = "借金は清算された。",
                ["Don't come through the bar. I'll text a spot."] = "バーには来るな。場所はメッセージで送る。",
                ["Leave it somewhere for me. I'll send it to you."] = "どこかに置いておけ。場所は送る。",
                ["Bet. My driver's coming through. Garage is on your GPS. Leave the bags and text me."] = "わかった。運転手を行かせる。ガレージはGPSに入れた。バッグを置いたら連絡しろ。",
                ["Marked it for you. Leave the bags and text me."] = "印をつけておいた。バッグを置いたら連絡しろ。",
        } },
        lines = {
            greet    = { 'Back room, quick. What you got for me?', "Shine and paper, that's what I like.", "Talk to me, I'm listening.",
                         'You bring me something nice?', 'Pull up, let me see that.', 'My guy. What we doing today?' },
            noBag    = { 'No bag, no business, my guy.', 'You came empty? Come on now.', 'Bring me something, then we talk.' },
            done     = { 'Clean. Check your phone.', "Good doing business. Money's on the way.", "That's sent, my guy. Phone's gon' light up.",
                         'Smooth. Keep it coming.', "We good. Wire's going through now.", "That's what I like. Paid." },
            hot      = { "Dye packs still live. Jam 'em first or walk.", 'That cash is booby trapped. Jammer first.', "I'll take marked bills all day, just not with the packs live." },
            rates    = { 'Jewelry and marked cash, I pay the best in the city. Product, not so much.', "Shine and dirty paper, that's my lane. Drugs, I'm low.",
                         "Bring me watches and hot money. That's where I pay up." },
            bye      = { 'Out the back door.', 'Stay low.', 'Be easy.', 'Back door, my guy.', 'Hit me later.' },
            cooldown = { "Hold up, I'm still moving the last one.", 'Give me a minute, my guy.', 'Too fast. Come back in a bit.' },
            cancel   = { 'Changed your mind? No problem.', 'All good, another time.' },
            cut      = { "This product's been cut, my guy. I'm paying less.", "Stepped on. Price goes down." },
            request  = { "That's the order. Bonus is going through.", "Exactly what I asked for. Extra on top." },
            front    = { "I'll front you, my guy. One hour, then I want mine.", "Take it and move it. My money comes back to me." },
            owe      = { "You still owe me, my guy. Pay first.", "We ain't doing business till I'm paid." },
            paid     = { "Appreciate that. We good.", "Debt's clear, my guy." },
            drop     = { "Don't come through the bar. I'll text a spot.", "Leave it somewhere for me. I'll send it to you." },
            pickup   = { "Bet. My driver's coming through. Garage is on your GPS. Leave the bags and text me." },
            garage   = { 'Marked it for you. Leave the bags and text me.' },
        },
        texts = {
            paid = { 'Sent %s. Pleasure my guy', '%s on the way', 'Wire went through. %s. Keep it coming' },
            heat = { "Undercovers sitting outside the bar. Stay away", "Back room's hot. Don't come by" },
            back = { "We clear. Back room's open", "All good now. Pull up" },
            request = { "Got a buyer for %d %s. %d min. Paying %.1fx", "Need %d %s in %d min. %.1fx" },
        },
        pickup = {
            enabled       = true,
            cut           = 0.15,
            account       = 'black_money',
            delay         = { min = 120, max = 240 },
            cooldown      = 900,
            garage = { coords = vec4(-1184.60, -1572.40, 4.40, 125.0), radius = 4.0, maxBags = 10 },
            courier = {
                label    = 'Shorty',
                model    = `g_m_y_famca_01`,      -- Families (Black American)
                fallback = `s_m_m_gentransport`,
                vehicle  = `burrito3`,
                spawn    = vec4(-1093.20, -1611.50, 4.40, 35.0),
                parking  = vec4(-1181.90, -1576.80, 4.40, 125.0),
                despawn  = vec4(-1045.00, -1500.00, 4.90, 300.0),
                visibleRange = 250.0,
            },
        },
    },

    heisenberg = {
        label   = 'Tigran',
        place   = 'El Gordo Lighthouse',
        enabled = true,
        mode    = 'direct',
        model   = `g_m_m_armboss_01`,   -- Armenian mob boss, product supplier (Armenian)
        coords  = vec4(3311.1082, 5176.1812, 19.6146, 231.4406),
        weapon  = 'WEAPON_HAZARDCAN',                                          -- holding the hazardous jerry can
        rates   = { narcotics = 1.15, jewelry = 0.35, marked = 0.30 },          -- best for drugs, worst for the rest
        account = 'black_money',
        risk    = 0.5,                                                           -- police alert multiplier at his spot
        minQuality = 90,                                                       -- refuses anything cut
        cooldown = 60,
        front   = { { item = 'meth_baggy', qty = 25, price = 55 }, { item = 'meth_baggy', qty = 60, price = 50 } },
        contact = { number = '(555) 016-1959', about = 'Pays more for product than anyone. Nothing else interests him.' },
        trunkSell = true,
        voice   = { id = 'afdad89c2d34494a81f199e42932888a', style = '[cold, calm, deliberate]' },
        lines = {
            greet    = { 'Say what you came to say.', "I hope you're not wasting my time.", 'You have something for me. Show me.',
                         "Let's be efficient about this.", "I don't do small talk. Product?", "You're late. What do you have?" },
            noBag    = { 'You came here with nothing.', 'No product. No conversation.', "Don't come back empty handed." },
            done     = { 'Acceptable. The money will reach you shortly.', "We're done here. Check your phone.", 'Good. Payment is already on its way.',
                         "That's quality. You'll be compensated.", 'Done. The wire is processing.', "Fine. Don't make me wait next time." },
            hot      = { 'Marked money is a liability. Not interested.', 'Dye packs. Amateur. Neutralize them first.', "I don't touch contaminated money." },
            rates    = { 'Product. Quality product. I pay more than anyone. Everything else, barely.',
                         "Bring me narcotics and you'll never find a better price. The rest is beneath me.", 'Jewelry and cash are not my business. Product is.' },
            bye      = { 'Go.', "We're finished.", 'Leave. Now.', "Don't contact me unless it matters.", 'Be careful out there.' },
            cooldown = { 'Patience. Come back later.', "Not yet. I'm still processing the last one.", 'Too soon.' },
            cancel   = { 'Then stop wasting my time.', 'Fine. Go.' },
            cut      = { "This product has been stepped on. I don't buy garbage.", "Cut. Diluted. Bring me something pure or don't come back." },
            request  = { "Precisely what I asked for. You'll be compensated accordingly.", "Good. That was the order. Bonus included." },
            front    = { "I'm extending you credit. One hour. Do not disappoint me.", "Take it. You have an hour to bring me what you owe." },
            owe      = { "You owe me money. Until that changes, we have nothing to discuss.", "Pay what you owe. Then we talk." },
            paid     = { "Good. Your debt is settled.", "We're square. Don't make a habit of owing me." },
            drop     = { "We shouldn't be seen together. I'll send you a location.", "Not here. I'll text you where to leave it." },
        },
        texts = {
            paid = { '%s transferred.', 'Payment sent. %s.', "%s. We're square." },
            heat = { "There are eyes on the lighthouse. Stay away until I say otherwise.", "Law enforcement nearby. Do not approach." },
            back = { "It's clear. We can resume.", "The situation has resolved. Come." },
            request = { "I need %d %s within %d minutes. %.1fx.", "%d %s. %d minutes. I'll pay %.1fx." },
        },
    },

    kingvon = {
        label   = 'OG Tre',
        place   = 'Forum Drive Apartments',
        enabled = true,
        mode    = 'direct',
        model   = `g_m_y_famdnf_01`,   -- Families OG, Grove Street launderer (Black American)
        coords  = vec4(-141.7161, -1693.4418, 36.1671, 49.8182),
        animDict = 'cellphone@', animName = 'cellphone_text_read_base',          -- holding his phone out
        prop    = { model = `prop_npc_phone_02`, bone = 28422, pos = vec3(0.0, 0.0, 0.0), rot = vec3(0.0, 0.0, 0.0) },
        rates   = { narcotics = 0.60, jewelry = 0.70, marked = 1.10 },          -- best for marked bills
        account = 'black_money',
        risk    = 1.3,                                                           -- police alert multiplier at his spot
        launder = { cut = 0.25, installments = 5, every = 120, min = 1000, max = 250000 },   -- washes dirty money into the bank, minus his cut
        cooldown = 45,
        front   = { { item = 'weed_baggy', qty = 25, price = 30 }, { item = 'cokebaggy', qty = 20, price = 65 } },
        contact = { number = '(555) 064-1994', about = 'Pays the most for marked bills. Washes dirty money into the bank.' },
        trunkSell = true,
        voice   = { id = '1c8d64d9d19d47038f46c0cc068b166e', style = '[confident, calm, Chicago accent]' },
        lines = {
            greet    = { "What's up with it? Show me what you got.", 'You came to the right one. Talk to me.', 'Pull up, what you got for me?',
                         "Speak on it. I'm listening.", 'Ayy, you good? What we doing?', 'Real ones only. What you bringing?' },
            noBag    = { 'You came all this way with nothing? Come on now.', "Where the bag at? Don't play with me.", 'Empty handed? Nah, come back right.' },
            done     = { "That's a bet. Check your phone.", 'We good. Money already moving.', 'Money about to hit. Good look.',
                         "That's solid. Sent it.", 'Locked in. Watch your phone.', 'Bet. Keep that same energy.' },
            hot      = { 'Them bills still got dye in them. Jam it or keep it.', 'Hot paper is my thing, but not with them packs live.', "Jammer first, then I'm paying top." },
            rates    = { "Marked cash, I pay the best. Jewelry, I'm fair. Product, I'm low.", "Bring me that dirty paper. That's where my money at.",
                         "Hot bills? Top dollar. Everything else, it's whatever." },
            bye      = { 'Stay ten toes.', 'Move smart out there.', "I'm gone.", 'Keep your circle small.', 'Hit my line.' },
            cooldown = { 'Slow down, let the last one clear.', 'Give me a minute, bro.', 'Too fast. Come back.' },
            cancel   = { 'Changed your mind? Say less.', 'Cool, another time.' },
            cut      = { "Somebody stepped on this. I'm paying less.", "This cut, bro. Number going down." },
            request  = { "That's what I asked for. Bonus on the way.", "You came through. Extra on the way." },
            front    = { "Take this and move it. You got an hour to bring my money.", "I'm trusting you with this. Don't make me come find you." },
            owe      = { "You still owe me. We ain't talking till I'm paid.", "Where my money at? Pay up first." },
            paid     = { "That's what I like. We square.", "Good. Debt cleared." },
            drop     = { "Don't come here. I'll text you a spot.", "Too many eyes. I'll mark a drop for you." },
            launder  = { "Leave it with me. It comes back clean, a piece at a time.", "Bet. I'll wash it. Watch your bank." },
        },
        texts = {
            paid = { 'Sent %s. On everything.', '%s dropped. Good look.', 'Bet. %s sent.' },
            heat = { "Feds sitting on Grove. Don't come around", "Block hot. Stay away for a minute" },
            back = { "We good again. Pull up", "Block cool. Slide" },
            request = { "Need %d %s in %d. Paying %.1fx", "Get me %d %s. %d min. %.1fx" },
            launder = { "Wash cycle done. %s clean in your bank", "Another piece clean. %s in your bank" },
        },
    },
    scarface = {
        label   = 'Don Miguel',
        place   = 'Vinewood Hills Mansion',
        enabled = true,
        mode    = 'direct',
        model   = `g_m_m_mexboss_01`,   -- cartel boss, drug lord (Mexican)
        coords  = vec4(-824.0566, 806.1860, 202.7841, 22.2123),
        weapon  = 'WEAPON_CARBINERIFLE', actionMode = true,  -- rifle at the ready
        rates   = { narcotics = 1.05, jewelry = 0.80, marked = 0.85 },
        itemBonus = { coke_brick = 1.25 },                   -- cocaine bricks: the best price in the city (1.05 x 1.25)
        account = 'black_money',
        risk    = 1.1,
        cooldown = 60,
        front   = { { item = 'cokebaggy', qty = 50, price = 60 }, { item = 'cokebaggy', qty = 100, price = 55 } },
        contact = { number = '(555) 019-8300', about = 'Pays the most for cocaine. Big fronts for people he trusts.' },
        trunkSell = true,
        voice   = { id = 'daf69c7130eb44c9889d522b6190021f', style = '[intense, confident, Cuban accent]' },
        lines = {
            greet    = { "Okay, chico. What you bring me?", "You come to my house. You better have something good.", "Talk to me. I don't got all night.",
                         "Look at you. You got something for me or what?", "Come in, come in. Show me the merchandise.", "Every day above ground is a good day. What you got?" },
            noBag    = { "You come here with empty hands? To my house?", "No bag? Then you wasting my time, chico.", "Go get something, then you come back." },
            done     = { "Okay. Good. The money is already moving.", "That's beautiful. Check your phone.", "Business is business. You get paid.",
                         "Now we are talking. Money's on the way.", "I like you. Keep bringing me this.", "Done. Don't spend it all in one place." },
            hot      = { "Those bills got dye in them. You think I'm stupid?", "Jam the dye packs first, then we talk money.", "Hot money? Not in my house." },
            rates    = { "Cocaine, I pay more than anybody in this city. The rest, I'm fair.", "You bring me white, I make you rich. Jewelry and cash, it's okay.",
                         "Coke is my business. Everything else is a favor." },
            bye      = { "Go. And don't get followed.", "Okay, chico. Stay out of trouble.", "Watch your back out there.", "We done. Get out of here.", "Next time bring me more." },
            cooldown = { "Slow down. I'm still counting the last one.", "Easy, easy. Come back later.", "Too soon, chico. Give it time." },
            cancel   = { "You change your mind? Okay. Your loss.", "Fine. Another time." },
            cut      = { "Somebody stepped on this. I'm paying you less.", "This is cut, chico. The price goes down." },
            request  = { "That's what I asked for. You get a little extra.", "Now that is service. Bonus is coming." },
            front    = { "I'm giving you this on trust. One hour, I want my money.", "Take it, move it, bring me back what's mine." },
            owe      = { "You owe me money. We don't talk business until I get it.", "Where's my money, chico? Pay first." },
            paid     = { "Good. Now we are square.", "That's how it works. Debt is clean." },
            drop     = { "Don't come to the house. I send you a spot.", "Too many eyes. I mark a drop for you." },
        },
        texts = {
            paid    = { 'Sent %s. Pleasure doing business.', '%s dropped. Keep it coming chico.', 'Done. %s.' },
            heat    = { "Cops parked outside the house. Stay away.", "Too much heat on the hills right now. Don't come." },
            back    = { "It's quiet again. Come by.", "We're clear. The door is open." },
            request = { "I need %d %s in %d min. Paying %.1fx.", "Bring me %d %s. %d min. %.1fx." },
        },
    },
}

--[[ ------------------------------------------------------------------------
    STREET SELLING  /selldrug (or /selldrugs) - street baggies and your own drugs, in a hood zone.
    Pick what you're selling from the menu, take the call, and buyers keep walking up
    until you run out, walk off or type the command again. Higher street level = more
    money per sale and buyers come quicker (Config.levels).
    Stolen goods (Config.Contraband) never sell on the street - they go in the stash bag
    and only dealers buy them.
--------------------------------------------------------------------------- ]]
Config.Street = {
    commands  = { 'selldrug', 'selldrugs' },
    account   = 'black_money',          -- dirty money
    zonesOnly = true,                   -- only inside the hood zones (Boss Panel > Turf, or Config.Zones below)
    zoneBlips = true,                   -- show the hood zones on the map
    minCops   = 0,                      -- police on duty needed to sell on the street
    phoneCall = 5000,                   -- the call before the first buyer shows up (ms)
    interval  = { min = 20, max = 40 }, -- seconds between buyers at the first level (levels make it quicker)
    buyerTimeout = 30,                  -- a buyer who can't reach you in this time gets spooked
    maxDistance  = 30.0,                -- wander this far from where you started and you stop selling
    pedCooldown  = 900,                 -- seconds before the same local buys again (walk-up)
    approach = { enabled = true, label = 'Sell drugs' },   -- third eye a local -> pick the drug -> he buys

    -- buyers who say no, call your product trash, or swing on you
    refusals = {
        enabled       = true,
        base          = 0.08,           -- chance a buyer just isn't feeling it
        perHeat       = 0.002,          -- + per point of your heat
        perLevel      = 0.01,           -- - per street level (regulars trust you)
        lowQuality    = 70,             -- product under this quality (metadata.quality) is "bs"
        lowQualityAdd = 0.30,           -- + refusal chance for bs product
        fight         = 0.30,           -- share of refusals that turn into a fight
        fightLowQuality = 0.60,         -- share when the product is bs
        weapons = { 'WEAPON_UNARMED', 'WEAPON_UNARMED', 'WEAPON_KNIFE', 'WEAPON_BAT', 'WEAPON_BOTTLE' },
        -- grab and run: the buyer takes the product without paying. Chase him, drop him, third eye the body to get it back.
        snatch = {
            enabled   = true,
            chance    = 0.06,               -- per buyer
            perLevel  = 0.008,              -- less per street level
            timeLimit = 300,                -- seconds before he gets away with it
            searchTime = 3000,
            lines = { "Appreciate it, sucker!", "Thanks for the free pack!", "Yoink!", "Catch me if you can!" },
        },
        lines = {
            refuse = { "Nah, I'm good.", "Not today, man.", "Changed my mind.", "Nah, you look like a cop.", "I'm straight, keep it." },
            bs     = { "You selling me some bs?", "This ain't real. Get outta here.", "That's stepped on garbage.", "You think I'm stupid? This is trash." },
            fight  = { "You tryna play me?!", "You sold my boy that trash last week!", "Run me my money back!", "Oh you think this a game?!" },
        },
    },
}

Config.DrugList = {
    weed_baggy = { label = 'Weed', quantity = { min = 1, max = 3 }, price = { min = 45, max = 60 },  leveladd = 15 },
    meth_baggy = { label = 'Meth', quantity = { min = 1, max = 2 }, price = { min = 80, max = 100 }, leveladd = 25 },
    cokebaggy  = { label = 'Coke', quantity = { min = 1, max = 2 }, price = { min = 95, max = 120 }, leveladd = 25 },
}

Config.leaderboardCommand = 'trapleaderboard'
Config.showTrapRank = 'traprank'
Config.maxDisplayedInLeaderBoard = 5
Config.levels = {      -- street level (trap points). percentmore = extra money per sale, speed = buyer wait multiplier
    [1] = { points = 1000,  percentmore = 10, speed = 0.90, lable = 'Corner Boy' },
    [2] = { points = 4000,  percentmore = 20, speed = 0.80, lable = 'Dope Boy' },
    [3] = { points = 6000,  percentmore = 30, speed = 0.70, lable = 'Trapstar' },
    [4] = { points = 10000, percentmore = 40, speed = 0.60, lable = 'OG' },
    [5] = { points = 20000, percentmore = 50, speed = 0.50, lable = 'Kingpin' },
}
Config.StreetStartLabel = 'Lookout'     -- name shown before the first street level

-- XP bar at the bottom of the screen after every street sale (street level) and dealer payout (stash bag level)
Config.XPBar = {
    enabled  = true,
    segments = 15,
    duration = 4500,                  -- ms on screen after the last XP
    colors   = { street = '#08afa2', bag = '#08afa2', xp = '#ffd02e' },   -- teal level blocks, yellow XP text
}

--[[ ------------------------------------------------------------------------
    STASH BAG LEVEL  (selling bags to dealers - separate from the street level)
    percentmore = extra on every dealer deal, speed = multiplier on dealer cooldowns and wire delays
--------------------------------------------------------------------------- ]]
Config.BagLevels = {
    perThousand = 10,                  -- points per $1,000 a dealer pays you
    levels = {
        { points = 0,     percentmore = 0,  speed = 1.00, label = 'Runner' },
        { points = 500,   percentmore = 5,  speed = 0.90, label = 'Mover' },
        { points = 2000,  percentmore = 10, speed = 0.80, label = 'Connect' },
        { points = 6000,  percentmore = 15, speed = 0.70, label = 'Supplier' },
        { points = 15000, percentmore = 20, speed = 0.60, label = 'Cartel' },
    },
}

--[[ ------------------------------------------------------------------------
    TERRITORY  hood zones a gang or crew can own (set owners in /drugpanel > Turf).
    With OP Gangs (op-crime) running, its turf zones and loyalty decide the owners instead,
    and sales are reported to it like its other drug script integrations.
    Outsiders selling on your turf: extra heat, the owners get a text, and the owners
    take a cut of every sale. Owners collect the turf money from the burner (Levels tab).
--------------------------------------------------------------------------- ]]
Config.Territory = {
    enabled      = true,
    -- who runs turf: 'auto' = OP Gangs (op-crime) when it is running, otherwise the built-in turf below
    --                'op-crime' = always OP Gangs, 'builtin' = never OP Gangs
    provider     = 'auto',
    opCrime = {
        resource        = 'op-crime',
        sellInTurfZones = true,   -- /selldrug also works anywhere inside an OP turf zone (not only the hood zones)
        reportSales     = true,   -- every sale in an OP turf zone counts for OP loyalty + gang EXP (op-crime:drugSold)
        ownerCut        = true,   -- outsiders pay the owning gang a cut (Territory.cut) into its dirty money account
        noCutInRivalry  = true,   -- contested zones (rivalry running) take no cut
    },
    group        = 'job',     -- built-in crews: 'job' (ESX/QB job), 'gang' (QB gang), 'job2' (ESX job2), 'op-crime' (OP Gangs org), or function(src) return name end
    cut          = 0.10,      -- default share of an outsider's sale that goes to the owners
    ownerBonus   = 0.05,      -- owners selling on their own turf get +5%
    foreignHeat  = 3,         -- extra heat for selling on someone else's turf
    alertEvery   = 300,       -- seconds between "someone's on your turf" texts for the same seller
    collectGrade = 0,         -- lowest grade in the crew that can collect turf money
    blip = { free = 42, owned = 1, mine = 2, alpha = 140 },
}

--[[ ------------------------------------------------------------------------
    CREDIT (fronting)  Trusted+ players can get product fronted by dealers with `front`.
    Pay it back (dirty money) by the deadline. Late = rep loss and he stops dealing with
    you until paid. Owe a lot and stay late = he sends people after you.
    Anything a dealer pays you while you owe him goes to the debt first.
--------------------------------------------------------------------------- ]]
Config.Credit = {
    enabled    = true,
    tier       = 3,            -- Trusted
    minutes    = 60,           -- time to pay it back
    lateRep    = 200,          -- rep lost when the deadline passes
    bigFront   = 2500,         -- owing this much (or more) gets you a visit
    hitAfter   = 15,           -- minutes past the deadline before the first visit
    hitEvery   = 30,           -- minutes between visits while you still owe
    payAccount = 'black_money',
    enforcers  = { count = 2, models = { 'g_m_y_ballaorig_01', 'g_m_y_famdnf_01', 'g_m_y_mexgoon_02' }, weapon = 'WEAPON_PISTOL', armour = 50, accuracy = 35 },
}

--[[ ------------------------------------------------------------------------
    DEAD DROPS  ask a dealer (Known+) for a drop on the burner instead of meeting him.
    He marks a spot, you leave the stash bag there, the money comes later.
    No hand-off = no witnesses, but police can get tipped off or stake an area out
    (/stakeout) and search the drop before the money moves.
--------------------------------------------------------------------------- ]]
Config.DeadDrops = {
    enabled  = true,
    tier     = 2,                           -- Known
    distance = { min = 250, max = 700 },    -- how far from you he picks a spot (when there are no fixed spots)
    spots    = {},                          -- fixed spots (vec4). Add them in game: /drugpanel > Drops > Add spot here
    expire   = 15,                          -- minutes to make the drop
    delay    = { min = 120, max = 300 },    -- seconds after the drop before the money comes
    rate     = 0.95,                        -- he pays a little less for the drop
    model    = `prop_rub_binbag_01`,
    tipChance = 0.15,                       -- chance somebody tips the police off about a drop
    stakeout = { command = 'stakeout', minutes = 30, radius = 60.0 },   -- police: any drop made in this area gets reported
    searchTime = 4000,
}

-- where a game position lands on the zone map (html/img/map.webp): share of the picture = x * sx + ox, and oy - y * sy.
-- If the "you are here" marker sits a little off, nudge ox / oy. Swapping in a sharper picture of the same map just works.
Config.Map = { sx = 0.02072 / 256, ox = 117.3 / 256, sy = 0.0206 / 256, oy = 172.8 / 256 }

-- hood zones (first start copies these into the database; after that edit them in /drugpanel > Turf)
Config.Zones = {
    -- a circle: coords + maxRange. A drawn shape: points = { { x = , y = }, ... } instead (easier to draw in the panel).
    { id = 'vespucci', label = 'Vespucci Canals', coords = vector3(-920.1055, -742.7942, 19.9269), isHotSpot = true, maxRange = 40.0 },
    { id = 'harmony',  label = 'Harmony',         coords = vector3(361.1025, 2637.1228, 44.2289), maxRange = 50.0 },
}

Config.pedlist = {
    'g_f_y_families_01', 'g_m_y_ballaeast_01', 'g_f_y_ballas_01', 'g_m_y_ballaorig_01',
    'g_f_y_vagos_01', 'g_m_y_ballasout_01', 'g_m_y_famca_01', 'g_m_y_famdnf_01',
}

Config.Offsets = {
    { x = 0.0, y = 5.0 },  { x = 0.0, y = -5.0 },  { x = 5.0, y = 0.0 },   { x = -5.0, y = 0.0 },
    { x = 5.0, y = 5.0 },  { x = -5.0, y = 5.0 },  { x = 5.0, y = -5.0 },  { x = -5.0, y = -5.0 },
    { x = 0.0, y = 15.0 }, { x = 0.0, y = -15.0 }, { x = -5.0, y = 15.0 }, { x = 15.0, y = -5.0 },
    { x = 0.0, y = 10.0 }, { x = 0.0, y = -10.0 }, { x = 10.0, y = 0.0 },  { x = -10.0, y = 0.0 },
    { x = 10.0, y = 10.0 }, { x = -10.0, y = 10.0 }, { x = 10.0, y = -10.0 }, { x = -10.0, y = -10.0 },
}

-- /fencecoords prints and copies your position as a vec4 (admin only)
Config.CoordsCommand = { name = 'fencecoords' }
