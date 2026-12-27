--[[
    How a body lies: your own ped and the NPC patients this client controls. Always face up.

      EMS.Pose.Override(ped, fn | nil)     somebody else animates this ped for now (CPR, crawling); fn is not called, any value blocks
      EMS.Pose.Refresh(ped)                apply again now
      EMS.Pose.IsLying(ped) -> bool        the body really is horizontal

    A lying animation keeps the body some way below the ped's root, and how far differs per animation. It is measured once
    per animation from the pelvis bone, then the ped is lifted so the back rests on the mattress - nobody sinks in.
]]

EMS.Pose = {}
local Pose, C = EMS.Pose, EMS.Const
local A = Config.Attach

local DOWN  = { dict = 'combat@damage@writhe', clip = 'writhe_loop' }
local STILL = { dict = 'mini@cpr@char_b@cpr_def', clip = 'cpr_pumpchest_idle' }
local LIE   = { dict = 'anim@gangops@morgue@table@', clip = 'body_search' }
local SIT   = { dict = 'timetable@ron@ig_3_couch', clip = 'base', lift = 0.0 }
local PELVIS, HEAD = 11816, 31086

local bodies = {}       -- [ped] = { bag, key, lift, applied }
local blocked = {}
local drops = {}        -- [clip] = metres from the root down to the pelvis
local running = false

local function controls(ped) return ped == PlayerPedId() or NetworkHasControlOfEntity(ped) end

function Pose.IsLying(ped)
    local h, p = GetPedBoneCoords(ped, HEAD, 0.0, 0.0, 0.0), GetPedBoneCoords(ped, PELVIS, 0.0, 0.0, 0.0)
    return math.abs(h.z - p.z) < 0.38
end

function Pose.Override(ped, on)
    blocked[ped] = on and true or nil
    if not on then Pose.Refresh(ped) end
end

local function liftOf(anim)
    if anim.lift then return anim.lift end
    local d = drops[anim.clip]
    return d and d + A.lieBack or A.lieLift
end

local function play(ped, anim)
    if not lib.requestAnimDict(anim.dict, 5000) then return end
    TaskPlayAnim(ped, anim.dict, anim.clip, 8.0, -4.0, -1, 1, 0.0, false, false, false)
end

local function surfaceUnder(x, y, z, up, ignore)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(x, y, z + up, x, y, z - 1.0, 1 + 16, ignore, 7)
    local _, hit, at = GetShapeTestResult(ray)
    return (hit == 1 or hit == true) and at.z or nil
end

-- what this bag asks for: a key that changes when the pose has to be applied again, the animation, and how to place the ped
local function wanted(bag)
    local on = bag.on
    if type(on) == 'table' then
        if on.kind == 'point' then return 'point' .. tostring(on.point), on.type == 'donation' and SIT or LIE, 'point' end
        return 'cot' .. on.kind .. tostring(on.net), LIE, 'cot'
    end
    if bag.s == C.WOUNDED then return 'down', DOWN end
    if bag.s == C.ARREST or bag.s == C.DEAD then return 'still', STILL end
    return nil
end

local function placeOnPoint(ped, on, anim)
    local pt = EMS.Points.Get(on.point)
    local lie = A.lie[on.type]
    if not pt or not lie then return false end
    local r = math.rad(pt.heading)
    local x = pt.coords.x + lie.pos.x * math.cos(r) - lie.pos.y * math.sin(r)
    local y = pt.coords.y + lie.pos.x * math.sin(r) + lie.pos.y * math.cos(r)
    local z = pt.coords.z + lie.pos.z
    if not lie.sit then z = surfaceUnder(x, y, z, pt.data.noProp and 1.2 or 0.35, ped) or z end
    if IsEntityAttached(ped) then DetachEntity(ped, true, false) end
    FreezeEntityPosition(ped, true)
    SetEntityCoordsNoOffset(ped, x, y, z + liftOf(anim), false, false, false)
    SetEntityHeading(ped, pt.heading + lie.heading)
    return true
end

local function placeOnCot(ped, on, anim)
    local e = NetworkDoesNetworkIdExist(on.net) and NetworkGetEntityFromNetworkId(on.net) or 0
    if e == 0 or not DoesEntityExist(e) then return false end
    local lie = on.kind == 'bay' and A.lie.stretcher_low or A.lie.stretcher      -- the legs are folded inside the ambulance
    FreezeEntityPosition(ped, false)
    AttachEntityToEntity(ped, e, 0, lie.pos.x, lie.pos.y, lie.pos.z + liftOf(anim), 0.0, 0.0, lie.heading, false, false, false, false, 2, true)
    return true
end

local function place(ped, b, anim, how)
    if how == 'point' then return placeOnPoint(ped, b.bag.on, anim) end
    if how == 'cot' then return placeOnCot(ped, b.bag.on, anim) end
    return true
end

local function release(ped, b)
    if IsEntityAttached(ped) then DetachEntity(ped, true, false) end
    FreezeEntityPosition(ped, false)
    SetPedCanRagdoll(ped, true)
    if b.key:find('^[pc]o') then      -- step off beside the bed
        local side = GetOffsetFromEntityInWorldCoords(ped, 1.0, 0.0, 0.0)
        local ok, gz = GetGroundZFor_3dCoord(side.x, side.y, side.z + 0.5, false)
        SetEntityCoordsNoOffset(ped, side.x, side.y, (ok and math.abs(gz - side.z) < 2.5) and gz + 1.0 or side.z, false, false, false)
        ClearPedTasksImmediately(ped)
        return
    end
    CreateThread(function()
        if lib.requestAnimDict('get_up@directional@movement@from_knees@action', 3000) then
            TaskPlayAnim(ped, 'get_up@directional@movement@from_knees@action', 'getup_r_0', 4.0, -4.0, 1500, 0, 0.0, false, false, false)
            Wait(1500)
        end
        if not bodies[ped] or not bodies[ped].key then ClearPedTasks(ped) end
    end)
end

local function ensure(ped, b)
    if blocked[ped] or not controls(ped) then return end
    local key, anim, how = wanted(b.bag)
    if not key then
        if b.key then release(ped, b) b.key = nil end
        return
    end
    if how == nil then
        if IsPedInAnyVehicle(ped, false) or IsPedSwimming(ped) or IsPedFalling(ped) then return end
        if b.wait and GetGameTimer() < b.wait then return end        -- still tumbling from the fall
        if IsPedRagdoll(ped) and GetEntitySpeed(ped) > 0.6 then return end
    end
    local playing = IsEntityPlayingAnim(ped, anim.dict, anim.clip, 3)
    local attached = how ~= 'cot' or IsEntityAttached(ped)
    if b.key == key and playing and attached then return end
    if b.key ~= key and how == nil then
        if IsEntityAttached(ped) then DetachEntity(ped, true, false) end
        FreezeEntityPosition(ped, false)
        if b.key and b.key:find('^[pc]o') then       -- taken off a bed or stretcher: down to the floor beside it
            local c = GetOffsetFromEntityInWorldCoords(ped, 0.9, 0.0, 0.0)
            local ok, gz = GetGroundZFor_3dCoord(c.x, c.y, c.z + 0.3, false)
            if ok then SetEntityCoordsNoOffset(ped, c.x, c.y, gz + 1.0, false, false, false) end
        end
    end
    if IsPedRagdoll(ped) then ClearPedTasksImmediately(ped) end
    if not place(ped, b, anim, how) then return end
    SetPedCanRagdoll(ped, false)
    b.key = key
    play(ped, anim)
    if not anim.lift and how and not drops[anim.clip] then
        CreateThread(function()
            Wait(1200)          -- fully blended in
            if not DoesEntityExist(ped) or not IsEntityPlayingAnim(ped, anim.dict, anim.clip, 3) then return end
            local drop = GetEntityCoords(ped).z - GetPedBoneCoords(ped, PELVIS, 0.0, 0.0, 0.0).z
            if drop < -0.4 or drop > 1.8 then return end
            drops[anim.clip] = drop
            if b.key == key then place(ped, b, anim, how) end
        end)
    end
end

local function loop()
    if running then return end
    running = true
    CreateThread(function()
        while next(bodies) do
            for ped, b in pairs(bodies) do
                if not DoesEntityExist(ped) then
                    bodies[ped], blocked[ped] = nil, nil
                else
                    ensure(ped, b)
                    if not b.key and not wanted(b.bag) then bodies[ped] = nil end
                end
            end
            Wait(500)
        end
        running = false
    end)
end

function Pose.Refresh(ped)
    local b = bodies[ped]
    if not b then return end
    if b.key then b.key = b.key .. '*' end       -- same place, applied again
    ensure(ped, b)
end

-- a fall first, then the body is taken back and laid on its back
function Pose.Fall(ped, ms)
    local b = bodies[ped]
    SetPedCanRagdoll(ped, true)
    SetPedToRagdoll(ped, ms, ms, 0, false, false, false)
    if b then b.wait = GetGameTimer() + ms end
end

EMS.Bus.On('bag:changed', function(ped, bag)
    if ped ~= PlayerPedId() and IsPedAPlayer(ped) then return end       -- other players pose themselves
    local b = bodies[ped]
    if not b then
        if not wanted(bag) then return end
        b = { bag = bag }
        bodies[ped] = b
    end
    b.bag = bag
    if bag.npc and controls(ped) then
        SetBlockingOfNonTemporaryEvents(ped, true)
        SetEntityInvincible(ped, true)
        SetPedDropsWeaponsWhenDead(ped, false)
        StopPedSpeaking(ped, true)
        DisablePedPainAudio(ped, true)
    end
    ensure(ped, b)
    loop()
end)

-- respawning gives the player a new ped handle
lib.onCache('ped', function(ped, old)
    if old and bodies[old] then
        bodies[ped] = { bag = bodies[old].bag }
        bodies[old], blocked[old] = nil, nil
        loop()
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= EMS.Resource then return end
    for ped, b in pairs(bodies) do
        if DoesEntityExist(ped) and b.key and controls(ped) then
            DetachEntity(ped, true, false)
            FreezeEntityPosition(ped, false)
            SetPedCanRagdoll(ped, true)
            ClearPedTasks(ped)
        end
    end
end)
