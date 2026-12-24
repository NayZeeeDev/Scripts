-- Dealer life: job requests over the burner, dealers going dark when their block gets hot.
if not CSS then   -- server/core.lua didn't load: the server is still using the old fxmanifest
    print(('^1[%s] server/core.lua is not loaded. Your server is still using the old fxmanifest.lua - type "refresh" then "ensure %s" in the server console (or restart the server).^7'):format(GetCurrentResourceName(), GetCurrentResourceName()))
    return
end
local now, money = CSS.now, CSS.money
local RQ = Config.Requests

local function pick(list) return list[math.random(#list)] end
local function online()
    local out = {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local identifier = Bridge.Identifier(src)
        if identifier then out[#out + 1] = { src = src, identifier = identifier } end
    end
    return out
end
local function isOffline(fence) return CSS.Offline[fence] ~= nil and CSS.Offline[fence] > now() end

---------------------------------------------------------------------------
-- dealer requests ("Need 3 watches in 30, paying 1.3x")
---------------------------------------------------------------------------
local function openRequests(identifier)
    return MySQL.query.await("SELECT * FROM cs_requests WHERE identifier = ? AND status = 'open' AND expires > ?", { identifier, now() }) or {}
end

local function describe(r)
    local c = Config.Contraband[r.item]
    local f = Config.Fences[r.fence]
    return { id = r.id, fence = r.fence, label = f and f.label or r.fence, item = r.item, itemLabel = c and c.label or r.item,
        qty = tonumber(r.qty), done = tonumber(r.done) or 0, mult = tonumber(r.mult), left = math.max(0, tonumber(r.expires) - now()) }
end

function CSS.requestsList(identifier)
    local out = {}
    for _, r in ipairs(openRequests(identifier)) do out[#out + 1] = describe(r) end
    table.sort(out, function(a, b) return a.left < b.left end)
    return out
end

function CSS.requestsFor(identifier, fenceId)
    local out = {}
    for _, r in ipairs(openRequests(identifier)) do if r.fence == fenceId then out[#out + 1] = describe(r) end end
    return out
end

-- called with what a sale just moved; pays the bonus on the requested units
function CSS.fulfilRequests(src, identifier, fenceId, items)
    local bonus, filled = 0, {}
    for _, r in ipairs(openRequests(identifier)) do
        local have = r.fence == fenceId and items[r.item] or 0
        local need = tonumber(r.qty) - (tonumber(r.done) or 0)
        if have > 0 and need > 0 then
            local use = math.min(have, need)
            items[r.item] = have - use
            local c = Config.Contraband[r.item]
            bonus = bonus + c.value * use * CSS.rate(fenceId, c.category, identifier) * (tonumber(r.mult) - 1)
            local done = (tonumber(r.done) or 0) + use
            local complete = done >= tonumber(r.qty)
            MySQL.update.await('UPDATE cs_requests SET done = ?, status = ? WHERE id = ?', { done, complete and 'done' or 'open', r.id })
            if complete then CSS.addRep(identifier, fenceId, RQ.repBonus) end
            filled[#filled + 1] = { label = c.label, qty = use, complete = complete }
        end
    end
    return math.floor(bonus), filled
end

-- a request for a dealer this player is in good with, for something that dealer pays well for
local function makeRequest(p)
    local options = {}
    for id, f in pairs(Config.Fences) do
        if f.enabled and not isOffline(id) and CSS.repTier(p.identifier, id) >= Config.Rep.requestTier and not (CSS.refusesYou and CSS.refusesYou(p.identifier, id)) then options[#options + 1] = id end
    end
    if #options == 0 then return end
    local fenceId = pick(options)
    local fence = Config.Fences[fenceId]
    local items = {}
    for item, c in pairs(Config.Contraband) do
        if not Config.DrugList[item] and (fence.rates[c.category] or 0) >= 0.6 then items[#items + 1] = item end
    end
    if #items == 0 then return end
    local item = pick(items)
    local c = Config.Contraband[item]
    local qty = c.units >= 5 and math.random(1, 2) or c.units >= 2 and math.random(2, 4) or math.random(2, 5)
    local mult = math.floor((RQ.bonus.min + math.random() * (RQ.bonus.max - RQ.bonus.min)) * 10 + 0.5) / 10
    local minutes = math.random(RQ.minutes.min, RQ.minutes.max)
    MySQL.insert.await('INSERT INTO cs_requests (identifier, fence, item, qty, mult, expires) VALUES (?, ?, ?, ?, ?, ?)',
        { p.identifier, fenceId, item, qty, mult, now() + minutes * 60 })
    local fmt = fence.texts and fence.texts.request and pick(fence.texts.request) or 'Need %d %s in %d min. Paying %.1fx'
    CSS.SendFenceText(p.src, fenceId, fmt:format(qty, c.label, minutes, mult))
end

CSS.makeRequest = makeRequest
CreateThread(function()
    while true do
        Wait(RQ.every * 60000)
        if RQ.enabled then
            for _, p in ipairs(online()) do
                if Bridge.Count(p.src, Config.Burner.item) > 0 and math.random() < RQ.chance and #openRequests(p.identifier) < RQ.maxActive then
                    makeRequest(p)
                end
            end
        end
    end
end)

CreateThread(function()     -- run out the clock on requests
    while true do
        Wait(30000)
        local rows = MySQL.query.await("SELECT * FROM cs_requests WHERE status = 'open' AND expires <= ?", { now() }) or {}
        for _, r in ipairs(rows) do
            MySQL.update.await("UPDATE cs_requests SET status = 'expired' WHERE id = ?", { r.id })
            local src = CSS.sourceOf(r.identifier)
            if src then CSS.SendFenceText(src, r.fence, 'Too late. Forget about that order.') end
        end
    end
end)

---------------------------------------------------------------------------
-- dealer heat: too much traffic (or a police call) and he goes dark for a while
---------------------------------------------------------------------------
local DH = Config.Heat.dealer
CSS.DealerHeat = {}

local function publish()
    local list = {}
    for id, t in pairs(CSS.Offline) do if t > now() then list[id] = t end end
    GlobalState.csFenceOffline = list
end

-- text everyone who has done business with him
local function tellRegulars(fenceId, key, fallback)
    local f = Config.Fences[fenceId]
    local list = f.texts and f.texts[key]
    for _, p in ipairs(online()) do
        local _, deals = CSS.rep(p.identifier, fenceId)
        if deals > 0 then CSS.SendFenceText(p.src, fenceId, list and pick(list) or fallback) end
    end
end

function CSS.setOffline(fenceId, minutes)
    if minutes and minutes > 0 then
        CSS.Offline[fenceId] = now() + math.floor(minutes * 60)
        CSS.DealerHeat[fenceId] = 0
        publish()
        tellRegulars(fenceId, 'heat', "Cops on my block. Don't come by for a while.")
    else
        CSS.Offline[fenceId] = nil
        publish()
        tellRegulars(fenceId, 'back', "Block's cool again. Pull up.")
    end
end

function CSS.dealerHeat(fenceId, n)
    if isOffline(fenceId) then return end
    CSS.DealerHeat[fenceId] = (CSS.DealerHeat[fenceId] or 0) + (n or 0)
    if CSS.DealerHeat[fenceId] >= DH.threshold then
        CSS.setOffline(fenceId, math.random(DH.offlineMinutes.min, DH.offlineMinutes.max))
    end
end

CreateThread(function()
    publish()
    while true do
        Wait(60000)
        for id, f in pairs(Config.Fences) do
            CSS.DealerHeat[id] = math.max(0, (CSS.DealerHeat[id] or 0) - DH.decayPerMin)
            if CSS.Offline[id] and CSS.Offline[id] <= now() then
                CSS.setOffline(id, nil)
            elseif f.enabled and not isOffline(id) and math.random() < (DH.randomPerHour or 0) / 60 then
                CSS.setOffline(id, math.random(DH.offlineMinutes.min, DH.offlineMinutes.max))
            end
        end
    end
end)
