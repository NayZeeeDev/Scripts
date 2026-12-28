--[[
    nayzeee-cryptomining - the building itself: shell, lamps, breaker panels, warning beacons, furniture,
    cameras. Everything is local. Nothing here runs per frame, only while something moves.
]]

Room = { state = nil, panels = {} }

local shell, lamps, laptop, decor = nil, nil, nil, {}
local flicker = 0
local abs = math.abs

local function del(e) if e and DoesEntityExist(e) then DeleteEntity(e) end end

local function put(model, x, y, z, h)
    local hash = Grid.LoadModel(model)
    if not hash then return nil end
    local e = CreateObjectNoOffset(hash, x + 0.0, y + 0.0, z + 0.0, false, false, false)
    SetEntityHeading(e, (h or 0) + 0.0)
    FreezeEntityPosition(e, true)
    SetModelAsNoLongerNeeded(hash)
    return e
end

--- Sound of the page, louder when closer
function Room.Sound(name, at, volume)
    local v = volume or 0.6
    if at then v = v * math.max(0.0, 1.0 - #(GetEntityCoords(PlayerPedId()) - at) / 22.0) end
    if v > 0.02 then SendNUIMessage({ action = 'sound', name = name, volume = v }) end
end

-- ── light ───────────────────────────────────────────────────────────────────
-- Outside light is switched off for the whole visit; the modifier only changes with the lamps.
local function look(lit)
    SetTimecycleModifier(lit and Config.Room.lit or Config.Room.dark)
    SetTimecycleModifierStrength(Config.Room.strength)
end

local function light(on, quick)
    flicker = flicker + 1
    local mine, o = flicker, Grid.Origin()
    if not on then del(lamps) lamps = nil look(false) return end
    if lamps then return end
    CreateThread(function()
        local model = Config.Shells[Grid.inside.shell].model .. '_lights'
        -- tubes strike a few times before they stay on
        for _, ms in ipairs(quick and {} or { 60, 110, 70, 190 }) do
            if mine ~= flicker or not Grid.inside then return end
            local e = put(model, o.x, o.y, o.z)
            look(true) Wait(ms) del(e) look(false) Wait(ms)
        end
        if mine ~= flicker or not Grid.inside or lamps then return end
        lamps = put(model, o.x, o.y, o.z)
        look(true)
        if mine ~= flicker then del(lamps) lamps = nil look(false) end
    end)
    if not quick then Room.Sound('lights', nil, 0.5) end
end

-- ── breaker panels ──────────────────────────────────────────────────────────
local ON, OFF, DOOR = 8.0, 172.0, -112.0

local function offset(p, v) return vector3(p.x + v[1], p.y + v[2], p.z + v[3]) end

local function turn(e, from, to, ms, axis)
    if not e then return end
    local start = GetGameTimer()
    while DoesEntityExist(e) do
        local t = math.min(1.0, (GetGameTimer() - start) / ms)
        local v = from + (to - from) * t * t * (3 - 2 * t)
        SetEntityRotation(e, axis == 'z' and 0.0 or v + 0.0, 0.0, axis == 'z' and v + 0.0 or 0.0, 2, true)
        if t >= 1 then return end
        Wait(0)
    end
end

--- Which circuits a panel shows: the first one everything up to row C, the second one the rest
local function list(shellId, n)
    local all, two = Catalog.Circuits(shellId), #Config.Shells[shellId].panels > 1
    if not two then return all end
    local out = {}
    for _, k in ipairs(all) do
        local r = tonumber(k:match('^row(%d)$'))
        if n == 1 and (k == 'light' or r and r <= 3) or n == 2 and (r and r > 3 or k == 'hvac' or k == 'aux') then out[#out + 1] = k end
    end
    return out
end

-- every circuit has its own place on the panel, next to its printed label
local SEAT = { light = 1, row1 = 2, row2 = 3, row3 = 4, row4 = 5, row5 = 6, row6 = 7, hvac = 8, aux = 9 }

local function buildPanels(shellId)
    local o, B = Grid.Origin(), Props.Breaker
    for i, p in ipairs(Config.Shells[shellId].panels) do
        local at = vector3(o.x + p[1], o.y + p[2], o.z + B.z)
        local x = { at = at, circuits = list(shellId, i), toggles = {}, lever = OFF, box = put('nz_breaker_box', at.x, at.y, at.z) }
        local d, l = offset(at, B.door), offset(at, B.lever)
        x.door = put('nz_breaker_door', d.x, d.y, d.z)
        x.arm = put('nz_breaker_lever', l.x, l.y, l.z)
        if x.arm then SetEntityRotation(x.arm, OFF, 0.0, 0.0, 2, true) end
        for _, c in ipairs(x.circuits) do
            local t = offset(at, B.toggles[SEAT[c]])
            x.toggles[c] = { e = put('nz_breaker_toggle', t.x, t.y, t.z), led = offset(at, B.leds[SEAT[c]]) }
        end
        Room.panels[i] = x
        Target.Box('panel' .. i, vector3(at.x, at.y - 0.15, at.z + 0.45), vector3(0.9, 0.7, 1.3), 0.0, {
            { label = 'Power panel', icon = 'bolt', canInteract = function() return not Grid.Busy() end, onSelect = function() Panel.Open(i) end },
        })
    end
end

local function applyPanels(r)
    for _, x in ipairs(Room.panels) do
        local lever = r.lever and ON or OFF
        -- lamps: green = has power, red = dropped because of too much load, dark = off
        for k, t in pairs(x.toggles) do
            local want = r.circuits[k] == 'trip' and 'red' or r.main and r.circuits[k] == 'on' and 'green' or nil
            if t.lit ~= want then
                t.lit = want
                del(t.lamp)
                t.lamp = want and put('nz_breaker_led_' .. want, t.led.x, t.led.y, t.led.z) or nil
            end
        end
        if x.lever ~= lever then
            local from = x.lever
            x.lever = lever
            CreateThread(function() turn(x.arm, from, lever, 260) end)
        end
        for k, t in pairs(x.toggles) do
            local s = r.circuits[k]
            if t.state ~= s and t.e and DoesEntityExist(t.e) then
                t.state = s
                SetEntityRotation(t.e, s == 'on' and 18.0 or s == 'trip' and 0.0 or -18.0, 0.0, 0.0, 2, true)
            end
        end
        local m = 'nz_beacon_' .. r.beacon
        if x.beaconModel ~= m then
            x.beaconModel = m
            del(x.beacon)
            x.beacon = put(m, x.at.x, x.at.y - 0.115, x.at.z + 0.95)
        end
    end
end

function Room.Door(i, open)
    local x = Room.panels[i]
    if x and x.door then turn(x.door, open and 0.0 or DOOR, open and DOOR or 0.0, 520, 'z') end
end

-- ── furniture of the game, wherever the player has not put anything ─────────
local size = {} -- measured once per model

local function furnish()
    if not Grid.inside then return end
    local o, id = Grid.Origin(), Grid.inside.shell
    local taken = {}
    for _, e in pairs(World.list) do
        local w, d = Placement.Size(e.item)
        local x, y = Placement.Centre(e.item, e.x, e.y, e.h)
        if w and e.z < 2.4 then taken[#taken + 1] = Placement.Corners(x, y, w, d, e.h) end
    end
    for i, d in ipairs(Config.Shells[id].decor or {}) do
        if not size[d[1]] then
            local hash = Grid.LoadModel(d[1])
            if hash then
                local lo, hi = GetModelDimensions(hash)
                size[d[1]] = { lo, hi }
                SetModelAsNoLongerNeeded(hash)
            end
            if not Grid.inside or Grid.inside.shell ~= id then return end
        end
        local m, pos, box = size[d[1]], nil, nil
        if m then pos, box = Placement.Fit(id, m[1], m[2], d, taken) end
        if box then taken[#taken + 1] = box end
        local was = decor[i]
        if was and (not pos or abs(was.x - pos.x) + abs(was.y - pos.y) > 0.01) then del(was.e) decor[i] = nil end
        if pos and not decor[i] then decor[i] = { x = pos.x, y = pos.y, e = put(d[1], o.x + pos.x, o.y + pos.y, o.z + pos.z, pos.h) } end
    end
end

--- One at a time: loading models takes a moment, and equipment may change meanwhile
local fitting, again
function Room.Furnish()
    if fitting then again = true return end
    fitting = true
    repeat again = false furnish() until not again
    fitting = false
end

-- ── life of the room ────────────────────────────────────────────────────────
function Room.Build(id)
    local s, o = Config.Shells[id], Grid.Origin()
    shell = put(s.model, o.x, o.y, o.z)
    if not shell then return false end
    look(false)
    if Config.Room.stopWeather then SetRainLevel(0.0) end
    local l = s.laptop
    laptop = put('nz_control_laptop', o.x + l.x, o.y + l.y, o.z + l.z, l.h)
    Target.Box('laptop', vector3(o.x + l.x, o.y + l.y, o.z + l.z + 0.15), vector3(0.7, 0.7, 0.6), 0.0, {
        { label = 'Use laptop', icon = 'laptop', canInteract = function() return not Grid.Busy() end, onSelect = function() Nui.Laptop() end },
    })
    Target.Box('exit', vector3(o.x + s.door.x, o.y + s.door.y - 0.5, o.z + 1.1), vector3(1.4, 0.9, 2.2), 0.0, {
        { label = 'Leave', icon = 'door-open', onSelect = function() Grid.Leave() end },
    })
    buildPanels(id)
    return true
end

--- New state from the server. first = the player is just coming in
function Room.Apply(r, first)
    if not r or not Grid.inside then return end
    local was = Room.state
    Room.state = r
    if r.light ~= (was and was.light or false) then
        light(r.light, first)
        if was and not r.light and not r.main then Room.Sound('trip', nil, 0.5) end
    end
    if was then
        for k, s in pairs(r.circuits) do
            if s == 'trip' and was.circuits[k] ~= 'trip' then
                Room.Sound('trip', Room.panels[1] and Room.panels[1].at, 0.8)
                break
            end
        end
    end
    applyPanels(r)
    if first and not r.started and not r.guide then Grid.Toast('info', 'No power', 'Find the power panel on the back wall and push the big lever up', 9000) end
end

function Room.Clear()
    flicker = flicker + 1
    for _, k in ipairs({ 'laptop', 'exit' }) do Target.Remove(k) end
    for i, x in ipairs(Room.panels) do
        Target.Remove('panel' .. i)
        for _, e in ipairs({ x.box, x.door, x.arm, x.beacon }) do del(e) end
        for _, k in ipairs({ 'box', 'door', 'arm', 'beacon' }) do del(x[k]) end
        for _, t in pairs(x.toggles) do del(t.e) del(t.lamp) t.lamp, t.lit = nil, nil end
    end
    for _, x in pairs(decor) do del(x.e) end
    del(shell) del(lamps) del(laptop)
    shell, lamps, laptop, decor, Room.panels, Room.state = nil, nil, nil, {}, {}, nil
    ClearTimecycleModifier()
    if Config.Room.stopWeather then SetRainLevel(-1.0) end
end

function Room.LaptopEntity() return laptop end

-- ── cameras used by the laptop, the panel and the CCTV ──────────────────────
local cam

--- Glides to a viewpoint. from the gameplay camera the first time, between two views afterwards
function Room.Camera(pos, at, fov, ms)
    local n = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', pos.x, pos.y, pos.z, 0.0, 0.0, 0.0, fov + 0.0, false, 2)
    PointCamAtCoord(n, at.x, at.y, at.z)
    if cam then
        local old = cam
        if ms > 0 then SetCamActiveWithInterp(n, old, ms, 1, 1) else SetCamActive(n, true) end
        SetTimeout(ms + 50, function() DestroyCam(old, false) end)
    else
        SetCamActive(n, true)
        RenderScriptCams(true, ms > 0, ms, true, false)
    end
    cam = n
end

function Room.CameraOff(ms)
    if not cam then return end
    RenderScriptCams(false, ms > 0, ms, true, false)
    DestroyCam(cam, false)
    cam = nil
end
