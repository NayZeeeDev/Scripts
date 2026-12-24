-- Stash bag + fence network. Bag contents, values, payouts, cooldowns and item changes all live here.
if not CSS then   -- server/core.lua didn't load: the server is still using the old fxmanifest
    print(('^1[%s] server/core.lua is not loaded. Your server is still using the old fxmanifest.lua - type "refresh" then "ensure %s" in the server console (or restart the server).^7'):format(GetCurrentResourceName(), GetCurrentResourceName()))
    return
end
local RES = GetCurrentResourceName()
local ox = exports.ox_inventory
local B = Config.Bags
local DP = Config.DyePack

local Bags = {}           -- [bagId] = { id, contents = {item=qty}, skims = {item=n}, full, location, owner, created }
local World = {}          -- [bagId] = { coords = vec3, dropped = time }
local Pickups = {}        -- [identifier] = { state, bags = {id,...}, due, clear }
local Cooldowns, Disarm, RateLimit, Busy = {}, {}, {}, {}

local function dbg(...) if Config.Debug then print(('[%s]'):format(RES), ...) end end
local function now() return os.time() end
local function money(n) return Config.Locale.currency .. lib.math.groupdigits(math.floor(n)) end
local function notify(src, kind, msg, title, icon) TriggerClientEvent('cs_drugselling:client:notify', src, kind, msg, title, icon) end

-- items that get stashed automatically: contraband that is not a street baggy
local Stashable = {}
local function buildStashable()
    for k in pairs(Stashable) do Stashable[k] = nil end
    for item, c in pairs(Config.Contraband) do
        if type(c) == 'table' and not Config.DrugList[item] then Stashable[item] = c end
    end
end
buildStashable()
for brick, s in pairs(Config.Skim) do
    if Stashable[s.give] then print(('^3[%s] Config.Skim.%s gives %s which is stolen contraband - it would go straight back in the bag^7'):format(RES, brick, s.give)) end
end

---------------------------------------------------------------------------
-- bag maths
---------------------------------------------------------------------------
local function skimmedOf(bag, item, qty)
    local s = Config.Skim[item]
    return s and math.min(bag.skims[item] or 0, qty * s.maxPerBrick) or 0, s and s.valueLoss or 0
end

local function bagStats(bag)
    local units, value = 0, 0
    for item, qty in pairs(bag.contents) do
        local c = Config.Contraband[item]
        if c and qty > 0 then
            local skimmed, loss = skimmedOf(bag, item, qty)
            units = units + c.units * qty
            value = value + c.value * qty - c.value * loss * skimmed
        end
    end
    if units >= B.capacity then bag.full = true end
    return units, math.floor(value)
end

local function bagHasMarked(bag)
    for item, qty in pairs(bag.contents) do
        local c = Config.Contraband[item]
        if c and c.category == 'marked' and qty > 0 then return true end
    end
    return false
end

local function bagMetadata(bag)
    local units, value = bagStats(bag)
    local parts = {}
    for item, qty in pairs(bag.contents) do
        local c = Config.Contraband[item]
        if qty > 0 and c then
            local q = c.category == 'narcotics' and (' (%s)'):format(CSS.qualityTier(CSS.itemQuality(bag, item)).label) or ''
            parts[#parts + 1] = ('%dx %s%s'):format(qty, c.label, q)
        end
    end
    table.sort(parts)
    return {
        bagId = bag.id,
        label = bag.full and 'Stash Bag (Full)' or 'Stash Bag',
        description = ('%s street value · %d/%d space\n%s'):format(money(value), units, B.capacity, table.concat(parts, ', ')),
        weight = 1000 + units * 250,
    }
end

---------------------------------------------------------------------------
-- persistence
---------------------------------------------------------------------------
local function saveBag(bag)
    local w = World[bag.id]
    MySQL.prepare('INSERT INTO cs_stash_bags (id, contents, skims, quality, full, location, owner, coords, created) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE contents = VALUES(contents), skims = VALUES(skims), quality = VALUES(quality), full = VALUES(full), location = VALUES(location), coords = VALUES(coords)',
        { bag.id, json.encode(bag.contents), json.encode(bag.skims), json.encode(bag.quality or {}), bag.full and 1 or 0, bag.location, bag.owner,
          w and json.encode({ w.coords.x, w.coords.y, w.coords.z }) or nil, bag.created })
end

local function deleteBag(id)
    Bags[id], World[id] = nil, nil
    MySQL.prepare('DELETE FROM cs_stash_bags WHERE id = ?', { id })
end

local function newBagId()
    local id
    repeat id = lib.string.random('AAAA1111') until not Bags[id]
    return id
end

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `cs_stash_bags` (
        `id` VARCHAR(16) NOT NULL, `contents` LONGTEXT NOT NULL, `skims` LONGTEXT NULL, `quality` LONGTEXT NULL, `full` TINYINT NOT NULL DEFAULT 0,
        `location` VARCHAR(64) NOT NULL DEFAULT 'inv', `owner` VARCHAR(64) NULL, `coords` VARCHAR(96) NULL,
        `created` INT NOT NULL DEFAULT 0, PRIMARY KEY (`id`), INDEX (`location`)) ENGINE=InnoDB]])
    if (tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'cs_stash_bags' AND COLUMN_NAME = 'full'")) or 0) == 0 then
        MySQL.query.await('ALTER TABLE `cs_stash_bags` ADD COLUMN `full` TINYINT NOT NULL DEFAULT 0')
    end
    while not CSS.ready do Wait(100) end     -- core.lua finishes its migrations (quality column, rep points, SIMs)
    local garage
    for _, f in pairs(Config.Fences) do if f.enabled and f.pickup and f.pickup.enabled then garage = f.pickup.garage.coords end end
    local rows = MySQL.query.await('SELECT * FROM cs_stash_bags') or {}
    for _, r in ipairs(rows) do
        local bag = { id = r.id, contents = json.decode(r.contents) or {}, skims = r.skims and json.decode(r.skims) or {},
                      quality = r.quality and json.decode(r.quality) or {},
                      full = r.full == 1 or r.full == true, location = r.location, owner = r.owner, created = r.created }
        Bags[bag.id] = bag
        if bag.location == 'world' and r.coords then
            local c = json.decode(r.coords)
            if c then World[bag.id] = { coords = vec3(c[1], c[2], c[3]), dropped = bag.created } end
        elseif bag.location:sub(1, 7) == 'garage:' and garage then
            -- a pickup was waiting when the server stopped: the bag is left on the garage floor
            bag.location = 'world'
            World[bag.id] = { coords = garage.xyz, dropped = now() }
            saveBag(bag)
        end
    end
    dbg(('loaded %d stash bags'):format(#rows))
end)

---------------------------------------------------------------------------
-- guards
---------------------------------------------------------------------------
local function limited(src, name, ms)
    RateLimit[src] = RateLimit[src] or {}
    local t = GetGameTimer()
    if RateLimit[src][name] and t - RateLimit[src][name] < (ms or 400) then return true end
    RateLimit[src][name] = t
    return false
end

local function onCooldown(src, key, secs)
    local last = Cooldowns[src] and Cooldowns[src][key]
    if last and now() - last < secs then return secs - (now() - last) end
    return false
end
local function startCooldown(src, key) Cooldowns[src] = Cooldowns[src] or {}; Cooldowns[src][key] = now() end

local function pedCoords(src) return GetEntityCoords(GetPlayerPed(src)) end
local function near(src, coords, dist) return #(pedCoords(src) - vec3(coords.x, coords.y, coords.z)) <= dist end

local function vehicleFromNet(netId)
    if type(netId) ~= 'number' then return end
    local veh = NetworkGetEntityFromNetworkId(netId)
    if not veh or veh == 0 or not DoesEntityExist(veh) or GetEntityType(veh) ~= 2 then return end
    local vtype = GetVehicleType(veh)
    if vtype ~= 'automobile' and vtype ~= 'trailer' then return end
    return veh
end
local function plateOf(veh) return (GetVehicleNumberPlateText(veh) or ''):gsub('^%s+', ''):gsub('%s+$', ''):upper() end

local maxTrunk = B.trunk.default
for _, n in pairs(B.trunk.classes) do maxTrunk = math.max(maxTrunk, n) end
local function trunkLimit(class)
    class = tonumber(class)
    if class and B.trunk.blockedClasses[class] then return 0 end
    return math.min(B.trunk.classes[class or -1] or B.trunk.default, maxTrunk)
end
local function trunkBags(plate)
    local out, key = {}, 'trunk:' .. plate
    for _, bag in pairs(Bags) do if bag.location == key then out[#out + 1] = bag end end
    table.sort(out, function(a, b) return a.created < b.created end)
    return out
end

---------------------------------------------------------------------------
-- carried bag (max one) + HUD
---------------------------------------------------------------------------
local function carried(src)
    for _, s in ipairs(Bridge.BagSlots(src)) do
        local bag = s.bagId and Bags[s.bagId]
        if bag and bag.location == 'inv' then return { slot = s.slot, bag = bag } end
    end
end

local function pushBag(src, added)
    local e = carried(src)
    local n = e and 1 or 0
    Player(src).state:set('csBags', n, true)
    Player(src).state:set('csBagFull', e and e.bag.full or false, true)
    if not e then return TriggerClientEvent('cs_drugselling:client:bag', src, false) end
    local units, value = bagStats(e.bag)
    TriggerClientEvent('cs_drugselling:client:bag', src, { units = units, capacity = B.capacity, value = value, full = e.bag.full, added = added })
end

-- remove exactly this bag: check the slot ourselves, then remove by slot (ox matches metadata strictly,
-- so passing a partial { bagId } table never matched the real bag and the removal always failed)
local function takeFromPlayer(src, e)
    local slot = ox:GetSlot(src, e.slot)
    if not slot or slot.name ~= B.item or not slot.metadata or slot.metadata.bagId ~= e.bag.id then return false end
    return Bridge.RemoveItem(src, B.item, 1, nil, e.slot)
end

local function giveToPlayer(src, bag)
    bag.location = 'inv'
    if not Bridge.AddItem(src, B.item, 1, bagMetadata(bag)) then return false end
    saveBag(bag)
    return true
end

local function refreshMeta(src, e)
    local fresh = carried(src)
    if fresh and fresh.bag.id == e.bag.id then ox:SetMetadata(src, fresh.slot, bagMetadata(e.bag)) end
end

---------------------------------------------------------------------------
-- auto-stash: stolen contraband goes straight into the bag on your back
---------------------------------------------------------------------------
local FullWarn = {}

local Pending = {}
local absorb
absorb = function(src, extra)
    if not GetPlayerName(src) then return end
    if Busy[src] then Pending[src] = true return end   -- loot that lands mid-run is picked up right after
    local pocket = {}
    for item, c in pairs(Stashable) do
        local n = Bridge.Count(src, item)
        if n > 0 then pocket[#pocket + 1] = { item = item, n = n, c = c } end
    end
    if #pocket == 0 and not extra then return end
    Busy[src] = true

    local e = carried(src)
    if not e and #pocket == 0 then
        Busy[src] = nil
        return pushBag(src)
    end
    if not e then
        if B.requireEmptyBag and Bridge.Count(src, B.emptyItem) < 1 then
            Busy[src] = nil
            if not FullWarn[src] or now() - FullWarn[src] > 30 then
                FullWarn[src] = now()
                notify(src, 'error', 'You need an empty duffel bag to stash loot.')
            end
            return
        end
        if B.requireEmptyBag then Bridge.RemoveItem(src, B.emptyItem, 1) end
        local bag = { id = newBagId(), contents = {}, skims = {}, quality = {}, full = false, location = 'inv', owner = Bridge.Identifier(src), created = now() }
        Bags[bag.id] = bag
        if not giveToPlayer(src, bag) then
            Bags[bag.id] = nil
            if B.requireEmptyBag then Bridge.AddItem(src, B.emptyItem, 1) end
            Busy[src] = nil
            return notify(src, 'error', 'No room for a stash bag.')
        end
        e = carried(src)
        if not e then Busy[src] = nil return end
    end

    local bag = e.bag
    local added = {}
    if not bag.full then
        local units = bagStats(bag)
        table.sort(pocket, function(a, b) return a.c.value > b.c.value end)
        for _, p in ipairs(pocket) do
            local fit = math.floor((B.capacity - units) / p.c.units)
            local n = math.min(p.n, fit)
            local q = p.c.category == 'narcotics' and Bridge.ItemQuality(src, p.item) or nil
            if n > 0 and Bridge.RemoveItem(src, p.item, n) then
                local had = bag.contents[p.item] or 0
                if q then   -- weighted average quality of the stack
                    bag.quality = bag.quality or {}
                    bag.quality[p.item] = ((bag.quality[p.item] or Config.Quality.default) * had + q * n) / (had + n)
                end
                bag.contents[p.item] = had + n
                units = units + p.c.units * n
                added[#added + 1] = { label = p.c.label, qty = n }
            end
            if n < p.n then bag.full = true end      -- something did not fit: the bag is stuffed
        end
        bagStats(bag)
        saveBag(bag)
        refreshMeta(src, e)
    end
    Busy[src] = nil
    pushBag(src, #added > 0 and added or nil)
    if Pending[src] then
        Pending[src] = nil
        SetTimeout(100, function() absorb(src) end)
    end
    if bag.full and #pocket > 0 and (not FullWarn[src] or now() - FullWarn[src] > 20) then
        FullWarn[src] = now()
        notify(src, 'warning', 'Your stash bag is full. Load it into a trunk to start a new one.')
    end
end

-- for robbery scripts that want to skip the pockets: exports['nayzeee-drugselling']:StashLoot(src, 'rolex', 3)
local function stashLoot(src, item, count)
    if not Stashable[item] then return false end
    if not Bridge.AddItem(src, item, count) then return false end
    absorb(src)
    return true
end
local function getCarriedBag(src)
    local e = carried(src)
    if not e then return nil end
    local units, value = bagStats(e.bag)
    return { id = e.bag.id, units = units, capacity = B.capacity, value = value, full = e.bag.full, contents = e.bag.contents }
end
exports('StashLoot', stashLoot)
exports('GetCarriedBag', getCarriedBag)

-- scripts that still call exports['CS-Drugselling'] keep working after the rename
AddEventHandler('__cfx_export_CS-Drugselling_StashLoot', function(setCB) setCB(stashLoot) end)
AddEventHandler('__cfx_export_CS-Drugselling_GetCarriedBag', function(setCB) setCB(getCarriedBag) end)
CreateThread(function()
    if RES ~= 'CS-Drugselling' and GetResourceState('CS-Drugselling') == 'started' then
        print(('^1[%s] The old CS-Drugselling resource is also running. Both share the same tables and commands: remove the old one from server.cfg.^7'):format(RES))
    end
end)

---------------------------------------------------------------------------
-- market + rates
---------------------------------------------------------------------------
local Market, Wants = {}, {}
local CATS = { 'narcotics', 'jewelry', 'marked' }

-- fences with `demand` pick what they want; the wanted category pays `want`, the rest `other`
local function rollDemand(id)
    local d = Config.Fences[id].demand
    local pick
    repeat pick = CATS[math.random(#CATS)] until pick ~= Wants[id] or #CATS == 1
    Wants[id] = pick
    Market[id] = {}
    for _, cat in ipairs(CATS) do Market[id][cat] = cat == pick and d.want or d.other end
end

local function shiftMarket()
    for id, f in pairs(Config.Fences) do
        if f.demand then
            if not Wants[id] then rollDemand(id) end
        else
            Market[id] = {}
            for cat in pairs(Config.Categories) do
                Market[id][cat] = Config.Market.enabled and (1 + (math.random() * 2 - 1) * Config.Market.swing) or 1.0
            end
        end
    end
    GlobalState.csFenceMarket = Market
end
shiftMarket()
CreateThread(function()     -- always running so the Boss Panel can switch drift on and off live
    while true do Wait(Config.Market.interval * 60000) shiftMarket() end
end)
for id, f in pairs(Config.Fences) do
    if f.demand then
        CreateThread(function()
            while true do
                Wait((f.demand.every or 20) * 60000)
                rollDemand(id)
                GlobalState.csFenceMarket = Market
            end
        end)
    end
end

-- what a fence pays for a category: his rate x market x supply/demand x your rep bonus
local function rate(fenceId, cat, identifier)
    local r = (Config.Fences[fenceId].rates[cat] or 0) * ((Market[fenceId] and Market[fenceId][cat]) or 1) * CSS.satMult(fenceId, cat) * CSS.boost('dealer')
    if identifier then
        local _, t = CSS.repTier(identifier, fenceId)
        local _, lvl = CSS.bagLevel(identifier)
        r = r * (1 + (t.bonus or 0)) * (1 + (lvl.percentmore or 0) / 100)
    end
    return r
end

local function tier(m)
    for _, t in ipairs(Config.Tiers) do if m >= t.min then return t.label end end
    return Config.Tiers[#Config.Tiers].label
end

---------------------------------------------------------------------------
-- burner texts
---------------------------------------------------------------------------
local sourceOf = CSS.sourceOf

local function trimTexts(sim, contact)
    MySQL.prepare('DELETE FROM cs_fence_texts WHERE sim = ? AND contact = ? AND id NOT IN (SELECT id FROM (SELECT id FROM cs_fence_texts WHERE sim = ? AND contact = ? ORDER BY id DESC LIMIT ?) t)',
        { sim, contact, sim, contact, Config.Burner.keepTexts })
end

-- a text from a fence (fromMe = the player's own outgoing message). It lands on the player's active SIM.
function SendFenceText(src, fenceId, body, fromMe)
    local fence = Config.Fences[fenceId]
    local identifier = src and Bridge.Identifier(src)
    if not fence or not identifier then return end
    local sim = CSS.activeSim(identifier)
    MySQL.insert('INSERT INTO cs_fence_texts (identifier, sim, contact, from_me, body, time, seen) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { identifier, sim, fenceId, fromMe and 1 or 0, body, now(), fromMe and 1 or 0 })
    trimTexts(sim, fenceId)
    TriggerClientEvent('cs_drugselling:client:text', src, { contact = fenceId, label = fence.label, body = body, fromMe = fromMe or false, time = now() })
end
CSS.SendFenceText = SendFenceText

---------------------------------------------------------------------------
-- reputation + delayed payouts
---------------------------------------------------------------------------
local function getDeals(identifier, fence) return select(2, CSS.rep(identifier, fence)) end
-- a finished deal: rep (per deal + per $1,000), dealer heat, your heat
local function addDeal(identifier, fence, total, bags)
    CSS.addRep(identifier, fence, Config.Rep.perDeal + math.floor((total or 0) / 1000) * Config.Rep.perThousand, true)
    CSS.addBagXP(identifier, total)
    if CSS.dealerHeat then CSS.dealerHeat(fence, Config.Heat.dealer.perSale) end
    if bags then CSS.addHeat(identifier, Config.Heat.fenceSale * bags) end
end

local function paidText(fenceId, amount)
    local f = Config.Fences[fenceId]
    local list = f and f.texts and f.texts.paid
    local fmt = (type(list) == 'table' and #list > 0) and list[math.random(#list)] or 'Sent %s your way. Pleasure.'
    return fmt:format(money(amount))
end

-- pays one payout row exactly once (the status flip is atomic, so the timer and the sweeper can't both pay)
local function deliver(p)
    local src = sourceOf(p.identifier)
    if not src then return end      -- offline: the sweeper pays when they're back
    if p.method == 'stash' then
        if (MySQL.update.await("UPDATE cs_fence_payouts SET status = 'collect' WHERE id = ? AND status = 'pending'", { p.id }) or 0) ~= 1 then return end
        SendFenceText(src, p.fence, ('Counted it. %s is waiting in the box. Come get it.'):format(money(p.amount)))
    else
        if (MySQL.update.await("UPDATE cs_fence_payouts SET status = 'done' WHERE id = ? AND status = 'pending'", { p.id }) or 0) ~= 1 then return end
        local amount = tonumber(p.amount) or 0
        -- you owe this dealer for a front: he keeps what you owe out of it first
        local taken = (p.kind ~= 'launder' and CSS.takeDebt) and CSS.takeDebt(p.identifier, p.fence, amount) or 0
        if amount - taken > 0 then Bridge.AddMoney(src, p.account, amount - taken, 'fence-' .. p.fence) end
        CSS.ledger(p.identifier, p.kind or 'sale', p.fence, amount - taken, p.note)
        SendFenceText(src, p.fence, p.note or paidText(p.fence, amount))
        if taken > 0 then SendFenceText(src, p.fence, ('Kept %s of that for what you owe me.'):format(money(taken))) end
    end
end

local function queuePayout(identifier, fenceId, amount, account, delay, method, note, kind)
    if math.floor(amount) <= 0 then return end
    local row = { identifier = identifier, fence = fenceId, amount = math.floor(amount), account = account, method = method or 'wire', note = note, kind = kind or 'sale' }
    MySQL.insert('INSERT INTO cs_fence_payouts (identifier, fence, amount, account, due, method, note, kind) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        { identifier, fenceId, row.amount, account, now() + delay, row.method, note, row.kind }, function(id)
            if not id then return end
            row.id = id
            SetTimeout(math.max(0, delay) * 1000, function() deliver(row) end)   -- lands within seconds, not on the next sweep
        end)
end

CreateThread(function()     -- sweeper: anything missed (restart, player was offline)
    while true do
        Wait(15000)
        local due = MySQL.query.await("SELECT * FROM cs_fence_payouts WHERE status = 'pending' AND due <= ?", { now() }) or {}
        for _, p in ipairs(due) do deliver(p) end
    end
end)

---------------------------------------------------------------------------
-- dye packs + pricing
---------------------------------------------------------------------------
local function clearance(src, list, useDisarm)
    local hasMarked = false
    for _, bag in ipairs(list) do if bagHasMarked(bag) then hasMarked = true break end end
    if not hasMarked then return 'none' end
    if Bridge.Count(src, DP.jammerItem) > 0 then
        if DP.consumeJammer then Bridge.RemoveItem(src, DP.jammerItem, 1) end
        return 'jammer'
    end
    if useDisarm and DP.allowDisarm and Disarm[src] then
        local elapsed = GetGameTimer() - Disarm[src]
        Disarm[src] = nil
        if elapsed >= DP.disarmTime - 500 and elapsed <= DP.disarmTime + 60000 then
            return math.random() < DP.disarmFail and 'popped' or 'disarmed'
        end
    end
    return 'blocked'
end

-- the worst narcotics quality in a bag (100 when there are none)
local function bagLowQuality(bag)
    local low = 100
    for item, qty in pairs(bag.contents) do
        local c = Config.Contraband[item]
        if c and c.category == 'narcotics' and qty > 0 then low = math.min(low, CSS.itemQuality(bag, item)) end
    end
    return low
end

-- what a fence pays for a list of bags; sold / kept lists, ruined marked-bill count and a breakdown
-- (per-category value for supply & demand, sold items for dealer requests, bags refused for being cut)
local function settle(fenceId, list, clear, identifier)
    local fence = Config.Fences[fenceId]
    local total, sold, kept, ruined = 0, {}, {}, 0
    local info = { cats = {}, items = {}, cut = 0 }
    for _, bag in ipairs(list) do
        local marked = bagHasMarked(bag)
        if fence.minQuality and bagLowQuality(bag) < fence.minQuality then
            kept[#kept + 1] = bag
            info.cut = info.cut + 1
        elseif marked and clear == 'blocked' and DP.noJammer == 'reject' then
            kept[#kept + 1] = bag
        else
            local destroy = marked and (clear == 'popped' or (clear == 'blocked' and DP.noJammer == 'ruin'))
            for item, qty in pairs(bag.contents) do
                local c = Config.Contraband[item]
                if c and qty > 0 then
                    if destroy and c.category == 'marked' then
                        ruined = ruined + qty
                    else
                        local skimmed, loss = skimmedOf(bag, item, qty)
                        local base = c.value * qty - c.value * loss * skimmed
                        local qmult = c.category == 'narcotics' and CSS.qualityTier(CSS.itemQuality(bag, item)).mult or 1
                        local ib = fence.itemBonus and fence.itemBonus[item] or 1      -- a dealer's speciality item
                        total = total + base * qmult * rate(fenceId, c.category, identifier) * ib
                        info.cats[c.category] = (info.cats[c.category] or 0) + base
                        info.items[item] = (info.items[item] or 0) + qty
                    end
                end
            end
            sold[#sold + 1] = bag
        end
    end
    return math.floor(total), sold, kept, ruined, info
end

local function clearanceText(clear, kept, ruined, cut)
    if clear == 'popped' then return 'The dye pack popped - the marked bills are ruined.' end
    if ruined > 0 then return 'The marked bills were stained and worthless.' end
    if (cut or 0) > 0 then return ('%d bag(s) were refused - the product is cut.'):format(cut) end
    if kept > 0 then return ('%d bag(s) with marked bills were refused.'):format(kept) end
    return nil
end

---------------------------------------------------------------------------
-- inspect + skim
---------------------------------------------------------------------------
lib.callback.register('cs_drugselling:bags:inspect', function(src)
    local e = carried(src)
    if not e then return false end
    local units, value = bagStats(e.bag)
    local contents = {}
    for item, qty in pairs(e.bag.contents) do
        local c = Config.Contraband[item]
        if c and qty > 0 then
            local s = Config.Skim[item]
            contents[#contents + 1] = { item = item, label = c.label, qty = qty, category = c.category,
                quality = c.category == 'narcotics' and CSS.qualityTier(CSS.itemQuality(e.bag, item)).label or nil,
                canSkim = s ~= nil and (e.bag.skims[item] or 0) < qty * s.maxPerBrick }
        end
    end
    table.sort(contents, function(a, b) return a.label < b.label end)
    return { id = e.bag.id, units = units, capacity = B.capacity, value = value, full = e.bag.full, marked = bagHasMarked(e.bag), contents = contents }
end)

lib.callback.register('cs_drugselling:bags:skim', function(src, item)
    local s = Config.Skim[item]
    if not s then return false, 'That cannot be skimmed.' end
    if limited(src, 'skim', math.max(1000, s.time - 750)) then return false, 'Slow down.' end
    local e = carried(src)
    if not e then return false, 'You are not carrying a stash bag.' end
    local qty = e.bag.contents[item] or 0
    if qty < 1 then return false, 'No brick to skim.' end
    if (e.bag.skims[item] or 0) >= qty * s.maxPerBrick then return false, 'Every brick in here is already cut.' end
    if not Bridge.CanCarry(src, s.give, s.amount) then return false, 'Your pockets are full.' end
    e.bag.skims[item] = (e.bag.skims[item] or 0) + 1
    Bridge.AddItem(src, s.give, s.amount)
    saveBag(e.bag)
    refreshMeta(src, e)
    pushBag(src)
    local label = Config.DrugList[s.give] and Config.DrugList[s.give].label or s.give
    return true, ('Skimmed %dx %s baggies. What is left is cut now (%s).'):format(s.amount, label, CSS.qualityTier(CSS.itemQuality(e.bag, item)).label)
end)

lib.callback.register('cs_drugselling:bags:sync', function(src)
    absorb(src, true)
    return true
end)

---------------------------------------------------------------------------
-- trunks
---------------------------------------------------------------------------
lib.callback.register('cs_drugselling:trunk:info', function(src, netId, class)
    local veh = vehicleFromNet(netId)
    if not veh or not near(src, GetEntityCoords(veh), 8.0) then return false end
    local list = trunkBags(plateOf(veh))
    local value = 0
    for _, bag in ipairs(list) do value = value + select(2, bagStats(bag)) end
    return { count = #list, limit = trunkLimit(class), value = value, plate = plateOf(veh) }
end)

lib.callback.register('cs_drugselling:trunk:load', function(src, netId, class)
    if limited(src, 'trunk', 1200) then return false, 'Slow down.' end
    local veh = vehicleFromNet(netId)
    if not veh or not near(src, GetEntityCoords(veh), 8.0) then return false, 'Get closer to the vehicle.' end
    local plate, limit = plateOf(veh), trunkLimit(class)
    if limit == 0 then return false, 'A bag does not fit on this.' end
    local e = carried(src)
    if not e then return false, 'You are not carrying a stash bag.' end
    if B.trunk.requireFull and not e.bag.full then
        local units = bagStats(e.bag)
        return false, ('Fill the bag first (%d/%d).'):format(units, B.capacity)
    end
    if #trunkBags(plate) >= limit then return false, ('The trunk is full (%d bags).'):format(limit) end
    if not takeFromPlayer(src, e) then return false, 'Could not move the bag.' end
    e.bag.location = 'trunk:' .. plate
    saveBag(e.bag)
    pushBag(src)
    SetTimeout(300, function() absorb(src) end)   -- leftovers in your pockets start the next bag
    return true, ('Bag loaded (%d/%d). You can start a new one.'):format(#trunkBags(plate), limit)
end)

lib.callback.register('cs_drugselling:trunk:unload', function(src, netId)
    if limited(src, 'trunk', 1200) then return false, 'Slow down.' end
    local veh = vehicleFromNet(netId)
    if not veh or not near(src, GetEntityCoords(veh), 8.0) then return false, 'Get closer to the vehicle.' end
    if carried(src) then return false, 'You already have a bag on your back.' end
    local bag = trunkBags(plateOf(veh))[1]
    if not bag then return false, 'No stash bags in this trunk.' end
    if not Bridge.CanCarry(src, B.item, 1, bagMetadata(bag)) or not giveToPlayer(src, bag) then return false, 'You cannot carry the bag.' end
    pushBag(src)
    return true, 'You threw a bag over your shoulder.'
end)

---------------------------------------------------------------------------
-- fences
---------------------------------------------------------------------------
local function fenceSpot(fence) return fence.mode == 'dropbox' and fence.dropbox.coords or fence.coords end

local function trunkAllowed(fence)
    return (fence.mode == 'dropbox' and fence.dropbox.trunk) or (fence.mode == 'direct' and fence.trunkSell)
end

local function fenceSource(src, fenceId, from, netId)
    local fence = Config.Fences[fenceId]
    if not fence or not fence.enabled then return nil, 'Nobody here.' end
    local reach = Config.FencePedDefaults.interactDistance + 2.5
    if not near(src, fence.coords, reach) and not (fence.mode == 'dropbox' and near(src, fence.dropbox.coords, reach)) then
        return nil, 'Get closer.'
    end
    if from == 'trunk' then
        if not trunkAllowed(fence) then return nil, ('%s will not deal out of a trunk.'):format(fence.label) end
        local veh = vehicleFromNet(netId)
        if not veh then return nil, 'No vehicle.' end
        local spot = fenceSpot(fence)
        if #(GetEntityCoords(veh) - vec3(spot.x, spot.y, spot.z)) > B.trunk.sellRange then return nil, 'Park closer.' end
        return { kind = 'trunk', bags = trunkBags(plateOf(veh)) }
    end
    local e = carried(src)
    return { kind = 'person', entry = e, bags = e and { e.bag } or {} }
end

local function quote(src, fenceId, from, netId)
    local s = fenceSource(src, fenceId, from, netId)
    if not s or #s.bags == 0 then return nil end
    local marked = false
    for _, bag in ipairs(s.bags) do if bagHasMarked(bag) then marked = true break end end
    local hasJammer = Bridge.Count(src, DP.jammerItem) > 0
    local total, sold, kept, _, info = settle(fenceId, s.bags, marked and (hasJammer and 'jammer' or 'blocked') or 'none', Bridge.Identifier(src))
    local markedValue = 0
    for _, bag in ipairs(s.bags) do
        for item, qty in pairs(bag.contents) do
            local c = Config.Contraband[item]
            if c and c.category == 'marked' then markedValue = markedValue + c.value * qty end
        end
    end
    return { total = total, bags = #s.bags, sold = #sold, kept = #kept, marked = marked, hasJammer = hasJammer, cut = info.cut, markedValue = markedValue }
end

local function fenceCooldown(identifier, fenceId)
    local _, t = CSS.repTier(identifier, fenceId)
    local _, lvl = CSS.bagLevel(identifier)
    return math.floor((Config.Fences[fenceId].cooldown or 0) * (t.cooldown or 1) * (lvl.speed or 1))
end
local function quicker(identifier, secs)
    local _, lvl = CSS.bagLevel(identifier)
    return math.max(1, math.floor(secs * (lvl.speed or 1)))
end

-- laundering cut (dealers with `launder`): better rep, smaller cut
local function launderCut(identifier, fenceId)
    local L = Config.Fences[fenceId].launder
    local _, t = CSS.repTier(identifier, fenceId)
    return math.max(0.05, (L.cut or 0.25) - (t.bonus or 0))     -- better rep, smaller cut
end

-- everything the conversation needs in one call
lib.callback.register('cs_drugselling:fence:talk', function(src, fenceId, netId)
    local fence = Config.Fences[fenceId]
    if not fence or not fence.enabled then return false end
    local identifier = Bridge.Identifier(src)
    if CSS.Bans[identifier] then return { blocked = CSS.closed('dealers', identifier) } end
    local rates = {}
    for cat in pairs(Config.Categories) do rates[cat] = tier(rate(fenceId, cat)) end
    if CSS.Offline[fenceId] and CSS.Offline[fenceId] > now() then return { offline = true } end
    if CSS.refusesYou and CSS.refusesYou(identifier, fenceId) then     -- late on a front: pay first
        return { refuse = true, credit = CSS.creditInfo(src, identifier, fenceId) }
    end
    for cat in pairs(Config.Categories) do rates[cat] = tier(rate(fenceId, cat, identifier)) end
    local tierIdx, repTier = CSS.repTier(identifier, fenceId)
    local out = {
        person = quote(src, fenceId, 'person'),
        trunk = netId and trunkAllowed(fence) and quote(src, fenceId, 'trunk', netId) or nil,
        rates = rates,
        cooldown = onCooldown(src, 'fence:' .. fenceId, fenceCooldown(identifier, fenceId)) or 0,
        canDisarm = DP.allowDisarm, noJammer = DP.noJammer,
        wants = Wants[fenceId],
        rep = repTier.name,
        canLaunder = fence.launder ~= nil and not CSS.closed('launder') and tierIdx >= Config.Rep.launderTier,
        launder = fence.launder and { cut = launderCut(identifier, fenceId), min = fence.launder.min, max = fence.launder.max,
            installments = fence.launder.installments, dirty = Bridge.GetMoney(src, 'black_money') } or nil,
        credit = CSS.creditInfo and CSS.creditInfo(src, identifier, fenceId) or nil,
        canDrop = CSS.canDrop and CSS.canDrop(identifier, fenceId) or false,
        requests = CSS.requestsFor and CSS.requestsFor(identifier, fenceId) or nil,
    }
    if fence.mode == 'dropbox' then
        -- SUM() comes back from MySQL as a DECIMAL string ("0"), so force a number
        out.collect = tonumber(MySQL.scalar.await("SELECT COALESCE(SUM(amount), 0) FROM cs_fence_payouts WHERE identifier = ? AND fence = ? AND status = 'collect'", { identifier, fenceId })) or 0
    end
    if fence.pickup and fence.pickup.enabled then
        out.deals = tierIdx
        out.required = Config.Rep.pickupTier
        out.requiredName = Config.Rep.tiers[Config.Rep.pickupTier].name
        out.pickup = Pickups[identifier] and Pickups[identifier].state or nil
    end
    return out
end)

lib.callback.register('cs_drugselling:fence:startDisarm', function(src)
    if not DP.allowDisarm then return false end
    Disarm[src] = GetGameTimer()
    return DP.disarmTime
end)

local function runDeal(src, fenceId, from, netId, useDisarm)
    local identifier = Bridge.Identifier(src)
    local no = CSS.closed('dealers', identifier)
    if no then return nil, no end
    if CSS.Offline[fenceId] and CSS.Offline[fenceId] > now() then return nil, 'Nobody is here right now.' end
    if CSS.refusesYou and CSS.refusesYou(identifier, fenceId) then return nil, 'Pay what you owe first.' end
    local cd = onCooldown(src, 'fence:' .. fenceId, fenceCooldown(identifier, fenceId))
    if cd then return nil, ('Come back in %ds.'):format(cd) end
    local s, err = fenceSource(src, fenceId, from, netId)
    if not s then return nil, err end
    if #s.bags == 0 then return nil, 'No stash bags.' end
    local clear = clearance(src, s.bags, useDisarm)
    local total, sold, kept, ruined, info = settle(fenceId, s.bags, clear, identifier)
    if s.kind == 'person' and #sold > 0 and not takeFromPlayer(src, s.entry) then return nil, 'Could not hand over the bag.' end
    for _, bag in ipairs(sold) do deleteBag(bag.id) end
    for cat, value in pairs(info.cats) do CSS.satAdd(fenceId, cat, value) end
    local bonus, filled = 0, {}
    if #sold > 0 and CSS.fulfilRequests then bonus, filled = CSS.fulfilRequests(src, identifier, fenceId, info.items) end
    return { total = total, bonus = bonus, filled = filled, sold = #sold, kept = #kept, cut = info.cut, note = clearanceText(clear, #kept, ruined, info.cut) }
end

-- police: a hand-off at a dealer's spot can get called in
local function fenceAlert(src, fenceId, bags, witnesses)
    local P, fence = Config.Police.fenceSale, Config.Fences[fenceId]
    local heat = CSS.heat(Bridge.Identifier(src))
    local chance = (P.base + P.perBag * bags + P.perHeat * heat + P.perWitness * math.min(tonumber(witnesses) or 0, 15)) * (fence.risk or 1)
    return CSS.rollAlert(src, math.min(P.max, chance), 'Suspicious hand-off',
        ('Possible narcotics deal reported near %s.'):format(fence.place or 'the area'), fenceId, { priority = 3 })
end

lib.callback.register('cs_drugselling:fence:sell', function(src, fenceId, from, netId, useDisarm, witnesses)
    if limited(src, 'sell', 2000) then return false, 'Slow down.' end
    local fence = Config.Fences[fenceId]
    if not fence or fence.mode ~= 'direct' then return false, 'Wrong fence.' end
    local r, err = runDeal(src, fenceId, from, netId, useDisarm)
    if not r then return false, err end
    if r.sold == 0 then return false, r.note or 'Nothing sold.', r end
    local identifier = Bridge.Identifier(src)
    local P = Config.Payout or {}
    local delay = quicker(identifier, P.delay and math.random(P.delay.min, P.delay.max) or 5)
    queuePayout(identifier, fenceId, r.total, fence.account or 'black_money', delay, 'wire', nil, 'sale')
    if r.bonus > 0 then queuePayout(identifier, fenceId, r.bonus, fence.account or 'black_money', delay + 2, 'wire', ('Bonus for the order: %s.'):format(money(r.bonus)), 'bonus') end
    startCooldown(src, 'fence:' .. fenceId)
    addDeal(identifier, fenceId, r.total, r.sold)
    r.alert = fenceAlert(src, fenceId, r.sold, witnesses)
    pushBag(src)
    SetTimeout(500, function() absorb(src) end)
    dbg(('%s sold %d bag(s) to %s for %d'):format(GetPlayerName(src), r.sold, fenceId, r.total))
    return true, ('%d bag(s) sold for %s. The money lands in a few seconds.'):format(r.sold, money(r.total)), r
end)

lib.callback.register('cs_drugselling:fence:deposit', function(src, fenceId, from, netId, useDisarm, witnesses)
    if limited(src, 'sell', 2000) then return false, 'Slow down.' end
    local fence = Config.Fences[fenceId]
    if not fence or fence.mode ~= 'dropbox' then return false, 'Wrong drop.' end
    local r, err = runDeal(src, fenceId, from, netId, useDisarm)
    if not r then return false, err end
    if r.sold == 0 then return false, r.note or 'Nothing went in the box.', r end
    local d = fence.dropbox
    local identifier = Bridge.Identifier(src)
    local delay = quicker(identifier, math.random(d.delay.min, d.delay.max))
    queuePayout(identifier, fenceId, r.total, fence.account or 'black_money', delay, d.payout, nil, 'drop')
    if r.bonus > 0 then queuePayout(identifier, fenceId, r.bonus, fence.account or 'black_money', delay + 2, 'wire', ('Bonus for the order: %s.'):format(money(r.bonus)), 'bonus') end
    startCooldown(src, 'fence:' .. fenceId)
    addDeal(identifier, fenceId, r.total, r.sold)
    r.alert = fenceAlert(src, fenceId, r.sold, witnesses)
    pushBag(src)
    SetTimeout(500, function() absorb(src) end)
    return true, ('%d bag(s) in the box. Payment comes by text.'):format(r.sold), r
end)

lib.callback.register('cs_drugselling:fence:collect', function(src, fenceId)
    if limited(src, 'collect', 2000) then return false end
    local fence = Config.Fences[fenceId]
    if not fence or fence.mode ~= 'dropbox' then return false, 'Wrong drop.' end
    if not near(src, fence.dropbox.coords, 4.0) and not near(src, fence.coords, 4.0) then return false, 'Get closer.' end
    local identifier = Bridge.Identifier(src)
    local rows = MySQL.query.await("SELECT id, amount, account FROM cs_fence_payouts WHERE identifier = ? AND fence = ? AND status = 'collect'", { identifier, fenceId }) or {}
    local total = 0
    for _, r in ipairs(rows) do
        if MySQL.update.await("UPDATE cs_fence_payouts SET status = 'done' WHERE id = ? AND status = 'collect'", { r.id }) == 1 then
            Bridge.AddMoney(src, r.account, r.amount, 'fence-' .. fenceId)
            total = total + r.amount
        end
    end
    if total == 0 then return false, 'The box is empty.' end
    return true, ('You picked up %s.'):format(money(total))
end)

---------------------------------------------------------------------------
-- laundering (dealers with `launder`): dirty money in, clean bank money back in pieces, minus his cut
---------------------------------------------------------------------------

lib.callback.register('cs_drugselling:fence:launder', function(src, fenceId, amount, witnesses)
    if limited(src, 'sell', 2000) then return false, 'Slow down.' end
    local fence = Config.Fences[fenceId]
    if not fence or not fence.launder then return false, 'He does not wash money.' end
    local identifier = Bridge.Identifier(src)
    local no = CSS.closed('launder', identifier)
    if no then return false, no end
    if CSS.repTier(identifier, fenceId) < Config.Rep.launderTier then
        return false, ('He only washes for people he knows (%s).'):format(Config.Rep.tiers[Config.Rep.launderTier].name)
    end
    if CSS.Offline[fenceId] and CSS.Offline[fenceId] > now() then return false, 'Nobody is here right now.' end
    if not near(src, fence.coords, Config.FencePedDefaults.interactDistance + 2.5) then return false, 'Get closer.' end
    local L = fence.launder
    amount = math.floor(tonumber(amount) or 0)
    local have = Bridge.GetMoney(src, 'black_money')
    if amount < (L.min or 1) then return false, ('He washes %s or more.'):format(money(L.min or 1)) end
    if amount > (L.max or math.huge) then return false, ('He washes up to %s at a time.'):format(money(L.max)) end
    if amount > have then return false, ('You only have %s dirty.'):format(money(have)) end
    local cut = launderCut(identifier, fenceId)
    if not Bridge.RemoveMoney(src, 'black_money', amount, 'launder-' .. fenceId) then return false, 'Could not hand it over.' end
    local clean = math.floor(amount * (1 - cut))
    local n = math.max(1, L.installments or 1)
    local piece = math.floor(clean / n)
    local texts = fence.texts and fence.texts.launder
    for i = 1, n do
        local part = i == n and (clean - piece * (n - 1)) or piece
        local fmt = texts and texts[math.random(#texts)] or 'Wash cycle done. %s clean.'
        queuePayout(identifier, fenceId, part, 'bank', (L.every or 120) * i, 'wire', ('%s (%d/%d)'):format(fmt:format(money(part)), i, n), 'launder')
    end
    CSS.addRep(identifier, fenceId, Config.Rep.perDeal, false)
    local alert = fenceAlert(src, fenceId, 1, witnesses)
    return true, ('%s washing, %s comes back clean in %d pieces.'):format(money(amount), money(clean), n), { amount = amount, clean = clean, cut = cut, installments = n, alert = alert }
end)

---------------------------------------------------------------------------
-- BH Jeffy's garage pickup (courier: Shorty)
---------------------------------------------------------------------------
local function pickupFence()
    for id, f in pairs(Config.Fences) do if f.enabled and f.pickup and f.pickup.enabled then return id, f end end
end

local function requestPickup(src)
    local fenceId, fence = pickupFence()
    if not fenceId then return false, 'No pickup service.' end
    local identifier = Bridge.Identifier(src)
    local p = fence.pickup
    local no = CSS.closed('dealers', identifier)
    if no then return false, no end
    if CSS.repTier(identifier, fenceId) < Config.Rep.pickupTier then
        return false, ('You need to be %s with me first.'):format(Config.Rep.tiers[Config.Rep.pickupTier].name)
    end
    if Pickups[identifier] then return false, 'You already have a pickup booked.' end
    local cd = onCooldown(src, 'pickup', p.cooldown)
    if cd then return false, ('%s is busy. Try again in %d min.'):format(p.courier.label, math.ceil(cd / 60)) end
    Pickups[identifier] = { state = 'open', bags = {} }
    SendFenceText(src, fenceId, ('Leave the bags in my garage and text me when they are in. %s takes his cut.'):format(p.courier.label))
    TriggerClientEvent('cs_drugselling:client:pickupState', src, 'open')
    return true, 'Pickup booked. Drop your bags at the garage.', p.garage.coords
end

lib.callback.register('cs_drugselling:pickup:request', function(src)
    if limited(src, 'pickup', 2000) then return false, 'Slow down.' end
    return requestPickup(src)
end)

lib.callback.register('cs_drugselling:pickup:leave', function(src, from, netId)
    if limited(src, 'pickup', 1200) then return false, 'Slow down.' end
    local fenceId, fence = pickupFence()
    local identifier = Bridge.Identifier(src)
    local job = Pickups[identifier]
    if not fenceId or not job or job.state ~= 'open' then return false, 'You have no open pickup.' end
    local g = fence.pickup.garage
    if not near(src, g.coords, g.radius + 3.0) then return false, 'You are not at the garage.' end
    local moved = 0
    if from == 'trunk' then
        local veh = vehicleFromNet(netId)
        if not veh or #(GetEntityCoords(veh) - vec3(g.coords.x, g.coords.y, g.coords.z)) > g.radius + 8.0 then return false, 'Back the vehicle into the garage.' end
        for _, bag in ipairs(trunkBags(plateOf(veh))) do
            if #job.bags >= g.maxBags then break end
            bag.location = 'garage:' .. identifier
            saveBag(bag)
            job.bags[#job.bags + 1] = bag.id
            moved = moved + 1
        end
    else
        local e = carried(src)
        if e and #job.bags < g.maxBags and takeFromPlayer(src, e) then
            e.bag.location = 'garage:' .. identifier
            saveBag(e.bag)
            job.bags[#job.bags + 1] = e.bag.id
            moved = 1
            pushBag(src)
        end
    end
    if moved == 0 then return false, 'No bags to leave.' end
    return true, ('%d bag(s) left in the garage (%d/%d).'):format(moved, #job.bags, g.maxBags)
end)

lib.callback.register('cs_drugselling:pickup:retrieve', function(src)
    local _, fence = pickupFence()
    local identifier = Bridge.Identifier(src)
    local job = Pickups[identifier]
    if not job or job.state ~= 'open' then return false, 'Nothing to take back.' end
    if not near(src, fence.pickup.garage.coords, fence.pickup.garage.radius + 3.0) then return false, 'You are not at the garage.' end
    if carried(src) then return false, 'You already have a bag on your back.' end
    local id = table.remove(job.bags)
    local bag = id and Bags[id]
    if not bag or not giveToPlayer(src, bag) then
        if id then job.bags[#job.bags + 1] = id end
        return false, 'Nothing to take back.'
    end
    pushBag(src)
    return true, ('Took a bag back (%d left in the garage).'):format(#job.bags)
end)

local function callCourier(src)
    local fenceId, fence = pickupFence()
    local identifier = Bridge.Identifier(src)
    local job = Pickups[identifier]
    if not job or job.state ~= 'open' then return false, 'You have no open pickup.' end
    if #job.bags == 0 then return false, 'Leave some bags in the garage first.' end
    local p = fence.pickup
    local delay = math.random(p.delay.min, p.delay.max)
    local list = {}
    for _, id in ipairs(job.bags) do if Bags[id] then list[#list + 1] = Bags[id] end end
    job.state, job.due, job.clear = 'dispatched', now() + delay, clearance(src, list, false)
    startCooldown(src, 'pickup')
    SendFenceText(src, fenceId, ('%s is on the way. About %d minutes.'):format(p.courier.label, math.max(1, math.floor(delay / 60 + 0.5))))
    TriggerClientEvent('cs_drugselling:client:courier', src, delay)
    TriggerClientEvent('cs_drugselling:client:pickupState', src, 'dispatched')
    return true, ('%s is on the way.'):format(p.courier.label)
end

lib.callback.register('cs_drugselling:pickup:call', function(src)
    if limited(src, 'pickup', 2000) then return false, 'Slow down.' end
    return callCourier(src)
end)

CreateThread(function()
    while true do
        Wait(5000)
        local t = now()
        for identifier, job in pairs(Pickups) do
            if job.state == 'dispatched' and t >= job.due then
                local fenceId, fence = pickupFence()
                local list = {}
                for _, id in ipairs(job.bags) do if Bags[id] then list[#list + 1] = Bags[id] end end
                local total, sold, kept, _, info = settle(fenceId, list, job.clear, identifier)
                for cat, value in pairs(info.cats) do CSS.satAdd(fenceId, cat, value) end
                total = math.floor(total * (1 - fence.pickup.cut))
                for _, bag in ipairs(sold) do deleteBag(bag.id) end
                local left = {}
                for _, bag in ipairs(kept) do
                    bag.location = 'world'
                    World[bag.id] = { coords = fence.pickup.garage.coords.xyz, dropped = t }
                    saveBag(bag)
                    left[#left + 1] = { id = bag.id, coords = World[bag.id].coords }
                end
                if #left > 0 then TriggerClientEvent('cs_drugselling:client:worldAdd', -1, left) end
                Pickups[identifier] = nil
                queuePayout(identifier, fenceId, total, fence.pickup.account, 0, 'wire',
                    ('%s grabbed %d bag(s). %s sent, minus his %d%%.%s'):format(fence.pickup.courier.label, #sold, money(total),
                        math.floor(fence.pickup.cut * 100), #left > 0 and ' He left the ones with hot bills in the garage.' or ''), 'pickup')
                addDeal(identifier, fenceId, total, nil)
                local src = sourceOf(identifier)
                if src then TriggerClientEvent('cs_drugselling:client:pickupState', src, nil) end
            end
        end
    end
end)

---------------------------------------------------------------------------
-- burner phone (texts live on the phone's SIM; someone else's phone opens read-only)
---------------------------------------------------------------------------
local OpenPhones = {}   -- [src] = { sim, evidence, slot }
CSS.OpenPhones, CSS.trimTexts = OpenPhones, trimTexts

local function contactList(sim, evidence)
    local last = MySQL.query.await([[SELECT t.contact, t.body, t.time, t.from_me,
            (SELECT COUNT(*) FROM cs_fence_texts u WHERE u.sim = t.sim AND u.contact = t.contact AND u.seen = 0) AS unread
        FROM cs_fence_texts t
        WHERE t.sim = ? AND t.id IN (SELECT MAX(id) FROM cs_fence_texts WHERE sim = ? GROUP BY contact)]], { sim, sim }) or {}
    local byContact = {}
    for _, r in ipairs(last) do byContact[r.contact] = r end
    local out = {}
    for id, f in pairs(Config.Fences) do
        local r = byContact[id]
        if f.enabled and (r or not evidence) then
            out[#out + 1] = { id = id, label = f.label, number = f.contact and f.contact.number or '', about = f.contact and f.contact.about or '',
                place = f.place, last = r and r.body or nil, time = r and r.time or 0, unread = r and tonumber(r.unread) or 0,
                pickup = f.pickup and f.pickup.enabled or false, mode = f.mode,
                offline = CSS.Offline[id] ~= nil and CSS.Offline[id] > now() }
        end
    end
    local names = CSS.phoneData(sim).names
    for contact, r in pairs(byContact) do          -- texts with other players
        local number = contact:match('^p:(%d+)$')
        if number then
            out[#out + 1] = { id = contact, player = true, sim = number, label = names[number] or CSS.simNumber(number), number = CSS.simNumber(number), about = '',
                last = r.body, time = r.time, unread = tonumber(r.unread) or 0, offline = false }
        end
    end
    table.sort(out, function(a, b) if a.time ~= b.time then return a.time > b.time end return a.label < b.label end)
    return out
end

local function burnerSlot(src, slot)
    local slots = Bridge.Slots(src, Config.Burner.item)
    if slot then for _, s in ipairs(slots) do if s.slot == slot then return s end end end
    local mine = CSS.player(Bridge.Identifier(src))
    for _, s in ipairs(slots) do if s.metadata and s.metadata.sim and mine and s.metadata.sim == mine.sim then return s end end
    return slots[1]
end

lib.callback.register('cs_drugselling:phone:open', function(src, slot)
    local identifier = Bridge.Identifier(src)
    if not identifier then return false end
    local s = burnerSlot(src, slot)
    if not s and Config.Burner.requireItem then return false, 'You need a burner phone.' end
    local sim = s and s.metadata and s.metadata.sim
    if not sim then
        sim = CSS.activeSim(identifier)
        if s then ox:SetMetadata(src, s.slot, { sim = sim, label = 'Burner Phone', description = ('SIM %s'):format(CSS.simNumber(sim)) }) end
    end
    local owner, burned = CSS.simOwner(sim)
    if burned then return false, 'The SIM in this phone is burned.' end
    local evidence = owner ~= nil and owner ~= identifier
    OpenPhones[src] = { sim = sim, evidence = evidence, slot = s and s.slot }
    return {
        sim = sim, number = CSS.simNumber(sim), evidence = evidence,
        contacts = contactList(sim, evidence),
        heat = math.floor(CSS.heat(identifier)), heatMax = Config.Heat.max,
        burnTime = Config.Burner.burnTime,
        levels = true,
        data = CSS.phoneData(sim), dirty = not evidence and Bridge.GetMoney(src, 'black_money') or nil, calls = Config.Burner.calls ~= false,
    }
end)

lib.callback.register('cs_drugselling:phone:contacts', function(src)
    local ph = OpenPhones[src]
    if not ph then return {} end
    return contactList(ph.sim, ph.evidence)
end)

lib.callback.register('cs_drugselling:phone:thread', function(src, fenceId)
    local ph = OpenPhones[src]
    local player = type(fenceId) == 'string' and fenceId:match('^p:%d+$') ~= nil
    if not ph or not (player or Config.Fences[fenceId]) then return { messages = {}, info = {} } end
    local identifier = Bridge.Identifier(src)
    if not ph.evidence then MySQL.update('UPDATE cs_fence_texts SET seen = 1 WHERE sim = ? AND contact = ? AND seen = 0', { ph.sim, fenceId }) end
    local rows = MySQL.query.await('SELECT from_me, body, time FROM cs_fence_texts WHERE sim = ? AND contact = ? ORDER BY id DESC LIMIT ?',
        { ph.sim, fenceId, Config.Burner.keepTexts }) or {}
    local out = {}
    for i = #rows, 1, -1 do out[#out + 1] = { fromMe = rows[i].from_me == 1 or rows[i].from_me == true, body = rows[i].body, time = rows[i].time } end
    local f = Config.Fences[fenceId]
    local extra = { evidence = ph.evidence }
    if not ph.evidence and not player then
        local idx, t = CSS.repTier(identifier, fenceId)
        extra.rep, extra.repIndex = t.name, idx
        extra.canDrop = CSS.canDrop and CSS.canDrop(identifier, fenceId) or false
        extra.refuse = CSS.refusesYou and CSS.refusesYou(identifier, fenceId) or false
        if f.pickup and f.pickup.enabled then
            extra.deals, extra.required = idx, Config.Rep.pickupTier
            extra.requiredName = Config.Rep.tiers[Config.Rep.pickupTier].name
            extra.pickup = Pickups[identifier] and Pickups[identifier].state or nil
        end
    end
    return { messages = out, info = extra }
end)

lib.callback.register('cs_drugselling:phone:jobs', function(src)
    local identifier = Bridge.Identifier(src)
    return { requests = CSS.requestsList and CSS.requestsList(identifier) or {}, fronts = CSS.frontList and CSS.frontList(identifier) or {},
        drop = CSS.dropFor and CSS.dropFor(identifier) or nil }
end)

-- Levels app: street level (/selldrug) + stash bag level (dealers), session stats, crew turf
local function levelCard(idx, cur, nxt, points, label, nextLabel)
    return { index = idx, label = label, points = points, floor = cur.points or 0, nextAt = nxt and nxt.points or nil, next = nextLabel,
        percent = cur.percentmore or 0, speed = math.floor((1 - (cur.speed or 1)) * 100 + 0.5) }
end
lib.callback.register('cs_drugselling:phone:levels', function(src)
    if not OpenPhones[src] or OpenPhones[src].evidence then return false end
    local identifier = Bridge.Identifier(src)
    local sIdx, sCur, sNext, sPts = CSS.streetLevelOf(src)
    local bIdx, bCur, bNext, bXP = CSS.bagLevel(identifier)
    local st = CSS.streetStats(src)
    local today = tonumber(MySQL.scalar.await("SELECT COALESCE(SUM(amount), 0) FROM cs_ledger WHERE identifier = ? AND kind = 'street' AND time >= ?",
        { identifier, now() - (now() % 86400) })) or 0
    return {
        street = levelCard(sIdx, sCur, sNext, sPts, sCur.lable, sNext and sNext.lable),
        bag = levelCard(bIdx, bCur, bNext, bXP, bCur.label, bNext and bNext.label),
        session = { sold = st.sold, earned = st.earned, selling = CSS.streetSelling(src) }, today = today,
        dirty = Bridge.GetMoney(src, 'black_money'), turf = CSS.turfFor and CSS.turfFor(src) or nil,
    }
end)
lib.callback.register('cs_drugselling:phone:rep', function(src)
    return CSS.repList(Bridge.Identifier(src))
end)
lib.callback.register('cs_drugselling:phone:ledger', function(src)
    return CSS.ledgerList(Bridge.Identifier(src))
end)

-- burn the SIM: the phone is destroyed and every text on it is gone
lib.callback.register('cs_drugselling:phone:burn', function(src)
    if limited(src, 'burn', 3000) then return false, 'Slow down.' end
    local ph = OpenPhones[src]
    if not ph or ph.evidence then return false, 'Not your phone.' end
    local s = ph.slot and burnerSlot(src, ph.slot)
    if s and (not s.metadata or s.metadata.sim ~= ph.sim) then return false, 'That phone is gone.' end
    if s and not Bridge.RemoveItem(src, Config.Burner.item, 1, nil, s.slot) then return false, 'Could not burn it.' end
    CSS.endCall(src, 'hangup')
    CSS.burnSim(Bridge.Identifier(src), ph.sim)
    CSS.wipePhone(ph.sim)
    OpenPhones[src] = nil
    return true, 'SIM burned. Every text on it is gone.'
end)

lib.callback.register('cs_drugselling:phone:close', function(src)
    OpenPhones[src] = nil
    return true
end)

-- quick replies: the player's text goes out, the fence answers
lib.callback.register('cs_drugselling:phone:action', function(src, fenceId, action)
    if limited(src, 'phone', 1500) then return false end
    local fence = Config.Fences[fenceId]
    if not fence or not fence.enabled then return false end
    local ph = OpenPhones[src]
    if not ph or ph.evidence then return false end
    local identifier = Bridge.Identifier(src)
    if CSS.refusesYou and CSS.refusesYou(identifier, fenceId) then
        SendFenceText(src, fenceId, ({ rates = 'What are you paying right now?', location = 'Where you at?', owed = 'We square?', drop = 'Got a drop spot?' })[action] or 'Yo', true)
        local f = CSS.frontOf(identifier, fenceId)
        SetTimeout(1500, function() SendFenceText(src, fenceId, ('Pay me my %s. Then we talk.'):format(money(f and (f.owed - f.paid) or 0))) end)
        return true
    end
    if action == 'rates' then
        SendFenceText(src, fenceId, 'What are you paying right now?', true)
        local parts = {}
        for _, cat in ipairs({ 'narcotics', 'jewelry', 'marked' }) do
            parts[#parts + 1] = ('%s: %s'):format(Config.Categories[cat].label, tier(rate(fenceId, cat, identifier)))
        end
        local msg = table.concat(parts, ' · ')
        if Wants[fenceId] then msg = ('Right now I want %s. %s'):format(Config.Categories[Wants[fenceId]].label:lower(), msg) end
        SetTimeout(1800, function() SendFenceText(src, fenceId, msg) end)
        return true
    elseif action == 'location' then
        SendFenceText(src, fenceId, 'Where you at?', true)
        if CSS.Offline[fenceId] and CSS.Offline[fenceId] > now() then
            local mins = math.ceil((CSS.Offline[fenceId] - now()) / 60)
            SetTimeout(1500, function() SendFenceText(src, fenceId, ("Not now. Block's hot. Try me in %d min."):format(mins)) end)
            return true
        end
        SetTimeout(1500, function() SendFenceText(src, fenceId, ('Pull up to %s. Dropped you a pin.'):format(fence.place or 'the spot')) end)
        local c = fenceSpot(fence)
        return true, { x = c.x, y = c.y }
    elseif action == 'owed' then
        SendFenceText(src, fenceId, 'We square?', true)
        local owed = tonumber(MySQL.scalar.await("SELECT COALESCE(SUM(amount), 0) FROM cs_fence_payouts WHERE identifier = ? AND fence = ? AND status IN ('pending', 'collect')", { identifier, fenceId })) or 0
        SetTimeout(1800, function()
            SendFenceText(src, fenceId, owed > 0 and ('Still owe you %s. Be patient.'):format(money(owed)) or 'We square. Nothing owed.')
        end)
        return true
    elseif action == 'drop' then
        SendFenceText(src, fenceId, 'Got a drop spot?', true)
        local ok, r = CSS.requestDrop(src, fenceId)
        if not ok then SetTimeout(1500, function() SendFenceText(src, fenceId, r) end) return true end
        return true, r
    elseif action == 'pickup' and fence.pickup and fence.pickup.enabled then
        SendFenceText(src, fenceId, 'Can your driver come grab some bags?', true)
        local ok, msg = requestPickup(src)
        if not ok then SetTimeout(1500, function() SendFenceText(src, fenceId, msg) end) end
        return true
    elseif action == 'ready' and fence.pickup and fence.pickup.enabled then
        SendFenceText(src, fenceId, 'Bags are in the garage.', true)
        local ok, msg = callCourier(src)
        if not ok then SetTimeout(1500, function() SendFenceText(src, fenceId, msg) end) end
        return true
    end
    return false
end)

---------------------------------------------------------------------------
-- dropped bags (downed / cuffed) - police seize, anyone can steal
---------------------------------------------------------------------------
lib.callback.register('cs_drugselling:world:list', function()
    local out = {}
    for id, w in pairs(World) do out[#out + 1] = { id = id, coords = w.coords } end
    return out
end)

RegisterNetEvent('cs_drugselling:server:dropAll', function()
    local src = source
    if limited(src, 'drop', 3000) then return end
    local e = carried(src)
    if not e or not takeFromPlayer(src, e) then return end
    local c = pedCoords(src)
    e.bag.location = 'world'
    World[e.bag.id] = { coords = vec3(c.x + 0.6, c.y, c.z), dropped = now() }
    saveBag(e.bag)
    pushBag(src)
    TriggerClientEvent('cs_drugselling:client:worldAdd', -1, { { id = e.bag.id, coords = World[e.bag.id].coords } })
end)

lib.callback.register('cs_drugselling:world:pickup', function(src, bagId)
    if limited(src, 'world', 1500) then return false, 'Slow down.' end
    local w, bag = World[bagId], Bags[bagId]
    if not w or not bag or not near(src, w.coords, 3.0) then return false, 'It is gone.' end
    if carried(src) then return false, 'You already have a bag on your back.' end
    World[bagId] = nil
    if not giveToPlayer(src, bag) then
        World[bagId] = w
        return false, 'You cannot carry the bag.'
    end
    pushBag(src)
    TriggerClientEvent('cs_drugselling:client:worldRemove', -1, bagId)
    return true, 'You grabbed the stash bag.'
end)

lib.callback.register('cs_drugselling:world:seize', function(src, bagId)
    if limited(src, 'world', 1500) then return false, 'Slow down.' end
    if not B.drop.policeJobs[Bridge.Job(src) or ''] and not CSS.isPolice(src) then return false, 'You are not police.' end
    local w, bag = World[bagId], Bags[bagId]
    if not w or not bag or not near(src, w.coords, 3.0) then return false, 'It is gone.' end
    local _, value = bagStats(bag)
    deleteBag(bagId)
    TriggerClientEvent('cs_drugselling:client:worldRemove', -1, bagId)
    if B.drop.seizeReward > 0 then Bridge.AddMoney(src, 'money', B.drop.seizeReward, 'stash-seize') end
    print(('[%s] %s seized stash bag %s (%s)'):format(RES, Bridge.Name(src), bagId, money(value)))
    return true, ('Bag seized as evidence (%s street value).'):format(money(value))
end)

if B.drop.expireMins > 0 then
    CreateThread(function()
        while true do
            Wait(60000)
            local cutoff = now() - B.drop.expireMins * 60
            for id, w in pairs(World) do
                if w.dropped < cutoff then
                    deleteBag(id)
                    TriggerClientEvent('cs_drugselling:client:worldRemove', -1, id)
                end
            end
        end
    end)
end

---------------------------------------------------------------------------
-- ox_inventory hooks
---------------------------------------------------------------------------
local LootHooks = {}
local function registerLootHooks()
    for _, id in ipairs(LootHooks) do ox:removeHooks(id) end
    LootHooks = {}
    local filter = {}
    for item in pairs(Stashable) do filter[item] = true end

    -- loot created in a player's pockets (any robbery script, admin give, shops...)
    LootHooks[#LootHooks + 1] = ox:registerHook('createItem', function(p)
        if type(p.inventoryId) == 'number' then
            local src = p.inventoryId
            SetTimeout(250, function() absorb(src) end)
        end
    end, { itemFilter = filter })

    -- loot taken from another inventory (robbing a player, a stash, the ground)
    LootHooks[#LootHooks + 1] = ox:registerHook('swapItems', function(p)
        if p.toType == 'player' and type(p.toInventory) == 'number' and p.toInventory ~= p.fromInventory then
            local src = p.toInventory
            SetTimeout(250, function() absorb(src) end)
        end
        return true
    end, { itemFilter = filter })
end
-- the Boss Panel changed what goes in a stash bag
function CSS.itemsChanged()
    buildStashable()
    registerLootHooks()
end

CreateThread(function()
    Wait(1000)
    while not CSS.ready do Wait(100) end
    buildStashable()
    registerLootHooks()

    -- one stash bag on foot, and none in ox containers
    ox:registerHook('swapItems', function(p)
        if p.toType == 'player' and p.toInventory ~= p.fromInventory and Bridge.Count(p.toInventory, B.item) >= 1 then
            notify(p.source, 'error', 'You can only carry one stash bag.')
            return false
        end
        if B.blockOxContainers and p.toType ~= 'player' and p.toType ~= 'drop' and p.toType ~= 'newdrop' then
            notify(p.source, 'error', 'Use the boot option (third eye) to load stash bags.')
            return false
        end
        SetTimeout(250, function()
            if type(p.fromInventory) == 'number' then pushBag(p.fromInventory) end
            if type(p.toInventory) == 'number' and p.toInventory ~= p.fromInventory then pushBag(p.toInventory) end
        end)
        return true
    end, { itemFilter = { [B.item] = true } })
end)

---------------------------------------------------------------------------
-- misc
---------------------------------------------------------------------------
AddEventHandler('playerDropped', function()
    local src = source
    Cooldowns[src], Disarm[src], RateLimit[src], Busy[src], FullWarn[src], Pending[src], OpenPhones[src] = nil, nil, nil, nil, nil, nil, nil
end)

-- shared with dealers.lua / street.lua / admin.lua
CSS.Bags, CSS.World, CSS.Pickups, CSS.Market, CSS.Wants, CSS.Cooldowns = Bags, World, Pickups, Market, Wants, Cooldowns
CSS.carried, CSS.bagStats, CSS.pushBag, CSS.rate, CSS.tier, CSS.limited = carried, bagStats, pushBag, rate, tier, limited
CSS.queuePayout, CSS.rollDemand, CSS.near, CSS.fenceSpot, CSS.notify = queuePayout, rollDemand, near, fenceSpot, notify
CSS.onCooldown, CSS.startCooldown, CSS.fenceCooldown, CSS.deliver = onCooldown, startCooldown, fenceCooldown, deliver
CSS.settle, CSS.clearance, CSS.clearanceText, CSS.takeFromPlayer, CSS.deleteBag, CSS.addDeal = settle, clearance, clearanceText, takeFromPlayer, deleteBag, addDeal
CSS.fenceAlert, CSS.quicker, CSS.pedCoords, CSS.World = fenceAlert, quicker, pedCoords, World
CSS.Stashable, CSS.buildStashable, CSS.absorb = Stashable, buildStashable, absorb

lib.addCommand(Config.CoordsCommand.name, { help = 'Print your position as a vec4 for fence placement', restricted = 'group.admin' }, function(src)
    local c, h = pedCoords(src), GetEntityHeading(GetPlayerPed(src))
    TriggerClientEvent('cs_drugselling:client:coords', src, ('vec4(%.2f, %.2f, %.2f, %.1f)'):format(c.x, c.y, c.z, h))
end)
