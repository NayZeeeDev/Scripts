-- Fence network: custom peds, face-to-face conversations, Jessy P's drop box,
-- BH Jeffy's garage pickup + the driver's courier run, NaySung burner phone.
local target = exports.ox_target
local D = Config.FencePedDefaults
local B = Config.Bags
local DP = Config.DyePack

local Peds, Props, Points = {}, {}, {}
local GarageZone, Courier = nil, {}
local PickupState = nil

local function line(f, key, fallback)
    local l = f.lines and f.lines[key]
    if type(l) == 'table' and #l > 0 then return l[math.random(#l)] end
    return fallback or ''
end
local function spotOf(f) return f.mode == 'dropbox' and f.dropbox.coords or f.coords end


---------------------------------------------------------------------------
-- conversation camera
---------------------------------------------------------------------------
local Talk = nil    -- { id, cam, ped, data, netId, handler }

local function startCam(ped)
    if not ped or not DoesEntityExist(ped) then return end
    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
    local fwd = GetEntityForwardVector(ped)
    local right = vec3(fwd.y, -fwd.x, 0.0)
    local pos = head + fwd * 0.95 + right * 0.28 + vec3(0.0, 0.0, 0.02)
    local cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', pos.x, pos.y, pos.z, 0.0, 0.0, 0.0, 38.0, false, 0)
    PointCamAtCoord(cam, head.x, head.y, head.z - 0.04)
    SetCamUseShallowDofMode(cam, true)
    SetCamNearDof(cam, 0.6)
    SetCamFarDof(cam, 3.5)
    SetCamDofStrength(cam, 0.9)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, 650, true, true)
    return cam
end

local function stopCam(cam)
    if not cam then return end
    RenderScriptCams(false, true, 550, true, true)
    SetTimeout(600, function() if DoesCamExist(cam) then DestroyCam(cam, false) end end)
end

local function speak(ped)
    if ped and DoesEntityExist(ped) and CS.dict('mp_facial', 1500) then PlayFacialAnim(ped, 'mic_chatter', 'mp_facial') end
end

-- voice clip for a line: html/voices/<fence>/<joaat of the config line>.mp3 (made by tools/fish-voices.js)
local VO = Config.Voices or {}
local function voiceFor(id, text)
    local f = Config.Fences[id]
    if not VO.enabled or not f.voice or not f.voice.id or f.voice.id == '' or not f.lines or not text then return end
    local best
    for _, list in pairs(f.lines) do
        for _, l in ipairs(list) do
            if #l > 0 and text:find(l, 1, true) and (not best or #l > #best) then best = l end
        end
    end
    if best then return ('voices/%s/%08x.mp3'):format(id, GetHashKey(best) & 0xFFFFFFFF) end
end

local function say(text, options)
    if not Talk then return end
    local f = Config.Fences[Talk.id]
    speak(Talk.ped)
    SendNUIMessage({ action = 'dialog', data = { eyebrow = f.place or 'Fence', name = f.label, text = text, options = options,
        voice = voiceFor(Talk.id, text), volume = VO.volume or 0.85 } })
end

local function endTalk()
    if not Talk then return end
    local t = Talk
    Talk = nil
    if t.ped and DoesEntityExist(t.ped) then     -- back to his spot and idle
        if t.heading then SetEntityHeading(t.ped, t.heading) end
        CS.pedIdle(t.ped, Config.Fences[t.id])
    end
    SendNUIMessage({ action = 'dialogClose' })
    SetNuiFocus(false, false)
    stopCam(t.cam)
end

local function sayAndLeave(text)
    say(text, { { id = 'leave', label = 'Leave' } })
end

local function nearbyTrunk(f)
    local veh = CS.vehicleNear(vec3(spotOf(f).x, spotOf(f).y, spotOf(f).z), B.trunk.sellRange)
    if veh and not B.trunk.blockedClasses[GetVehicleClass(veh)] then return veh end
end

---------------------------------------------------------------------------
-- conversation flow
---------------------------------------------------------------------------
local menu   -- forward

local function doDeal(from, useDisarm)
    local t = Talk
    local f = Config.Fences[t.id]
    local cb = f.mode == 'dropbox' and 'cs_drugselling:fence:deposit' or 'cs_drugselling:fence:sell'
    if f.mode == 'direct' and from == 'person' then CS.handoff(t.ped) end
    local ok, msg, r = lib.callback.await(cb, false, t.id, from, from == 'trunk' and t.netId or nil, useDisarm, CS.witnesses())
    if not Talk then return end
    if not ok then
        if r and (r.cut or 0) > 0 then return sayAndLeave(line(f, 'cut', msg)) end
        return sayAndLeave(msg or line(f, 'bye'))
    end
    local filled = r.filled and #r.filled > 0
    local text = filled and line(f, 'request', line(f, 'done', 'Pleasure.')) or line(f, 'done', 'Pleasure.')
    local money = r.total + (r.bonus or 0)
    if f.mode == 'direct' then text = ('%s  (%s dirty money%s)'):format(text, CS.money(money), (r.bonus or 0) > 0 and ', order bonus included' or '') end
    if r.note then text = text .. '  ' .. r.note end
    PlaySoundFrontend(-1, 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET', true)
    if r.alert then CS.notify('warning', 'Somebody saw that. The police are on the way.', 'Police', 'tower-broadcast') end
    sayAndLeave(text)
end

local function doLaunder()
    local t = Talk
    local f = Config.Fences[t.id]
    local L = t.data.launder
    if not L then return menu() end
    if (L.dirty or 0) < (L.min or 1) then return sayAndLeave(('You need at least %s dirty to wash.'):format(CS.money(L.min or 1))) end
    SendNUIMessage({ action = 'dialogClose' })
    SetNuiFocus(false, false)
    local input = lib.inputDialog(('Wash dirty money (%d%% cut)'):format(math.floor(L.cut * 100 + 0.5)), {
        { type = 'number', label = ('Amount (you have %s)'):format(CS.money(L.dirty)), default = math.min(L.dirty, L.max or L.dirty),
          min = L.min or 1, max = math.min(L.dirty, L.max or L.dirty), required = true },
    })
    if not Talk then return end
    SetNuiFocus(true, true)
    if not input or not input[1] then return menu(line(f, 'cancel', 'Changed your mind?')) end
    CS.handoff(t.ped)
    local ok, msg, r = lib.callback.await('cs_drugselling:fence:launder', false, t.id, input[1], CS.witnesses())
    if not Talk then return end
    if not ok then return sayAndLeave(msg) end
    if r.alert then CS.notify('warning', 'Somebody saw that. The police are on the way.', 'Police', 'tower-broadcast') end
    sayAndLeave(('%s  (%s back clean in %d pieces)'):format(line(f, 'launder', 'I got you.'), CS.money(r.clean), r.installments))
end

-- credit: take a front / pay it back
local function doFront(index)
    local t = Talk
    local f = Config.Fences[t.id]
    local ok, msg = lib.callback.await('cs_drugselling:credit:take', false, t.id, index)
    if not Talk then return end
    if not ok then return sayAndLeave(msg) end
    CS.notify('success', msg)
    sayAndLeave(line(f, 'front', "Take it. Bring my money back."))
end

local function doPay()
    local t = Talk
    local f = Config.Fences[t.id]
    local c = t.data.credit
    if not c or not c.owes then return menu() end
    local amount = c.owes
    if (c.dirty or 0) < c.owes then
        SendNUIMessage({ action = 'dialogClose' })
        SetNuiFocus(false, false)
        local input = lib.inputDialog(('You owe %s'):format(CS.money(c.owes)), {
            { type = 'number', label = ('Pay how much? (you have %s dirty)'):format(CS.money(c.dirty or 0)), default = c.dirty or 0, min = 1, max = c.owes, required = true },
        })
        if not Talk then return end
        SetNuiFocus(true, true)
        if not input or not input[1] then return menu() end
        amount = input[1]
    end
    local ok, msg, r = lib.callback.await('cs_drugselling:credit:pay', false, t.id, amount)
    if not Talk then return end
    if not ok then return sayAndLeave(msg) end
    PlaySoundFrontend(-1, 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET', true)
    CS.notify('success', msg)
    if r and r.owes == 0 then
        if t.data.refuse then return sayAndLeave(line(f, 'paid', 'We square.')) end
        t.data.credit = nil
        return menu(line(f, 'paid', 'We square.'))
    end
    t.data.credit.owes = r and r.owes or c.owes
    sayAndLeave(msg)
end

local function disarmThenDeal(from)
    local time = lib.callback.await('cs_drugselling:fence:startDisarm', false)
    if not time or not Talk then return end
    SendNUIMessage({ action = 'dialogClose' })
    SetNuiFocus(false, false)
    RenderScriptCams(false, true, 400, true, true)
    local done = lib.progressBar({ duration = time, label = 'Disarming dye packs', canCancel = true,
        disable = { move = true, car = true, combat = true }, anim = { dict = 'mini@repair', clip = 'fixing_a_ped' } })
    if not Talk then return end
    RenderScriptCams(true, true, 400, true, true)
    SetNuiFocus(true, true)
    if not done then return sayAndLeave(line(Config.Fences[Talk.id], 'cancel', 'Changed your mind? Whatever.')) end
    doDeal(from, true)
end

local function offerDeal(from)
    local t = Talk
    local f = Config.Fences[t.id]
    local q = t.data[from]
    if not q then return menu() end
    if (q.cut or 0) > 0 and q.sold == 0 then
        return say(line(f, 'cut', 'That product is cut. Not interested.'), { { id = 'back', label = 'Back' }, { id = 'leave', label = 'Leave' } })
    end
    if q.marked and not q.hasJammer then
        local opts = {}
        if t.data.canDisarm then opts[#opts + 1] = { id = 'disarm:' .. from, label = 'I\'ll disarm the dye packs myself', note = 'risky' } end
        if t.data.noJammer == 'ruin' then
            opts[#opts + 1] = { id = 'deal:' .. from, label = 'Take it anyway', note = 'the hot bills get ruined', danger = true }
        elseif q.kept < q.bags then
            opts[#opts + 1] = { id = 'deal:' .. from, label = ('Just take the clean bags (%d)'):format(q.bags - q.kept), money = CS.money(q.total) }
        end
        opts[#opts + 1] = { id = 'back', label = 'Never mind' }
        return say(line(f, 'hot', 'Those bills are hot.'), opts)
    end
    doDeal(from, false)
end

menu = function(text)
    local t = Talk
    local f = Config.Fences[t.id]
    local d = t.data
    local opts = {}
    if d.refuse then       -- late on a front: he only wants his money
        local c = d.credit or {}
        return say(line(f, 'owe', 'You owe me. Pay first.'), {
            { id = 'pay', label = ('Pay what I owe'), money = CS.money(c.owes or 0), note = (c.dirty or 0) < (c.owes or 0) and ('you have %s dirty'):format(CS.money(c.dirty or 0)) or nil },
            { id = 'leave', label = 'Later.' } })
    end
    if d.cooldown and d.cooldown > 0 then
        return sayAndLeave(('%s  (%ds)'):format(line(f, 'cooldown', 'Give it a minute.'), d.cooldown))
    end
    if d.person then
        local note = (d.person.cut or 0) > 0 and 'cut product' or d.person.marked and not d.person.hasJammer and 'hot bills' or nil
        opts[#opts + 1] = { id = 'person', label = f.mode == 'dropbox' and 'Drop my bag in the box' or 'Sell the bag on my back',
            money = CS.money(d.person.total), note = note }
    end
    if d.trunk then
        opts[#opts + 1] = { id = 'trunk', label = f.mode == 'dropbox' and ('Unload my trunk into the box (%d)'):format(d.trunk.bags) or ('Sell what\'s in my trunk (%d bags)'):format(d.trunk.bags),
            money = CS.money(d.trunk.total), note = d.trunk.marked and not d.trunk.hasJammer and 'hot bills' or nil }
    end
    if (tonumber(d.collect) or 0) > 0 then opts[#opts + 1] = { id = 'collect', label = 'Pick up my money', money = CS.money(d.collect) } end
    if d.canLaunder and d.launder then
        opts[#opts + 1] = { id = 'launder', label = 'Wash some dirty money', note = ('%d%% cut, back in %d pieces'):format(math.floor(d.launder.cut * 100 + 0.5), d.launder.installments) }
    end
    local c = d.credit
    if c and c.owes then
        opts[#opts + 1] = { id = 'pay', label = 'Pay what I owe', money = CS.money(c.owes), note = ('%d min left'):format(math.max(0, math.ceil(c.due / 60))) }
    elseif c and c.offers then
        for _, o in ipairs(c.offers) do
            opts[#opts + 1] = { id = 'front:' .. o.index, label = ('Front me %d %s'):format(o.qty, o.label), money = CS.money(o.owed), note = ('pay back in %d min'):format(o.minutes) }
        end
    end
    if d.canDrop then opts[#opts + 1] = { id = 'drop', label = 'Can I leave it at a drop next time?' } end
    opts[#opts + 1] = { id = 'rates', label = 'What are you buying?' }
    if d.required then
        if d.pickup then
            opts[#opts + 1] = { id = 'garage', label = 'Where\'s your garage again?' }
        elseif d.deals >= d.required then
            opts[#opts + 1] = { id = 'pickup', label = ('Can %s grab bags from your garage?'):format(f.pickup.courier.label) }
        end
    end
    if d.requests and #d.requests > 0 then
        local r = d.requests[1]
        opts[#opts + 1] = { id = 'order', label = ('About that order: %d %s'):format(r.qty - r.done, r.itemLabel), note = ('%.1fx, %d min left'):format(r.mult, math.ceil(r.left / 60)) }
    end
    opts[#opts + 1] = { id = 'leave', label = 'Nothing. Later.' }
    local greet = text or ((d.person or d.trunk) and line(f, 'greet') or line(f, 'noBag', line(f, 'greet')))
    say(greet, opts)
end

local handlers = {}
handlers.person = function() offerDeal('person') end
handlers.launder = function() doLaunder() end
handlers.front = function(arg) doFront(tonumber(arg)) end
handlers.pay = function() doPay() end
handlers.drop = function()
    local f = Config.Fences[Talk.id]
    sayAndLeave(line(f, 'drop', 'Text me for a drop spot.') .. '  (Text him "Got a drop spot?" on the burner.)')
end
handlers.order = function()
    local t = Talk
    local r = t.data.requests[1]
    say(('%s  %d %s, %.1fx. You got %d min.'):format(line(Config.Fences[t.id], 'greet'), r.qty - r.done, r.itemLabel, r.mult, math.ceil(r.left / 60)),
        { { id = 'back', label = 'Back' }, { id = 'leave', label = 'Leave' } })
end
handlers.trunk = function() offerDeal('trunk') end
handlers.back = function() menu(line(Config.Fences[Talk.id], 'greet')) end
handlers.leave = function()
    local f = Config.Fences[Talk.id]
    local bye = line(f, 'bye', 'Later.')
    local voice = voiceFor(Talk.id, bye)
    speak(Talk.ped)
    SendNUIMessage({ action = 'dialog', data = { eyebrow = f.place, name = f.label, text = bye, options = {}, voice = voice, volume = VO.volume or 0.85 } })
    SetTimeout(voice and 2600 or 1400, endTalk)
end
handlers.rates = function()
    local t = Talk
    local f = Config.Fences[t.id]
    local r = t.data.rates
    local opener = t.data.wants and line(f, 'want_' .. t.data.wants) or ''
    if opener == '' then opener = line(f, 'rates') end
    local text = ('%s  Narcotics: %s. Jewelry: %s. Marked bills: %s.'):format(opener, r.narcotics, r.jewelry, r.marked)
    if t.data.rep then text = text .. ('  You\'re %s with me.'):format(t.data.rep) end
    if t.data.required and t.data.deals < t.data.required then
        text = text .. ('  Get to %s and %s picks up from you.'):format(t.data.requiredName or 'Trusted', f.pickup.courier.label)
    end
    say(text, { { id = 'back', label = 'Back' }, { id = 'leave', label = 'Leave' } })
end
handlers.collect = function()
    local ok, msg = lib.callback.await('cs_drugselling:fence:collect', false, Talk.id)
    if not Talk then return end
    if ok then PlaySoundFrontend(-1, 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET', true) end
    sayAndLeave(ok and (msg .. ' ' .. line(Config.Fences[Talk.id], 'done')) or msg)
end
handlers.pickup = function()
    local ok, msg, garage = lib.callback.await('cs_drugselling:pickup:request', false)
    if not Talk then return end
    if ok and garage then SetNewWaypoint(garage.x, garage.y) end
    sayAndLeave(ok and line(Config.Fences[Talk.id], 'pickup', 'Garage is marked on your GPS. Leave the bags, then text me.') or msg)
end
handlers.garage = function()
    local f = Config.Fences[Talk.id]
    local g = f.pickup.garage.coords
    SetNewWaypoint(g.x, g.y)
    sayAndLeave(line(f, 'garage', 'Marked it for you. Leave the bags and text me.'))
end

RegisterNUICallback('dialogPick', function(data, cb)
    cb(1)
    if not Talk or type(data.id) ~= 'string' then return end
    local kind, arg = data.id:match('^(%w+):?(%w*)$')
    CreateThread(function()
        if kind == 'disarm' then return disarmThenDeal(arg) end
        if kind == 'deal' then return doDeal(arg, false) end
        if handlers[kind] then handlers[kind](arg) end
    end)
end)

RegisterNUICallback('dialogClose', function(_, cb)
    cb(1)
    if Talk then handlers.leave() end
end)

local function talkTo(id)
    if Talk or LocalPlayer.state.invBusy then return end
    local f = Config.Fences[id]
    local veh = nearbyTrunk(f)
    local netId = veh and NetworkGetNetworkIdFromEntity(veh) or nil
    local data = lib.callback.await('cs_drugselling:fence:talk', false, id, netId)
    if not data then return end
    if data.blocked then return CS.notify('error', data.blocked) end
    if data.offline then return CS.notify('error', 'Nobody is here right now.') end
    if data.required then PickupState = data.pickup end
    Talk = { id = id, ped = Peds[id], data = data, netId = netId }
    local ped = Peds[id]
    if ped and DoesEntityExist(ped) then
        -- drop the idle scenario and square the dealer up to you, so the camera gets his face, not his profile
        Talk.heading = GetEntityHeading(ped)
        ClearPedTasksImmediately(ped)
        local d = GetEntityCoords(PlayerPedId()) - GetEntityCoords(ped)
        SetEntityHeading(ped, GetHeadingFromVector_2d(d.x, d.y))
        TaskTurnPedToFaceEntity(PlayerPedId(), ped, 1000)
        Wait(60)     -- let the pose settle before reading the head bone
        if not Talk then return end
    end
    Talk.cam = startCam(ped)
    SetNuiFocus(true, true)
    local ok, err = pcall(menu)
    if not ok then      -- never leave the player stuck behind an invisible camera
        print(('^1[nayzeee-drugselling] conversation with %s failed: %s^0'):format(id, err))
        endTalk()
        return
    end
    CreateThread(function()
        while Talk do
            HideHudAndRadarThisFrame()
            SetUseHiDof()
            SetEntityLocallyInvisible(PlayerPedId())
            Wait(0)
        end
    end)
end

---------------------------------------------------------------------------
-- fence peds + drop box
---------------------------------------------------------------------------
local function offline(id)
    local t = (GlobalState.csFenceOffline or {})[id]
    return t ~= nil and t > GetCloudTimeAsInt()
end

local function spawnFence(id)
    local f = Config.Fences[id]
    if Peds[id] and DoesEntityExist(Peds[id]) then return end
    if offline(id) or not f.enabled then return end
    local ped = CS.spawnPed(f, f.coords)
    if not ped then return end
    Peds[id] = ped
    target:addLocalEntity(ped, { {
        name = 'cs_fence_talk', icon = 'fas fa-comments', label = ('Talk to %s'):format(f.label), distance = D.interactDistance,
        canInteract = function() return not Talk end,
        onSelect = function() talkTo(id) end,
    } })
    if f.mode == 'dropbox' and CS.model(f.dropbox.model, 3000) then
        local d = f.dropbox.coords
        local obj = CreateObject(f.dropbox.model, d.x, d.y, CS.groundZ(d), false, false, false)
        SetEntityHeading(obj, d.w)
        PlaceObjectOnGroundProperly(obj)
        FreezeEntityPosition(obj, true)
        SetModelAsNoLongerNeeded(f.dropbox.model)
        Props[id] = obj
        target:addLocalEntity(obj, { {
            name = 'cs_dropbox_use', icon = 'fas fa-box-archive', label = 'Drop box', distance = D.interactDistance,
            canInteract = function() return not Talk end,
            onSelect = function() talkTo(id) end,
        } })
    end
end

local function despawnFence(id)
    for _, list in ipairs({ Peds, Props }) do
        local e = list[id]
        if e then
            if DoesEntityExist(e) then target:removeLocalEntity(e); CS.deletePed(e) end
            list[id] = nil
        end
    end
end

---------------------------------------------------------------------------
-- burner phone (NaySung)
---------------------------------------------------------------------------
local Phone = { open = false, prop = nil, pins = {}, prefs = {}, torch = false }
local Call = nil       -- { state, number, label } while a player call is ringing or going

local function phoneProp(on)
    local ped = PlayerPedId()
    if on then
        if CS.dict('cellphone@', 2000) then TaskPlayAnim(ped, 'cellphone@', 'cellphone_text_read_base', 3.0, 3.0, -1, 49, 0, false, false, false) end
        if CS.model(`prop_npc_phone_02`, 2000) then
            Phone.prop = CreateObject(`prop_npc_phone_02`, 0.0, 0.0, 0.0, true, true, false)
            AttachEntityToEntity(Phone.prop, ped, GetPedBoneIndex(ped, 28422), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
            SetModelAsNoLongerNeeded(`prop_npc_phone_02`)
        end
    else
        StopAnimTask(ped, 'cellphone@', 'cellphone_text_read_base', 2.0)
        if Phone.prop and DoesEntityExist(Phone.prop) then DeleteEntity(Phone.prop) end
        Phone.prop = nil
    end
end

local function closePhone()
    if not Phone.open then return end
    Phone.open = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'phoneClose' })
    phoneProp(false)
    lib.callback('cs_drugselling:phone:close', false, function() end)
end

local function openPhone(slot)
    if Phone.open or Talk then return end
    if Config.Burner.requireItem and exports.ox_inventory:Search('count', Config.Burner.item) < 1 then
        return CS.notify('error', 'You need a burner phone.')
    end
    local data, err = lib.callback.await('cs_drugselling:phone:open', false, slot)
    if not data then return CS.notify('error', err or 'The phone will not turn on.') end
    Phone.open = true
    Phone.prefs = data.evidence and Phone.prefs or (data.data and data.data.settings or {})
    data.torch, data.call = Phone.torch, not data.evidence and Call or nil
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(false)
    SendNUIMessage({ action = 'phone', data = data })
    SendNUIMessage({ action = 'pickupState', data = PickupState })
    phoneProp(true)
end

RegisterCommand(Config.Burner.command, function() openPhone() end, false)
local function useBurner(_, slot) openPhone(slot and slot.slot or nil) end
exports('useBurner', useBurner)
AddEventHandler('__cfx_export_CS-Drugselling_useBurner', function(setCB) setCB(useBurner) end)   -- items.lua still on the old name

RegisterNUICallback('phoneClose', function(_, cb) cb(1) closePhone() end)
RegisterNUICallback('phoneThread', function(data, cb)
    local res = lib.callback.await('cs_drugselling:phone:thread', false, data.id) or { messages = {}, info = {} }
    if res.info and res.info.required then PickupState = res.info.pickup end
    cb(res)
end)
RegisterNUICallback('phoneAction', function(data, cb)
    local ok, extra = lib.callback.await('cs_drugselling:phone:action', false, data.id, data.action)
    if ok and data.action == 'location' and extra then
        SetNewWaypoint(extra.x, extra.y)
        Phone.pins[data.id] = { x = extra.x, y = extra.y, label = Config.Fences[data.id].label }     -- stays on the Maps app until you leave the server
    end
    if ok and data.action == 'drop' and type(extra) == 'table' then CS.makeDrop(data.id, extra) end
    cb(ok and 1 or 0)
end)
RegisterNUICallback('phoneTab', function(data, cb)
    local name = ({ jobs = 'phone:jobs', rep = 'phone:rep', ledger = 'phone:ledger', contacts = 'phone:contacts', levels = 'phone:levels' })[data.tab]
    if not name then return cb(false) end
    cb(lib.callback.await('cs_drugselling:' .. name, false) or {})
end)
RegisterNUICallback('phoneBurn', function(_, cb)
    cb(1)
    closePhone()
    local done = lib.progressBar({ duration = Config.Burner.burnTime, label = 'Snapping the SIM', canCancel = true,
        disable = { move = false, car = false, combat = true }, anim = { dict = 'mp_arresting', clip = 'a_uncuff' } })
    if not done then return end
    lib.callback('cs_drugselling:phone:open', false, function(data)
        if not data or data.evidence then return CS.notify('error', 'That is not your phone.') end
        local ok, msg = lib.callback.await('cs_drugselling:phone:burn', false)
        CS.notify(ok and 'success' or 'error', msg)
    end)
end)
RegisterNUICallback('turfCollect', function(_, cb)
    local ok, msg, turf = lib.callback.await('cs_drugselling:turf:collect', false)
    if ok then PlaySoundFrontend(-1, 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET', true) end
    cb({ ok = ok, msg = msg, turf = turf })
end)
RegisterNUICallback('jobWaypoint', function(data, cb)
    if tonumber(data.x) and tonumber(data.y) then SetNewWaypoint(data.x + 0.0, data.y + 0.0) end
    cb(1)
end)

---------------------------------------------------------------------------
-- the phone's own apps: one relay with a list of what it may call
---------------------------------------------------------------------------
local PhoneFns = { save = 1, send = 1, clear = 1, call = 1, answer = 1, hangup = 1, dial = 1, market = 1 }
RegisterNUICallback('phoneCall', function(d, cb)
    if not Phone.open or not PhoneFns[d.fn] then return cb({ ok = false }) end
    local a = d.args or {}
    local r1, r2 = lib.callback.await('cs_drugselling:phone:' .. d.fn, false, a[1], a[2])
    if d.fn == 'save' and a[1] == 'settings' and r1 then Phone.prefs = a[2] end
    if d.fn == 'call' and r1 then Call = { state = 'outgoing', number = tostring(a[1]) } end
    if d.fn == 'dial' and r1 and r2 then r2.voice, r2.volume = voiceFor(a[1], r2.line), VO.volume or 0.85 end
    cb({ ok = r1 ~= false and r1 ~= nil, a = r1, b = r2 })
end)

RegisterNUICallback('phoneLocation', function(d, cb)
    local c = GetEntityCoords(PlayerPedId())
    local ok, msg = lib.callback.await('cs_drugselling:phone:sendLocation', false, d.number, GetStreetNameFromHashKey(GetStreetNameAtCoord(c.x, c.y, c.z)))
    cb({ ok = ok, b = msg })
end)

local WEATHER = {}      -- [hash] = label
for name, label in pairs({ EXTRASUNNY = 'Sunny', CLEAR = 'Clear', NEUTRAL = 'Clear', SMOG = 'Smog', FOGGY = 'Fog', OVERCAST = 'Overcast', CLOUDS = 'Cloudy', CLEARING = 'Clearing', RAIN = 'Rain',
    THUNDER = 'Storm', SNOW = 'Snow', BLIZZARD = 'Blizzard', SNOWLIGHT = 'Light snow', XMAS = 'Snow', HALLOWEEN = 'Dark' }) do WEATHER[joaat(name) & 0xFFFFFFFF] = label end
RegisterNUICallback('phoneInfo', function(_, cb)
    local c = GetEntityCoords(PlayerPedId())
    cb({ hour = GetClockHours(), minute = GetClockMinutes(), weather = WEATHER[GetPrevWeatherTypeHashName() & 0xFFFFFFFF] or 'Clear', area = GetLabelText(GetNameOfZone(c.x, c.y, c.z)),
        street = GetStreetNameFromHashKey(GetStreetNameAtCoord(c.x, c.y, c.z)) })
end)

RegisterNUICallback('phoneMap', function(_, cb)
    local c = GetEntityCoords(PlayerPedId())
    local pins = {}
    for _, p in pairs(Phone.pins) do pins[#pins + 1] = p end
    cb({ cal = Config.Map, me = { x = c.x, y = c.y, h = GetEntityHeading(PlayerPedId()) }, zones = Config.Street.zoneBlips and GlobalState.csZones or {}, pins = pins })
end)

RegisterNUICallback('phoneStreet', function(d, cb)
    if d.act == 'menu' then return cb(CS.streetApp('menu') or {}) end
    cb(1)
    if d.act == 'start' or d.act == 'stop' then
        closePhone()
        CreateThread(function() CS.streetApp(d.act, d.drug) end)
    end
end)

RegisterNUICallback('phoneCopy', function(d, cb) cb(1) lib.setClipboard(tostring(d.text or ''):sub(1, 1200)) end)

-- torch: a light from the player's chest, stays on after the phone goes away
RegisterNUICallback('phoneTorch', function(d, cb)
    cb(1)
    local was = Phone.torch
    Phone.torch = d.on == true
    if was or not Phone.torch then return end
    CreateThread(function()
        while Phone.torch do
            local ped = PlayerPedId()
            if IsEntityDead(ped) then Phone.torch = false break end
            local from, dir = GetOffsetFromEntityInWorldCoords(ped, 0.15, 0.35, 0.45), GetEntityForwardVector(ped)
            DrawSpotLight(from.x, from.y, from.z, dir.x, dir.y, dir.z - 0.12, 235, 245, 255, 22.0, 3.5, 0.0, 26.0, 18.0)
            Wait(0)
        end
    end)
end)

-- player calls
RegisterNetEvent('cs_drugselling:client:call', function(d)
    if d.state == 'ended' then Call = nil else Call = { state = d.state, number = d.number, label = d.label or (Call and Call.label), voice = d.voice } end
    d.quiet = Phone.prefs.dnd or nil
    SendNUIMessage({ action = 'call', data = d })
    if d.state == 'incoming' and not d.quiet and Phone.prefs.sound ~= false then
        CreateThread(function()
            while Call and Call.state == 'incoming' do PlaySoundFrontend(-1, 'Remote_Ring', 'Phone_SoundSet_Michael', true) Wait(3500) end
        end)
    end
end)

RegisterNetEvent('cs_drugselling:client:text', function(t)
    -- no burner on you, no buzz (the text still waits on your SIM)
    if not Phone.open and exports.ox_inventory:Search('count', Config.Burner.item) < 1 then return end
    local P = Phone.prefs
    t.quiet = P.dnd or P.air or nil
    if not t.fromMe and not t.quiet and P.sound ~= false then PlaySoundFrontend(-1, 'Text_Arrive_Tone', 'Phone_SoundSet_Default', true) end
    SendNUIMessage({ action = 'text', data = t })
end)

AddStateBagChangeHandler('csFenceOffline', 'global', function(_, _, list)
    SetTimeout(0, function()
        local me = GetEntityCoords(PlayerPedId())
        for id, f in pairs(Config.Fences) do
            local t = (list or {})[id]
            if t and t > GetCloudTimeAsInt() then
                if not (Talk and Talk.id == id) then despawnFence(id) end
            elseif f.enabled and #(me - f.coords.xyz) < D.spawnDistance then
                spawnFence(id)
            end
        end
    end)
end)

RegisterNetEvent('cs_drugselling:client:pickupState', function(state)
    PickupState = state
    SendNUIMessage({ action = 'pickupState', data = state })
end)

---------------------------------------------------------------------------
-- BH Jeffy's garage + driver
---------------------------------------------------------------------------
local function pickupFence()
    for id, f in pairs(Config.Fences) do if f.enabled and f.pickup and f.pickup.enabled then return id, f end end
end

local function garageZone()
    local _, f = pickupFence()
    if not f then return end
    local g, courier = f.pickup.garage, f.pickup.courier.label
    GarageZone = target:addSphereZone({
        coords = g.coords.xyz, radius = g.radius, debug = Config.Debug,
        options = {
            { name = 'cs_garage_leave', icon = 'fas fa-sack-dollar', label = ('Leave your bag for %s'):format(courier),
              canInteract = function() return PickupState == 'open' and CS.myBag() end,
              onSelect = function()
                  local ok, msg = lib.callback.await('cs_drugselling:pickup:leave', false, 'person')
                  CS.notify(ok and 'success' or 'error', msg)
              end },
            { name = 'cs_garage_trunk', icon = 'fas fa-car-rear', label = ('Leave your trunk bags for %s'):format(courier),
              canInteract = function() return PickupState == 'open' and CS.vehicleNear(g.coords.xyz, g.radius + 8.0) ~= nil end,
              onSelect = function()
                  local veh = CS.vehicleNear(g.coords.xyz, g.radius + 8.0)
                  if not veh then return end
                  local ok, msg = lib.callback.await('cs_drugselling:pickup:leave', false, 'trunk', NetworkGetNetworkIdFromEntity(veh))
                  CS.notify(ok and 'success' or 'error', msg)
              end },
            { name = 'cs_garage_back', icon = 'fas fa-rotate-left', label = 'Take a bag back',
              canInteract = function() return PickupState == 'open' and not CS.myBag() end,
              onSelect = function()
                  local ok, msg = lib.callback.await('cs_drugselling:pickup:retrieve', false)
                  CS.notify(ok and 'success' or 'error', msg)
              end },
        },
    })
end

local function clearCourier()
    for _, e in pairs({ Courier.ped, Courier.veh }) do if e and DoesEntityExist(e) then DeleteEntity(e) end end
    Courier = {}
end

-- visual only: the server pays on its own timer whether or not you watch
RegisterNetEvent('cs_drugselling:client:courier', function(delay)
    local _, f = pickupFence()
    if not f then return end
    local c, g = f.pickup.courier, f.pickup.garage
    SetTimeout(math.max(0, delay - 45) * 1000, function()
        if #(GetEntityCoords(PlayerPedId()) - g.coords.xyz) > c.visibleRange then return end
        clearCourier()
        local vhash = CS.loadModel(c.vehicle, `burrito3`)
        if not vhash then return end
        local veh = CreateVehicle(vhash, c.spawn.x, c.spawn.y, c.spawn.z, c.spawn.w, false, false)
        SetModelAsNoLongerNeeded(vhash)
        local phash = CS.loadModel(c.model, c.fallback)
        if not phash then DeleteEntity(veh) return end
        local ped = CreatePedInsideVehicle(veh, 4, phash, -1, false, false)
        SetModelAsNoLongerNeeded(phash)
        CS.applyLook(ped, c)
        SetBlockingOfNonTemporaryEvents(ped, true)
        SetEntityInvincible(ped, true)
        SetPedKeepTask(ped, true)
        Courier = { ped = ped, veh = veh }
        CreateThread(function()
            local p = c.parking
            TaskVehicleDriveToCoordLongrange(ped, veh, p.x, p.y, p.z, 14.0, 786603, 4.0)
            local t = GetGameTimer()
            while DoesEntityExist(veh) and #(GetEntityCoords(veh) - p.xyz) > 6.0 and GetGameTimer() - t < 90000 do Wait(1000) end
            if not DoesEntityExist(ped) then return clearCourier() end
            TaskLeaveVehicle(ped, veh, 0)
            Wait(1800)
            TaskGoStraightToCoord(ped, g.coords.x, g.coords.y, g.coords.z, 1.0, 12000, g.coords.w, 0.5)
            Wait(6000)
            if CS.dict('anim@heists@box_carry@', 2000) then
                TaskPlayAnim(ped, 'anim@heists@box_carry@', 'idle', 4.0, -4.0, -1, 49, 0, false, false, false)
            end
            Wait(2500)
            TaskEnterVehicle(ped, veh, 12000, -1, 1.0, 1, 0)
            local t2 = GetGameTimer()
            while DoesEntityExist(ped) and not IsPedInVehicle(ped, veh, false) and GetGameTimer() - t2 < 15000 do Wait(500) end
            ClearPedSecondaryTask(ped)
            TaskVehicleDriveToCoordLongrange(ped, veh, c.despawn.x, c.despawn.y, c.despawn.z, 18.0, 786603, 10.0)
            Wait(40000)
            clearCourier()
        end)
    end)
end)

---------------------------------------------------------------------------
-- start / stop
---------------------------------------------------------------------------
local function makePoint(id)
    if Points[id] then Points[id]:remove() end
    Points[id] = lib.points.new({
        coords = Config.Fences[id].coords.xyz, distance = D.spawnDistance,
        onEnter = function() spawnFence(id) end,
        onExit = function() if not (Talk and Talk.id == id) then despawnFence(id) end end,
    })
end

CreateThread(function()
    -- a point for every dealer: spawnFence skips the disabled ones, so the Boss Panel can turn them on live
    for id in pairs(Config.Fences) do makePoint(id) end
    garageZone()
end)

-- Boss Panel: a dealer turned on or off shows up or leaves right away
AddEventHandler('cs_drugselling:client:overridesChanged', function(paths)
    local garage = false
    local moved = {}
    for _, p in ipairs(paths) do
        -- moved in the Boss Panel: take him down here, his new point puts him back up
        local m = p:match('^Fences%.([^%.]+)%.coords$') or p:match('^Fences%.([^%.]+)%.dropbox%.coords$')
        if m and Config.Fences[m] then moved[m] = true end
        local id = p:match('^Fences%.([^%.]+)%.enabled$')
        local f = id and Config.Fences[id]
        if f then
            garage = true
            if not f.enabled then
                if Talk and Talk.id == id then endTalk() end
                despawnFence(id)
            elseif #(GetEntityCoords(PlayerPedId()) - f.coords.xyz) < D.spawnDistance then
                spawnFence(id)
            end
        elseif p:find('^Fences%.[^%.]+%.pickup') then
            garage = true
        end
    end
    for id in pairs(moved) do
        if Talk and Talk.id == id then endTalk() end
        despawnFence(id)
        makePoint(id)
    end
    if garage then
        if GarageZone then target:removeZone(GarageZone); GarageZone = nil end
        garageZone()
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= CS.res then return end
    Phone.torch = false
    if Talk then endTalk() end
    closePhone()
    for id in pairs(Peds) do despawnFence(id) end
    for id in pairs(Props) do despawnFence(id) end
    if GarageZone then target:removeZone(GarageZone) end
    clearCourier()
end)
