-- Placed laptops: persistence, pick-up and the shared ticker shown on their screens.

Props = { list = {}, inUse = {}, watchers = {} }

local LAPTOP = Config.Laptop

local function coordsOf(p) return vec3(p.x, p.y, p.z) end

local function truthy(v) return v == true or v == 1 end   -- oxmysql returns TINYINT(1) as a boolean

function Props.init()
    for _, row in ipairs(Database.props()) do
        Props.list[row.id] = { id = row.id, owner = row.owner, x = row.x, y = row.y, z = row.z, rx = row.rx, ry = row.ry, rz = row.rz, open = truthy(row.is_open), on = truthy(row.is_on) }
    end
end

-- May this player touch the laptop at all (lid, power button, keyboard)?
local function reachable(src, id)
    local p = Props.list[id]
    if not p then return nil, 'Laptop not found' end
    if not Security.near(src, coordsOf(p), 3.0) then return nil, 'You are too far away' end
    local user = Props.inUse[id]
    if user and user ~= src and GetPlayerPing(user) > 0 then return nil, 'Someone is using this laptop' end
    if not LAPTOP.anyoneCanUse and p.owner ~= Bridge.getIdentifier(src) then return nil, 'This is not your laptop' end
    return p
end

function Props.canUse(src, id)
    local p, why = reachable(src, id)
    if not p then return false, why end
    if not p.open then return false, 'Open the laptop first' end
    if not p.on then return false, 'Turn the laptop on first' end
    return true
end

-- What the player asks for: 'open', 'close', 'on' or 'off'. Closing the lid only puts it to sleep.
local ACTIONS = {
    open  = function(p) p.open = true end,
    close = function(p) p.open = false end,
    on    = function(p) p.open, p.on = true, true end,
    off   = function(p) p.on = false end,
}

lib.callback.register('trading:props:state', function(src, id, action)
    if not Security.allow(src, 'write') then return false, 'Slow down' end
    local change = ACTIONS[action]
    if not change then return false, 'Unknown action' end
    local p, why = reachable(src, id)
    if not p then return false, why end
    local wasOpen, wasOn = p.open, p.on
    change(p)
    if p.open ~= wasOpen or p.on ~= wasOn then
        Database.savePropState(p)
        TriggerClientEvent('trading:props:state', -1, { id = id, open = p.open, on = p.on })
    end
    if action == 'off' then Accounts.signOut(src) end
    return true
end)

lib.callback.register('trading:props:list', function(src)
    local out = {}
    for _, p in pairs(Props.list) do out[#out + 1] = p end
    return out, Bridge.getIdentifier(src)
end)

local function finite(v) return type(v) == 'number' and v == v and math.abs(v) < 1e5 end

lib.callback.register('trading:props:place', function(src, d)
    if not Security.allow(src, 'write') or type(d) ~= 'table' then return false, 'Slow down' end
    for _, key in ipairs({ 'x', 'y', 'z', 'rx', 'ry', 'rz' }) do if not finite(d[key]) then return false, 'Invalid position' end end
    local owner = Bridge.getIdentifier(src)
    if not owner then return false, 'Character not loaded' end
    if not Security.near(src, coordsOf(d), LAPTOP.placeDistance + 1.5) then return false, 'Too far away' end
    local count = 0
    for _, p in pairs(Props.list) do if p.owner == owner then count = count + 1 end end
    if count >= LAPTOP.maxPerPlayer then return false, ('You can place %d laptops at most'):format(LAPTOP.maxPerPlayer) end
    if not Bridge.removeItem(src, LAPTOP.item) then return false, 'You need a trading laptop' end

    local p = { owner = owner, x = d.x, y = d.y, z = d.z, rx = d.rx, ry = d.ry, rz = d.rz, open = false, on = false }
    p.id = Database.addProp(owner, p)
    if not p.id then
        Bridge.addItem(src, LAPTOP.item)
        return false, 'Could not place the laptop'
    end
    Props.list[p.id] = p
    TriggerClientEvent('trading:props:add', -1, p)
    return true
end)

lib.callback.register('trading:props:pickup', function(src, id)
    local p = Props.list[id]
    if not p then return false, 'Laptop not found' end
    if not Security.near(src, coordsOf(p), 3.0) then return false, 'You are too far away' end
    if Props.inUse[id] and Props.inUse[id] ~= src then return false, 'Someone is using this laptop' end
    if not LAPTOP.anyoneCanPickup and p.owner ~= Bridge.getIdentifier(src) then return false, 'This is not your laptop' end
    Props.list[id], Props.inUse[id] = nil, nil   -- removed first so it can never be picked up twice
    if not Bridge.addItem(src, LAPTOP.item) then
        Props.list[id] = p
        return false, 'Your inventory is full'
    end
    Database.deleteProp(id)
    TriggerClientEvent('trading:props:remove', -1, id)
    return true
end)

-- People standing near a laptop get a light ticker strip for its screen.
RegisterNetEvent('trading:strip', function(on)
    Props.watchers[source] = on == true or nil
    if on == true and MarketEngine.ready then TriggerClientEvent('trading:strip', source, MarketEngine.tickerStrip()) end
end)

function Props.pushStrip()
    if not next(Props.watchers) then return end
    local strip = MarketEngine.tickerStrip()
    for src in pairs(Props.watchers) do TriggerClientEvent('trading:strip', src, strip) end
end

Bridge.registerUsable(LAPTOP.item, function(src) TriggerClientEvent('trading:useLaptopItem', src) end)
Bridge.registerUsable(Config.Tablet.item, function(src) TriggerClientEvent('trading:useTablet', src) end)
