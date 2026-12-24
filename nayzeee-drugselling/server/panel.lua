-- Boss Panel, part two: analytics, player search, orders, bags, payouts, police, events, backup, simulator and health check.
if not CSS then return end
-- server/admin.lua holds the schema, items, turf, fronts and drops. Everything here checks permission through reg().
local now, money = CSS.now, CSS.money
local A = CSS.Admin
local P = {}
CSS.Panel = P

local function reg(name, fn)
    lib.callback.register('cs_drugselling:admin:' .. name, function(src, ...)
        if not A.allowed(src) then return false, 'No permission.' end
        return fn(src, ...)
    end)
end
local function n0(v) return tonumber(v) or 0 end
local function clean(s, max) return (tostring(s or ''):gsub('[%c<>]', ' '):gsub('^%s+', ''):gsub('%s+$', ''):sub(1, max or 200)) end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function marks(n) return ('?,'):rep(n):sub(1, -2) end

---------------------------------------------------------------------------
-- who is who (names for offline players come from the skills table)
---------------------------------------------------------------------------
local Known = {}      -- [identifier] = last seen name

local function onlineMap()
    local map = {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local identifier = Bridge.Identifier(src)
        if identifier then map[identifier] = src; Known[identifier] = Bridge.Name(src) end
    end
    return map
end

-- rows with an .identifier -> { [identifier] = name }
function P.names(rows)
    local online, out, missing, asked = onlineMap(), {}, {}, {}
    for _, r in ipairs(rows) do
        local id = r.identifier
        if id then
            out[id] = Known[id] or id
            if not online[id] and not Known[id] and not asked[id] then asked[id] = true; missing[#missing + 1] = id end
        end
    end
    if #missing > 0 then
        for _, r in ipairs(MySQL.query.await(('SELECT user, name FROM drug_selling_skills WHERE user IN (%s)'):format(marks(#missing)), missing) or {}) do
            if r.name then Known[r.user] = r.name; out[r.user] = r.name end
        end
    end
    return out, online
end
function P.name(identifier) return P.names({ { identifier = identifier } })[identifier] end

-- a server id or an identifier -> identifier, server id (nil when offline)
function P.resolve(target)
    if type(target) == 'number' then return Bridge.Identifier(target), target end
    if type(target) ~= 'string' or target == '' or #target > 64 then return nil end
    local online = CSS.sourceOf(target)
    if online then return target, online end
    local known = MySQL.scalar.await('SELECT identifier FROM cs_drug_players WHERE identifier = ?', { target })
        or MySQL.scalar.await('SELECT user FROM drug_selling_skills WHERE user = ?', { target })
    return known and target or nil
end

function P.streetPoints(identifier)
    return n0(MySQL.scalar.await('SELECT levelpoints FROM drug_selling_skills WHERE user = ?', { identifier }))
end

function P.setStreetPoints(identifier, points)
    points = math.max(0, math.floor(points))
    if MySQL.scalar.await('SELECT id FROM drug_selling_skills WHERE user = ?', { identifier }) then
        MySQL.update.await('UPDATE drug_selling_skills SET levelpoints = ? WHERE user = ?', { points, identifier })
    else
        MySQL.insert.await('INSERT INTO drug_selling_skills (`levelpoints`, `name`, `user`) VALUES (?, ?, ?)', { points, P.name(identifier), identifier })
    end
end

function P.owes(identifier)
    local owed = 0
    for _, f in pairs(CSS.Fronts or {}) do if f.identifier == identifier then owed = owed + math.max(0, f.owed - f.paid) end end
    return owed
end

---------------------------------------------------------------------------
-- overview / dealers extras
---------------------------------------------------------------------------
local function eventInfo()
    local e = CSS.Event
    if not e or e.endsAt <= now() then return nil end
    return { label = e.label, street = e.street, dealer = e.dealer, xp = e.xp, police = e.police, left = e.endsAt - now(), total = e.total, by = e.by }
end

function P.overview(since)
    local hours = {}
    for _, r in ipairs(MySQL.query.await('SELECT FLOOR((time - ?) / 3600) AS h, COUNT(*) AS n, SUM(amount) AS total FROM cs_ledger WHERE time >= ? GROUP BY h', { since, since }) or {}) do
        hours[#hours + 1] = { h = n0(r.h), n = n0(r.n), total = n0(r.total) }
    end
    -- the same stretch of yesterday, so "vs yesterday" compares like with like
    local y = MySQL.single.await('SELECT COUNT(*) AS n, COALESCE(SUM(amount), 0) AS total FROM cs_ledger WHERE time >= ? AND time <= ?', { since - 86400, now() - 86400 }) or {}
    local recent = MySQL.query.await('SELECT identifier, kind, fence, amount, detail, time FROM cs_ledger ORDER BY id DESC LIMIT 10') or {}
    local names = P.names(recent)
    for _, r in ipairs(recent) do
        r.name, r.amount = names[r.identifier], n0(r.amount)
        r.fenceLabel = r.fence and Config.Fences[r.fence] and Config.Fences[r.fence].label or nil
    end
    local pend = MySQL.single.await("SELECT COUNT(*) AS n, COALESCE(SUM(amount), 0) AS total FROM cs_fence_payouts WHERE status IN ('pending', 'collect')") or {}
    local late, tipped, blocked, stakeouts = 0, 0, 0, 0
    for _, f in pairs(CSS.Fronts or {}) do if f.status == 'late' then late = late + 1 end end
    for _, d in pairs(CSS.Drops or {}) do if d.tipped then tipped = tipped + 1 end end
    for _ in pairs(CSS.Bans) do blocked = blocked + 1 end
    for _, s in ipairs(CSS.Stakeouts or {}) do if s.untilT >= now() then stakeouts = stakeouts + 1 end end
    return { hours = hours, yesterday = { n = n0(y.n), total = n0(y.total) }, recent = recent, late = late, tipped = tipped, blocked = blocked, stakeouts = stakeouts,
        pending = { n = n0(pend.n), total = n0(pend.total) }, event = eventInfo() }
end

function P.dealersToday(since)
    local out = {}
    for _, r in ipairs(MySQL.query.await('SELECT fence, COUNT(*) AS n, SUM(amount) AS total FROM cs_ledger WHERE time >= ? AND fence IS NOT NULL GROUP BY fence', { since }) or {}) do
        out[r.fence] = { n = n0(r.n), total = n0(r.total) }
    end
    return out
end

function P.meta(src)
    return { version = GetResourceMetadata(GetCurrentResourceName(), 'version', 0) or '', framework = Config.Framework == 'qb' and 'QBCore' or 'ESX',
        dispatch = tostring(Config.Police.dispatch and CSS.dispatchName() or 'off'), turf = CSS.turfProvider(), command = Config.Admin.command, me = src, map = Config.Map }
end

---------------------------------------------------------------------------
-- one player, in depth
---------------------------------------------------------------------------
function P.playerExtra(identifier, src)
    local since = A.midnight()
    local kinds, total, count = {}, 0, 0
    for _, r in ipairs(MySQL.query.await('SELECT kind, COUNT(*) AS n, SUM(amount) AS total FROM cs_ledger WHERE identifier = ? GROUP BY kind', { identifier }) or {}) do
        kinds[#kinds + 1] = { kind = r.kind, n = n0(r.n), total = n0(r.total) }
        total, count = total + n0(r.total), count + n0(r.n)
    end
    local recent = MySQL.single.await('SELECT COALESCE(SUM(CASE WHEN time >= ? THEN amount ELSE 0 END), 0) AS today, COALESCE(SUM(amount), 0) AS week FROM cs_ledger WHERE identifier = ? AND time >= ?',
        { since, identifier, since - 6 * 86400 }) or {}
    local out = { stats = { kinds = kinds, total = total, n = count, today = n0(recent.today), week = n0(recent.week) }, cooldowns = {} }
    local pend = MySQL.single.await("SELECT COUNT(*) AS n, COALESCE(SUM(amount), 0) AS total FROM cs_fence_payouts WHERE identifier = ? AND status IN ('pending', 'collect')", { identifier }) or {}
    out.pending = { n = n0(pend.n), total = n0(pend.total) }
    if not src then return out end
    out.dirty = Bridge.GetMoney(src, 'black_money')
    local st = CSS.streetStats(src)
    out.session = { selling = CSS.StreetSessions[src] ~= nil, sold = st.sold, earned = st.earned }
    for key, at in pairs(CSS.Cooldowns[src] or {}) do
        local id = key:match('^fence:(.+)$')
        if id and Config.Fences[id] then
            local left = CSS.fenceCooldown(identifier, id) - (now() - at)
            if left > 0 then out.cooldowns[#out.cooldowns + 1] = { label = Config.Fences[id].label, left = left } end
        end
    end
    local e = CSS.carried(src)
    if e then out.carrying = P.bagRow(e.bag) end
    return out
end

function P.playerAction(src, identifier, online, action, a, b)
    if action == 'ban' then
        CSS.Bans[identifier] = { name = P.name(identifier), reason = clean(a, 160), by = GetPlayerName(src), time = now() }
        local r = CSS.Bans[identifier]
        MySQL.query.await('REPLACE INTO cs_drug_bans (identifier, name, reason, `by`, time) VALUES (?, ?, ?, ?, ?)', { identifier, r.name, r.reason, r.by, r.time })
        if online then P.stopSelling(online) end
    elseif action == 'unban' then
        CSS.Bans[identifier] = nil
        MySQL.update.await('DELETE FROM cs_drug_bans WHERE identifier = ?', { identifier })
    elseif action == 'wipe' then
        P.setStreetPoints(identifier, 0)
        CSS.setBagXP(identifier, 0)
        CSS.setHeat(identifier, 0)
        CSS.wipeRep(identifier)
        if online then CSS.Cooldowns[online] = nil end
        MySQL.update.await("UPDATE cs_requests SET status = 'cancelled' WHERE identifier = ? AND status = 'open'", { identifier })
    elseif action == 'repall' then
        for id in pairs(Config.Fences) do CSS.setRep(identifier, id, n0(a)) end
    elseif not online then
        return false, 'The player has to be online for that.'
    elseif action == 'stop' then
        if not CSS.StreetSessions[online] then return false, 'This player is not selling.' end
        P.stopSelling(online)
    elseif action == 'text' then
        local msg = clean(b, 300)
        if not Config.Fences[a] or msg == '' then return false, 'Pick a dealer and write something.' end
        CSS.SendFenceText(online, a, msg)
    elseif action == 'goto' then
        if online == src then return false, 'That is you.' end
        local c = CSS.pedCoords(online)
        SetEntityCoords(GetPlayerPed(src), c.x, c.y, c.z, false, false, false, false)
    elseif action == 'takebag' then
        local e = CSS.carried(online)
        if not e or not CSS.takeFromPlayer(online, e) then return false, 'This player has no stash bag.' end
        CSS.deleteBag(e.bag.id)
        CSS.pushBag(online)
    else
        return false, 'Unknown action.'
    end
    return true
end

function P.stopSelling(src)
    if not CSS.StreetSessions[src] then return end
    CSS.StreetSessions[src] = nil
    TriggerClientEvent('cs_drugselling:client:stopSelling', src)
end

-- everyone who ever touched the script, online or not. sort: street | bag | heat | earned | blocked
reg('search', function(_, query, sort)
    query = clean(query, 48)
    local ids, seen = {}, {}
    local function add(id) if id and not seen[id] and #ids < 60 then seen[id] = true; ids[#ids + 1] = id end end
    if query ~= '' then
        local like = '%' .. query:gsub('[%%_\\]', '\\%0') .. '%'
        for id in pairs(onlineMap()) do if Known[id]:lower():find(query:lower(), 1, true) then add(id) end end
        for _, r in ipairs(MySQL.query.await('SELECT user FROM drug_selling_skills WHERE name LIKE ? OR user LIKE ? LIMIT 60', { like, like }) or {}) do add(r.user) end
        for _, r in ipairs(MySQL.query.await('SELECT identifier FROM cs_drug_players WHERE identifier LIKE ? LIMIT 60', { like }) or {}) do add(r.identifier) end
    elseif sort == 'blocked' then
        for id in pairs(CSS.Bans) do add(id) end
    elseif sort == 'bag' then
        for _, r in ipairs(MySQL.query.await('SELECT identifier FROM cs_drug_players WHERE bag_xp > 0 ORDER BY bag_xp DESC LIMIT 60') or {}) do add(r.identifier) end
    elseif sort == 'heat' then
        for _, r in ipairs(MySQL.query.await('SELECT identifier FROM cs_drug_players ORDER BY GREATEST(0, heat - (? - heat_at) / 60 * ?) DESC LIMIT 60', { now(), Config.Heat.decayPerMin }) or {}) do add(r.identifier) end
    elseif sort == 'earned' then
        for _, r in ipairs(MySQL.query.await('SELECT identifier, SUM(amount) AS total FROM cs_ledger GROUP BY identifier ORDER BY total DESC LIMIT 60') or {}) do add(r.identifier) end
    else
        for _, r in ipairs(MySQL.query.await('SELECT user FROM drug_selling_skills WHERE user IS NOT NULL ORDER BY CAST(levelpoints AS UNSIGNED) DESC LIMIT 60') or {}) do add(r.user) end
    end
    if #ids == 0 then return {} end
    local rows, byId = {}, {}
    for i, id in ipairs(ids) do rows[i] = { identifier = id, points = 0, bagXP = 0, heat = 0, earned = 0, blocked = CSS.Bans[id] ~= nil, reason = CSS.Bans[id] and CSS.Bans[id].reason or nil }; byId[id] = rows[i] end
    local q = marks(#ids)
    -- one table at a time: old installs can have different collations, which breaks JOINs
    for _, r in ipairs(MySQL.query.await(('SELECT user, levelpoints FROM drug_selling_skills WHERE user IN (%s)'):format(q), ids) or {}) do if byId[r.user] then byId[r.user].points = n0(r.levelpoints) end end
    for _, r in ipairs(MySQL.query.await(('SELECT identifier, heat, heat_at, bag_xp FROM cs_drug_players WHERE identifier IN (%s)'):format(q), ids) or {}) do
        local row = byId[r.identifier]
        if row then
            row.bagXP = n0(r.bag_xp)
            row.heat = math.floor(math.max(0, n0(r.heat) - (now() - n0(r.heat_at)) / 60 * Config.Heat.decayPerMin))
        end
    end
    for _, r in ipairs(MySQL.query.await(('SELECT identifier, SUM(amount) AS total FROM cs_ledger WHERE identifier IN (%s) GROUP BY identifier'):format(q), ids) or {}) do if byId[r.identifier] then byId[r.identifier].earned = n0(r.total) end end
    local names, online = P.names(rows)
    for _, r in ipairs(rows) do
        r.name, r.src = names[r.identifier], online[r.identifier]
        local idx, lvl = CSS.streetLevel(r.points)
        r.level, r.levelIndex = lvl.lable, idx
        local list = Config.BagLevels.levels
        r.bagLevel = list[1].label
        for _, l in ipairs(list) do if r.bagXP >= l.points then r.bagLevel = l.label end end
    end
    return rows
end)

---------------------------------------------------------------------------
-- dealers
---------------------------------------------------------------------------
local function savePos(by, path, x, y, z, w)
    return CSS.saveOverride(path, { x = math.floor(x * 100) / 100, y = math.floor(y * 100) / 100, z = math.floor(z * 100) / 100, w = math.floor(w * 10) / 10, vec = 4 }, by)
end

function P.dealerAction(src, id, action, a)
    local f, by = Config.Fences[id], Bridge.Identifier(src)
    if action == 'heat' then
        CSS.DealerHeat[id] = clamp(n0(a), 0, math.max(0, Config.Heat.dealer.threshold - 1))
    elseif action == 'sat' then
        if a and Config.Categories[a] then if CSS.Sat[id] then CSS.Sat[id][a] = 0 end else CSS.Sat[id] = {} end
    elseif action == 'want' and f.demand and Config.Categories[a] then
        CSS.Wants[id] = a
        for cat in pairs(Config.Categories) do CSS.Market[id][cat] = cat == a and f.demand.want or f.demand.other end
        GlobalState.csFenceMarket = CSS.Market
    elseif action == 'drift' and not f.demand then
        for cat in pairs(Config.Categories) do CSS.Market[id][cat] = 1 + (math.random() * 2 - 1) * Config.Market.swing end
        GlobalState.csFenceMarket = CSS.Market
    elseif action == 'enable' then
        CSS.saveOverride('Fences.' .. id .. '.enabled', a == true, by)
    elseif action == 'move' then
        local c, h = CSS.pedCoords(src), GetEntityHeading(GetPlayerPed(src))
        savePos(by, 'Fences.' .. id .. '.coords', c.x, c.y, c.z, h)
        if f.dropbox then      -- his drop box goes two metres to his right
            local r = math.rad(h)
            savePos(by, 'Fences.' .. id .. '.dropbox.coords', c.x + math.cos(r) * 2.0, c.y + math.sin(r) * 2.0, c.z, h)
        end
    elseif action == 'moveReset' then
        CSS.resetOverride('Fences.' .. id .. '.coords')
        if f.dropbox then CSS.resetOverride('Fences.' .. id .. '.dropbox.coords') end
    else
        return false, 'Unknown action.'
    end
    return true
end

reg('dealer', function(_, id)
    local f = Config.Fences[id]
    if not f then return false, 'No such dealer.' end
    local since = A.midnight() - 6 * 86400
    local days = {}
    for _, r in ipairs(MySQL.query.await('SELECT FLOOR((time - ?) / 86400) AS d, COUNT(*) AS n, SUM(amount) AS total FROM cs_ledger WHERE fence = ? AND time >= ? GROUP BY d', { since, id, since }) or {}) do
        days[#days + 1] = { d = n0(r.d), n = n0(r.n), total = n0(r.total) }
    end
    local life = MySQL.single.await('SELECT COUNT(*) AS n, COALESCE(SUM(amount), 0) AS total FROM cs_ledger WHERE fence = ?', { id }) or {}
    local regulars = MySQL.query.await('SELECT identifier, deals, points FROM cs_fence_rep WHERE fence = ? AND (deals > 0 OR points > 0) ORDER BY points DESC LIMIT 10', { id }) or {}
    local names, online = P.names(regulars)
    for _, r in ipairs(regulars) do
        r.name, r.online, r.points, r.deals = names[r.identifier], online[r.identifier] ~= nil, n0(r.points), n0(r.deals)
        local idx, t = CSS.tierOf(r.points)
        r.tier, r.tierIndex = t.name, idx
    end
    local ledger = MySQL.query.await('SELECT identifier, kind, amount, detail, time FROM cs_ledger WHERE fence = ? ORDER BY id DESC LIMIT 12', { id }) or {}
    names = P.names(ledger)
    for _, r in ipairs(ledger) do r.name, r.amount = names[r.identifier], n0(r.amount) end
    local owed = 0
    for _, fr in pairs(CSS.Fronts) do if fr.fence == id then owed = owed + math.max(0, fr.owed - fr.paid) end end
    return { id = id, since = since, days = days, life = { n = n0(life.n), total = n0(life.total) }, regulars = regulars, ledger = ledger, owed = owed }
end)

-- text players as a dealer. who: 'regulars' (did business with him) | 'all'
reg('dealerText', function(src, id, msg, who)
    msg = clean(msg, 300)
    if not Config.Fences[id] or msg == '' then return false, 'Write something first.' end
    local sent = 0
    for identifier, player in pairs(onlineMap()) do
        if who == 'all' or select(2, CSS.rep(identifier, id)) > 0 then CSS.SendFenceText(player, id, msg); sent = sent + 1 end
    end
    A.log(src, ('texted %d player(s) as %s: %s'):format(sent, Config.Fences[id].label, msg))
    return true, sent
end)

---------------------------------------------------------------------------
-- orders
---------------------------------------------------------------------------
local function orders()
    local rows = MySQL.query.await("SELECT * FROM cs_requests WHERE status = 'open' AND expires > ? ORDER BY expires ASC LIMIT 200", { now() }) or {}
    local names, online = P.names(rows)
    local out = {}
    for _, r in ipairs(rows) do
        local c, f = Config.Contraband[r.item], Config.Fences[r.fence]
        out[#out + 1] = { id = r.id, identifier = r.identifier, name = names[r.identifier], online = online[r.identifier] ~= nil, fence = r.fence, label = f and f.label or r.fence,
            item = r.item, itemLabel = type(c) == 'table' and c.label or r.item, qty = n0(r.qty), done = n0(r.done), mult = n0(r.mult), left = n0(r.expires) - now() }
    end
    return out
end
reg('orders', function() return orders() end)

reg('orderAdd', function(src, d)
    if type(d) ~= 'table' then return false, 'Fill in every field.' end
    local target = tonumber(d.target)
    local identifier = target and Bridge.Identifier(target)
    if not identifier then return false, 'Pick a player who is online.' end
    local c, f = Config.Contraband[d.item], Config.Fences[d.fence]
    if type(c) ~= 'table' or not f then return false, 'Pick a dealer and an item.' end
    local qty, mult, minutes = clamp(math.floor(n0(d.qty)), 1, 500), clamp(n0(d.mult), 1, 10), clamp(math.floor(n0(d.minutes)), 1, 1440)
    mult = math.floor(mult * 10 + 0.5) / 10
    MySQL.insert.await('INSERT INTO cs_requests (identifier, fence, item, qty, mult, expires) VALUES (?, ?, ?, ?, ?, ?)', { identifier, d.fence, d.item, qty, mult, now() + minutes * 60 })
    local list = f.texts and f.texts.request
    CSS.SendFenceText(target, d.fence, (list and list[math.random(#list)] or 'Need %d %s in %d min. Paying %.1fx'):format(qty, c.label, minutes, mult))
    A.log(src, ('order for %s: %dx %s from %s'):format(Bridge.Name(target), qty, c.label, f.label))
    return true, orders()
end)

reg('orderAction', function(src, id, action, minutes)
    id = tonumber(id)
    local r = id and MySQL.single.await("SELECT * FROM cs_requests WHERE id = ? AND status = 'open'", { id })
    if not r then return false, 'That order is gone.' end
    local player, f = CSS.sourceOf(r.identifier), Config.Fences[r.fence]
    if action == 'cancel' then
        MySQL.update.await("UPDATE cs_requests SET status = 'cancelled' WHERE id = ?", { id })
        if player and f then CSS.SendFenceText(player, r.fence, 'Forget that order. I got it somewhere else.') end
    elseif action == 'extend' then
        MySQL.update.await('UPDATE cs_requests SET expires = expires + ? WHERE id = ?', { clamp(math.floor(n0(minutes)), 1, 1440) * 60, id })
        if player and f then CSS.SendFenceText(player, r.fence, 'I can wait a little longer on that order.') end
    else
        return false, 'Unknown action.'
    end
    A.log(src, ('order %d: %s'):format(id, action))
    return true, orders()
end)

---------------------------------------------------------------------------
-- stash bags
---------------------------------------------------------------------------
function P.bagRow(bag)
    local units, value = CSS.bagStats(bag)
    local items, marked = {}, false
    for item, qty in pairs(bag.contents) do
        local c = Config.Contraband[item]
        if qty > 0 then
            local isType = type(c) == 'table'
            items[#items + 1] = { item = item, label = isType and c.label or item, qty = qty, category = isType and c.category or nil,
                quality = isType and c.category == 'narcotics' and CSS.itemQuality(bag, item) or nil }
            if isType and c.category == 'marked' then marked = true end
        end
    end
    table.sort(items, function(a, b) return a.label < b.label end)
    return { id = bag.id, units = units, capacity = Config.Bags.capacity, value = value, full = bag.full == true, marked = marked, items = items, created = bag.created }
end

local function bagHolders()
    local out = {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local e = Bridge.Identifier(src) and CSS.carried(src)
        if e then out[e.bag.id] = src end
    end
    return out
end

local function bags()
    local holders, list, owners = bagHolders(), {}, {}
    for _, bag in pairs(CSS.Bags) do owners[#owners + 1] = { identifier = bag.owner } end
    local names = P.names(owners)
    for _, bag in pairs(CSS.Bags) do
        local r, l = P.bagRow(bag), bag.location
        r.owner = bag.owner and names[bag.owner] or nil
        if l == 'inv' then
            r.where = 'carried'
            r.detail = holders[bag.id] and Bridge.Name(holders[bag.id]) or nil
            r.locked = holders[bag.id] == nil       -- the item is with someone offline, so it can't be taken from here
        elseif l == 'world' then
            r.where = 'world'
            local w = CSS.World[bag.id]
            if w then r.x, r.y, r.z = w.coords.x, w.coords.y, w.coords.z end
        elseif l:sub(1, 6) == 'trunk:' then r.where, r.detail = 'trunk', l:sub(7)
        else r.where, r.detail = 'garage', 'Waiting for the driver' end
        list[#list + 1] = r
    end
    table.sort(list, function(a, b) return a.value > b.value end)
    return list
end
reg('bags', function() return bags() end)

reg('bagDelete', function(src, id)
    local bag = CSS.Bags[id]
    if not bag then return false, 'That bag is gone.' end
    local _, value = CSS.bagStats(bag)
    if bag.location == 'inv' then
        local holder = bagHolders()[id]
        local e = holder and CSS.carried(holder)
        if not e or not CSS.takeFromPlayer(holder, e) then return false, 'The player holding it is offline.' end
        CSS.deleteBag(id)
        CSS.pushBag(holder)
    else
        local world = bag.location == 'world'
        CSS.deleteBag(id)
        if world then TriggerClientEvent('cs_drugselling:client:worldRemove', -1, id) end
    end
    A.log(src, ('deleted stash bag %s (%s)'):format(id, money(value)))
    return true, bags()
end)

---------------------------------------------------------------------------
-- payouts still on their way
---------------------------------------------------------------------------
local function payouts()
    local rows = MySQL.query.await("SELECT id, identifier, fence, amount, account, due, kind, status FROM cs_fence_payouts WHERE status IN ('pending', 'collect') ORDER BY due ASC LIMIT 200") or {}
    local names, online = P.names(rows)
    for _, r in ipairs(rows) do
        r.name, r.online, r.amount, r.left = names[r.identifier], online[r.identifier] ~= nil, n0(r.amount), n0(r.due) - now()
        r.fenceLabel = Config.Fences[r.fence] and Config.Fences[r.fence].label or r.fence
    end
    return rows
end
reg('payouts', function() return payouts() end)

reg('payoutAction', function(src, id, action)
    id = tonumber(id)
    local row = id and MySQL.single.await("SELECT * FROM cs_fence_payouts WHERE id = ? AND status IN ('pending', 'collect')", { id })
    if not row then return false, 'Already paid.' end
    if action == 'now' then
        if row.status == 'collect' then return false, 'It is in the drop box, waiting to be picked up.' end
        if not CSS.sourceOf(row.identifier) then return false, 'The player is offline. It pays out when they are back.' end
        CSS.deliver(row)
    elseif action == 'cancel' then
        if MySQL.update.await("UPDATE cs_fence_payouts SET status = 'cancelled' WHERE id = ? AND status IN ('pending', 'collect')", { id }) ~= 1 then return false, 'Already paid.' end
    else
        return false, 'Unknown action.'
    end
    A.log(src, ('payout %d (%s): %s'):format(id, money(row.amount), action))
    return true, payouts()
end)

---------------------------------------------------------------------------
-- analytics
---------------------------------------------------------------------------
reg('analytics', function(_, days)
    days = clamp(math.floor(n0(days)), 1, 90)
    local since = A.midnight() - (days - 1) * 86400
    local out = { days = days, since = since, daily = {}, dealers = {}, top = {}, hours = {}, products = {} }
    for _, r in ipairs(MySQL.query.await('SELECT FLOOR((time - ?) / 86400) AS d, kind, COUNT(*) AS n, SUM(amount) AS total FROM cs_ledger WHERE time >= ? GROUP BY d, kind', { since, since }) or {}) do
        out.daily[#out.daily + 1] = { d = n0(r.d), kind = r.kind, n = n0(r.n), total = n0(r.total) }
    end
    for _, r in ipairs(MySQL.query.await('SELECT fence, COUNT(*) AS n, SUM(amount) AS total FROM cs_ledger WHERE time >= ? AND fence IS NOT NULL GROUP BY fence ORDER BY total DESC', { since }) or {}) do
        out.dealers[#out.dealers + 1] = { label = Config.Fences[r.fence] and Config.Fences[r.fence].label or r.fence, n = n0(r.n), total = n0(r.total) }
    end
    local top = MySQL.query.await('SELECT identifier, COUNT(*) AS n, SUM(amount) AS total FROM cs_ledger WHERE time >= ? GROUP BY identifier ORDER BY total DESC LIMIT 10', { since }) or {}
    local names = P.names(top)
    for _, r in ipairs(top) do out.top[#out.top + 1] = { identifier = r.identifier, name = names[r.identifier], n = n0(r.n), total = n0(r.total) } end
    for _, r in ipairs(MySQL.query.await('SELECT FLOOR(MOD(time - ?, 86400) / 3600) AS h, COUNT(*) AS n, SUM(amount) AS total FROM cs_ledger WHERE time >= ? GROUP BY h', { since, since }) or {}) do
        out.hours[#out.hours + 1] = { h = n0(r.h), n = n0(r.n), total = n0(r.total) }
    end
    -- street sales are logged as "3x Weed": add them up per product
    local prod = {}
    for _, r in ipairs(MySQL.query.await("SELECT detail, COUNT(*) AS n, SUM(amount) AS total FROM cs_ledger WHERE kind = 'street' AND time >= ? GROUP BY detail", { since }) or {}) do
        local qty, label = tostring(r.detail or ''):match('^(%d+)x (.+)$')
        if label then
            local p = prod[label] or { label = label, qty = 0, n = 0, total = 0 }
            p.qty, p.n, p.total = p.qty + tonumber(qty) * n0(r.n), p.n + n0(r.n), p.total + n0(r.total)
            prod[label] = p
        end
    end
    for _, p in pairs(prod) do out.products[#out.products + 1] = p end
    table.sort(out.products, function(a, b) return a.total > b.total end)
    local s = MySQL.single.await('SELECT COUNT(DISTINCT identifier) AS players FROM cs_ledger WHERE time >= ?', { since }) or {}
    local prev = MySQL.single.await('SELECT COALESCE(SUM(amount), 0) AS total FROM cs_ledger WHERE time >= ? AND time < ?', { since - days * 86400, since }) or {}
    out.players, out.previous = n0(s.players), n0(prev.total)
    return out
end)

---------------------------------------------------------------------------
-- police + heat
---------------------------------------------------------------------------
local function police()
    local officers = {}
    for _, src in ipairs(CSS.policeList()) do officers[#officers + 1] = { src = src, name = Bridge.Name(src), job = Bridge.Job(src) } end
    local stakeouts = {}
    for _, s in ipairs(CSS.Stakeouts) do
        if s.untilT >= now() then stakeouts[#stakeouts + 1] = { by = s.by, left = s.untilT - now(), key = s.untilT, radius = s.radius, x = s.coords.x, y = s.coords.y, z = s.coords.z } end
    end
    return { officers = officers, stakeouts = stakeouts, dispatch = tostring(Config.Police.dispatch and CSS.dispatchName() or 'off'), needed = Config.Street.minCops }
end
reg('police', function() return police() end)

reg('stakeoutEnd', function(src, key, by)
    for i = #CSS.Stakeouts, 1, -1 do
        local s = CSS.Stakeouts[i]
        if s.untilT == tonumber(key) and s.by == by then
            table.remove(CSS.Stakeouts, i)
            A.log(src, ('ended the stakeout by %s'):format(by))
            return true, police()
        end
    end
    return false, 'That stakeout is over.'
end)

-- what: 'players' | 'dealers'
reg('coolAll', function(src, what)
    if what == 'players' then
        for identifier in pairs(onlineMap()) do CSS.setHeat(identifier, 0) end
    elseif what == 'dealers' then
        for id in pairs(Config.Fences) do CSS.DealerHeat[id] = 0; CSS.Sat[id] = {} end
    else
        return false, 'Unknown action.'
    end
    A.log(src, 'cooled off every ' .. (what == 'players' and 'player' or 'dealer'))
    return true, { dealers = A.dealers(), players = A.players() }
end)

---------------------------------------------------------------------------
-- zones drawn on the map (Turf page)
---------------------------------------------------------------------------
reg('zoneDraw', function(src, id, points, data)
    if type(id) ~= 'string' then id = nil end
    local zone, err = CSS.zoneShape(id, points, type(data) == 'table' and clean(data.label, 64) or nil)
    if not zone then return false, err end
    if type(data) == 'table' then
        local label = clean(data.label, 64)
        CSS.zoneEdit(zone, { label = label ~= '' and label or nil, hotspot = data.hotspot, owner = data.owner, cut = data.cut })
    end
    A.log(src, ('zone %s %s on the map (%d points)'):format(zone, id and 'reshaped' or 'drawn', #points))
    return true, { zones = CSS.zoneList(), id = zone }
end)

-- a drawn zone has no height, so the client finds the ground itself
reg('zoneGoto', function(src, id)
    local z = CSS.Zones[id]
    if not z then return false, 'No such zone.' end
    if z.points and z.coords.z == 0.0 then
        TriggerClientEvent('cs_drugselling:client:groundTeleport', src, z.coords.x, z.coords.y)
    else
        SetEntityCoords(GetPlayerPed(src), z.coords.x, z.coords.y, z.coords.z + 0.5, false, false, false, false)
    end
    return true
end)

---------------------------------------------------------------------------
-- timed events (not saved: a restart ends them)
---------------------------------------------------------------------------
local eventToken = 0
local function tellAll(msg) TriggerClientEvent('cs_drugselling:client:notify', -1, 'inform', msg, 'Word on the street', 'bullhorn') end

reg('eventStart', function(src, d)
    if type(d) ~= 'table' then return false, 'Fill in every field.' end
    local function mult(v) return clamp(math.floor((tonumber(v) or 1) * 100 + 0.5) / 100, 0, 5) end
    local minutes = clamp(math.floor(n0(d.minutes)), 1, 720)
    local label = clean(d.label, 40)
    CSS.Event = { label = label ~= '' and label or 'Event', street = mult(d.street), dealer = mult(d.dealer), xp = mult(d.xp), police = mult(d.police),
        endsAt = now() + minutes * 60, total = minutes * 60, by = GetPlayerName(src) }
    eventToken = eventToken + 1
    local token, announce = eventToken, d.announce == true
    if announce then tellAll(('%s is on for the next %d min.'):format(CSS.Event.label, minutes)) end
    SetTimeout(minutes * 60000, function()
        if token ~= eventToken or not CSS.Event then return end
        if announce then tellAll(('%s is over.'):format(CSS.Event.label)) end
        CSS.Event = nil
    end)
    A.log(src, ('event "%s": street x%s, dealers x%s, xp x%s, police x%s for %d min'):format(CSS.Event.label, CSS.Event.street, CSS.Event.dealer, CSS.Event.xp, CSS.Event.police, minutes))
    return true, eventInfo()
end)

reg('eventStop', function(src)
    if not CSS.Event then return false, 'Nothing is running.' end
    A.log(src, ('stopped event "%s"'):format(CSS.Event.label))
    CSS.Event = nil
    eventToken = eventToken + 1
    return true
end)

---------------------------------------------------------------------------
-- bulk pricing
---------------------------------------------------------------------------
reg('itemScale', function(src, kind, percent)
    percent = tonumber(percent)
    if (kind ~= 'street' and kind ~= 'stash') or not percent then return false, 'Pick a list and a percentage.' end
    percent = clamp(percent, -90, 500)
    local m, by, v = 1 + percent / 100, Bridge.Identifier(src), A.itemsView()
    local function up(x) return math.max(1, math.floor(x * m + 0.5)) end
    for _, it in ipairs(v[kind]) do
        if kind == 'street' then it.priceMin, it.priceMax = up(it.priceMin), up(it.priceMax) else it.value = up(it.value) end
        A.saveItem(by, kind, it.name, it)
    end
    CSS.itemsChanged()
    A.log(src, ('%s prices %s%d%%'):format(kind, percent >= 0 and '+' or '', math.floor(percent)))
    return true, A.itemsView()
end)

---------------------------------------------------------------------------
-- every change against config.lua, export / import
---------------------------------------------------------------------------
local function changes()
    local fields = {}
    for _, g in ipairs(A.buildSchema()) do
        for _, sec in ipairs(g.sections) do for _, f in ipairs(sec.fields) do fields[f.path] = { group = g.id, where = g.label .. ' / ' .. sec.label, label = f.label } end end
    end
    local saved, rows = {}, {}
    for _, r in ipairs(MySQL.query.await('SELECT path, `by`, time FROM cs_overrides') or {}) do
        saved[r.path] = r
        if r.by then rows[#rows + 1] = { identifier = r.by } end
    end
    local names, out = P.names(rows), {}
    for path, value in pairs(CSS.Overrides) do
        local f, s, d = fields[path], saved[path] or {}, CSS.Defaults[path]
        local kind, item = path:match('^(%w+)%.([%w_%-]+)$')
        local row = { path = path, by = s.by and (names[s.by] or s.by) or nil, time = n0(s.time) }
        if f then
            row.group, row.where, row.label, row.value = f.group, f.where, f.label, value
            row.default = d and d[1]
        elseif kind == 'DrugList' or kind == 'Contraband' then
            row.group = 'items'
            row.where = kind == 'DrugList' and 'Items / Street drugs' or 'Items / Stash bag items'
            local def = d and type(d[1]) == 'table' and d[1] or nil
            row.label = type(value) == 'table' and value.label or def and def.label or item
            row.value = value == CSO.DELETED and 'Removed' or def and 'Edited' or 'Added'
        elseif path == 'DeadDrops.spots' then
            row.group, row.where, row.label, row.value = 'drops', 'Drops', 'Fixed drop spots', ('%d set'):format(type(value) == 'table' and #value or 0)
        else
            local id = path:match('^Fences%.([^%.]+)%.')
            row.group, row.where = 'dealers', 'Dealers'
            row.label, row.value = ('%s: %s'):format(id and Config.Fences[id] and Config.Fences[id].label or path, path:find('dropbox') and 'drop box position' or 'position'), 'Moved'
        end
        out[#out + 1] = row
    end
    table.sort(out, function(a, b) if a.time ~= b.time then return a.time > b.time end return a.path < b.path end)
    return out
end
reg('changes', function() return changes() end)

local function resetPath(path)
    if CSS.Overrides[path] == nil then return false end
    CSS.resetOverride(path)
    return true
end
local function afterMany() CSS.itemsChanged() CSS.reloadDropSpots() end

-- several settings back to config.lua at once (a whole section, or rows on the Changes page)
reg('resetMany', function(src, paths)
    if type(paths) ~= 'table' then return false, 'Nothing to reset.' end
    local n = 0
    for _, p in ipairs(paths) do if type(p) == 'string' and resetPath(p) then n = n + 1 end end
    afterMany()
    if n > 0 then A.log(src, ('reset %d setting(s)'):format(n)) end
    return true, { schema = A.withValues(A.buildSchema()), n = n }
end)

reg('export', function() return json.encode({ script = 'nayzeee-drugselling', v = 1, settings = CSS.Overrides }) end)

local function coords(v) return type(v) == 'table' and v.vec == 4 and tonumber(v.x) and tonumber(v.y) and tonumber(v.z) and tonumber(v.w) end

-- every line goes through the same checks as editing it by hand; anything unknown is skipped
reg('import', function(src, text)
    if type(text) ~= 'string' or #text > 400000 then return false, 'Paste an export first.' end
    local ok, data = pcall(json.decode, text)
    if not ok or type(data) ~= 'table' or type(data.settings) ~= 'table' then return false, 'That is not a settings export.' end
    local by, done, skipped = Bridge.Identifier(src), 0, 0
    for path, value in pairs(data.settings) do
        local good = false
        path = tostring(path)
        local field = A.findField(path)
        local kind, item = path:match('^(%w+)%.([%w_%-]+)$')
        local fence = path:match('^Fences%.([%w_]+)%.coords$') or path:match('^Fences%.([%w_]+)%.dropbox%.coords$')
        if field then
            local v
            if value == false and path:find('minQuality') then v = false else v = A.validate(field, value) end
            if v ~= nil then good = CSS.saveOverride(path, v, by) end
        elseif kind == 'DrugList' or kind == 'Contraband' then
            if value == CSO.DELETED then
                if type(CSO.get(path)) == 'table' then A.removeEntry(path) end
                good = true
            elseif type(value) == 'table' then
                local d = { label = value.label, category = value.category, value = value.value, units = value.units, xp = value.leveladd }
                if type(value.price) == 'table' then d.priceMin, d.priceMax = value.price.min, value.price.max end
                if type(value.quantity) == 'table' then d.qtyMin, d.qtyMax = value.quantity.min, value.quantity.max end
                good = A.saveItem(by, kind == 'DrugList' and 'street' or 'stash', item, d) == true
            end
        elseif path == 'DeadDrops.spots' and type(value) == 'table' then
            local list = {}
            for _, s in ipairs(value) do
                if type(s) == 'table' and tonumber(s.x) and tonumber(s.y) and tonumber(s.z) then
                    list[#list + 1] = { x = tonumber(s.x), y = tonumber(s.y), z = tonumber(s.z), w = tonumber(s.w) or 0.0, label = clean(s.label or ('Spot ' .. (#list + 1)), 40) }
                end
            end
            A.saveSpots(list)
            good = true
        elseif fence and Config.Fences[fence] and coords(value) and (not path:find('dropbox') or Config.Fences[fence].dropbox) then
            good = savePos(by, path, tonumber(value.x), tonumber(value.y), tonumber(value.z), tonumber(value.w))
        end
        if good then done = done + 1 else skipped = skipped + 1 end
    end
    afterMany()
    A.log(src, ('imported %d setting(s), skipped %d'):format(done, skipped))
    return true, { done = done, skipped = skipped, schema = A.withValues(A.buildSchema()) }
end)

---------------------------------------------------------------------------
-- simulator: everything the page needs to work out a deal the way the server does
---------------------------------------------------------------------------
reg('sim', function()
    local items = A.itemsView()
    local street = {}
    for i, l in ipairs(Config.levels) do street[i] = { label = l.lable, percent = l.percentmore, speed = l.speed } end
    table.insert(street, 1, { label = Config.StreetStartLabel or 'Lookout', percent = 0, speed = 1 })
    local bagLv = {}
    for i, l in ipairs(Config.BagLevels.levels) do bagLv[i] = { label = l.label, percent = l.percentmore, speed = l.speed } end
    local R = Config.Street.refusals
    return { street = items.street, stash = items.stash, streetLevels = street, bagLevels = bagLv, tiers = Config.Rep.tiers, quality = Config.Quality.tiers,
        capacity = Config.Bags.capacity, police = { dealer = Config.Police.fenceSale, street = Config.Police.streetSale }, interval = Config.Street.interval,
        refusals = { enabled = R.enabled, base = R.base, perHeat = R.perHeat, perLevel = R.perLevel, lowQuality = R.lowQuality, lowQualityAdd = R.lowQualityAdd,
            fight = R.fight, fightLowQuality = R.fightLowQuality, snatch = { enabled = R.snatch.enabled, chance = R.snatch.chance, perLevel = R.snatch.perLevel } },
        heatMax = Config.Heat.max, turfCut = Config.Territory.enabled and Config.Territory.cut or 0, event = eventInfo(), dealers = A.dealers() }
end)

---------------------------------------------------------------------------
-- health check
---------------------------------------------------------------------------
reg('health', function()
    local out = {}
    local function add(level, label, detail) out[#out + 1] = { level = level, label = label, detail = detail } end
    local known = {}
    for _, it in ipairs(Bridge.AllItems()) do known[it.name] = true end
    local function missing(list)
        local m = {}
        for _, name in ipairs(list) do if not known[name] then m[#m + 1] = name end end
        table.sort(m)
        return m
    end
    local function check(label, list, fix)
        local m = missing(list)
        add(#m == 0 and 'ok' or 'bad', label, #m == 0 and 'Every item exists in ox_inventory.' or ('Missing: %s. %s'):format(table.concat(m, ', '), fix))
    end

    for _, dep in ipairs({ 'ox_lib', 'oxmysql', 'ox_inventory', 'ox_target', Config.Framework == 'qb' and 'qb-core' or 'es_extended' }) do
        local up = GetResourceState(dep) == 'started'
        add(up and 'ok' or 'bad', dep, up and 'Running.' or 'Not running. Start it before this resource.')
    end
    if GetResourceState('CS-Drugselling') == 'started' then add('bad', 'Old resource', 'CS-Drugselling is still running next to this one. Remove it from server.cfg.') end

    check('Script items', { Config.Bags.item, Config.Burner.item, Config.DyePack.jammerItem }, 'Paste install/ox_inventory_items.lua into ox_inventory/data/items.lua.')
    local street, stash, fronts = {}, {}, {}
    for name, d in pairs(Config.DrugList) do if type(d) == 'table' then street[#street + 1] = name end end
    for name, c in pairs(Config.Contraband) do if type(c) == 'table' then stash[#stash + 1] = name end end
    local seen = {}
    for _, f in pairs(Config.Fences) do for _, o in ipairs(f.front or {}) do if not seen[o.item] then seen[o.item] = true; fronts[#fronts + 1] = o.item end end end
    check('Street drugs', street, 'Add them to ox_inventory or remove them on the Items page.')
    check('Stash bag items', stash, 'Add them to ox_inventory or remove them on the Items page.')
    check('Fronted product', fronts, 'Dealers cannot front items that do not exist.')
    local skim = {}
    for _, s in pairs(Config.Skim) do skim[#skim + 1] = s.give end
    check('Skimming results', skim, 'Change `give` in Config.Skim.')

    local zones = 0
    for _ in pairs(CSS.Zones) do zones = zones + 1 end
    if zones == 0 and Config.Street.zonesOnly then add('warn', 'Hood zones', 'There are none, so /selldrug works nowhere. Add one on the Turf page.')
    else add('ok', 'Hood zones', ('%d zone(s) set up.'):format(zones)) end
    local on, total = 0, 0
    for _, f in pairs(Config.Fences) do total = total + 1; if f.enabled then on = on + 1 end end
    add(on == 0 and 'warn' or 'ok', 'Dealers', ('%d of %d turned on.'):format(on, total))
    local d = Config.Police.dispatch and CSS.dispatchName() or nil
    if not d then add('warn', 'Police alerts', 'Turned off in config.lua (Config.Police.dispatch).')
    elseif d == 'custom' and Config.Police.dispatch ~= 'custom' then add('warn', 'Police alerts', 'No known dispatch script is running, so alerts go to Config.Police.custom.')
    else add('ok', 'Police alerts', ('Going out through %s.'):format(d)) end
    if #CSS.policeList() < Config.Street.minCops then add('warn', 'Police on duty', ('Street selling needs %d and there are %d.'):format(Config.Street.minCops, #CSS.policeList())) end
    for key, label in pairs({ street = 'Street selling', dealers = 'Dealers buying', launder = 'Money laundering' }) do
        if Config.Access[key] == false then add('warn', label, 'Switched off on the Events & Switches page.') end
    end
    local hasImage = LoadResourceFile('ox_inventory', ('web/images/%s.png'):format(Config.Burner.item)) ~= nil
    add(hasImage and 'ok' or 'info', 'Burner phone picture', hasImage and 'In ox_inventory.' or 'Copy install/images/burner_phone.png into ox_inventory/web/images.')
    if Config.Burner.calls ~= false and not Config.Burner.setCall and GetResourceState('pma-voice') ~= 'started' then add('info', 'Phone calls', 'pma-voice is not running, so players can ring each other but not talk.') end
    local voices = json.decode(LoadResourceFile(GetCurrentResourceName(), 'html/voices/index.json') or '[]') or {}
    add(#voices > 0 and 'ok' or 'info', 'Dealer voices', #voices > 0 and ('%d voice clips.'):format(#voices) or 'None made yet. Dealers talk in text only. See Voices in the README.')
    return out
end)
