-- Boss Panel: live economy + player management. Changes are validated here, saved to cs_overrides
if not CSS then   -- server/core.lua didn't load: the server is still using the old fxmanifest
    print(('^1[%s] server/core.lua is not loaded. Your server is still using the old fxmanifest.lua - type "refresh" then "ensure %s" in the server console (or restart the server).^7'):format(GetCurrentResourceName(), GetCurrentResourceName()))
    return
end
-- and applied immediately (server + every client), with a reset back to the config.lua value.
local now, money = CSS.now, CSS.money

---------------------------------------------------------------------------
-- what can be edited
---------------------------------------------------------------------------
local ACCOUNTS = { 'bank', 'money', 'black_money' }

local function num(path, label, min, max, step) return { path = path, label = label, type = 'number', min = min, max = max, step = step or 0.01 } end
local function int(path, label, min, max) return { path = path, label = label, type = 'int', min = min, max = max, step = 1 } end
local function bool(path, label) return { path = path, label = label, type = 'bool' } end
local function sel(path, label, options) return { path = path, label = label, type = 'select', options = options } end
local function color(path, label) return { path = path, label = label, type = 'color' } end

local function sortedKeys(t)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys)
    return keys
end

local function buildSchema()
    local groups = {}
    local function group(id, label, sections) groups[#groups + 1] = { id = id, label = label, sections = sections } end

    -- dealers
    local dealerSections = {}
    for _, id in ipairs(sortedKeys(Config.Fences)) do
        local f = Config.Fences[id]
        local p = 'Fences.' .. id .. '.'
        local fields = {
            bool(p .. 'enabled', 'Enabled'),
            num(p .. 'rates.narcotics', 'Narcotics rate', 0, 3), num(p .. 'rates.jewelry', 'Jewelry rate', 0, 3), num(p .. 'rates.marked', 'Marked bills rate', 0, 3),
            int(p .. 'cooldown', 'Cooldown (s)', 0, 3600), num(p .. 'risk', 'Police risk x', 0, 5, 0.05),
            int(p .. 'minQuality', 'Min drug quality (0 = any)', 0, 100), sel(p .. 'account', 'Pays into', ACCOUNTS),
        }
        if f.demand then
            fields[#fields + 1] = num(p .. 'demand.want', 'Pays for what he wants', 0, 3)
            fields[#fields + 1] = num(p .. 'demand.other', 'Pays for the rest', 0, 3)
            fields[#fields + 1] = int(p .. 'demand.every', 'Switches every (min)', 1, 240)
        end
        if f.launder then
            fields[#fields + 1] = num(p .. 'launder.cut', 'Laundering cut', 0, 0.9)
            fields[#fields + 1] = int(p .. 'launder.installments', 'Laundering pieces', 1, 20)
            fields[#fields + 1] = int(p .. 'launder.every', 'Seconds between pieces', 10, 3600)
            fields[#fields + 1] = int(p .. 'launder.min', 'Washes from', 0, 10000000)
            fields[#fields + 1] = int(p .. 'launder.max', 'Washes up to', 0, 100000000)
        end
        if f.itemBonus then
            for item in pairs(f.itemBonus) do
                local c = Config.Contraband[item]
                fields[#fields + 1] = num(p .. 'itemBonus.' .. item, (c and c.label or item) .. ' extra x', 0, 5)
            end
        end
        if f.front then
            for i, o in ipairs(f.front) do
                fields[#fields + 1] = int(('%sfront.%d.qty'):format(p, i), ('Front %d amount'):format(i), 1, 1000)
                fields[#fields + 1] = int(('%sfront.%d.price'):format(p, i), ('Front %d price each'):format(i), 0, 100000)
            end
        end
        if f.dropbox then
            fields[#fields + 1] = int(p .. 'dropbox.delay.min', 'Drop box wire min (s)', 0, 3600)
            fields[#fields + 1] = int(p .. 'dropbox.delay.max', 'Drop box wire max (s)', 0, 3600)
        end
        if f.trunkSell ~= nil then fields[#fields + 1] = bool(p .. 'trunkSell', 'Buys straight from a trunk') end
        if f.pickup then
            fields[#fields + 1] = num(p .. 'pickup.cut', 'Driver cut', 0, 0.9)
            fields[#fields + 1] = int(p .. 'pickup.cooldown', 'Pickup cooldown (s)', 0, 7200)
        end
        dealerSections[#dealerSections + 1] = { id = id, label = f.label, fields = fields }
    end
    group('dealers', 'Dealer Settings', dealerSections)

    -- economy (street drugs + stash bag items have their own Items tab)
    local qualityFields = { int('Quality.default', 'Default quality', 0, 100), int('Quality.skimHit', 'Quality lost to skimming', 0, 100) }
    for i, t in ipairs(Config.Quality.tiers) do
        qualityFields[#qualityFields + 1] = int(('Quality.tiers.%d.min'):format(i), t.label .. ' from', 0, 100)
        qualityFields[#qualityFields + 1] = num(('Quality.tiers.%d.mult'):format(i), t.label .. ' pays x', 0, 2)
    end
    group('economy', 'Economy', {
        { id = 'payout', label = 'Payouts', fields = { int('Payout.delay.min', 'Wire delay min (s)', 0, 600), int('Payout.delay.max', 'Wire delay max (s)', 0, 600) } },
        { id = 'market', label = 'Market drift', fields = { bool('Market.enabled', 'Enabled'), int('Market.interval', 'Every (min)', 1, 240), num('Market.swing', 'Swing ±', 0, 0.5) } },
        { id = 'sat', label = 'Supply & demand', fields = { bool('Saturation.enabled', 'Enabled'), num('Saturation.perThousand', 'Points per $1,000', 0, 10, 0.1),
            num('Saturation.dropPerPoint', 'Price drop per point', 0, 0.2, 0.001), num('Saturation.floor', 'Lowest price', 0, 1), num('Saturation.recoverPerMin', 'Recovery per min', 0, 10, 0.1) } },
        { id = 'quality', label = 'Drug quality', fields = qualityFields },
        { id = 'dye', label = 'Dye packs', fields = { bool('DyePack.consumeJammer', 'Jammer used up'), bool('DyePack.allowDisarm', 'Manual disarm allowed'),
            int('DyePack.disarmTime', 'Disarm time (ms)', 1000, 60000), num('DyePack.disarmFail', 'Disarm fail chance', 0, 1), sel('DyePack.noJammer', 'Without a jammer', { 'reject', 'ruin' }) } },
        { id = 'bags', label = 'Stash bags', fields = { int('Bags.capacity', 'Bag space', 1, 200), bool('Bags.trunk.requireFull', 'Only full bags in trunks'),
            int('Bags.trunk.default', 'Bags per trunk', 1, 50), num('Bags.trunk.sellRange', 'Sell-from-trunk range', 1, 60, 0.5) } },
    })

    -- progression
    local repFields = { int('Rep.perDeal', 'Points per deal', 0, 500), int('Rep.perThousand', 'Points per $1,000', 0, 500),
        int('Rep.requestTier', 'Requests from tier', 1, #Config.Rep.tiers), int('Rep.launderTier', 'Laundering from tier', 1, #Config.Rep.tiers),
        int('Rep.pickupTier', 'Garage pickup from tier', 1, #Config.Rep.tiers) }
    for i, t in ipairs(Config.Rep.tiers) do
        repFields[#repFields + 1] = int(('Rep.tiers.%d.points'):format(i), t.name .. ' at points', 0, 1000000)
        repFields[#repFields + 1] = num(('Rep.tiers.%d.bonus'):format(i), t.name .. ' price bonus', 0, 1)
        repFields[#repFields + 1] = num(('Rep.tiers.%d.cooldown'):format(i), t.name .. ' cooldown x', 0, 2)
    end
    local streetLv, bagLv = {}, { int('BagLevels.perThousand', 'Points per $1,000 from dealers', 0, 1000) }
    for i, l in ipairs(Config.levels) do
        streetLv[#streetLv + 1] = int(('levels.%d.points'):format(i), l.lable .. ' at points', 0, 10000000)
        streetLv[#streetLv + 1] = int(('levels.%d.percentmore'):format(i), l.lable .. ' extra money %', 0, 500)
        streetLv[#streetLv + 1] = num(('levels.%d.speed'):format(i), l.lable .. ' buyer wait x', 0.1, 2)
    end
    for i, l in ipairs(Config.BagLevels.levels) do
        bagLv[#bagLv + 1] = int(('BagLevels.levels.%d.points'):format(i), l.label .. ' at points', 0, 10000000)
        bagLv[#bagLv + 1] = int(('BagLevels.levels.%d.percentmore'):format(i), l.label .. ' extra money %', 0, 500)
        bagLv[#bagLv + 1] = num(('BagLevels.levels.%d.speed'):format(i), l.label .. ' wait x', 0.1, 2)
    end
    group('progression', 'Progression', {
        { id = 'streetlv', label = 'Street levels', fields = streetLv },
        { id = 'baglv', label = 'Stash bag levels', fields = bagLv },
        { id = 'rep', label = 'Reputation', fields = repFields },
        { id = 'requests', label = 'Dealer requests', fields = { bool('Requests.enabled', 'Enabled'), int('Requests.every', 'Roll every (min)', 1, 240),
            num('Requests.chance', 'Chance per roll', 0, 1), int('Requests.maxActive', 'Max open per player', 1, 10),
            int('Requests.minutes.min', 'Time limit min (min)', 1, 600), int('Requests.minutes.max', 'Time limit max (min)', 1, 600),
            num('Requests.bonus.min', 'Bonus min x', 1, 5), num('Requests.bonus.max', 'Bonus max x', 1, 5), int('Requests.repBonus', 'Rep for finishing', 0, 1000) } },
    })

    -- heat + police
    group('heat', 'Heat & Police', {
        { id = 'heat', label = 'Player heat', fields = { int('Heat.max', 'Max heat', 1, 1000), num('Heat.decayPerMin', 'Decay per min', 0, 50, 0.1),
            num('Heat.fenceSale', 'Per bag sold', 0, 100, 0.5), num('Heat.streetSale', 'Per street sale', 0, 100, 0.5), num('Heat.snitched', 'When called in', 0, 100, 0.5) } },
        { id = 'dealerheat', label = 'Dealers going dark', fields = { num('Heat.dealer.perSale', 'Dealer heat per deal', 0, 100, 0.5),
            num('Heat.dealer.perAlert', 'Dealer heat per police call', 0, 200, 0.5), num('Heat.dealer.decayPerMin', 'Dealer heat decay per min', 0, 50, 0.1),
            int('Heat.dealer.threshold', 'Goes dark at', 1, 1000), int('Heat.dealer.offlineMinutes.min', 'Dark for min (min)', 1, 240),
            int('Heat.dealer.offlineMinutes.max', 'Dark for max (min)', 1, 240), num('Heat.dealer.randomPerHour', 'Random chance per hour', 0, 1) } },
        { id = 'police', label = 'Police alerts', fields = {
            num('Police.fenceSale.base', 'Dealer sale: base chance', 0, 1, 0.005), num('Police.fenceSale.perBag', 'Dealer sale: per bag', 0, 1, 0.005),
            num('Police.fenceSale.perHeat', 'Dealer sale: per heat', 0, 0.1, 0.0005), num('Police.fenceSale.perWitness', 'Dealer sale: per witness', 0, 0.2, 0.001),
            num('Police.fenceSale.max', 'Dealer sale: max chance', 0, 1),
            num('Police.streetSale.base', 'Street: base chance', 0, 1, 0.005),
            num('Police.streetSale.perHeat', 'Street: per heat', 0, 0.1, 0.0005), num('Police.streetSale.perWitness', 'Street: per witness', 0, 0.2, 0.001),
            num('Police.streetSale.max', 'Street: max chance', 0, 1) } },
    })

    -- street
    group('street', 'Street', {
        { id = 'street', label = '/selldrug', fields = { sel('Street.account', 'Pays into', ACCOUNTS), bool('Street.zonesOnly', 'Hood zones only'),
            bool('Street.zoneBlips', 'Zones on the map'), int('Street.minCops', 'Police needed', 0, 50), int('Street.phoneCall', 'Phone call (ms)', 0, 30000),
            int('Street.interval.min', 'Buyer every min (s)', 3, 600), int('Street.interval.max', 'Buyer every max (s)', 3, 600),
            int('Street.buyerTimeout', 'Buyer gives up after (s)', 5, 300), num('Street.maxDistance', 'Leave your spot after (m)', 5, 200, 1),
            bool('Street.approach.enabled', 'Sell to locals (third eye)'), int('Street.pedCooldown', 'Same local again after (s)', 0, 86400) } },
        { id = 'refusals', label = 'Refusals & fights', fields = { bool('Street.refusals.enabled', 'Buyers can refuse / fight'),
            num('Street.refusals.base', 'Refusal chance', 0, 1, 0.005), num('Street.refusals.perHeat', 'Refusal per heat', 0, 0.1, 0.0005),
            num('Street.refusals.perLevel', 'Less refusal per street level', 0, 0.5, 0.005), int('Street.refusals.lowQuality', 'Bs product under quality', 0, 100),
            num('Street.refusals.lowQualityAdd', 'Extra refusal for bs product', 0, 1, 0.01), num('Street.refusals.fight', 'Refusals that become fights', 0, 1, 0.01),
            num('Street.refusals.fightLowQuality', 'Fights when it is bs', 0, 1, 0.01) } },
        { id = 'snatch', label = 'Grab & run', fields = { bool('Street.refusals.snatch.enabled', 'Buyers can snatch and run'),
            num('Street.refusals.snatch.chance', 'Snatch chance per buyer', 0, 1, 0.005), num('Street.refusals.snatch.perLevel', 'Less per street level', 0, 0.5, 0.001),
            int('Street.refusals.snatch.timeLimit', 'He gets away after (s)', 30, 3600), int('Street.refusals.snatch.searchTime', 'Body search (ms)', 0, 30000) } },
        { id = 'xpbar', label = 'XP bar', fields = { bool('XPBar.enabled', 'Show the XP bar'), int('XPBar.segments', 'Segments', 5, 40),
            int('XPBar.duration', 'On screen (ms)', 1000, 30000), color('XPBar.colors.street', 'Street level color'), color('XPBar.colors.bag', 'Stash bag level color'), color('XPBar.colors.xp', 'XP text color') } },
    })

    group('crime', 'Turf, Credit & Drops', {
        { id = 'turf', label = 'Territory', fields = { bool('Territory.enabled', 'Enabled'), num('Territory.cut', 'Default owners cut', 0, 0.9),
            num('Territory.ownerBonus', 'Owners bonus at home', 0, 1), num('Territory.foreignHeat', 'Heat for outsiders', 0, 100, 0.5),
            int('Territory.alertEvery', 'Owner text every (s)', 10, 3600), int('Territory.collectGrade', 'Lowest grade to collect', 0, 20) } },
        { id = 'credit', label = 'Credit (fronting)', fields = { bool('Credit.enabled', 'Enabled'), int('Credit.tier', 'From rep tier', 1, #Config.Rep.tiers),
            int('Credit.minutes', 'Time to pay (min)', 5, 1440), int('Credit.lateRep', 'Rep lost when late', 0, 100000), int('Credit.bigFront', 'Enforcers from owed', 0, 10000000),
            int('Credit.hitAfter', 'First visit after (min)', 0, 1440), int('Credit.hitEvery', 'Visits every (min)', 1, 1440), int('Credit.enforcers.count', 'Enforcers', 1, 6) } },
        { id = 'drops', label = 'Dead drops', fields = { bool('DeadDrops.enabled', 'Enabled'), int('DeadDrops.tier', 'From rep tier', 1, #Config.Rep.tiers),
            int('DeadDrops.distance.min', 'Spot distance min (m)', 30, 5000), int('DeadDrops.distance.max', 'Spot distance max (m)', 30, 5000),
            int('DeadDrops.expire', 'Time to drop (min)', 1, 240), int('DeadDrops.delay.min', 'Money after min (s)', 0, 3600), int('DeadDrops.delay.max', 'Money after max (s)', 0, 3600),
            num('DeadDrops.rate', 'Pays x', 0, 2), num('DeadDrops.tipChance', 'Police tip chance', 0, 1), int('DeadDrops.stakeout.minutes', 'Stakeout length (min)', 1, 600),
            num('DeadDrops.stakeout.radius', 'Stakeout radius (m)', 5, 500, 1) } },
    })
    -- carrying, phone and voices
    local skim = {}
    for _, brick in ipairs(sortedKeys(Config.Skim)) do
        local c = Config.Contraband[brick]
        local name = type(c) == 'table' and c.label or brick
        skim[#skim + 1] = int('Skim.' .. brick .. '.amount', name .. ': baggies', 1, 100)
        skim[#skim + 1] = num('Skim.' .. brick .. '.valueLoss', name .. ': value lost', 0, 1)
        skim[#skim + 1] = int('Skim.' .. brick .. '.maxPerBrick', name .. ': times per brick', 1, 10)
    end
    group('gear', 'Bags, Phone & Voices', {
        { id = 'bagdrop', label = 'Dropped bags', fields = { bool('Bags.drop.onDeath', 'Drop the bag when downed'), bool('Bags.drop.onCuffed', 'Drop the bag when cuffed'),
            int('Bags.drop.expireMins', 'Dropped bag vanishes after (min)', 1, 1440), int('Bags.drop.pickupTime', 'Grab time (ms)', 0, 30000),
            int('Bags.drop.seizeTime', 'Police seize time (ms)', 0, 30000), int('Bags.drop.seizeReward', 'Police seize reward', 0, 1000000),
            bool('Bags.requireEmptyBag', 'Needs an empty duffel first') } },
        { id = 'skim', label = 'Brick skimming', fields = skim },
        { id = 'phone', label = 'Burner phone', fields = { bool('Burner.requireItem', 'Command needs the phone item'), int('Burner.keepTexts', 'Texts kept per dealer', 5, 200),
            int('Burner.ledgerSize', 'Payouts in the Ledger', 5, 200), int('Burner.burnTime', 'Burn SIM time (ms)', 0, 30000), int('NotifyTime', 'Notifications stay (ms)', 1000, 20000) } },
        { id = 'voices', label = 'Dealer voices', fields = { bool('Voices.enabled', 'Play voice lines'), num('Voices.volume', 'Volume', 0, 1, 0.05) } },
    })

    -- on/off switches (shown on the Events & Switches page)
    group('access', 'Switches', { { id = 'access', label = 'Master switches', fields = {
        bool('Access.street', 'Street selling'), bool('Access.dealers', 'Dealers buying'), bool('Access.launder', 'Money laundering') } } })
    return groups
end

local function findField(path)
    for _, g in ipairs(buildSchema()) do
        for _, sec in ipairs(g.sections) do
            for _, f in ipairs(sec.fields) do if f.path == path then return f end end
        end
    end
end

local function withValues(groups)
    for _, g in ipairs(groups) do
        for _, sec in ipairs(g.sections) do
            for _, f in ipairs(sec.fields) do
                f.value = CSO.get(f.path)
                f.overridden = CSS.Overrides[f.path] ~= nil
                local d = CSS.Defaults[f.path]
                if d then f.default = d[1] else f.default = f.value end   -- d[1] can be false
            end
        end
    end
    return groups
end

local function validate(field, value)
    if field.type == 'bool' then if type(value) == 'boolean' then return value end return nil end
    if field.type == 'color' then
        return type(value) == 'string' and value:match('^#%x%x%x%x%x%x$') and value:lower() or nil
    end
    if field.type == 'select' then
        for _, o in ipairs(field.options) do if o == value then return value end end
        return nil
    end
    value = tonumber(value)
    if not value then return nil end
    if field.type == 'int' then value = math.floor(value + 0.5) end
    return math.max(field.min, math.min(field.max, value))
end

---------------------------------------------------------------------------
-- live views
---------------------------------------------------------------------------
local function midnight()
    local t = os.date('*t')
    t.hour, t.min, t.sec = 0, 0, 0
    return os.time(t)
end

local function overview()
    local since = midnight()
    local kinds = {}
    for _, r in ipairs(MySQL.query.await('SELECT kind, COUNT(*) AS n, COALESCE(SUM(amount), 0) AS total FROM cs_ledger WHERE time >= ? GROUP BY kind', { since }) or {}) do
        kinds[#kinds + 1] = { kind = r.kind, n = tonumber(r.n) or 0, total = tonumber(r.total) or 0 }
    end
    local top = MySQL.query.await('SELECT identifier, COALESCE(SUM(amount), 0) AS total FROM cs_ledger WHERE time >= ? GROUP BY identifier ORDER BY total DESC LIMIT 5', { since }) or {}
    local topNames = CSS.Panel.names(top)
    for _, r in ipairs(top) do
        r.total = tonumber(r.total) or 0
        r.name = topNames[r.identifier]
    end
    local bags = { carried = 0, trunks = 0, world = 0, garage = 0, value = 0 }
    for _, bag in pairs(CSS.Bags) do
        bags.value = bags.value + select(2, CSS.bagStats(bag))
        local l = bag.location
        if l == 'inv' then bags.carried = bags.carried + 1
        elseif l == 'world' then bags.world = bags.world + 1
        elseif l:sub(1, 6) == 'trunk:' then bags.trunks = bags.trunks + 1
        else bags.garage = bags.garage + 1 end
    end
    local requests = tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM cs_requests WHERE status = 'open' AND expires > ?", { now() })) or 0
    local extra = CSS.Panel.overview(since)
    return { kinds = kinds, top = top, bags = bags, hours = extra.hours, yesterday = extra.yesterday, recent = extra.recent, late = extra.late,
        tipped = extra.tipped, pending = extra.pending, blocked = extra.blocked, event = extra.event, stakeouts = extra.stakeouts, requests = requests, police = CSS.policeOnline(), players = #GetPlayers(),
        corners = (function() local n = 0 for _ in pairs(CSS.StreetSessions or {}) do n = n + 1 end return n end)(),
        fronts = (function() local n, owed = 0, 0 for _, f in pairs(CSS.Fronts or {}) do n = n + 1; owed = owed + (f.owed - f.paid) end return { n = n, owed = owed } end)(),
        drops = (function() local n = 0 for _ in pairs(CSS.Drops or {}) do n = n + 1 end return n end)() }
end

local function dealers()
    local out = {}
    local today = CSS.Panel.dealersToday(midnight())
    for _, id in ipairs(sortedKeys(Config.Fences)) do
        local f = Config.Fences[id]
        local rates, sat, base, market = {}, {}, {}, {}
        for cat in pairs(Config.Categories) do
            rates[cat] = math.floor(CSS.rate(id, cat) * 100 + 0.5) / 100
            sat[cat] = math.floor(CSS.satMult(id, cat) * 100 + 0.5)
            base[cat] = f.rates[cat] or 0
            market[cat] = CSS.Market[id] and CSS.Market[id][cat] or 1
        end
        local off = CSS.Offline[id] and CSS.Offline[id] > now() and CSS.Offline[id] - now() or 0
        out[#out + 1] = { id = id, label = f.label, place = f.place, enabled = f.enabled, mode = f.mode, rates = rates, sat = sat,
            heat = math.floor(CSS.DealerHeat[id] or 0), threshold = Config.Heat.dealer.threshold, offline = off,
            wants = CSS.Wants[id], demand = f.demand ~= nil, base = base, market = market, today = today[id] or { n = 0, total = 0 },
            number = f.contact and f.contact.number or nil, about = f.contact and f.contact.about or nil, risk = f.risk or 1, cooldown = f.cooldown or 0,
            account = f.account, minQuality = f.minQuality or 0, itemBonus = f.itemBonus, launder = f.launder and f.launder.cut or nil, front = f.front ~= nil,
            pickup = f.pickup ~= nil and f.pickup.enabled == true, moved = CSS.Overrides['Fences.' .. id .. '.coords'] ~= nil,
            x = f.coords.x, y = f.coords.y, z = f.coords.z }
    end
    return out
end

local function players()
    local out = {}
    for _, sid in ipairs(GetPlayers()) do
        local src = tonumber(sid)
        local identifier = Bridge.Identifier(src)
        if identifier then
            local e = CSS.carried(src)
            local units = e and CSS.bagStats(e.bag) or 0
            out[#out + 1] = { src = src, name = Bridge.Name(src), identifier = identifier, job = Bridge.Job(src),
                heat = math.floor(CSS.heat(identifier)), bag = e and ('%d/%d'):format(units, Config.Bags.capacity) or nil,
                selling = CSS.StreetSessions and CSS.StreetSessions[src] ~= nil, crew = (Bridge.Group(src)),
                owes = CSS.Panel.owes(identifier), blocked = CSS.Bans[identifier] ~= nil, police = CSS.isPolice(src) }
        end
    end
    table.sort(out, function(a, b) return a.src < b.src end)
    return out
end

-- target: a server id, or an identifier (players who are offline)
local function playerDetail(target)
    local identifier, src = CSS.Panel.resolve(target)
    if not identifier then return nil end
    local p = CSS.player(identifier)
    local sPts = CSS.Panel.streetPoints(identifier)
    local sIdx, sCur, sNext = CSS.streetLevel(sPts)
    local bIdx, bCur, bNext, bXP = CSS.bagLevel(identifier)
    local more = CSS.Panel.playerExtra(identifier, src)
    return { src = src, name = CSS.Panel.name(identifier), online = src ~= nil, blocked = CSS.Bans[identifier], stats = more.stats, carrying = more.carrying,
        cooldowns = more.cooldowns, session = more.session, dirty = more.dirty, pending = more.pending, job = src and Bridge.Job(src) or nil,
        identifier = identifier, heat = math.floor(CSS.heat(identifier)), heatMax = Config.Heat.max,
        street = { points = sPts, level = sCur.lable, index = sIdx, floor = sCur.points or 0, nextAt = sNext and sNext.points, next = sNext and sNext.lable },
        bag = { points = bXP, level = bCur.label, index = bIdx, floor = bCur.points or 0, nextAt = bNext and bNext.points, next = bNext and bNext.label },
        fronts = CSS.frontList and CSS.frontList(identifier) or {}, crew = src and (Bridge.Group(src)) or nil,
        sim = p.sim and CSS.simNumber(p.sim) or 'none', rep = CSS.repList(identifier), ledger = CSS.ledgerList(identifier, 25),
        requests = CSS.requestsList and CSS.requestsList(identifier) or {}, tiers = Config.Rep.tiers }
end

---------------------------------------------------------------------------
-- callbacks (every one checks permission)
---------------------------------------------------------------------------
local function allowed(src) return Bridge.IsAdmin(src) end
local function log(src, msg) CSS.log(GetPlayerName(src) or tostring(src), msg) end

lib.callback.register('cs_drugselling:admin:open', function(src)
    if not allowed(src) then return false end
    return { schema = withValues(buildSchema()), overview = overview(), dealers = dealers(), players = players(), categories = Config.Categories, meta = CSS.Panel.meta(src) }
end)

lib.callback.register('cs_drugselling:admin:refresh', function(src)
    if not allowed(src) then return false end
    return { overview = overview(), dealers = dealers(), players = players() }
end)

lib.callback.register('cs_drugselling:admin:set', function(src, path, value)
    if not allowed(src) then return false, 'No permission.' end
    local field = type(path) == 'string' and findField(path)
    if not field then return false, 'That setting cannot be changed here.' end
    local v = validate(field, value)
    if v == nil then return false, 'Invalid value.' end
    if field.type == 'int' and field.path:find('minQuality') and v == 0 then
        CSS.saveOverride(path, false, Bridge.Identifier(src))     -- 0 = no minimum
    elseif not CSS.saveOverride(path, v, Bridge.Identifier(src)) then
        return false, 'Could not apply it.'
    end
    log(src, ('%s = %s'):format(path, tostring(v)))
    return true, v
end)

lib.callback.register('cs_drugselling:admin:reset', function(src, path)
    if not allowed(src) then return false end
    if path == '*' then
        for p in pairs(CSS.Overrides) do CSS.resetOverride(p) end
        CSS.itemsChanged()
        CSS.reloadDropSpots()
        log(src, 'reset every override')
    elseif CSS.Overrides[path] ~= nil then
        CSS.resetOverride(path)
        log(src, 'reset ' .. path)
    end
    return true, CSO.get(path ~= '*' and path or 'Debug')
end)

lib.callback.register('cs_drugselling:admin:player', function(src, target)
    if not allowed(src) then return false end
    return playerDetail(target) or false
end)

lib.callback.register('cs_drugselling:admin:playerAction', function(src, target, action, a, b)
    if not allowed(src) then return false, 'No permission.' end
    local identifier, online = CSS.Panel.resolve(target)
    if not identifier then return false, 'Player is gone.' end
    if action == 'heat' then
        CSS.setHeat(identifier, tonumber(a) or 0)
    elseif action == 'rep' and Config.Fences[a] then
        CSS.setRep(identifier, a, tonumber(b) or 0)
    elseif action == 'streetxp' then
        CSS.Panel.setStreetPoints(identifier, tonumber(a) or 0)
    elseif action == 'bagxp' then
        CSS.setBagXP(identifier, tonumber(a) or 0)
    elseif action == 'cooldowns' then
        if CSS.Cooldowns and online then CSS.Cooldowns[online] = nil end
    elseif action == 'requests' then
        MySQL.update.await("UPDATE cs_requests SET status = 'cancelled' WHERE identifier = ? AND status = 'open'", { identifier })
    else
        local ok, err = CSS.Panel.playerAction(src, identifier, online, action, a, b)
        if not ok then return false, err or 'Unknown action.' end
    end
    log(src, ('%s on %s (%s %s)'):format(action, CSS.Panel.name(identifier), tostring(a), tostring(b)))
    return true, playerDetail(target)
end)

lib.callback.register('cs_drugselling:admin:dealerAction', function(src, fenceId, action, a)
    if not allowed(src) then return false, 'No permission.' end
    if not Config.Fences[fenceId] then return false, 'No such dealer.' end
    if action == 'offline' then
        CSS.setOffline(fenceId, math.max(1, tonumber(a) or 10))
    elseif action == 'online' then
        CSS.setOffline(fenceId, nil)
    elseif action == 'reroll' and Config.Fences[fenceId].demand then
        CSS.rollDemand(fenceId)
        GlobalState.csFenceMarket = CSS.Market
    elseif action == 'cool' then
        CSS.DealerHeat[fenceId] = 0
        CSS.Sat[fenceId] = {}
    else
        local ok, err = CSS.Panel.dealerAction(src, fenceId, action, a)
        if not ok then return false, err or 'Unknown action.' end
    end
    log(src, ('%s on %s'):format(action, fenceId))
    return true, dealers()
end)

---------------------------------------------------------------------------
-- Items: what sells on the street and what goes in a stash bag (saved as overrides, applied everywhere)
---------------------------------------------------------------------------
local function img(name, custom) return custom or ('nui://ox_inventory/web/images/%s.png'):format(name) end

local function itemsView()
    local street, stash = {}, {}
    for name, d in pairs(Config.DrugList) do
        if type(d) == 'table' then
            street[#street + 1] = { name = name, label = d.label, image = img(name, d.image), priceMin = d.price.min, priceMax = d.price.max,
                qtyMin = d.quantity.min, qtyMax = d.quantity.max, xp = d.leveladd, custom = CSS.Overrides['DrugList.' .. name] ~= nil }
        end
    end
    for name, c in pairs(Config.Contraband) do
        if type(c) == 'table' then
            stash[#stash + 1] = { name = name, label = c.label, image = img(name, c.image), category = c.category, value = c.value, units = c.units,
                custom = CSS.Overrides['Contraband.' .. name] ~= nil }
        end
    end
    table.sort(street, function(a, b) return a.label < b.label end)
    table.sort(stash, function(a, b) return a.label < b.label end)
    local cats = {}
    for id, c in pairs(Config.Categories) do cats[#cats + 1] = { id = id, label = c.label } end
    table.sort(cats, function(a, b) return a.label < b.label end)
    return { street = street, stash = stash, categories = cats }
end

-- clear per-field overrides under an item before the whole entry is saved
local function clearNested(prefix)
    for path in pairs(CSS.Overrides) do
        if path:sub(1, #prefix + 1) == prefix .. '.' then CSS.resetOverride(path) end
    end
end

local function removeEntry(path)
    clearNested(path)
    local d = CSS.Defaults[path]
    local fileDefault = d and d[1] or (CSS.Overrides[path] == nil and CSO.get(path) or nil)
    if fileDefault == nil then CSS.resetOverride(path) else CSS.saveOverride(path, CSO.DELETED, 'panel') end
end

local function clamp(v, lo, hi, intOnly)
    v = tonumber(v)
    if not v then return nil end
    if intOnly then v = math.floor(v + 0.5) end
    return math.max(lo, math.min(hi, v))
end

lib.callback.register('cs_drugselling:admin:items', function(src)
    if not allowed(src) then return false end
    local v = itemsView()
    v.all = Bridge.AllItems()
    return v
end)

-- checks and saves one item (Items page, bulk pricing and settings import all go through here)
local function saveItem(by, kind, name, data)
    if type(name) ~= 'string' or not name:match('^[%w_%-]+$') or type(data) ~= 'table' then return false, 'Bad item.' end
    local label = tostring(data.label or name):sub(1, 48)
    if kind == 'street' then
        local pmin, pmax = clamp(data.priceMin, 1, 1000000, true), clamp(data.priceMax, 1, 1000000, true)
        local qmin, qmax = clamp(data.qtyMin, 1, 100, true), clamp(data.qtyMax, 1, 100, true)
        local xp = clamp(data.xp, 0, 10000, true)
        if not (pmin and pmax and qmin and qmax and xp) then return false, 'Fill in every field.' end
        if pmax < pmin then pmin, pmax = pmax, pmin end
        if qmax < qmin then qmin, qmax = qmax, qmin end
        if type(Config.Contraband[name]) == 'table' then removeEntry('Contraband.' .. name) end
        clearNested('DrugList.' .. name)
        CSS.saveOverride('DrugList.' .. name, { label = label, price = { min = pmin, max = pmax }, quantity = { min = qmin, max = qmax }, leveladd = xp }, by)
    elseif kind == 'stash' then
        local value, units = clamp(data.value, 0, 100000000, true), clamp(data.units, 1, 200, true)
        if not (value and units) or not Config.Categories[data.category] then return false, 'Fill in every field.' end
        if type(Config.DrugList[name]) == 'table' then removeEntry('DrugList.' .. name) end
        clearNested('Contraband.' .. name)
        CSS.saveOverride('Contraband.' .. name, { label = label, category = data.category, value = value, units = units }, by)
    else
        return false, 'Bad type.'
    end
    return true
end

lib.callback.register('cs_drugselling:admin:itemSave', function(src, kind, name, data)
    if not allowed(src) then return false, 'No permission.' end
    local ok, err = saveItem(Bridge.Identifier(src), kind, name, data)
    if not ok then return false, err end
    CSS.itemsChanged()
    log(src, ('item %s saved as %s'):format(name, kind))
    return true, itemsView()
end)

lib.callback.register('cs_drugselling:admin:itemRemove', function(src, kind, name)
    if not allowed(src) then return false, 'No permission.' end
    local path = (kind == 'street' and 'DrugList.' or kind == 'stash' and 'Contraband.' or '') .. tostring(name)
    if path:sub(1, 1) == '.' or CSO.get(path) == nil then return false, 'No such item.' end
    removeEntry(path)
    CSS.itemsChanged()
    log(src, ('item %s removed from %s'):format(name, kind))
    return true, itemsView()
end)

lib.callback.register('cs_drugselling:admin:itemReset', function(src, kind, name)
    if not allowed(src) then return false, 'No permission.' end
    local path = (kind == 'street' and 'DrugList.' or 'Contraband.') .. tostring(name)
    clearNested(path)
    if CSS.Overrides[path] ~= nil then CSS.resetOverride(path) end
    CSS.itemsChanged()
    log(src, ('item %s back to config'):format(name))
    return true, itemsView()
end)

---------------------------------------------------------------------------
-- Turf / zones
---------------------------------------------------------------------------
lib.callback.register('cs_drugselling:admin:zones', function(src)
    if not allowed(src) then return false end
    return { zones = CSS.zoneList(), groups = Bridge.GroupList(), provider = CSS.turfProvider(), opZones = CSS.opZoneList() }
end)

lib.callback.register('cs_drugselling:admin:zoneSave', function(src, id, data)
    if not allowed(src) or type(data) ~= 'table' then return false, 'No permission.' end
    if data.moveHere then data.move = CSS.pedCoords(src) end
    if not CSS.zoneEdit(id, data) then return false, 'No such zone.' end
    log(src, ('zone %s edited'):format(id))
    return true, CSS.zoneList()
end)

lib.callback.register('cs_drugselling:admin:zoneAdd', function(src, label, radius, hotspot)
    if not allowed(src) then return false, 'No permission.' end
    local id = CSS.zoneAdd(label, CSS.pedCoords(src), radius, hotspot)
    log(src, ('zone %s added'):format(id))
    return true, CSS.zoneList()
end)

lib.callback.register('cs_drugselling:admin:zoneRemove', function(src, id)
    if not allowed(src) then return false, 'No permission.' end
    if not CSS.zoneRemove(id) then return false, 'No such zone.' end
    log(src, ('zone %s removed'):format(id))
    return true, CSS.zoneList()
end)

lib.callback.register('cs_drugselling:admin:goto', function(src, x, y, z)
    if not allowed(src) then return false end
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    if not (x and y and z) then return false end
    SetEntityCoords(GetPlayerPed(src), x, y, z + 0.5, false, false, false, false)
    return true
end)

---------------------------------------------------------------------------
-- Fronts, drops, logs
---------------------------------------------------------------------------
lib.callback.register('cs_drugselling:admin:fronts', function(src)
    if not allowed(src) then return false end
    return CSS.frontAdmin()
end)

lib.callback.register('cs_drugselling:admin:frontAction', function(src, id, action, minutes)
    if not allowed(src) then return false, 'No permission.' end
    if not CSS.frontAction(id, action, minutes) then return false, 'Could not do that.' end
    log(src, ('front %s: %s'):format(tostring(id), action))
    return true, CSS.frontAdmin()
end)

lib.callback.register('cs_drugselling:admin:drops', function(src)
    if not allowed(src) then return false end
    return CSS.dropAdmin()
end)

local function saveSpots(list)
    CSS.saveOverride('DeadDrops.spots', list, 'panel')
    CSS.reloadDropSpots()
end

lib.callback.register('cs_drugselling:admin:dropSpotAdd', function(src, label)
    if not allowed(src) then return false, 'No permission.' end
    local c = CSS.pedCoords(src)
    local list = {}
    for _, s in ipairs(CSS.dropSpots()) do list[#list + 1] = s end
    list[#list + 1] = { x = c.x, y = c.y, z = c.z - 0.95, w = GetEntityHeading(GetPlayerPed(src)), label = tostring(label or ('Spot ' .. (#list + 1))):sub(1, 40) }
    saveSpots(list)
    log(src, 'drop spot added')
    return true, CSS.dropAdmin()
end)

lib.callback.register('cs_drugselling:admin:dropSpotRemove', function(src, index)
    if not allowed(src) then return false, 'No permission.' end
    local list = {}
    for i, s in ipairs(CSS.dropSpots()) do if i ~= tonumber(index) then list[#list + 1] = s end end
    saveSpots(list)
    log(src, 'drop spot removed')
    return true, CSS.dropAdmin()
end)

lib.callback.register('cs_drugselling:admin:dropCancel', function(src, id)
    if not allowed(src) then return false, 'No permission.' end
    CSS.dropCancel(id)
    log(src, ('drop %s cancelled'):format(tostring(id)))
    return true, CSS.dropAdmin()
end)

lib.callback.register('cs_drugselling:admin:logs', function(src)
    if not allowed(src) then return false end
    local ledger = MySQL.query.await('SELECT identifier, kind, fence, amount, detail, time FROM cs_ledger ORDER BY id DESC LIMIT 400') or {}
    local names = CSS.Panel.names(ledger)
    for _, r in ipairs(ledger) do
        r.name = names[r.identifier]
        r.fenceLabel = r.fence and Config.Fences[r.fence] and Config.Fences[r.fence].label or nil
    end
    local actions = MySQL.query.await('SELECT `by`, action, time FROM cs_drug_log ORDER BY id DESC LIMIT 400') or {}
    return { ledger = ledger, actions = actions }
end)

-- used by server/panel.lua
CSS.Admin = { allowed = allowed, log = log, findField = findField, validate = validate, buildSchema = buildSchema, withValues = withValues, itemsView = itemsView,
    saveItem = saveItem, removeEntry = removeEntry, clearNested = clearNested, midnight = midnight, dealers = dealers, players = players, saveSpots = saveSpots }

lib.addCommand(Config.Admin.command, { help = 'Open the drug economy Boss Panel' }, function(src)
    if not allowed(src) then return CSS.notify(src, 'error', 'No permission.') end
    TriggerClientEvent('cs_drugselling:client:adminOpen', src)
end)
