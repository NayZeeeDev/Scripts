-- Dead drops (props + third eye), police tips/search, credit enforcers, turf zone blips + "someone's on your turf".
local DD = Config.DeadDrops
local target = exports.ox_target
local Drops = {}       -- [id] = { obj, blip, target, police }

---------------------------------------------------------------------------
-- hood zone blips (colour = owned or free)
---------------------------------------------------------------------------
local ZoneBlips = {}

-- The game has no polygon blip. A drawn zone is filled with thin rectangles lined up with its longest side,
-- so a city block looks exact and odd shapes get slightly stepped edges.
local STRIPS = 14
local function polygonBlips(points, style)
    local n, best, deg = #points, 0, 0
    for i = 1, n do
        local a, b = points[i], points[i % n + 1]
        local len = (b.x - a.x) ^ 2 + (b.y - a.y) ^ 2
        if len > best then best, deg = len, math.floor(math.deg(math.atan(b.y - a.y, b.x - a.x)) + 0.5) end
    end
    local c, s = math.cos(math.rad(deg)), math.sin(math.rad(deg))
    local p, lo, hi = {}, math.huge, -math.huge
    for i, v in ipairs(points) do      -- turn the shape so its longest side lies flat
        p[i] = { x = v.x * c + v.y * s, y = v.y * c - v.x * s }
        lo, hi = math.min(lo, p[i].y), math.max(hi, p[i].y)
    end
    local h = (hi - lo) / STRIPS
    for k = 1, STRIPS do
        local y, cuts = lo + (k - 0.5) * h, {}
        for i = 1, n do
            local a, b = p[i], p[i % n + 1]
            if (a.y <= y) ~= (b.y <= y) then cuts[#cuts + 1] = a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x) end
        end
        table.sort(cuts)
        for i = 1, #cuts - 1, 2 do
            local x, w = (cuts[i] + cuts[i + 1]) / 2, cuts[i + 1] - cuts[i]
            local b = AddBlipForArea(x * c - y * s, x * s + y * c, 0.0, w, h)
            SetBlipRotation(b, deg % 360)
            style(b)
        end
    end
end
local function drawZones(list)
    for _, b in ipairs(ZoneBlips) do RemoveBlip(b) end
    ZoneBlips = {}
    if not Config.Street.zoneBlips then return end
    local T = Config.Territory
    for _, z in ipairs(list or {}) do
        local function style(b)
            SetBlipHighDetail(b, true)
            SetBlipColour(b, (T.enabled and z.owner) and T.blip.owned or T.blip.free)
            SetBlipAlpha(b, T.blip.alpha or 140)
            SetBlipAsShortRange(b, true)
            ZoneBlips[#ZoneBlips + 1] = b
        end
        if z.points then polygonBlips(z.points, style) else style(AddBlipForRadius(z.x, z.y, z.z, z.radius)) end
    end
end
CreateThread(function()
    while not GlobalState.csZones do Wait(1000) end
    drawZones(GlobalState.csZones)
end)
AddStateBagChangeHandler('csZones', 'global', function(_, _, value) drawZones(value) end)
AddEventHandler('cs_drugselling:client:overridesChanged', function(paths)
    for _, p in ipairs(paths) do
        if p == 'Street.zoneBlips' or p:sub(1, 10) == 'Territory.' then return drawZones(GlobalState.csZones) end
    end
end)

RegisterNetEvent('cs_drugselling:client:turfAlert', function(d)
    CS.notify('warning', ('Somebody is selling on your turf at %s.'):format(d.label), 'Turf', 'flag')
    local b = AddBlipForCoord(d.coords.x, d.coords.y, d.coords.z)
    SetBlipSprite(b, 161)
    SetBlipColour(b, 1)
    SetBlipScale(b, 1.0)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName('Turf: outsider selling'); EndTextCommandSetBlipName(b)
    SetTimeout(60000, function() RemoveBlip(b) end)
end)

---------------------------------------------------------------------------
-- dead drops
---------------------------------------------------------------------------
local function clearDrop(id)
    local d = Drops[id]
    if not d then return end
    if d.obj and DoesEntityExist(d.obj) then
        target:removeLocalEntity(d.obj)
        DeleteEntity(d.obj)
    end
    if d.zone then target:removeZone(d.zone) end
    if d.blip then RemoveBlip(d.blip) end
    Drops[id] = nil
end

local function spawnProp(x, y, z, w)
    if not CS.model(DD.model, 5000) then return end
    local obj = CreateObject(DD.model, x, y, z, false, false, false)
    SetEntityHeading(obj, w or 0.0)
    PlaceObjectOnGroundProperly(obj)
    FreezeEntityPosition(obj, true)
    SetModelAsNoLongerNeeded(DD.model)
    return obj
end

local function dropBlip(x, y, z, label, colour)
    local b = AddBlipForCoord(x, y, z)
    SetBlipSprite(b, 478)
    SetBlipColour(b, colour or 1)
    SetBlipScale(b, 0.85)
    SetBlipRoute(b, colour ~= 3)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName(label); EndTextCommandSetBlipName(b)
    return b
end

-- a spot on a street 250-700 m away (when the server has no fixed spots)
local function pickSpot(dist)
    local me = GetEntityCoords(PlayerPedId())
    for _ = 1, 25 do
        local a = math.random() * math.pi * 2
        local r = math.random(dist.min, dist.max)
        local p = vec3(me.x + math.cos(a) * r, me.y + math.sin(a) * r, me.z)
        local ok, node = GetClosestVehicleNode(p.x, p.y, p.z, 1, 3.0, 0)
        if ok then
            local okSafe, safe = GetSafeCoordForPed(node.x, node.y, node.z, true, 16)
            local spot = okSafe and safe or node
            local d = #(spot - me)
            if d >= dist.min * 0.6 and d <= dist.max * 1.4 then
                local street = GetStreetNameFromHashKey(GetStreetNameAtCoord(spot.x, spot.y, spot.z))
                return spot, street
            end
        end
        Wait(0)
    end
end

local function placeDrop(r)
    local d = { id = r.id }
    Drops[r.id] = d
    d.obj = spawnProp(r.x, r.y, r.z, r.w)
    d.blip = dropBlip(r.x, r.y, r.z, 'Dead drop', 1)
    SetNewWaypoint(r.x, r.y)
    if d.obj then
        target:addLocalEntity(d.obj, { {
            name = 'cs_drop_leave', icon = 'fas fa-sack-dollar', label = 'Leave the stash bag', distance = 2.0,
            canInteract = function() return Drops[r.id] and not Drops[r.id].left and CS.myBag() ~= false and CS.myBag() ~= nil end,
            onSelect = function()
                local done = lib.progressBar({ duration = 2500, label = 'Stashing the bag', canCancel = true,
                    disable = { move = true, car = true, combat = true }, anim = { dict = 'pickup_object', clip = 'pickup_low' } })
                if not done then return end
                local ok, msg = lib.callback.await('cs_drugselling:drops:leave', false, r.id)
                CS.notify(ok and 'success' or 'error', msg)
                if ok and Drops[r.id] then
                    Drops[r.id].left = true
                    if Drops[r.id].blip then RemoveBlip(Drops[r.id].blip) Drops[r.id].blip = nil end
                end
            end,
        } })
    end
    -- the drop runs out
    SetTimeout((r.expires or 900) * 1000 + 5000, function() if Drops[r.id] and not Drops[r.id].left then clearDrop(r.id) end end)
end

-- the phone said "Got a drop spot?" and the dealer said yes
function CS.makeDrop(fenceId, r)
    CreateThread(function()
        local pos, street
        if r.fixed then
            pos, street = vec3(r.x, r.y, r.z), r.label or GetStreetNameFromHashKey(GetStreetNameAtCoord(r.x, r.y, r.z))
        else
            pos, street = pickSpot(r.distance or DD.distance)
        end
        if not pos then return CS.notify('error', 'He could not find a spot. Try again.') end
        local ok, res = lib.callback.await('cs_drugselling:drops:create', false, fenceId, { x = pos.x, y = pos.y, z = pos.z, w = r.w or 0.0 }, street)
        if not ok then return CS.notify('error', res) end
        placeDrop(res)
    end)
end

-- police: a tip about a drop (or a stakeout caught one)
RegisterNetEvent('cs_drugselling:client:dropTip', function(r)
    CS.notify('inform', ('Tip: a stash bag was just left %s. Search it before somebody picks it up.'):format(r.street and ('on ' .. r.street) or 'nearby'), 'Dispatch', 'tower-broadcast')
    local d = { id = r.id, police = true }
    Drops[r.id] = d
    d.blip = dropBlip(r.x, r.y, r.z, 'Dead drop (tip)', 3)
    d.zone = target:addSphereZone({ coords = vec3(r.x, r.y, r.z + 0.4), radius = 1.5, debug = false, options = { {
        name = 'cs_drop_search', icon = 'fas fa-magnifying-glass', label = 'Search the drop', distance = 2.5,
        onSelect = function()
            local done = lib.progressBar({ duration = DD.searchTime or 4000, label = 'Searching', canCancel = true,
                disable = { move = true, car = true, combat = true }, anim = { dict = 'amb@prop_human_bum_bin@base', clip = 'base' } })
            if not done then return end
            local ok, msg = lib.callback.await('cs_drugselling:drops:search', false, r.id)
            CS.notify(ok and 'success' or 'error', msg)
        end,
    } } })
end)

RegisterNetEvent('cs_drugselling:client:dropGone', function(id) clearDrop(id) end)

---------------------------------------------------------------------------
-- credit: the dealer sends people
---------------------------------------------------------------------------
local Enforcers = {}
RegisterNetEvent('cs_drugselling:client:enforcers', function(d)
    local e = d.e or Config.Credit.enforcers
    local me = PlayerPedId()
    if IsEntityDead(me) then return end
    CS.notify('error', ('%s sent people for his money. Watch your back.'):format(d.fence or 'Your dealer'), 'Debt', 'gun')
    AddRelationshipGroup('CS_ENFORCERS')
    SetRelationshipBetweenGroups(5, `CS_ENFORCERS`, `PLAYER`)
    SetRelationshipBetweenGroups(5, `PLAYER`, `CS_ENFORCERS`)
    for i = 1, e.count or 2 do
        local model = joaat(e.models[math.random(#e.models)])
        if CS.model(model, 5000) then
            local back = GetOffsetFromEntityInWorldCoords(me, math.random(-12, 12) + 0.0, -35.0 - i * 3.0, 0.0)
            local ok, spot = GetSafeCoordForPed(back.x, back.y, back.z, false, 16)
            spot = ok and spot or back
            local ped = CreatePed(4, model, spot.x, spot.y, spot.z, GetEntityHeading(me), true, true)
            SetModelAsNoLongerNeeded(model)
            SetPedRelationshipGroupHash(ped, `CS_ENFORCERS`)
            GiveWeaponToPed(ped, joaat(e.weapon or 'WEAPON_PISTOL'), 120, false, true)
            SetPedArmour(ped, e.armour or 0)
            SetPedAccuracy(ped, e.accuracy or 35)
            SetPedCombatAttributes(ped, 46, true)
            SetPedCombatAbility(ped, 1)
            SetPedFleeAttributes(ped, 0, false)
            SetPedDropsWeaponsWhenDead(ped, false)
            CS.OwnPeds[ped] = true
            TaskCombatPed(ped, me, 0, 16)
            Enforcers[#Enforcers + 1] = ped
        end
    end
    -- they leave after a few minutes (or once you're down)
    SetTimeout(240000, function()
        for _, ped in ipairs(Enforcers) do
            if DoesEntityExist(ped) then
                ClearPedTasks(ped)
                TaskWanderStandard(ped, 10.0, 10)
                SetPedAsNoLongerNeeded(ped)
            end
        end
        Enforcers = {}
    end)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= CS.res then return end
    for id in pairs(Drops) do clearDrop(id) end
    for _, b in ipairs(ZoneBlips) do RemoveBlip(b) end
    for _, ped in ipairs(Enforcers) do if DoesEntityExist(ped) then DeleteEntity(ped) end end
end)
