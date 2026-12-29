-- Notifications, prompts and progress bars (client)
local KIND = { success = 'success', error = 'error', warning = 'warning', info = 'info', inform = 'info', primary = 'info', warn = 'warning', danger = 'error' }

-- ═══════════════════════════════════════════════════════════
--  NOTIFICATIONS   n = { kind, message, title, duration }
-- ═══════════════════════════════════════════════════════════
local N = Adapters.notify

N['nayzeee'] = function(n) SendNUIMessage({ action = 'notify', data = n }) end
N['nayzeee-notify'] = function(n) exports['nayzeee-notify']:Notify({ title = n.title, message = n.message, type = n.kind, duration = n.duration }) end
N['ox_lib'] = function(n) exports.ox_lib:notify({ title = n.title, description = n.message, type = n.kind, duration = n.duration }) end
N['okokNotify'] = function(n) exports.okokNotify:Alert(n.title or '', n.message, n.duration, n.kind, false) end
N['wasabi_notify'] = function(n) exports.wasabi_notify:notify(n.title or '', n.message, n.duration, n.kind) end
N['brutal_notify'] = function(n) exports.brutal_notify:SendAlert(n.title or '', n.message, n.duration, n.kind, false) end
N['lation_ui'] = function(n) exports.lation_ui:notify({ title = n.title, message = n.message, type = n.kind, duration = n.duration }) end
N['esx_notify'] = function(n) exports.esx_notify:Notify(n.kind, n.duration, n.message, n.title or '') end
N['qbx_core'] = function(n) exports.qbx_core:Notify(n.message, n.kind == 'info' and 'inform' or n.kind, n.duration) end
N['qb-core'] = function(n)
    TriggerEvent('QBCore:Notify', n.title and { text = n.title, caption = n.message } or n.message, n.kind == 'info' and 'primary' or n.kind, n.duration)
end

local function clean(s)      -- some notification scripts run HTML, so a player name must not carry any
    return s ~= nil and (tostring(s):gsub('[<>]', '')) or nil
end

local function notify(message, kind, title, duration)
    message, title = clean(message), clean(title)
    if not message or message == '' then return end
    local n = { kind = KIND[kind] or 'info', message = message:sub(1, 400), title = title ~= '' and title or nil,
        duration = math.max(1000, math.min(30000, tonumber(duration) or Config.UI.notifyDuration)) }
    local name, show = Core.Pick('notify')
    if not show then return end
    if not Core.Try(name .. ' notify', show, n) then N['nayzeee'](n) end
end
Core.Expose('Notify', notify)
RegisterNetEvent('nayzeee-bridge:notify', notify)

-- How far down the bridge's own notifications reach: 0 = none on screen, 0.25 = a quarter of the screen height.
-- For scripts with cards in the same corner. Returns bottom, position ('top', 'top-right', 'top-left').
local bottom = 0
local where = Config.UI.notifyPosition
Core.Expose('GetNotifyArea', function() return bottom, where end)
local function area(n, position)
    bottom, where = math.max(0, math.min(1, tonumber(n) or 0)), position or Config.UI.notifyPosition
    TriggerEvent('nayzeee-bridge:notifyArea', bottom, where)
end
RegisterNUICallback('area', function(d, cb) area(d.bottom) cb(1) end)
-- For a notification script of your own (nayzeee-notify): tell how far down it reaches, 0 when nothing is on screen.
-- Only the one that is in use is heard.
Core.Expose('SetNotifyArea', function(n, position)
    if GetInvokingResource() ~= (Core.Pick('notify')) then return false end
    area(n, type(position) == 'string' and position or nil)
    return true
end)

-- ═══════════════════════════════════════════════════════════
--  PROMPTS   one per script, so a script can only hide its own
-- ═══════════════════════════════════════════════════════════
local T = Adapters.prompt
T['nayzeee'] = {
    show = function(owner, text, key) SendNUIMessage({ action = 'prompt', data = { id = owner, text = text, key = key } }) end,
    hide = function(owner) SendNUIMessage({ action = 'prompt', data = { id = owner } }) end
}
T['nayzeee-notify'] = {
    show = function(_, text, key) exports['nayzeee-notify']:ShowTextUI(text, key and { key = key } or nil) end,
    hide = function() exports['nayzeee-notify']:HideTextUI() end
}
T['ox_lib'] = {
    show = function(_, text, key) exports.ox_lib:showTextUI(key and ('[%s] %s'):format(key, text) or text) end,
    hide = function() exports.ox_lib:hideTextUI() end
}
T['okokTextUI'] = {
    show = function(_, text, key) exports.okokTextUI:Open(key and ('[%s] %s'):format(key, text) or text, 'darkgreen', 'left') end,
    hide = function() exports.okokTextUI:Close() end
}

local prompts = {}      -- [script] = 'text|key'

local function hidePrompt(owner)
    if not prompts[owner] then return end
    prompts[owner] = nil
    local name, a = Core.Pick('prompt')
    if a then Core.Try(name .. ' hide', a.hide, owner) end
end

-- safe to call every frame: it only does something when the text changes
Core.Expose('ShowPrompt', function(text, key)
    local owner = GetInvokingResource() or Core.Name
    local now = tostring(text) .. '|' .. tostring(key)
    if prompts[owner] == now then return end
    prompts[owner] = now
    local name, a = Core.Pick('prompt')
    if a then Core.Try(name .. ' show', a.show, owner, tostring(text), key and tostring(key):upper() or nil) end
end)
Core.Expose('HidePrompt', function() hidePrompt(GetInvokingResource() or Core.Name) end)

-- ═══════════════════════════════════════════════════════════
--  PROGRESS   waits, then returns true (done) or false (cancelled)
--  o = { label, duration, canCancel, disable = { move, car, combat }, anim = { dict, clip, flag } | { scenario },
--        prop = { model, bone, pos, rot } }
-- ═══════════════════════════════════════════════════════════
local active, owner, stop = false, nil, false

local function load(request, has, what)
    request(what)
    local limit = GetGameTimer() + 3000
    while not has(what) do
        if GetGameTimer() > limit then return false end
        Wait(0)
    end
    return true
end

local function startAnim(ped, anim)
    if not anim then return end
    if anim.scenario then TaskStartScenarioInPlace(ped, anim.scenario, 0, true) return end
    if anim.dict and anim.clip and load(RequestAnimDict, HasAnimDictLoaded, anim.dict) then
        TaskPlayAnim(ped, anim.dict, anim.clip, 3.0, 3.0, -1, anim.flag or 49, 0.0, false, false, false)
        RemoveAnimDict(anim.dict)
    end
end
local function stopAnim(ped, anim)
    if not anim then return end
    if anim.scenario then ClearPedTasks(ped) elseif anim.dict then StopAnimTask(ped, anim.dict, anim.clip, 1.0) end
end

local function makeProp(ped, prop)
    if not prop then return nil end
    local model = type(prop.model) == 'string' and joaat(prop.model) or prop.model
    if not IsModelInCdimage(model) or not load(RequestModel, HasModelLoaded, model) then return nil end
    local c, p, r = GetEntityCoords(ped), prop.pos or vector3(0.0, 0.0, 0.0), prop.rot or vector3(0.0, 0.0, 0.0)
    local obj = CreateObject(model, c.x, c.y, c.z, true, true, false)
    AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, prop.bone or 60309), p.x, p.y, p.z, r.x, r.y, r.z, true, true, false, true, 0, true)
    SetModelAsNoLongerNeeded(model)
    return obj
end

local MOVE, CAR, COMBAT = { 21, 22, 30, 31, 36 }, { 59, 60, 63, 64, 71, 72, 75 }, { 24, 25, 37, 44, 47, 58, 140, 141, 142, 257, 263 }
local function block(list) for _, c in ipairs(list) do DisableControlAction(0, c, true) end end

Adapters.progress['nayzeee'] = function(o)
    local ped, length = PlayerPedId(), math.max(100, tonumber(o.duration) or 5000)
    local disable = o.disable or {}
    startAnim(ped, o.anim)
    local obj = makeProp(ped, o.prop)
    local ends, done = GetGameTimer() + length, true
    SendNUIMessage({ action = 'progress', data = { label = o.label, duration = length, cancel = o.canCancel and Config.UI.cancelLabel or nil } })
    while GetGameTimer() < ends do
        if stop or IsEntityDead(ped) then done = false break end
        if disable.move then block(MOVE) end
        if disable.car then block(CAR) end
        if disable.combat then block(COMBAT) DisablePlayerFiring(PlayerId(), true) end
        if o.canCancel then
            DisableControlAction(0, Config.UI.cancelKey, true)
            if IsDisabledControlJustPressed(0, Config.UI.cancelKey) then done = false break end
        end
        Wait(0)
    end
    SendNUIMessage({ action = 'progressEnd', data = { done = done } })
    stopAnim(ped, o.anim)
    if obj and DoesEntityExist(obj) then DeleteEntity(obj) end
    return done
end
Adapters.progress['ox_lib'] = function(o)
    return exports.ox_lib:progressBar({ duration = o.duration, label = o.label, canCancel = o.canCancel, anim = o.anim, prop = o.prop, disable = o.disable })
end

Core.Expose('Progress', function(o)
    if active or type(o) ~= 'table' then return false end
    active, owner, stop = true, GetInvokingResource(), false
    local name, run = Core.Pick('progress')
    local ok, done = Core.Try((name or '') .. ' progress', run, o)
    active, owner = false, nil
    return ok and done == true
end)
Core.Expose('CancelProgress', function() stop = true end)
Core.Expose('IsBusy', function() return active end)

AddEventHandler('onClientResourceStop', function(res)
    hidePrompt(res)
    if active and owner == res then stop = true end
end)

CreateThread(function()
    Wait(500)
    SendNUIMessage({ action = 'setup', data = { position = Config.UI.notifyPosition } })
end)
