-----------------------------------------------------------------
-- Robbery (server)
--
-- The client only asks. Everything that matters is checked here.
-----------------------------------------------------------------

if not Config.Robbery or not Config.Robbery.enabled then return end

local ox = exports.ox_inventory
local cfg = Config.Robbery
local cooldowns = {}  -- [victimId] = os.time()

-- The alert is made here. The robber's game is only asked for the street name, and
-- when it stays silent the alert goes out without one.
local waiting = {} -- [robberId] = coords

local function sendAlert(robber, street)
    local coords = waiting[robber]
    if not coords then return end
    waiting[robber] = nil
    street = type(street) == 'string' and street:gsub('[%c<>]', ''):sub(1, 64) or ''
    local data = {
        coords  = coords,
        street  = street ~= '' and street or nil,
        code    = '10-31',
        title   = 'Bag Snatching',
        message = street ~= '' and ('Someone just had their bag taken on %s.'):format(street) or 'Someone just had their bag taken.',
        jobs    = Config.Jobs and Config.Jobs.policeSearch and Config.Jobs.policeSearch.jobs or { 'police' },
    }
    if Integrations.first('dispatch', robber, data) then return end
    data.type, data.priority, data.blip = 'robbery', 2, { sprite = 52, color = 1, scale = 1.0, seconds = 300 }
    NZBridge.SendDispatch(robber, data)
end

RegisterNetEvent('nayzeee-backpack:dispatchStreet', function(street) sendAlert(source, street) end)

local function alertPolice(robber, coords)
    waiting[robber] = coords
    TriggerClientEvent('nayzeee-backpack:dispatchStreet', robber, coords)
    SetTimeout(1500, function() if waiting[robber] == coords then sendAlert(robber) end end)
end

RegisterNetEvent('nayzeee-backpack:rob', function(victimId)
    local src = source
    victimId = tonumber(victimId)

    if not victimId or victimId == src then return end

    local robberPed = GetPlayerPed(src)
    local victimPed = GetPlayerPed(victimId)

    if not robberPed or not victimPed or robberPed == 0 or victimPed == 0 then return end

    -- distance is authoritative here, never trusted from the client
    local dist = #(GetEntityCoords(robberPed) - GetEntityCoords(victimPed))
    if dist > (cfg.distance or 2.0) + 1.5 then
        return TriggerClientEvent('nayzeee-backpack:notify', src, Strings.rob_failed, 'error')
    end

    -- cooldown per victim, so nobody gets farmed
    local now = os.time()
    if cooldowns[victimId] and now - cooldowns[victimId] < (cfg.cooldown or 30) then
        return TriggerClientEvent('nayzeee-backpack:notify', src, Strings.rob_cooldown, 'error')
    end

    local state = Player(victimId).state.nayzeee_backpack
    local bagKey = state and state.bag
    if not bagKey or not Config.Backpacks[bagKey] then
        return TriggerClientEvent('nayzeee-backpack:notify', src, Strings.rob_failed, 'error')
    end

    -- a stowed bag isn't on their back; allowStowed decides if it's still fair game
    if state.stowed and not cfg.allowStowed then
        return TriggerClientEvent('nayzeee-backpack:notify', src, Strings.rob_failed, 'error')
    end

    if cfg.protectJobBags and Bags.isJobBag(bagKey) then
        return TriggerClientEvent('nayzeee-backpack:notify', src, Strings.rob_job, 'error')
    end

    -- confirm they really hold it
    local item = FindBagItem(victimId)
    if not item or Bags.keyOf(item) ~= bagKey then
        RefreshBagState(victimId)
        return TriggerClientEvent('nayzeee-backpack:notify', src, Strings.rob_failed, 'error')
    end

    cooldowns[victimId] = now

    local metadata = item.metadata or {}
    metadata.stowed = nil

    if Config.Drop.enabled and Config.Drop.onRob then
        -- snapshot contents before the bag changes hands
        if Logs then Logs.rob(src, victimId, bagKey, metadata, true) end

        -- hits the floor as a physical bag; the robber still has to pick it up
        if not Drop.bag(victimId, bagKey, GetEntityCoords(victimPed), true) then
            return TriggerClientEvent('nayzeee-backpack:notify', src, Strings.rob_failed, 'error')
        end
    else
        if Logs then Logs.rob(src, victimId, bagKey, metadata, false) end

        if not NZBridge.RemoveItem(victimId, item.name, 1, item.slot) then
            return TriggerClientEvent('nayzeee-backpack:notify', src, Strings.rob_failed, 'error')
        end

        if (Config.OneBagOnly and FindBagItem(src)) or not NZBridge.AddItem(src, item.name, 1, metadata) then
            -- robber already has a bag or is full, so it lands on the ground instead
            local at = GetEntityCoords(robberPed)
            local dropId = ox:CustomDrop(Bags.label(bagKey), { { item.name, 1, metadata } }, at,
                1, Bags.storage(bagKey).weight, nil, joaat((Bags.resolve(bagKey, metadata.variant, true, BagHasCash(bagKey, metadata.bagid)))))
            Drop.track(dropId, bagKey, metadata, at) -- survives a restart
        end

        RefreshBagState(victimId)
    end

    if Sounds then Sounds.play('rustle', src) end
    TriggerClientEvent('nayzeee-backpack:notify', src, Strings.rob_success, 'success')
    TriggerClientEvent('nayzeee-backpack:robbed', victimId)
    TriggerEvent('nayzeee-backpack:server:robbed', src, victimId, bagKey)
    Integrations.each('onRobbed', src, victimId, bagKey)

    -- police alert
    local coords = GetEntityCoords(victimPed)
    if cfg.dispatch and math.random(100) <= (cfg.dispatchChance or 100) then
        if type(cfg.dispatch) == 'string' and cfg.dispatch ~= 'auto' then
            TriggerEvent(cfg.dispatch, src, victimId, coords)
        else
            alertPolice(src, coords)
        end
    end
    if cfg.policeEvent then
        TriggerEvent(cfg.policeEvent, src, victimId, coords)
    end
end)

AddEventHandler('playerDropped', function()
    cooldowns[source] = nil
end)
