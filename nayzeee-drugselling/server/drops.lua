-- Dead drops: a dealer marks a spot on the burner, you leave the stash bag there, the money comes later.
if not CSS then return end
-- No hand-off means no witnesses, but police can get tipped off, stake an area out, and search the drop first.
local DD = Config.DeadDrops
local now, money = CSS.now, CSS.money
local Drops = {}          -- [id] = { id, identifier, src, fence, coords, street, expires, state = 'open'|'waiting', payout, value, bag }
local Stakeouts = {}      -- { coords, radius, untilT, by }
local Spots = {}          -- fixed spots (config + Boss Panel)
local nextId = 0
CSS.Drops, CSS.Stakeouts = Drops, Stakeouts

local function policeJob(src) return CSS.isPolice(src) end
local function police() return CSS.policeList() end

-- fixed spots: config.lua + the ones added in the Boss Panel (saved as an override on DeadDrops.spots)
local function loadSpots()
    Spots = {}
    for _, s in ipairs(DD.spots or {}) do
        Spots[#Spots + 1] = { x = s.x, y = s.y, z = s.z, w = s.w or 0.0, label = s.label }
    end
end
CreateThread(function() while not CSS.ready do Wait(100) end loadSpots() end)
CSS.reloadDropSpots = loadSpots
function CSS.dropSpots() return Spots end

function CSS.canDrop(identifier, fenceId)
    if not DD.enabled or not Config.Fences[fenceId] then return false end
    return CSS.repTier(identifier, fenceId) >= DD.tier
end

local function activeFor(identifier)
    for _, d in pairs(Drops) do if d.identifier == identifier then return d end end
end

local function dropText(fenceId, d)
    local mins = math.max(1, math.floor((d.expires - now()) / 60 + 0.5))
    return ('Leave the bag %s. You got %d min. Pin is on your GPS.'):format(d.street and ('by the bins on ' .. d.street) or 'at the spot', mins)
end

-- phone: "Got a drop spot?" -> the server picks a fixed spot, or asks the client for a nearby street
function CSS.requestDrop(src, fenceId)
    local identifier = Bridge.Identifier(src)
    local no = CSS.closed('dealers', identifier)
    if no then return false, no end
    if not CSS.canDrop(identifier, fenceId) then
        return false, ('Drops are for people I know (%s).'):format(Config.Rep.tiers[DD.tier].name)
    end
    if CSS.refusesYou and CSS.refusesYou(identifier, fenceId) then return false, 'Pay me what you owe first.' end
    local d = activeFor(identifier)
    if d then return false, 'You already got a drop to make.' end
    if #Spots > 0 then
        local me = CSS.pedCoords(src)
        local list = {}
        for _, s in ipairs(Spots) do
            local dist = #(me - vec3(s.x, s.y, s.z))
            if dist >= 60.0 then list[#list + 1] = s end
        end
        if #list == 0 then list = Spots end
        local s = list[math.random(#list)]
        return true, { fixed = true, x = s.x, y = s.y, z = s.z, w = s.w, label = s.label }
    end
    return true, { pick = true, distance = DD.distance }
end

lib.callback.register('cs_drugselling:drops:create', function(src, fenceId, pos, street)
    if CSS.limited(src, 'drop', 3000) then return false, 'Slow down.' end
    local identifier = Bridge.Identifier(src)
    if not Config.Fences[fenceId] or not CSS.canDrop(identifier, fenceId) then return false, 'No drop.' end
    if activeFor(identifier) then return false, 'You already got a drop to make.' end
    if type(pos) ~= 'table' or not tonumber(pos.x) or not tonumber(pos.y) or not tonumber(pos.z) then return false, 'No spot.' end
    local c = vec3(pos.x + 0.0, pos.y + 0.0, pos.z + 0.0)
    local dist = #(CSS.pedCoords(src) - c)
    local fixed = false
    for _, s in ipairs(Spots) do if #(vec3(s.x, s.y, s.z) - c) < 2.0 then fixed = true break end end
    if not fixed and (dist < DD.distance.min * 0.5 or dist > DD.distance.max * 1.5) then return false, 'Bad spot.' end
    nextId = nextId + 1
    local d = { id = nextId, identifier = identifier, src = src, fence = fenceId, coords = c, heading = tonumber(pos.w) or 0.0,
        street = type(street) == 'string' and street:sub(1, 48) or nil, expires = now() + DD.expire * 60, state = 'open' }
    Drops[d.id] = d
    CSS.SendFenceText(src, fenceId, dropText(fenceId, d))
    return true, { id = d.id, x = c.x, y = c.y, z = c.z, w = d.heading, expires = DD.expire * 60, model = DD.model }
end)

local function staked(coords)
    for i = #Stakeouts, 1, -1 do
        local s = Stakeouts[i]
        if now() > s.untilT then table.remove(Stakeouts, i)
        elseif #(coords - s.coords) <= s.radius then return true end
    end
    return false
end

-- leave the bag on your back at the drop
lib.callback.register('cs_drugselling:drops:leave', function(src, dropId)
    if CSS.limited(src, 'dropleave', 2000) then return false, 'Slow down.' end
    local d = Drops[tonumber(dropId)]
    local identifier = Bridge.Identifier(src)
    if not d or d.identifier ~= identifier or d.state ~= 'open' then return false, 'That drop is gone.' end
    if #(CSS.pedCoords(src) - d.coords) > 4.0 then return false, 'Get to the drop.' end
    local e = CSS.carried(src)
    if not e then return false, 'You are not carrying a stash bag.' end
    local no = CSS.closed('dealers', identifier)
    if no then return false, no end
    local clear = CSS.clearance(src, { e.bag }, false)
    if clear == 'blocked' and Config.DyePack.noJammer == 'reject' then return false, 'He will not take hot bills at a drop. Jam the dye packs first.' end
    local total, sold, _, ruined, info = CSS.settle(d.fence, { e.bag }, clear, identifier)
    if #sold == 0 then return false, CSS.clearanceText(clear, 1, ruined, info.cut) or 'He will not take that.' end
    if not CSS.takeFromPlayer(src, e) then return false, 'Could not leave the bag.' end
    for cat, value in pairs(info.cats) do CSS.satAdd(d.fence, cat, value) end
    local bagId = e.bag.id
    local _, value = CSS.bagStats(e.bag)
    CSS.deleteBag(bagId)
    CSS.pushBag(src)
    total = math.floor(total * DD.rate)
    d.state, d.value, d.total = 'waiting', value, total
    local fence = Config.Fences[d.fence]
    local delay = CSS.quicker(identifier, math.random(DD.delay.min, DD.delay.max))
    d.payAt = now() + delay
    CSS.SendFenceText(src, d.fence, 'Got it. Money comes once I grab it.')

    -- police: a stakeout catches it for sure, otherwise somebody might tip them off
    local tipped = staked(d.coords) or math.random() < DD.tipChance
    if tipped then
        d.tipped = true
        for _, p in ipairs(police()) do
            TriggerClientEvent('cs_drugselling:client:dropTip', p, { id = d.id, x = d.coords.x, y = d.coords.y, z = d.coords.z, street = d.street, model = DD.model, w = d.heading })
        end
        CSS.addHeat(identifier, Config.Heat.snitched)
        -- also log it as an MDT call (the drop is searchable until the dealer grabs it)
        local stake = staked(d.coords)
        CSS.mdtCall({
            coords = d.coords, location = d.street, priority = stake and 4 or 3,
            title = stake and 'Stakeout: dead drop made' or 'Tip: dead drop',
            description = stake and 'The stakeout saw a bag left at a drop spot. Search it before it gets picked up.'
                or 'A caller saw someone leave a bag at a drop spot. Search it before it gets picked up.',
            sender = stake and 'Stakeout' or nil,
        })
    end
    SetTimeout(delay * 1000, function()
        local cur = Drops[d.id]
        if not cur or cur.state ~= 'waiting' then return end
        Drops[d.id] = nil
        TriggerClientEvent('cs_drugselling:client:dropGone', -1, d.id)
        CSS.queuePayout(identifier, d.fence, total, fence.account or 'black_money', 0, 'wire', ('Picked up the drop. %s sent.'):format(money(total)), 'drop')
        CSS.addDeal(identifier, d.fence, total, 1)
    end)
    SetTimeout(500, function() CSS.absorb(src) end)
    return true, ('Bag left. About %s comes in a few minutes.'):format(money(total)), { total = total, delay = delay }
end)

lib.callback.register('cs_drugselling:drops:cancel', function(src, dropId)
    local d = Drops[tonumber(dropId)]
    if not d or d.identifier ~= Bridge.Identifier(src) or d.state ~= 'open' then return false end
    Drops[d.id] = nil
    return true
end)

-- police search the drop before the money moves: the bag is seized, the payout never comes
lib.callback.register('cs_drugselling:drops:search', function(src, dropId)
    if CSS.limited(src, 'dropsearch', 2000) then return false, 'Slow down.' end
    if not policeJob(src) then return false, 'You are not police.' end
    local d = Drops[tonumber(dropId)]
    if not d or d.state ~= 'waiting' then return false, 'Nothing here anymore.' end
    if #(CSS.pedCoords(src) - d.coords) > 4.0 then return false, 'Get closer.' end
    Drops[d.id] = nil
    TriggerClientEvent('cs_drugselling:client:dropGone', -1, d.id)
    local owner = CSS.sourceOf(d.identifier)
    if owner then CSS.SendFenceText(owner, d.fence, 'Cops hit the drop before I got there. Bag is gone.') end
    print(('[%s] %s seized a dead drop (%s)'):format(GetCurrentResourceName(), Bridge.Name(src), money(d.value or 0)))
    return true, ('Stash bag seized from the drop (%s street value).'):format(money(d.value or 0))
end)

-- police: watch an area; any drop made inside it gets reported
lib.addCommand(DD.stakeout.command, { help = 'Stake out this area for dead drops' }, function(src)
    if not policeJob(src) then return CSS.notify(src, 'error', 'Police only.') end
    local c = CSS.pedCoords(src)
    Stakeouts[#Stakeouts + 1] = { coords = c, radius = DD.stakeout.radius, untilT = now() + DD.stakeout.minutes * 60, by = Bridge.Name(src) }
    CSS.notify(src, 'success', ('Staking out this area for %d minutes. Any drop made here gets called in.'):format(DD.stakeout.minutes))
end)

-- open drops expire
CreateThread(function()
    while true do
        Wait(30000)
        local t = now()
        for id, d in pairs(Drops) do
            if d.state == 'open' and t > d.expires then
                Drops[id] = nil
                local src = CSS.sourceOf(d.identifier)
                if src then
                    CSS.SendFenceText(src, d.fence, 'Too slow. Forget the drop.')
                    TriggerClientEvent('cs_drugselling:client:dropGone', src, id)
                end
            end
        end
    end
end)

-- burner Jobs tab + Boss Panel
function CSS.dropFor(identifier)
    local d = activeFor(identifier)
    if not d then return nil end
    local fence = Config.Fences[d.fence]
    return { id = d.id, label = fence and fence.label or d.fence, street = d.street, state = d.state,
        left = (d.state == 'open' and d.expires or d.payAt or now()) - now(), total = d.total, x = d.coords.x, y = d.coords.y }
end

function CSS.dropAdmin()
    local list = {}
    for _, d in pairs(Drops) do
        local src = CSS.sourceOf(d.identifier)
        list[#list + 1] = { id = d.id, name = CSS.Panel.name(d.identifier), identifier = d.identifier, online = src ~= nil, left = (d.state == 'open' and d.expires or d.payAt or now()) - now(), fence = (Config.Fences[d.fence] or {}).label or d.fence,
            street = d.street, state = d.state, tipped = d.tipped == true, value = d.value, total = d.total, x = d.coords.x, y = d.coords.y, z = d.coords.z }
    end
    local stake = {}
    for _, s in ipairs(Stakeouts) do
        if now() <= s.untilT then stake[#stake + 1] = { by = s.by, left = s.untilT - now(), x = s.coords.x, y = s.coords.y, z = s.coords.z } end
    end
    return { drops = list, stakeouts = stake, spots = Spots }
end

function CSS.dropCancel(id)
    local d = Drops[tonumber(id)]
    if not d then return false end
    Drops[d.id] = nil
    TriggerClientEvent('cs_drugselling:client:dropGone', -1, d.id)
    return true
end

AddEventHandler('playerDropped', function()
    local src = source
    for id, d in pairs(Drops) do if d.src == src and d.state == 'open' then Drops[id] = nil end end
end)
