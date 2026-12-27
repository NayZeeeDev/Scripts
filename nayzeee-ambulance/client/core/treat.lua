--[[
    Runs one treatment step on a patient (the server side is server/core/sessions.lua).

      EMS.Treat.Start(patientId, injury, treatment, item?) -> bool      blocks until it ended
      EMS.Treat.Active() -> ctx | nil
      EMS.Treat.Quick[treatment] = { dict, clip, flag, prop }    animation for a progress-bar treatment
      EMS.Treat.Games[treatment] = { view = 'suture', run = function(ctx) end, stop = function(ctx) end }
          Without `run` the web view opens with { data, resume, injury, bpm } and does everything itself.
          ctx = { token, treatment, patient, ped, injury, data, resume, finish = fn(result), stop = fn(snapshot | nil) }

    A web view ends with UI.post('game:finish', { result }) or UI.post('game:stop', { snapshot }).
]]

EMS.Treat = { Quick = {}, Games = {} }
local T = EMS.Treat
local active = nil

function T.Active() return active end

T.Quick.bleed  = { dict = 'amb@medic@standing@tendtodead@idle_a', clip = 'idle_a', flag = 1 }
T.Quick.bind   = { dict = 'amb@medic@standing@tendtodead@idle_a', clip = 'idle_a', flag = 1 }
T.Quick.ice    = { dict = 'amb@medic@standing@tendtodead@idle_a', clip = 'idle_a', flag = 1 }
T.Quick.splint = { dict = 'amb@medic@standing@tendtodead@idle_a', clip = 'idle_a', flag = 1 }
T.Quick.cast   = { dict = 'anim@gangops@facility@servers@bodysearch@', clip = 'player_search', flag = 49 }

-- what the medic holds while working, seen by everybody (offsets: Config.Attach.hand)
T.Tool = { suture = 'needle_driver', burn = 'burn_sprayer', extract = 'forceps', carm = 'guidewire', bleed = 'gauze_pad' }

local function props(ctx)
    local me, out = PlayerPedId(), {}
    local key = T.Tool[ctx.treatment]
    local a = key and Config.Attach.hand[key]
    if a and GetVehiclePedIsIn(me, false) == 0 then
        out[1] = EMS.Props.Spawn(key, { attach = { entity = me, bone = a.bone, pos = a.pos, rot = a.rot } }, { network = true, group = 'tool', collision = false })
    end
    -- the open trauma case stands next to a patient on the ground
    if (ctx.treatment == 'bleed' or ctx.treatment == 'bind') and ctx.ped ~= me and not EMS.Bag(ctx.ped).on and Bridge.Inv.Has(Config.Items.trauma_kit, 1) then
        local at = GetOffsetFromEntityInWorldCoords(me, 0.65, 0.15, 0.0)
        local ok, gz = GetGroundZFor_3dCoord(at.x, at.y, at.z, false)
        out[#out + 1] = EMS.Props.Spawn('kitcase_open', vector3(at.x, at.y, ok and gz or at.z - 1.0), { network = true, group = 'tool', collision = false, heading = GetEntityHeading(me) })
    end
    return function() for _, e in ipairs(out) do EMS.Props.Delete(e) end end
end

local function face(ped)
    if ped == 0 or ped == PlayerPedId() then return end
    TaskTurnPedToFaceEntity(PlayerPedId(), ped, 600)
    Wait(400)
end

local function finished(ctx, result)
    local r = lib.callback.await('ems:treat:finish', false, ctx.token, result)
    if type(r) ~= 'table' then r = { ok = false, err = 'err.failed' } end
    if r.ok then
        EMS.UI.Toast({ type = 'success', message = EMS.L(r.pay and r.pay > 0 and 'treat.done_pay' or 'treat.done',
            EMS.L('treat.' .. ctx.treatment), r.score or 100, r.pay or 0) })
    else
        EMS.UI.Toast({ type = 'error', message = EMS.L(r.err or 'err.failed') })
    end
    return r
end

local function quick(ctx, time)
    local a = T.Quick[ctx.treatment] or T.Quick.bleed
    local me = PlayerPedId()
    face(ctx.ped)
    local onBed = type(EMS.Bag(ctx.ped).on) == 'table'
    if onBed then a = T.Quick.cast end
    EMS.Anim.Play(me, a.dict, a.clip, { flag = a.flag })
    local ok = EMS.UI.Progress(EMS.L('treat.' .. ctx.treatment), time, { check = function() return active == ctx and not ctx.closed end })
    EMS.Anim.Stop(me)
    if ok then finished(ctx, { score = 100 }) elseif not ctx.closed then TriggerServerEvent('ems:treat:stop', ctx.token) end
    return ok
end

local function game(ctx)
    local g = T.Games[ctx.treatment]
    if not g then
        TriggerServerEvent('ems:treat:stop', ctx.token)
        return false
    end
    local ended = promise.new()
    local function over(value)
        if ctx.over then return end
        ctx.over = true
        ended:resolve(value)
    end
    function ctx.finish(result)
        if ctx.over or ctx.sending then return { ok = false } end
        ctx.sending = true
        local r = finished(ctx, result)
        over(r.ok == true)
        return r
    end
    function ctx.stop(snapshot)
        if ctx.over then return end
        TriggerServerEvent('ems:treat:stop', ctx.token, snapshot)
        if snapshot then EMS.UI.Toast({ type = 'info', message = EMS.L('treat.paused') }) end
        over(false)
    end
    ctx.close = function() over(false) end
    -- the medic's hands at work while the close-up is open
    local me = PlayerPedId()
    if GetVehiclePedIsIn(me, false) == 0 then
        face(ctx.ped)
        local a = type(EMS.Bag(ctx.ped).on) == 'table' and { 'anim@gangops@facility@servers@bodysearch@', 'player_search' } or { 'amb@medic@standing@tendtodead@idle_a', 'idle_a' }
        EMS.Anim.Play(me, a[1], a[2], { flag = 1 })
    end
    if g.run then
        CreateThread(function() g.run(ctx) end)
    else
        EMS.View.Region(ctx.ped, ctx.injury.region, 0.8)
        EMS.UI.Open(g.view, { data = ctx.data, resume = ctx.resume, injury = ctx.injury, treatment = ctx.treatment })
    end
    local ok = Citizen.Await(ended)
    ctx.over = true
    if g.view then EMS.UI.Close(g.view) end
    if g.stop then g.stop(ctx) end
    EMS.View.Stop()
    EMS.Anim.Stop(me)
    return ok
end

EMS.UI.On('game:finish', function(d) return active and active.finish and active.finish(d.result) or { ok = false } end)
EMS.UI.On('game:stop', function(d) if active and active.stop then active.stop(d.snapshot) end end)

RegisterNetEvent('ems:treat:closed', function(token)
    if active and active.token == token then
        active.closed = true
        if active.close then active.close() end
        EMS.UI.Toast({ type = 'error', message = EMS.L('err.session') })
    end
end)

function T.Start(patientId, injury, treatment, item)
    if active or EMS.UI.Busy() then return false end
    active = { treatment = treatment, patient = patientId, ped = EMS.PedOf(patientId), injury = injury }
    local ctx = active
    local r = lib.callback.await('ems:treat:start', false, { treatment = treatment, patient = patientId, injury = injury.id, item = item })
    if type(r) ~= 'table' or not r.ok then
        active = nil
        EMS.UI.Toast({ type = 'error', message = EMS.L(r and r.err or 'err.request', table.unpack(r and r.args or {})) })
        return false
    end
    ctx.token, ctx.data, ctx.resume, ctx.injury = r.token, r.data, r.resume, r.injury
    local clean = props(ctx)
    EMS.Bus.Emit('treat:start', ctx)
    local ok = r.kind == 'quick' and quick(ctx, r.time) or r.kind == 'game' and game(ctx) or false
    clean()
    active = nil
    EMS.Bus.Emit('treat:end', ctx, ok)
    return ok
end

EMS.Bus.On('me:state', function(new)
    if new ~= EMS.Const.HEALTHY and active and active.stop and not active.over then active.stop() end
end)
