-- Patrol plate reader. No thread runs while it is off.
-- also used by the CAD
function IsPatrol(veh)
    if veh == 0 then return false end
    if Config.CAD.classes[GetVehicleClass(veh)] then return true end
    local model = GetEntityModel(veh)
    for _, name in ipairs(Config.CAD.models) do if joaat(name) == model then return true end end
    return false
end

if not Config.ALPR.enabled then
    RegisterNUICallback('alpr', function(_, cb) cb({ ok = false, error = 'ALPR is turned off on this server.' }) end)
    return
end

local A = Config.ALPR
local on, locked = false, false
local held, pins = {}, {}  -- wanted plates locked in their slot, places of recent hits
local moving = false
local sent = {}          -- [plate] = game time of the last report

local function speedOf(veh) return math.floor(GetEntitySpeed(veh) * (Config.SpeedUnit == 'kmh' and 3.6 or 2.236936) + 0.5) end

local function limitAt(pos)
    local a = GetStreetNameAtCoord(pos.x, pos.y, pos.z)
    return A.limits[GetStreetNameFromHashKey(a)] or A.limits.default, GetStreetNameFromHashKey(a)
end

-- nearest vehicle in a lane-wide strip ahead of (dir 1) or behind (dir -1) the car
local function find(own, pool, dir)
    local best, dist = nil, A.range
    for _, veh in ipairs(pool) do
        if veh ~= own then
            local rel = GetOffsetFromEntityGivenWorldCoords(own, GetEntityCoords(veh))
            local ahead = rel.y * dir
            if ahead > 2.0 and ahead < dist and math.abs(rel.x) < A.width / 2 + ahead * 0.08 and math.abs(rel.z) < 6.0 then best, dist = veh, ahead end
        end
    end
    return best
end

local function side(name, veh, street)
    local h = held[name]
    if h and GetGameTimer() < h.till then
        if veh and Trim(GetVehicleNumberPlateText(veh)) == h.plate then h.speed = speedOf(veh) end
        return h
    end
    held[name] = nil
    if not veh then return nil end
    local plate = Trim(GetVehicleNumberPlateText(veh))
    local s = sent[plate]
    local now = GetGameTimer()
    if plate ~= '' and NetworkGetEntityIsNetworked(veh) and (not s or now - s.at > A.relog * 1000) then
        s = { at = now }
        sent[plate] = s
        local net = NetworkGetNetworkIdFromEntity(veh)
        CreateThread(function()
            local res = Request('alpr:read', { net = net, side = name, street = street })
            if not res.ok or type(res.data) ~= 'table' then return end
            s.hit = res.data.hit
            if res.data.seen and MDT.open then UI('live', { event = 'alpr:read', payload = res.data.seen }) end
        end)
    end
    local out = { plate = plate, speed = speedOf(veh), hit = s and s.hit or nil }
    if out.hit and (A.lockHits or 0) > 0 and not s.held then
        s.held, out.locked, out.till = true, true, now + A.lockHits * 1000
        held[name] = out
    end
    return out
end

function ALPRStop()
    if not on then return end
    on, locked = false, false
    UI('alpr', false)
end

local function recent()
    local now = GetGameTimer()
    for i = #pins, 1, -1 do if now > pins[i].till then table.remove(pins, i) end end
    return pins
end
function ALPRPin(x, y)            -- a hit from any unit, shown on the small map for five minutes
    if type(x) ~= 'number' or type(y) ~= 'number' then return end
    pins[#pins + 1] = { x = x, y = y, till = GetGameTimer() + 300000 }
    if #pins > 6 then table.remove(pins, 1) end
end

local function start()
    if on then return true end
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if MDT.service ~= 'police' then return false, 'Police on duty only.' end
    if not IsPatrol(veh) then return false, 'Get into a patrol car first.' end
    on, sent, held = true, {}, {}
    CreateThread(function()
        while on do
            veh = GetVehiclePedIsIn(PlayerPedId(), false)
            if veh == 0 or not IsPatrol(veh) then break end
            if not locked then
                local pos = GetEntityCoords(veh)
                local limit, street = limitAt(pos)
                local pool = GetGamePool('CVehicle')
                UI('alpr', {
                    speed = speedOf(veh), limit = limit, unit = Config.SpeedUnit, x = pos.x, y = pos.y, heading = GetEntityHeading(veh), position = A.position,
                    front = side('front', find(veh, pool, 1), street), rear = side('rear', find(veh, pool, -1), street), hidden = IsPauseMenuActive() or MDT.open, pins = recent()
                })
            end
            Wait(A.interval)
        end
        ALPRStop()
    end)
    return true
end

function ALPRToggle()
    if on then ALPRStop() return true end
    return start()
end

RegisterNUICallback('alpr', function(_, cb)
    local ok, why = ALPRToggle()
    cb({ ok = ok, error = why, on = on })
end)
RegisterNUICallback('alprstate', function(_, cb) cb(on) end)

RegisterCommand(A.command, function()
    local ok, why = ALPRToggle()
    if not ok then Toast('warning', 'ALPR', why) end
end, false)
if A.key then RegisterKeyMapping(A.command, 'MDT: patrol plate reader', 'keyboard', A.key) end

-- place the reader with the mouse. With the siren controller open (O) it can be dragged too
RegisterCommand('alprmove', function()
    if moving or MDT.open or IsNuiFocused() then return end
    moving = true
    SetNuiFocus(true, true)
    UI('alpredit', { unit = Config.SpeedUnit, position = A.position })
end, false)
RegisterNUICallback('alprmoved', function(_, cb)
    cb(true)
    if not moving then return end
    moving = false
    SetNuiFocus(false, false)
    UI('alpredit', false)
end)
AddEventHandler('onResourceStop', function(res) if res == RES and moving then SetNuiFocus(false, false) end end)
CreateThread(function() TriggerEvent('chat:addSuggestion', '/alprmove', 'Move or resize the plate reader') end)

RegisterCommand('nzm_alprlock', function()
    if not on then return end
    locked = not locked
    UI('alprlock', locked)
end, false)
RegisterKeyMapping('nzm_alprlock', 'MDT: lock the plate reader', 'keyboard', A.lockKey or '')
