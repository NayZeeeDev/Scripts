local _ENV = Sirens if not ON then return end      -- own space, see sirens/shared/env.lua
-- Everything the controller does by itself. Four checks a second, only while you are in the car.
Auto = {}
local running, cycleAt, remindAt, engineOff, jamAt = false, 0, 0, nil, 0

-- where the camera points, seen from the car
function Aim()
    local rot = GetGameplayCamRot(2)
    local head = ((rot.z - GetEntityHeading(Ctl.veh) + 540) % 360) - 180
    return { math.floor(head), math.floor(math.max(-60, math.min(45, rot.x + 4))) }
end

-- traffic lights ahead, only on your own screen
local LAMPS = {}
for _, n in ipairs({ 'prop_traffic_01a', 'prop_traffic_01b', 'prop_traffic_01d', 'prop_traffic_02a', 'prop_traffic_02b', 'prop_traffic_03a', 'prop_traffic_03b' }) do LAMPS[joaat(n)] = true end
local green = {}
local function wave(veh, now)
    if now < jamAt then return end
    jamAt = now + 1000
    for obj, till in pairs(green) do
        if now > till then
            if DoesEntityExist(obj) then SetEntityTrafficlightOverride(obj, 3) end
            green[obj] = nil
        end
    end
    if not Config.GreenWave.enabled or Ctl.st.l < 3 then return end
    local pos, fwd = GetEntityCoords(veh), GetEntityForwardVector(veh)
    for _, obj in ipairs(GetGamePool('CObject')) do
        if LAMPS[GetEntityModel(obj)] then
            local d = GetEntityCoords(obj) - pos
            if #d < Config.GreenWave.range and d.x * fwd.x + d.y * fwd.y > 0 then
                SetEntityTrafficlightOverride(obj, 0)
                green[obj] = now + Config.GreenWave.seconds * 1000
            end
        end
    end
end

local function junctionAhead(veh, speed)
    local p = GetOffsetFromEntityInWorldCoords(veh, 0.0, math.max(18.0, speed * 1.6), 0.0)
    local ok, _, flags = GetVehicleNodeProperties(p.x, p.y, p.z)
    return ok and flags and flags & 128 ~= 0
end

local function signals(veh)
    local t = Ctl.turn
    if not t or not Prefs.signalCancel or not Ctl.driver then return end
    local delta = math.abs(((GetEntityHeading(veh) - t.from + 540) % 360) - 180)
    if delta > 50 then t.turned = true end
    if t.turned and math.abs(GetVehicleSteeringAngle(veh)) < 6.0 then
        Ctl.turn = nil
        Ctl.Set({ i = 0 })
        UI.Click('tock')
    end
end

function Auto.Start()
    if running then return end
    running = true
    remindAt, engineOff = GetGameTimer() + Config.ReminderMinutes * 60000, nil
    CreateThread(function()
        while Ctl.veh and DoesEntityExist(Ctl.veh) do
            local veh, now, st = Ctl.veh, GetGameTimer(), Ctl.st
            local speed = GetEntitySpeed(veh)
            local short = Ctl.TickShort(now)

            if st.s and Prefs.autoCycle and not short then
                if cycleAt == 0 then cycleAt = now + Prefs.autoCycleTime * 1000
                elseif now > cycleAt then cycleAt = now + Prefs.autoCycleTime * 1000 Ctl.Tone(Ctl.Next()) end
            else cycleAt = 0 end

            if st.s and Prefs.intersection and speed > 7.0 and Ctl.driver and junctionAhead(veh, speed) then Ctl.Short(Ctl.setup.fast, 2.5) end
            signals(veh)
            wave(veh, now)

            if Ctl.aim then
                local a, sent = Aim(), st.p
                Ctl.aim = a
                if sent and (math.abs(a[1] - sent[1]) > 2 or math.abs(a[2] - sent[2]) > 2) then Ctl.Set({ p = a }) end
            end

            if Config.Battery.enabled and Config.Battery.minutes > 0 and st.l > 0 and not GetIsVehicleEngineRunning(veh) then
                engineOff = engineOff or now
                if now - engineOff > Config.Battery.minutes * 60000 then Ctl.Set({ l = 0, s = false, a = false, d = false, al = false, ar = false, t = 0, p = false }) Ctl.aim = nil engineOff = nil end
            else engineOff = nil end

            if st.l == 0 then remindAt = now + Config.ReminderMinutes * 60000
            elseif Prefs.reminder and now > remindAt then remindAt = now + Config.ReminderMinutes * 60000 UI.Click('remind') end

            UI.Speed(math.floor(speed * (Config.SpeedUnit == 'kmh' and 3.6 or 2.236936) + 0.5))
            Wait(250)
        end
        for obj in pairs(green) do if DoesEntityExist(obj) then SetEntityTrafficlightOverride(obj, 3) end end
        green, running = {}, false
    end)
end
