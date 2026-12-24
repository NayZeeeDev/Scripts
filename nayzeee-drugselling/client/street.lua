-- /selldrug (and /selldrugs): the original street hustle - take the call, buyers walk up and buy.
-- Pick what you're selling from the menu first. Buyers keep coming until you run out, walk off,
-- get in a car or type the command again. Higher street level = buyers come quicker.
local S = Config.Street
local target = exports.ox_target
local Selling = nil        -- { drug, origin, interval, timeout, maxDistance, buyer }
local Sold = {}            -- locals already sold to (walk-up)

local handProps = { weed_baggy = `prop_weed_bottle`, meth_baggy = `prop_meth_bag_01`, cokebaggy = `prop_meth_bag_01`,
                    weed_packaged = `prop_weed_bottle`, meth_packaged = `prop_syringe_01`, lean = `prop_syringe_01` }

---------------------------------------------------------------------------
-- the hand-off (original animation)
---------------------------------------------------------------------------
local function attach(obj, ped, bone, pos)
    pos = pos or vec3(0.05, 0.01, -0.05)
    AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, bone), pos.x, pos.y, pos.z, 0.0, 180.0, 0.0, true, true, false, true, 1, true)
end

local function handoff(ped, drug)
    local me = PlayerPedId()
    TaskTurnPedToFaceEntity(me, ped, -1)
    TaskTurnPedToFaceEntity(ped, me, -1)
    if not CS.dict('mp_common', 3000) then return end
    Wait(500)
    local item, cash
    local model = handProps[drug] or `prop_meth_bag_01`
    if CS.model(model, 3000) then item = CreateObject(model, 0.0, 0.0, 0.0, false, false, false) attach(item, me, 28422) end
    TaskPlayAnim(me, 'mp_common', 'givetake1_a', 8.0, -8.0, -1, 50, 0, false, false, false)
    Wait(1000)
    if item then attach(item, ped, 60309, vec3(0.0, 0.0, 0.0)) end
    if CS.model(`prop_anim_cash_note`, 3000) then cash = CreateObject(`prop_anim_cash_note`, 0.0, 0.0, 0.0, false, false, false) attach(cash, ped, 60309, vec3(0.0, 0.0, 0.0)) end
    TaskPlayAnim(ped, 'mp_common', 'givetake1_a', 8.0, -8.0, -1, 50, 0, false, false, false)
    Wait(500)
    if cash then attach(cash, me, 28422) end
    Wait(1500)
    ClearPedTasks(me)
    ClearPedTasks(ped)
    if cash then DeleteEntity(cash) end
    if item then DeleteEntity(item) end
    RemoveAnimDict('mp_common')
end

local function soldText(r)
    local t = ('You sold %dx %s for %s'):format(r.qty, r.label, CS.money(r.total))
    if (r.cut or 0) > 0 and r.turf then t = t .. (' (%s took %s for selling on their turf)'):format(r.turf, CS.money(r.cut)) end
    return t
end

local function afterSale(r)
    CS.notify('success', soldText(r))
    if r.alert then CS.notify('warning', 'Somebody called it in. The police are on the way.', 'Police', 'tower-broadcast') end
end

---------------------------------------------------------------------------
-- buyers who say no, or swing on you
---------------------------------------------------------------------------
local function say(line) if line then CS.notify('inform', ('"%s"'):format(line), 'Buyer') end end

local function refuse(ped, r)
    say(r.line)
    if DoesEntityExist(ped) and CS.dict('gestures@m@standing@casual', 1500) then
        TaskTurnPedToFaceEntity(ped, PlayerPedId(), 500)
        Wait(400)
        TaskPlayAnim(ped, 'gestures@m@standing@casual', r.bs and 'gesture_what_hard' or 'gesture_no_way', 4.0, -4.0, 1800, 48, 0, false, false, false)
        Wait(1600)
    end
end

local Fighters = {}
local function fight(ped, r)
    say(r.line)
    if not DoesEntityExist(ped) then return end
    local me = PlayerPedId()
    AddRelationshipGroup('CS_ANGRY_BUYER')
    SetRelationshipBetweenGroups(5, `CS_ANGRY_BUYER`, `PLAYER`)
    SetRelationshipBetweenGroups(5, `PLAYER`, `CS_ANGRY_BUYER`)
    SetPedRelationshipGroupHash(ped, `CS_ANGRY_BUYER`)
    SetBlockingOfNonTemporaryEvents(ped, false)
    local weapon = joaat(r.weapon or 'WEAPON_UNARMED')
    if weapon ~= `WEAPON_UNARMED` then GiveWeaponToPed(ped, weapon, 1, false, true) end
    SetPedCombatAttributes(ped, 5, true)        -- fight armed players
    SetPedCombatAttributes(ped, 46, true)       -- always fight
    SetPedFleeAttributes(ped, 0, false)
    SetPedDropsWeaponsWhenDead(ped, false)
    TaskCombatPed(ped, me, 0, 16)
    Fighters[#Fighters + 1] = ped
    -- he gives up after a while (or once you're down)
    SetTimeout(45000, function()
        if DoesEntityExist(ped) and not IsPedDeadOrDying(ped, true) then
            ClearPedTasks(ped)
            TaskSmartFleePed(ped, PlayerPedId(), 80.0, -1, false, false)
            SetTimeout(15000, function() if DoesEntityExist(ped) then DeleteEntity(ped) end end)
        end
    end)
end

-- grab and run: he takes it and sprints. Drop him, third eye the body, get it back.
local Thieves = {}     -- [snatchId] = { ped, blip }
local function clearThief(id, keepBody)
    local t = Thieves[id]
    if not t then return end
    Thieves[id] = nil
    if t.blip and DoesBlipExist(t.blip) then RemoveBlip(t.blip) end
    if t.ped and DoesEntityExist(t.ped) then
        exports.ox_target:removeLocalEntity(t.ped, 'cs_recover')
        if not keepBody then DeleteEntity(t.ped) else SetTimeout(30000, function() if DoesEntityExist(t.ped) then DeleteEntity(t.ped) end end) end
    end
end

local function snatch(ped, r)
    say(r.line)
    CS.notify('error', ('He ran off with your %dx %s! Chase him down.'):format(r.qty or 1, r.label or 'product'), 'Robbed', 'person-running')
    if not DoesEntityExist(ped) then return end
    local me = PlayerPedId()
    if CS.dict('mp_common', 1500) then
        TaskPlayAnim(ped, 'mp_common', 'givetake1_b', 8.0, -8.0, 700, 48, 0, false, false, false)
        Wait(600)
    end
    ClearPedTasks(ped)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedKeepTask(ped, true)
    SetPedMoveRateOverride(ped, 1.15)
    TaskSmartFleePed(ped, me, 1000.0, -1, false, false)
    local blip = AddBlipForEntity(ped)
    SetBlipSprite(blip, 1); SetBlipColour(blip, 1); SetBlipScale(blip, 0.9); SetBlipFlashes(blip, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName('Thief'); EndTextCommandSetBlipName(blip)
    local id = r.id
    Thieves[id] = { ped = ped, blip = blip }
    local SN = Config.Street.refusals.snatch or {}
    CreateThread(function()
        local deadline = GetGameTimer() + (r.timeLimit or SN.timeLimit or 300) * 1000
        while Thieves[id] and DoesEntityExist(ped) do
            if IsPedDeadOrDying(ped, true) then
                SetBlipFlashes(blip, false)
                SetBlipColour(blip, 2)
                exports.ox_target:addLocalEntity(ped, { {
                    name = 'cs_recover', icon = 'fas fa-hand-holding', label = 'Take the product back', distance = 2.0,
                    onSelect = function()
                        local done = lib.progressBar({ duration = SN.searchTime or 3000, label = 'Searching his pockets', canCancel = true,
                            disable = { move = true, car = true, combat = true }, anim = { dict = 'amb@medic@standing@kneel@base', clip = 'base' } })
                        if not done then return end
                        local ok, msg = lib.callback.await('cs_drugselling:street:recover', false, id)
                        CS.notify(ok and 'success' or 'error', msg)
                        if ok or (msg or ''):find('got away') or (msg or ''):find('Too late') then clearThief(id, true) end
                    end,
                } })
                return
            end
            if GetGameTimer() > deadline then
                CS.notify('error', 'He got away with your product.')
                clearThief(id)
                return
            end
            Wait(250)
        end
        if Thieves[id] then clearThief(id) end
    end)
end

RegisterNetEvent('cs_drugselling:client:snatchGone', function(id)
    if Thieves[id] then
        CS.notify('error', 'Too late. He already stashed your product.')
        clearThief(id, true)
    end
end)

-- the buyer's reaction from the server: buy (hand-off), refuse, fight or snatch
local function react(ped, r, drug)
    if r.result == 'snatch' then snatch(ped, r) return 'snatch' end
    if r.result == 'fight' then fight(ped, r) return 'fight' end
    if r.result == 'refuse' then refuse(ped, r) return 'refuse' end
    handoff(ped, drug)
    return 'buy'
end

---------------------------------------------------------------------------
-- buyers
---------------------------------------------------------------------------
local function sendAway(ped, scared)
    if not ped or not DoesEntityExist(ped) then return end
    SetBlockingOfNonTemporaryEvents(ped, false)
    if scared then
        TaskSmartFleePed(ped, PlayerPedId(), 80.0, -1, false, false)
    else
        TaskWanderStandard(ped, 10.0, 10)
    end
    SetTimeout(15000, function() if DoesEntityExist(ped) then DeleteEntity(ped) end end)
end

local function spawnBuyer()
    local me = PlayerPedId()
    local hash = joaat(Config.pedlist[math.random(#Config.pedlist)])
    if not CS.model(hash, 5000) then return end
    for _ = 1, 6 do
        local o = Config.Offsets[math.random(#Config.Offsets)]
        local c = GetOffsetFromEntityInWorldCoords(me, o.x, o.y, (o.z or 0.0))
        local found, z = GetGroundZFor_3dCoord(c.x, c.y, c.z + 2.0, false)
        if found then
            local ped = CreatePed(4, hash, c.x, c.y, z, 0.0, true, false)
            SetModelAsNoLongerNeeded(hash)
            SetEntityAsMissionEntity(ped, true, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            PlaceObjectOnGroundProperly(ped)
            CS.OwnPeds[ped] = true
            return ped
        end
    end
    SetModelAsNoLongerNeeded(hash)
end

local function stop(msg, kind)
    if not Selling then return end
    local buyer = Selling.buyer
    Selling = nil
    lib.callback('cs_drugselling:street:stop', false, function() end)
    if buyer then sendAway(buyer) end
    if msg then CS.notify(kind or 'inform', msg) end
end

local function stillOk()
    local me = PlayerPedId()
    if not Selling then return false end
    if IsPedInAnyVehicle(me, false) then stop('You got in a vehicle. Stopped selling.') return false end
    if IsEntityDead(me) or (Config.IsDowned and Config.IsDowned()) then stop() return false end
    if #(GetEntityCoords(me) - Selling.origin) > Selling.maxDistance then stop('You walked off your spot. Stopped selling.') return false end
    return true
end

-- one buyer: spawn, walk up, buy
local function nextBuyer()
    local me = PlayerPedId()
    local ped = spawnBuyer()
    if not ped then return true end
    Selling.buyer = ped
    TaskGoToEntity(ped, me, -1, 1.2, 1.3, 1073741824, 0)
    local start = GetGameTimer()
    while Selling and DoesEntityExist(ped) do
        if not stillOk() then return false end
        if #(GetEntityCoords(ped) - GetEntityCoords(me)) < 1.6 then
            ClearPedTasks(ped)
            TaskTurnPedToFaceEntity(ped, me, -1)
            local ok, r, ended = lib.callback.await('cs_drugselling:street:sell', false, CS.witnesses(), NetworkGetNetworkIdFromEntity(ped))
            Selling.buyer = nil
            if not ok then
                sendAway(ped)
                if ended then stop(r, 'error') return false end
                CS.notify('error', r)
                return true
            end
            local how = react(ped, r, r.item)
            if how == 'snatch' then stop() return false end
            if r.interval then Selling.interval = r.interval end
            if how == 'fight' then return true end
            if how == 'refuse' then sendAway(ped) return true end
            if not Selling then return false end
            afterSale(r)
            sendAway(ped, r.alert)
            if not r.left then stop("You're out of product. Stopped selling.") return false end
            return true
        end
        if GetGameTimer() - start > Selling.timeout * 1000 then
            CS.notify('inform', 'Buyer got spooked and ran away!')
            Selling.buyer = nil
            sendAway(ped, true)
            return true
        end
        Wait(200)
    end
    return Selling ~= nil
end

local function run()
    CreateThread(function()
        -- the call (original phone animation)
        local me = PlayerPedId()
        local phone
        if CS.dict('anim@heists@heist_safehouse_intro@phone', 3000) and CS.model(`prop_amb_phone`, 3000) then
            phone = CreateObject(`prop_amb_phone`, 0.0, 0.0, 0.0, true, true, true)
            AttachEntityToEntity(phone, me, GetPedBoneIndex(me, 57005), 0.15, 0.07, -0.03, -275.0, 75.0, 0.0, true, true, false, true, 1, true)
            TaskPlayAnim(me, 'anim@heists@heist_safehouse_intro@phone', 'phone_intro', 8.0, 8.0, -1, 50, 0, false, false, false)
        end
        Wait(S.phoneCall or 5000)
        if phone then DeleteEntity(phone) end
        ClearPedTasks(me)
        while Selling do
            if not stillOk() then break end
            if not nextBuyer() then break end
            if not Selling then break end
            local iv = Selling.interval
            local wait = math.random(iv.min, math.max(iv.min, iv.max)) * 1000
            local t0 = GetGameTimer()
            while Selling and GetGameTimer() - t0 < wait do
                if not stillOk() then break end
                Wait(500)
            end
        end
    end)
end

local function start(drug)
    local ok, r = lib.callback.await('cs_drugselling:street:start', false, drug)
    if not ok then return CS.notify('error', r) end
    Selling = { drug = drug, origin = GetEntityCoords(PlayerPedId()), interval = r.interval, timeout = r.timeout or 30, maxDistance = r.maxDistance or 30.0 }
    CS.notify('success', 'You started drug selling!')
    run()
end

---------------------------------------------------------------------------
-- the menu (pick what you sell)
---------------------------------------------------------------------------
local function drugMenu(onPick, title)
    local data, err = lib.callback.await('cs_drugselling:street:menu', false)
    if not data then return CS.notify('error', err) end
    local opts = {}
    if data.turf then
        opts[#opts + 1] = { title = data.turf.mine and ('Your turf: %s'):format(data.zone) or ('%s turf'):format(data.turf.owner), readOnly = true, icon = 'flag',
            description = data.turf.mine and ('+%d%% on every sale here'):format(data.turf.bonus) or ('They take %d%% of every sale here'):format(data.turf.cut) }
    end
    for _, d in ipairs(data.drugs) do
        opts[#opts + 1] = { title = d.label, icon = d.image, image = d.image, description = ('x%d on you · %s - %s each'):format(d.count, CS.money(d.min), CS.money(d.max)),
            onSelect = function() onPick(d.name) end }
    end
    if #data.drugs > 1 then
        opts[#opts + 1] = { title = 'Sell whatever they want', icon = 'shuffle', description = 'Each buyer picks from what you have', onSelect = function() onPick('*') end }
    end
    lib.registerContext({ id = 'cs_selldrugs', title = title or ('Sell drugs · %s (+%d%%)'):format(data.level, data.percent), options = opts })
    lib.showContext('cs_selldrugs')
end

-- staff ended the session from the Boss Panel
RegisterNetEvent('cs_drugselling:client:stopSelling', function() stop('The block is too hot. You stopped selling.', 'warning') end)

-- the Street app on the burner
function CS.streetApp(act, drug)
    if act == 'start' then return start(drug) end
    if act == 'stop' then return stop('You stopped selling.') end
    local data, err = lib.callback.await('cs_drugselling:street:menu', false)
    return { selling = Selling ~= nil, menu = data or nil, err = err }
end

local function command()
    if Selling then return stop('You stopped selling.') end
    if IsPedInAnyVehicle(PlayerPedId(), false) then return CS.notify('error', 'You cannot sell drugs from a vehicle!') end
    drugMenu(start)
end
for _, name in ipairs(S.commands or { 'selldrug' }) do RegisterCommand(name, command, false) end

local function sendAwayLocal(ped)
    if not DoesEntityExist(ped) then return end
    SetBlockingOfNonTemporaryEvents(ped, false)
    TaskWanderStandard(ped, 10.0, 10)
end

---------------------------------------------------------------------------
-- walk up to a local (third eye) -> pick -> he buys
---------------------------------------------------------------------------
-- always registered; the Boss Panel toggle (Street.approach.enabled) is checked live
do
    target:addGlobalPed({ {
        name = 'cs_street_sell', icon = 'fas fa-cannabis', label = S.approach.label, distance = 2.0,
        canInteract = function(entity)
            if not (S.approach and S.approach.enabled) then return false end
            if Selling or Sold[entity] or CS.OwnPeds[entity] then return false end
            if IsPedAPlayer(entity) or IsPedDeadOrDying(entity, true) or IsPedInAnyVehicle(entity, false) or not IsPedHuman(entity) then return false end
            local t = GetPedType(entity)
            return t ~= 6 and t ~= 27 and t ~= 29 and not IsPedInAnyVehicle(PlayerPedId(), false)
        end,
        onSelect = function(data)
            local ped = data.entity
            drugMenu(function(drug)
                if not DoesEntityExist(ped) or not NetworkGetEntityIsNetworked(ped) then return CS.notify('error', 'They walked off.') end
                ClearPedTasks(ped)
                SetBlockingOfNonTemporaryEvents(ped, true)
                TaskTurnPedToFaceEntity(ped, PlayerPedId(), -1)
                local ok, r = lib.callback.await('cs_drugselling:street:approach', false, NetworkGetNetworkIdFromEntity(ped), drug, CS.witnesses())
                Sold[ped] = true
                if not ok then CS.notify('error', r) sendAwayLocal(ped) return end
                local how = react(ped, r, r.item)
                if how == 'fight' or how == 'snatch' then return end
                if how == 'refuse' then sendAwayLocal(ped) return end
                afterSale(r)
                SetBlockingOfNonTemporaryEvents(ped, false)
                if r.alert then TaskSmartFleePed(ped, PlayerPedId(), 60.0, -1, false, false) else TaskWanderStandard(ped, 10.0, 10) end
            end)
        end,
    } })
end

function CS.isSelling() return Selling ~= nil end

AddEventHandler('onResourceStop', function(res)
    if res ~= CS.res then return end
    if Selling and Selling.buyer and DoesEntityExist(Selling.buyer) then DeleteEntity(Selling.buyer) end
    for _, ped in ipairs(Fighters) do if DoesEntityExist(ped) then DeleteEntity(ped) end end
    for id in pairs(Thieves) do clearThief(id) end
    Selling = nil
end)
