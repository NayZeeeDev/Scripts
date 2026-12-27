--[[ CPR and the portable defibrillator. The screen (web/views/cpr.js) keeps the rhythm, the server decides (server/modules/cpr.lua). ]]

EMS.Cpr = {}
local MEDIC = { intro = { 'mini@cpr@char_a@cpr_def', 'cpr_intro' }, pump = { 'mini@cpr@char_a@cpr_str', 'cpr_pumpchest' } }
local BODY  = { pump = { 'mini@cpr@char_b@cpr_str', 'cpr_pumpchest' } }
local STAND = { 'missheistfbi3b_ig8_2', 'cpr_loop_paramedic' }
local mine = nil          -- { ped, id }
local scenes = {}         -- [patientId] = { ped, medic, defib }

local function play(ped, a, flag)
    if lib.requestAnimDict(a[1], 4000) then TaskPlayAnim(ped, a[1], a[2], 4.0, -4.0, -1, flag or 1, 0.0, false, false, false) end
end

-- kneel beside the chest, on the side the medic already is
local function kneel(ped)
    local me = PlayerPedId()
    local chest = GetPedBoneCoords(ped, 24818, 0.0, 0.0, 0.0)
    local d, side = EMS.View.Axes(ped)
    local mc = GetEntityCoords(me)
    local s = (mc.x - chest.x) * side.x + (mc.y - chest.y) * side.y >= 0 and 1.0 or -1.0
    local onBed = EMS.Bag(ped).on ~= nil
    local at = chest + side * (s * (onBed and 0.62 or 0.52)) + d * 0.02
    SetEntityCoordsNoOffset(me, at.x, at.y, mc.z, false, false, false)
    SetEntityHeading(me, GetHeadingFromVector_2d(chest.x - at.x, chest.y - at.y))
    if onBed then play(me, STAND) else
        play(me, MEDIC.intro, 2)
        Wait(1500)
        if mine then play(me, MEDIC.pump) end
    end
end

local function finish()
    if not mine then return end
    local m = mine
    mine = nil
    EMS.UI.Close('cpr')
    EMS.View.Stop()
    EMS.Screens.Set('defib', nil, true)
    TriggerServerEvent('ems:cpr:stop')
    ClearPedTasks(PlayerPedId())
    m.done:resolve(true)
end

function EMS.Cpr.Start(ped, id)
    if mine then return end
    local r = lib.callback.await('ems:cpr:start', false, id)
    if not r or not r.ok then return EMS.UI.Toast({ type = 'error', message = EMS.L(r and r.err or 'err.request') }) end
    mine = { ped = ped, id = id, done = promise.new() }
    local done = mine.done
    CreateThread(function() kneel(ped) end)
    if not (EMS.Bag(ped).on and EMS.Bag(ped).on.kind == 'bay') then
        EMS.Cam.Orbit({ entity = ped, bone = 24818 }, { dist = 2.6, pitch = 52.0, orbit = false, pan = false, zoom = false, fov = 46.0 })
    end
    local c = Config.Cpr
    EMS.UI.Open('cpr', { defib = r.defib, rhythm = r.rhythm, left = r.left, bpm = c.bpm, window = c.window, cycle = c.cycle, energy = c.energy, charge = c.chargeTime })
    EMS.UI.OnClose('cpr', finish)
    CreateThread(function()
        while mine and mine.done == done do
            if EMS.Me().s ~= EMS.Const.HEALTHY or not DoesEntityExist(ped) then finish() end
            Wait(500)
        end
    end)
    Citizen.Await(done)
end

EMS.UI.On('cpr:rate', function(rate)
    if not mine then return end
    local me = PlayerPedId()
    if IsEntityPlayingAnim(me, MEDIC.pump[1], MEDIC.pump[2], 3) then SetEntityAnimSpeed(me, MEDIC.pump[1], MEDIC.pump[2], EMS.Util.clamp((rate.bpm or 0) / 105, 0.0, 1.6) + 0.0) end
end)
EMS.UI.On('cpr:cycle', function(d) return lib.callback.await('ems:cpr:cycle', false, d.good) end)
EMS.UI.On('cpr:charge', function(d) TriggerServerEvent('ems:cpr:charge', d.energy) end)
EMS.UI.On('cpr:shock', function() return lib.callback.await('ems:cpr:shock', false) end)
EMS.UI.On('cpr:screen', function(d) if mine and scenes[mine.id] and scenes[mine.id].defib then EMS.Screens.Set('defib', d, true) end end)
EMS.UI.On('cpr:rosc', function() Wait(2500) finish() end)

-- everybody nearby: the patient's chest moves, the monitor stands next to them
RegisterNetEvent('ems:cpr:scene', function(d)
    local old = scenes[d.patient]
    if old then
        scenes[d.patient] = nil
        if old.defib then EMS.Props.Delete(old.defib) end
        if DoesEntityExist(old.ped) then EMS.Pose.Override(old.ped, false) end
    end
    if not d.on then return end
    local ped = EMS.PedOf(d.patient)
    if ped == 0 or not DoesEntityExist(ped) or #(GetEntityCoords(ped) - GetEntityCoords(PlayerPedId())) > 60.0 then return end
    local s = { ped = ped }
    scenes[d.patient] = s
    if (ped == PlayerPedId() or NetworkHasControlOfEntity(ped)) and not EMS.Bag(ped).on then
        EMS.Pose.Override(ped, true)
        play(ped, BODY.pump)
    end
    if d.defib then
        local on = EMS.Bag(ped).on
        local at = EMS.View.At(ped, 'chest', 0.35, 0.62, 0.0)
        local ok, gz = GetGroundZFor_3dCoord(at.x, at.y, at.z + 0.2, false)
        local dir = EMS.View.Axes(ped)
        if not on or on.kind == 'point' then
            s.defib = EMS.Props.Spawn('defib', vector3(at.x, at.y, ok and gz or at.z - 0.2), { group = 'cpr', collision = false, heading = GetHeadingFromVector_2d(dir.x, dir.y) })
        end
        if scenes[d.patient] ~= s and s.defib then EMS.Props.Delete(s.defib) end
    end
end)

RegisterNetEvent('ems:cpr:fx', function(id, what)
    local ped = EMS.PedOf(id)
    if ped == 0 then return end
    if what == 'shock' then
        if ped == PlayerPedId() then ShakeGameplayCam('SMALL_EXPLOSION_SHAKE', 0.3) end
        if NetworkHasControlOfEntity(ped) or ped == PlayerPedId() then ApplyForceToEntity(ped, 1, 0.0, 0.0, 0.6, 0.0, 0.0, 0.0, 0, false, true, true, false, true) end
    end
    if mine and mine.id == id then EMS.UI.Send('cpr', what) end
end)
