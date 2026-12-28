--[[
    nayzeee-cryptomining - hands-on care: cleaning racks with compressed air, repasting, measuring, repairing,
    wiring, refuelling, extinguishing, and the thermal camera
]]

Service = { open = nil }

local busy, shown

local function anim(dict, name, flag) if Grid.LoadAnim(dict) then TaskPlayAnim(PlayerPedId(), dict, name, 4.0, -4.0, -1, flag or 49, 0.0, false, false, false) end end

--- A prop in the right hand. Returns the object.
local function hold(model, p, r)
    local hash = Grid.LoadModel(model)
    if not hash then return nil end
    local ped = PlayerPedId()
    local e = CreateObjectNoOffset(hash, GetEntityCoords(ped), false, false, false)
    SetEntityCollision(e, false, false)
    SetModelAsNoLongerNeeded(hash)
    AttachEntityToEntity(e, ped, GetPedBoneIndex(ped, 57005), p[1], p[2], p[3], r[1], r[2], r[3], true, true, false, false, 2, true)
    return e
end

local function puff(effect, at, scale, dir)
    RequestNamedPtfxAsset('core')
    local stop = GetGameTimer() + 1500
    while not HasNamedPtfxAssetLoaded('core') do if GetGameTimer() > stop then return end Wait(10) end
    UseParticleFxAsset('core')
    StartParticleFxNonLoopedAtCoord(effect, at.x, at.y, at.z, 0.0, 0.0, dir or 0.0, scale, false, false, false)
end

--- Timed work with an animation and a progress line. game() may run instead of the wait and returns the result.
function Service.Run(where, args, label, dict, name, prop, game)
    if busy then return nil end
    busy = true
    local b = Grid.Call('work:' .. where, args)
    if not b.ok then busy = false Grid.Toast('error', nil, b.err) return nil end
    anim(dict, name)
    local held = prop and hold(prop[1], prop[2], prop[3])
    local ped, start, result, gone = PlayerPedId(), GetGameTimer(), nil, false
    if game then result = game(b.data) gone = result == nil
    else
        SendNUIMessage({ action = 'progress', label = label, ms = b.data.ms })
        while GetGameTimer() - start < b.data.ms do
            Wait(0)
            DisableControlAction(0, 24, true) DisableControlAction(0, 25, true) DisableControlAction(0, 30, true) DisableControlAction(0, 31, true)
            if IsDisabledControlJustPressed(0, 177) or IsEntityDead(ped) or not Grid.inside then gone = true break end
        end
        SendNUIMessage({ action = 'progress' })
    end
    -- a quick hand still needs the least time the job takes
    while not gone and GetGameTimer() - start < b.data.ms * 0.92 do Wait(50) if not Grid.inside then gone = true end end
    if held and DoesEntityExist(held) then DeleteEntity(held) end
    StopAnimTask(ped, dict, name, 2.0)
    local r
    if gone then if Grid.inside then Grid.Call('work:cancel') end
    else
        r = Grid.Call('work:finish', { token = b.data.token, result = result })
        if not r.ok then Grid.Toast('error', nil, r.err) end
    end
    busy = false
    return r and r.ok and (r.data or true) or nil
end

local GRIP = { 0.10, 0.02, -0.02 }

-- ── at racks and machines ───────────────────────────────────────────────────
local swipe

--- Compressed air: wipe the dust off the picture, the rack in front of the camera loses its layer
function Service.Dust(id)
    local e, ent = World.list[id], World.Entity(id)
    if not e or not ent or Grid.Busy() then return end
    local _, _, h = Placement.Size(e.item)
    local at = GetOffsetFromEntityInWorldCoords(ent, 0.0, 0.0, h * 0.62)
    local from = GetOffsetFromEntityInWorldCoords(ent, 0.0, -1.35, h * 0.62 + 0.12)
    Service.open = 'dust'
    local r = Service.Run('equipment', { kind = 'dust', equip = id }, nil, 'timetable@gardener@filling_can', 'gar_ig_5_filling_can', { 'nz_air_can', GRIP, { -90.0, 0.0, 0.0 } }, function(d)
        Room.Camera(from, at, 50.0, 600)
        SetNuiFocus(true, true)
        swipe = { done = nil, ent = ent, h = h }
        SendNUIMessage({ action = 'dust', level = d.info.dust, ms = d.ms })
        local stop = GetGameTimer() + d.ms + 60000
        while swipe.done == nil and GetGameTimer() < stop and Grid.inside and not IsEntityDead(PlayerPedId()) do Wait(50) end
        local v = swipe.done
        SendNUIMessage({ action = 'dust' })
        SetNuiFocus(false, false)
        return v and v > 0 and v or nil
    end)
    Room.CameraOff(500)
    Service.open, swipe = nil, nil
    if r then Grid.Toast('success', nil, r.left and r.left > 3 and ('Still %d%% dust left'):format(r.left) or 'The rack is clean') end
end

RegisterNUICallback('dust:puff', function(a, cb)
    cb({})
    if not swipe or not DoesEntityExist(swipe.ent) then return end
    local at = GetOffsetFromEntityInWorldCoords(swipe.ent, ((tonumber(a.x) or 0.5) - 0.5) * 1.2, -0.25, swipe.h * (1.0 - (tonumber(a.y) or 0.5) * 0.8))
    puff('ent_anim_dusty_hands', at, 1.4)
    Room.Sound('air', nil, 0.35)
end)
RegisterNUICallback('dust:done', function(a, cb) cb({}) if swipe then swipe.done = tonumber(a.clean) or 0 end end)

function Service.Extinguish(id)
    if Grid.Busy() then return end
    local ent = World.Entity(id)
    local fx
    CreateThread(function()
        Wait(400)
        for _ = 1, 9 do
            if not busy or not ent or not DoesEntityExist(ent) then return end
            puff('exp_extinguisher', GetOffsetFromEntityInWorldCoords(ent, (math.random() - 0.5) * 0.8, -0.3, 0.5), 0.5)
            Room.Sound('air', nil, 0.5)
            Wait(480)
        end
    end)
    if Service.Run('equipment', { kind = 'extinguish', equip = id }, 'Putting out the fire', 'weapons@misc@fire_ext', 'fire_med', { 'prop_fire_exting_1b', { 0.10, 0.0, 0.0 }, { -90.0, 0.0, 180.0 } }) then Grid.Toast('success', nil, 'The fire is out') end
    return fx
end

function Service.Refuel(id)
    if Grid.Busy() then return end
    local r = Service.Run('equipment', { kind = 'refuel', equip = id }, 'Refuelling', 'timetable@gardener@filling_can', 'gar_ig_5_filling_can', { 'prop_jerrycan_01a', { 0.36, 0.0, 0.02 }, { -90.0, 270.0, 0.0 } })
    if r then Grid.Toast('success', nil, ('%d litres in the tank'):format(r.fuel)) end
end

function Service.Canister(id)
    if Grid.Busy() then return end
    if Service.Run('equipment', { kind = 'canister', equip = id }, 'Refilling the canister', 'mini@repair', 'fixing_a_ped') then Grid.Toast('success', nil, 'The suppression is ready again') end
end

--- From the assembly panel: new risers or cables
RegisterNUICallback('work:kit', function(a, cb)
    local id = Bench.active
    if not id then return cb({ ok = false }) end
    SetNuiFocus(false, false)
    local r = Service.Run('equipment', { kind = 'kit', equip = id, what = a.what }, a.what == 'riser' and 'Fitting shielded risers' or 'Laying dedicated cables', 'mini@repair', 'fixing_a_ped')
    if Bench.active == id then SetNuiFocus(true, true) Bench.Refresh() end
    cb({ ok = r ~= nil })
end)

-- ── repair bench ────────────────────────────────────────────────────────────
local function clearPart() if shown and DoesEntityExist(shown) then DeleteEntity(shown) end shown = nil end

local function sync()
    local d = Grid.Try('service:open')
    if not d then return false end
    SendNUIMessage({ action = 'service', data = d })
    return true
end

function Service.Open(id)
    local ent = World.Entity(id)
    if not ent or Grid.Busy() then return end
    Service.open = id
    if not sync() then Service.open = nil return end
    TaskTurnPedToFaceEntity(PlayerPedId(), ent, 600)
    Room.Camera(GetOffsetFromEntityInWorldCoords(ent, -0.55, -1.05, 1.62), GetOffsetFromEntityInWorldCoords(ent, 0.05, 0.05, 0.92), 44.0, 700)
    SetNuiFocus(true, true)
end

function Service.Close()
    if not Service.open then return end
    if Service.open == 'dust' then if swipe then swipe.done = 0 end return end
    Service.open = nil
    clearPart()
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'service' })
    Room.CameraOff(500)
    if busy then CreateThread(function() Grid.Call('work:cancel') end) end
end

--- The part lies on the mat
RegisterNUICallback('service:show', function(a, cb)
    cb({})
    clearPart()
    local ent, d = World.Entity(Service.open), Catalog.Items[a.item]
    if not ent or not d then return end
    local hash = Grid.LoadModel(d.model)
    if not hash or not Service.open then return end
    shown = CreateObjectNoOffset(hash, GetEntityCoords(ent), false, false, false)
    SetEntityCollision(shown, false, false)
    SetModelAsNoLongerNeeded(hash)
    local gpu = d.cat == 'gpu'
    AttachEntityToEntity(shown, ent, 0, -0.18, gpu and 0.06 or -0.06, gpu and 0.945 or 0.905, 0.0, gpu and 90.0 or 0.0, gpu and 90.0 or 0.0, false, false, false, false, 2, true)
end)

local LABEL = { repaste = 'Cleaning the chip and applying fresh paste', bench = 'Running the benchmark', repair = 'Soldering in new parts' }
local TOOL = { repaste = { 'nz_paste_syringe', GRIP, { -90.0, 0.0, 0.0 } }, repair = { 'nz_prop_screwdriver', GRIP, { -80.0, 0.0, 10.0 } }, measure = { 'nz_meter_probe', GRIP, { -80.0, 0.0, 10.0 } }, bench = { 'nz_diag_tablet', { 0.14, 0.03, -0.04 }, { -110.0, 10.0, 0.0 } } }
local answer

RegisterNUICallback('service:do', function(a, cb)
    if type(Service.open) ~= 'string' or Service.open == 'dust' or busy then return cb({ ok = false }) end
    if a.kind == 'measure' then
        answer = nil
        local r = Service.Run('service', { kind = 'measure', serial = a.serial }, nil, 'mini@repair', 'fixing_a_ped', TOOL.measure, function(d)
            SendNUIMessage({ action = 'meter', points = d.info, ms = d.ms })
            local stop = GetGameTimer() + 80000
            while answer == nil and GetGameTimer() < stop and Service.open do Wait(50) end
            return answer
        end)
        if Service.open then sync() end
        return cb({ ok = r ~= nil, data = r })
    end
    local r = Service.Run('service', { kind = a.kind, serial = a.serial }, LABEL[a.kind], 'mini@repair', 'fixing_a_ped', TOOL[a.kind])
    if Service.open then sync() end
    cb({ ok = r ~= nil, data = r })
end)
RegisterNUICallback('service:answer', function(a, cb) cb({}) answer = tonumber(a.point) or 0 end)

-- ── thermal camera ──────────────────────────────────────────────────────────
local thermal

local function colour(t)
    local k = math.max(0.0, math.min(1.0, (t - 30) / 60))
    if k < 0.33 then return 40, math.floor(60 + 400 * k), 200 - math.floor(300 * k) end
    if k < 0.66 then return math.floor(60 + (k - 0.33) * 580), 200, 40 end
    return 250, math.floor(200 - (k - 0.66) * 560), 30
end

local function sheet(ent, x0, z0, x1, z1, y, r, g, b, a)
    local p = { GetOffsetFromEntityInWorldCoords(ent, x0, y, z0), GetOffsetFromEntityInWorldCoords(ent, x1, y, z0), GetOffsetFromEntityInWorldCoords(ent, x1, y, z1), GetOffsetFromEntityInWorldCoords(ent, x0, y, z1) }
    for _, t in ipairs({ { 1, 2, 3 }, { 1, 3, 4 }, { 3, 2, 1 }, { 4, 3, 1 } }) do
        local q, w, e = p[t[1]], p[t[2]], p[t[3]]
        DrawPoly(q.x, q.y, q.z, w.x, w.y, w.z, e.x, e.y, e.z, r, g, b, a)
    end
end

--- Hot racks, dry or failing cards and overloaded cables light up. Only runs while the camera is in the hand.
function Service.Thermal()
    if thermal then thermal = nil return end
    if Grid.Busy() or not Grid.inside then return end
    local d = Grid.Try('thermal')
    if not d then return end
    thermal = { data = d, at = GetGameTimer() }
    local mine = thermal
    anim('amb@world_human_security_shine_torch@male@base', 'base')
    local held = hold('nz_thermal_wand', { 0.12, 0.03, 0.0 }, { -90.0, 0.0, 0.0 })
    SetTimecycleModifier('heliGunCam')
    SetTimecycleModifierStrength(0.55)
    SendNUIMessage({ action = 'hints', title = 'Thermal camera', keys = { { 'Backspace', 'Put away', true } } })
    CreateThread(function()
        while thermal == mine and Grid.inside do
            Wait(3000)
            local n = thermal == mine and Grid.Call('thermal')
            if n and n.ok then mine.data = n.data end
        end
    end)
    CreateThread(function()
        while thermal == mine and Grid.inside and not IsEntityDead(PlayerPedId()) do
            Wait(0)
            if IsControlJustPressed(0, 177) or IsPauseMenuActive() then break end
            local me = GetEntityCoords(PlayerPedId())
            for _, x in ipairs(mine.data) do
                local ent, e = World.Entity(x.id), World.list[x.id]
                if ent and e and #(GetEntityCoords(ent) - me) < 14.0 then
                    local w, dp, h = Placement.Size(e.item)
                    local r, g, b = colour(x.temp)
                    sheet(ent, -w / 2, 0.03, w / 2, h, -dp / 2 - 0.02, r, g, b, 70)
                    local seats = Props.Mounts[Catalog.Items[e.item].model]
                    for slot, t in pairs(x.spots or {}) do
                        local m = seats and seats[(slot:gsub('^gpu_', 'gpu_slot_'))]
                        if m then local r2, g2, b2 = colour(t) sheet(ent, m[1] - 0.04, m[3], m[1] + 0.04, m[3] + 0.15, -dp / 2 - 0.03, r2, g2, b2, 190) end
                    end
                    if x.wire > 1.0 then local r3, g3, b3 = colour(45 + x.wire * 30) sheet(ent, -w / 2, 0.02, w / 2, 0.07, -dp / 2 - 0.04, r3, g3, b3, 200) end
                    local top = GetOffsetFromEntityInWorldCoords(ent, 0.0, -dp / 2, h + 0.10)
                    local on, sx, sy = GetScreenCoordFromWorldCoord(top.x, top.y, top.z)
                    if on then
                        SetTextFont(4) SetTextScale(0.0, 0.38) SetTextColour(255, 255, 255, 230) SetTextCentre(true) SetTextOutline()
                        BeginTextCommandDisplayText('STRING') AddTextComponentSubstringPlayerName(('%.0f °C%s'):format(x.temp, x.note and '  ' .. x.note or '')) EndTextCommandDisplayText(sx, sy)
                    end
                end
            end
        end
        if held and DoesEntityExist(held) then DeleteEntity(held) end
        StopAnimTask(PlayerPedId(), 'amb@world_human_security_shine_torch@male@base', 'base', 2.0)
        SendNUIMessage({ action = 'hints' })
        if thermal == mine then thermal = nil end
        if Grid.inside then SetTimecycleModifier(Room.state and Room.state.light and Config.Room.lit or Config.Room.dark) SetTimecycleModifierStrength(Config.Room.strength) end
    end)
end

function Service.Busy() return busy or Service.open ~= nil or thermal ~= nil end
function Service.Stop() thermal = nil Service.Close() end
