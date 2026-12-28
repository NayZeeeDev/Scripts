-- Answers the exports of dispatch scripts you do not run, so the robberies and shops on your server need no edits.
-- Which ones: Config.Dispatch.answerFor. Also the client half of a few phones.
local answers = Config.Dispatch.answerFor or {}

local function streetAt(pos)
    local a, b = GetStreetNameAtCoord(pos.x, pos.y, pos.z)
    local street, cross = GetStreetNameFromHashKey(a), b ~= 0 and GetStreetNameFromHashKey(b) or ''
    return cross ~= '' and street .. ' / ' .. cross or street
end

local function send(o)
    local pos = o.coords or GetEntityCoords(PlayerPedId())
    if type(pos) == 'table' and not pos.x then pos = { x = pos[1], y = pos[2], z = pos[3] } end
    o.coords = { x = pos.x, y = pos.y, z = pos.z or 0.0 }
    o.street = o.street or streetAt(vector3(pos.x + 0.0, pos.y + 0.0, (pos.z or 0.0) + 0.0))
    TriggerServerEvent('nzm:alert', o)
end

local function answer(res, name, fn)
    if not answers[res] then return end
    AddEventHandler(('__cfx_export_%s_%s'):format(res, name), function(set) if not Started(res) then set(fn) end end)
end

-- ═══════════════════════════════════════════════════════════
--  WHO AND WHERE   what cd_dispatch, qs-dispatch and rcore_dispatch hand to other scripts
-- ═══════════════════════════════════════════════════════════
local WINDS = { 'North', 'West', 'South', 'East' }
local function me()
    local ped = PlayerPedId()
    local pos, veh = GetEntityCoords(ped), GetVehiclePedIsIn(ped, false)
    local o = {
        ped = ped, coords = pos, street = streetAt(pos), zone = GetLabelText(GetNameOfZone(pos.x, pos.y, pos.z)),
        sex = GetEntityModel(ped) == `mp_f_freemode_01` and 'female' or 'male', heading = WINDS[math.floor(((GetEntityHeading(ped) + 45.0) % 360) / 90) + 1]
    }
    if veh ~= 0 then
        local key = GetDisplayNameFromVehicleModel(GetEntityModel(veh))
        local label = GetLabelText(key)
        local r, g, b = GetVehicleColor(veh)
        o.veh, o.model, o.plate, o.speed = veh, label ~= 'NULL' and label or key, Trim(GetVehicleNumberPlateText(veh)), GetEntitySpeed(veh) * 3.6
        o.colour = ('#%02x%02x%02x'):format(r, g, b)
    end
    return o
end

local function cdInfo()
    local o = me()
    return {
        ped = o.ped, coords = o.coords, street = o.street, street_1 = o.street, street_2 = o.zone, sex = o.sex, heading = o.heading .. ' Bound', speed = math.floor(o.speed or 0),
        vehicle = o.veh, vehicle_label = o.model or '', vehicle_plate = o.plate or '', vehicle_colour = o.colour or '', unique_id = tostring(math.random(1000000, 9999999))
    }
end
answer('cd_dispatch', 'GetPlayerInfo', cdInfo)
answer('cd_dispatch3d', 'GetPlayerInfo', cdInfo)
answer('qs-dispatch', 'GetPlayerInfo', cdInfo)
answer('rcore_dispatch', 'GetPlayerData', function()
    local o = me()
    local out = { ped = o.ped, coords = o.coords, street = o.street .. ', ' .. o.zone, street_1 = o.street, zone = o.zone, sex = o.sex }
    if o.veh then
        out.vehicle, out.vehicle_label, out.vehicle_plate, out.vehicle_colour, out.heading, out.speed = o.veh, o.model, o.plate, '/' .. o.colour, o.heading, ('%.0f km/h'):format(o.speed)
        out.vehicle_data = { vehicle_entity = o.veh, model = GetEntityModel(o.veh), model_form = o.model, model_string = o.model, plate = o.plate, color = o.colour, dispatch_color = '/' .. o.colour, heading = o.heading, speed = out.speed }
    end
    return out
end)

-- ═══════════════════════════════════════════════════════════
--  READY-MADE ALERTS OF ps-dispatch   name = { title, code, priority, jobs }
-- ═══════════════════════════════════════════════════════════
local PS = {
    VehicleTheft = { 'Vehicle theft', '10-35' }, Shooting = { 'Shots fired', '10-11', 1 }, Hunting = { 'Illegal hunting', '10-13' }, VehicleShooting = { 'Shots fired from a vehicle', '10-60', 1 },
    SpeedingVehicle = { 'Reckless driver', '10-11' }, Fight = { 'Fight in progress', '10-10' }, PrisonBreak = { 'Prison break', '10-90', 1 }, StoreRobbery = { 'Store robbery', '10-90', 1 },
    FleecaBankRobbery = { 'Fleeca bank robbery', '10-90', 1 }, PaletoBankRobbery = { 'Paleto bank robbery', '10-90', 1 }, PacificBankRobbery = { 'Pacific bank robbery', '10-90', 1 },
    VangelicoRobbery = { 'Vangelico robbery', '10-90', 1 }, HouseRobbery = { 'House robbery', '10-90' }, YachtHeist = { 'Yacht heist', '10-65', 1 }, DrugSale = { 'Drug sale', '10-13' },
    SuspiciousActivity = { 'Suspicious activity', '10-66', 3 }, CarJacking = { 'Carjacking', '10-35', 1 }, CarBoosting = { 'Car boosting', '10-50' }, SignRobbery = { 'Street sign theft', '10-35', 3 },
    InjuriedPerson = { 'Injured person', '10-69', 1, { 'ems' } }, DeceasedPerson = { 'Person not breathing', '10-69', 1, { 'ems' } }, EmsDown = { 'Medic down', '10-99', 1, { 'ems', 'leo' } },
    OfficerDown = { 'Officer down', '10-99', 1, { 'ems', 'leo' } }, OfficerBackup = { 'Officer needs backup', '10-32', 1 }, OfficerInDistress = { 'Officer in distress', '10-99', 1 }, Explosion = { 'Explosion', '10-80', 1 },
    ArtGalleryRobbery = { 'Art gallery robbery', '10-90', 1 }, HumaneRobbery = { 'Humane Labs robbery', '10-90', 1 }, TrainRobbery = { 'Train robbery', '10-90', 1 }, VanRobbery = { 'Security van robbery', '10-90', 1 },
    UndergroundRobbery = { 'Bunker robbery', '10-90', 1 }, DrugBoatRobbery = { 'Suspicious boat', '10-31' }, UnionRobbery = { 'Union Depository robbery', '10-90', 1 }, BobcatSecurityHeist = { 'Bobcat Security heist', '10-90', 1 }
}
local WITH_CAR = { VehicleTheft = true, VehicleShooting = true, SpeedingVehicle = true, CarJacking = true, CarBoosting = true }
for name, a in pairs(PS) do
    answer('ps-dispatch', name, function()
        local o, about = me(), nil
        if WITH_CAR[name] and o.model then about = o.model end
        send({ title = a[1], code = a[2], priority = a[3] or 2, jobs = a[4] or { 'leo' }, coords = o.coords, message = about, plate = about and o.plate or nil })
    end)
end
answer('ps-dispatch', 'CustomAlert', function(d)
    d = type(d) == 'table' and d or {}
    send({ title = d.message, code = d.code or d.dispatchCode, message = d.information or d.description or d.model, priority = (tonumber(d.priority) or 2) <= 1 and 1 or 2, jobs = d.jobs or d.job or { 'leo' }, coords = d.coords, plate = d.plate })
end)

-- ═══════════════════════════════════════════════════════════
--  OTHERS
-- ═══════════════════════════════════════════════════════════
answer('core_dispatch', 'addCall', function(code, title, info, coords, job)
    local about = {}
    for _, i in ipairs(type(info) == 'table' and info or {}) do about[#about + 1] = tostring(i.info or '') end
    send({ code = code, title = title, message = table.concat(about, ', '), coords = coords, jobs = job })
end)
answer('core_dispatch', 'sendDrugSellAlert', function(coords) send({ code = '10-13', title = 'Drug sale', coords = coords, jobs = 'police' }) end)
answer('tk_dispatch', 'addCall', function(d) send({ code = d.code, title = d.title, message = d.message, coords = d.coords, jobs = d.jobs, priority = tonumber(tostring(d.priority or 2):match('%d')) }) end)
answer('nn_dispatch', 'SendAlert', function(d) send({ code = d.code, title = d.title, message = d.message, coords = d.coords, jobs = d.jobs, priority = (tonumber(d.priority) or 2) + 1 }) end)
answer('kibra-dispatch', 'SendAlert', function(title, code, _, jobs) send({ code = code, title = title, jobs = jobs }) end)

-- ═══════════════════════════════════════════════════════════
--  PHONES THAT ONLY LISTEN TO THE PLAYER'S OWN GAME
-- ═══════════════════════════════════════════════════════════
local PHONE = {
    npwd = function(d) exports.npwd:createNotification({ notisId = 'nzm:' .. GetGameTimer(), appId = 'MESSAGES', content = d.message, secondaryTitle = d.title, keepOpen = false, duration = 8000, path = '/' }) end,
    qsmail = function(d) TriggerServerEvent(d.res .. ':server:sendNewMail', { sender = d.sender, subject = d.subject, message = d.message, button = {} }) end,
    roadmail = function(d) exports['roadphone']:sendMail({ sender = d.sender, subject = d.subject, message = d.message }) end
}
RegisterNetEvent('nzm:phone', function(action, data)
    if not PHONE[action] then return end
    local ok, err = pcall(PHONE[action], data)
    if not ok then Debug('phone ' .. action, err) end
end)
