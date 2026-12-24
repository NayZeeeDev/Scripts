-- Street selling: /selldrug. Street baggies and custom drugs (Config.DrugList) only - stolen goods go in the stash bag.
if not CSS then   -- server/core.lua didn't load: the server is still using the old fxmanifest
    print(('^1[%s] server/core.lua is not loaded. Your server is still using the old fxmanifest.lua - type "refresh" then "ensure %s" in the server console (or restart the server).^7'):format(GetCurrentResourceName(), GetCurrentResourceName()))
    return
end
-- Pick a drug, take the call, buyers walk up one after another. Price, amount, XP and risk are all decided here.
local S = Config.Street
local now, money = CSS.now, CSS.money
local Sessions, SoldPeds, Stats = {}, {}, {}
local Limit = {}

local function limited(src, name, ms)
    Limit[src] = Limit[src] or {}
    local t = GetGameTimer()
    if Limit[src][name] and t - Limit[src][name] < ms then return true end
    Limit[src][name] = t
    return false
end

local function pedPos(src) return GetEntityCoords(GetPlayerPed(src)) end

local function stats(src)
    Stats[src] = Stats[src] or { sold = 0, earned = 0 }
    return Stats[src]
end

local function image(name) return ('nui://ox_inventory/web/images/%s.png'):format(name) end

-- what's in the player's pockets that sells on the street
local function baggies(src)
    local out = {}
    for name, info in pairs(Config.DrugList) do
        if type(info) == 'table' then
            local n = Bridge.Count(src, name)
            if n > 0 then out[#out + 1] = { name = name, label = info.label, count = n, min = info.price.min, max = info.price.max, image = info.image or image(name) } end
        end
    end
    table.sort(out, function(a, b) return a.label < b.label end)
    return out
end

local function levelOf(src)
    local row = getplayerlevelAwait(src)
    local points = row and tonumber(row.levelpoints) or 0
    local idx, cur, nxt = CSS.streetLevel(points)
    return idx, cur, nxt, points
end

local function canWork(src)
    local no = CSS.closed('street', Bridge.Identifier(src))
    if no then return false, no end
    if S.minCops > 0 and CSS.policeOnline() < S.minCops then return false, 'The streets are dead right now.' end
    if GetVehiclePedIsIn(GetPlayerPed(src), false) ~= 0 then return false, 'You cannot sell drugs from a vehicle!' end
    local zone = CSS.zoneAt and CSS.zoneAt(pedPos(src))
    local oz = CSS.opZone and CSS.opZone(src) or nil         -- OP Gangs turf zone (when op-crime runs)
    if not zone and oz and Config.Territory.opCrime and Config.Territory.opCrime.sellInTurfZones then zone = oz end
    if S.zonesOnly and not zone then return false, 'You cannot sell here try some hood areas!' end
    return true, zone, oz
end

---------------------------------------------------------------------------
-- the menu: what can I sell here?
---------------------------------------------------------------------------
lib.callback.register('cs_drugselling:street:menu', function(src)
    if limited(src, 'menu', 800) then return false, 'Slow down.' end
    local ok, zone, oz = canWork(src)
    if not ok then return false, zone end
    local list = baggies(src)
    if #list == 0 then return false, "You don't have any drugs to sell!" end
    local idx, cur = levelOf(src)
    local mult = (1 + (cur.percentmore or 0) / 100) * CSS.boost('street')
    for _, d in ipairs(list) do d.min, d.max = math.floor(d.min * mult), math.floor(d.max * mult) end
    local turf = (zone or oz) and CSS.turfInfo and CSS.turfInfo(src, zone, oz) or nil
    return { drugs = list, level = cur.lable, levelIndex = idx, percent = cur.percentmore or 0, selling = Sessions[src] ~= nil,
        zone = (turf and turf.zone) or (zone and zone.label) or nil, turf = turf }
end)

---------------------------------------------------------------------------
-- start / stop the session
---------------------------------------------------------------------------
local function interval(src)
    local _, cur = levelOf(src)
    local sp = cur.speed or 1
    return { min = math.max(3, math.floor(S.interval.min * sp)), max = math.max(4, math.floor(S.interval.max * sp)) }
end

lib.callback.register('cs_drugselling:street:start', function(src, drug)
    if limited(src, 'start', 1500) then return false, 'Slow down.' end
    if Sessions[src] then return false, 'You are already selling.' end
    local ok, zone = canWork(src)
    if not ok then return false, zone end
    if drug ~= '*' and (type(drug) ~= 'string' or type(Config.DrugList[drug]) ~= 'table') then return false, 'Pick something to sell.' end
    if drug ~= '*' and Bridge.Count(src, drug) < 1 then return false, "You don't have any of that." end
    if drug == '*' and #baggies(src) == 0 then return false, "You don't have any drugs to sell!" end
    local iv = interval(src)
    Sessions[src] = { drug = drug, origin = pedPos(src), zone = zone, started = now(), next = now() + math.floor((S.phoneCall or 0) / 1000) - 1, iv = iv }
    return true, { interval = iv, phoneCall = S.phoneCall, timeout = S.buyerTimeout, maxDistance = S.maxDistance, origin = Sessions[src].origin }
end)

lib.callback.register('cs_drugselling:street:stop', function(src)
    Sessions[src] = nil
    return true
end)

---------------------------------------------------------------------------
-- a sale (a buyer reached you, or you walked up to a local)
---------------------------------------------------------------------------
local function pick(src, drug)
    if drug ~= '*' then return Bridge.Count(src, drug) > 0 and drug or nil end
    local list = baggies(src)
    return list[1] and list[math.random(#list)].name or nil
end

local function pickLine(list) return type(list) == 'table' and #list > 0 and list[math.random(#list)] or nil end

-- refuse / fight / buy. Bad product (metadata.quality) gets called out and starts more fights.
local Snatches, nextSnatch = {}, 0     -- [id] = { owner, item, qty, label, netId, expires }

local function reaction(src, drug, identifier, levelIdx)
    local RF = S.refusals
    if not RF or not RF.enabled then return nil end
    local SN = RF.snatch
    if SN and SN.enabled and math.random() < math.max(0, (SN.chance or 0) - (SN.perLevel or 0) * (levelIdx or 0)) then
        return { result = 'snatch', line = pickLine(SN.lines) or 'Thanks for the free pack!' }
    end
    local quality = Bridge.ItemQuality(src, drug)
    local bs = quality < (RF.lowQuality or 70)
    local chance = (RF.base or 0) + (RF.perHeat or 0) * CSS.heat(identifier) - (RF.perLevel or 0) * (levelIdx or 0) + (bs and (RF.lowQualityAdd or 0) or 0)
    if math.random() >= math.max(0, math.min(0.95, chance)) then return nil end
    local fight = math.random() < (bs and (RF.fightLowQuality or 0) or (RF.fight or 0))
    local L = RF.lines or {}
    if fight then
        local w = RF.weapons or { 'WEAPON_UNARMED' }
        return { result = 'fight', line = pickLine(L.fight) or 'You tryna play me?!', weapon = w[math.random(#w)], bs = bs }
    end
    return { result = 'refuse', line = (bs and pickLine(L.bs)) or pickLine(L.refuse) or "Nah, I'm good.", bs = bs }
end

local buyerNet = nil     -- the buyer ped's net id for the sale being worked out
local function sell(src, drug, zone, witnesses, oz)
    local info = Config.DrugList[drug]
    local have = Bridge.Count(src, drug)
    if not info or have < 1 then return nil, "You don't have any drugs to sell!" end
    local identifier = Bridge.Identifier(src)
    local lvlIdx = levelOf(src)
    local no = reaction(src, drug, identifier, lvlIdx)
    if no then
        no.label = info.label; no.item = drug
        if no.result == 'snatch' then
            local qty = math.min(have, math.random(info.quantity.min, info.quantity.max))
            if not Bridge.RemoveItem(src, drug, qty) then return nil, 'Could not hand it over.' end
            nextSnatch = nextSnatch + 1
            Snatches[nextSnatch] = { owner = src, item = drug, qty = qty, label = info.label, netId = buyerNet,
                expires = now() + ((S.refusals.snatch or {}).timeLimit or 300) }
            no.id, no.qty, no.timeLimit = nextSnatch, qty, (S.refusals.snatch or {}).timeLimit or 300
        end
        return no
    end
    local qty = math.min(have, math.random(info.quantity.min, info.quantity.max))
    local _, cur, _, pointsBefore = levelOf(src)
    local each = math.random(info.price.min, info.price.max) * (1 + (cur.percentmore or 0) / 100) * CSS.boost('street')
    local total = math.floor(each * qty)
    if not Bridge.RemoveItem(src, drug, qty) then return nil, 'Could not hand it over.' end

    -- turf: owners selling at home get a bonus, outsiders pay the owners a cut
    local cutTaken, turf = 0, nil
    if (zone or oz) and CSS.turfSale then total, cutTaken, turf = CSS.turfSale(src, zone, total, oz) end
    Bridge.AddMoney(src, S.account, total, 'street-sale')

    local xp = (zone and zone.isHotSpot) and info.leveladd * 2 or info.leveladd
    xp = math.floor(xp * CSS.boost('xp'))
    addlevelpoints(src, xp)
    CSS.xpBar(src, 'street', pointsBefore, pointsBefore + xp)
    CSS.addHeat(identifier, Config.Heat.streetSale)
    CSS.ledger(identifier, 'street', nil, total, ('%dx %s'):format(qty, info.label))
    local st = stats(src)
    st.sold, st.earned = st.sold + qty, st.earned + total

    local P = Config.Police.streetSale
    local heat = CSS.heat(identifier)
    local chance = math.min(P.max, P.base + P.perHeat * heat + P.perWitness * math.min(tonumber(witnesses) or 0, 15))
    local alert = CSS.rollAlert(src, chance, 'Drug sale', 'A caller reports a hand-to-hand drug sale.')
    return { result = 'buy', qty = qty, label = info.label, item = drug, total = total, cut = cutTaken, turf = turf, alert = alert }
end

lib.callback.register('cs_drugselling:street:sell', function(src, witnesses, netId)
    local sess = Sessions[src]
    if not sess then return false, 'You are not selling.' end
    if limited(src, 'sell', 2500) then return false, 'Slow down.' end
    local t = now()
    if t < sess.next then return false, 'Too fast.' end        -- buyers can't come faster than your level allows
    local ok, zone, oz = canWork(src)
    if not ok then Sessions[src] = nil return false, zone, true end
    if #(pedPos(src) - sess.origin) > S.maxDistance + 5.0 then Sessions[src] = nil return false, 'You walked off your spot.', true end
    local drug = pick(src, sess.drug)
    if not drug then Sessions[src] = nil return false, "You don't have any drugs to sell!", true end
    buyerNet = tonumber(netId)
    local r, err = sell(src, drug, zone, witnesses, oz)
    buyerNet = nil
    if not r then return false, err end
    if r.result == 'snatch' then Sessions[src] = nil r.left = false return true, r end
    sess.iv = interval(src)
    sess.next = t + math.max(2, sess.iv.min - 2)
    r.interval = sess.iv
    r.left = (sess.drug == '*' and #baggies(src) > 0) or Bridge.Count(src, drug) > 0
    if not r.left then Sessions[src] = nil end
    return true, r
end)

lib.callback.register('cs_drugselling:street:approach', function(src, netId, drug, witnesses)
    if not S.approach.enabled then return false, 'Not here.' end
    if limited(src, 'approach', 4000) then return false, 'Slow down.' end
    local ok, zone, oz = canWork(src)
    if not ok then return false, zone end
    if type(drug) ~= 'string' or (drug ~= '*' and type(Config.DrugList[drug]) ~= 'table') then return false, 'Pick something to sell.' end
    local ped = type(netId) == 'number' and NetworkGetEntityFromNetworkId(netId) or 0
    if ped == 0 or not DoesEntityExist(ped) or IsPedAPlayer(ped) then return false, 'They walked off.' end
    if #(GetEntityCoords(ped) - pedPos(src)) > 4.0 then return false, 'Get closer.' end
    if SoldPeds[netId] and now() - SoldPeds[netId] < S.pedCooldown then return false, 'They already bought.' end
    drug = pick(src, drug)
    if not drug then return false, "You don't have any drugs to sell!" end
    buyerNet = netId
    local r, err = sell(src, drug, zone, witnesses, oz)
    buyerNet = nil
    if not r then return false, err end
    SoldPeds[netId] = now()
    return true, r
end)

---------------------------------------------------------------------------
-- he ran off with it: drop him, search the body, get it back
---------------------------------------------------------------------------
local function pedDead(ped)
    return GetEntityHealth(ped) <= 0 or (GetPedSourceOfDeath and GetPedSourceOfDeath(ped) ~= 0)
end

lib.callback.register('cs_drugselling:street:recover', function(src, id)
    if limited(src, 'recover', 1500) then return false, 'Slow down.' end
    local sn = Snatches[tonumber(id) or 0]
    if not sn then return false, 'Nothing on him.' end
    if now() > sn.expires then Snatches[id] = nil return false, 'Too late. He already stashed it.' end
    local ped = sn.netId and NetworkGetEntityFromNetworkId(sn.netId) or 0
    if ped == 0 or not DoesEntityExist(ped) then return false, 'He got away with it.' end
    if not pedDead(ped) then return false, 'Put him down first.' end
    if #(GetEntityCoords(ped) - pedPos(src)) > 4.0 then return false, 'Get closer.' end
    if not Bridge.CanCarry(src, sn.item, sn.qty) then return false, 'You cannot carry it.' end
    Snatches[id] = nil
    Bridge.AddItem(src, sn.item, sn.qty)
    return true, ('Got your %dx %s back.'):format(sn.qty, sn.label)
end)

CreateThread(function()       -- he got away
    while true do
        Wait(15000)
        local t = now()
        for id, sn in pairs(Snatches) do
            if t > sn.expires then
                Snatches[id] = nil
                if GetPlayerName(sn.owner) then TriggerClientEvent('cs_drugselling:client:snatchGone', sn.owner, id) end
            end
        end
    end
end)

-- burner Levels app
function CSS.streetStats(src) return stats(src) end
function CSS.streetSelling(src) return Sessions[src] ~= nil end
function CSS.streetLevelOf(src) return levelOf(src) end
CSS.StreetSessions = Sessions

AddEventHandler('playerDropped', function()
    local src = source
    Sessions[src], Stats[src], Limit[src] = nil, nil, nil
end)
