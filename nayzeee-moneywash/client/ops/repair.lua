--[[ Facilities: the hands-on washer repair. The washer turns its back to the player, the page tells which
     part to work on and reports the movement, this file moves the real parts. ]]

Repair = { active = nil }

local C, O = Catalog, Config.Ops
local job

local function off(v) return GetOffsetFromEntityInWorldCoords(job.body, v[1] + 0.0, v[2] + 0.0, v[3] + 0.0) end
local function ease(t) return t * t * (3 - 2 * t) end

--- Puts a part at a place in the space of the washer
local function set(e, v, spin, yaw)
    if not e or not DoesEntityExist(e) then return end
    local p = off(v)
    SetEntityCoordsNoOffset(e, p.x, p.y, p.z, false, false, false)
    SetEntityRotation(e, 0.0, (spin or 0) + 0.0, job.h + (yaw or 0.0), 2, true)
end

local function corners(s)
    local c = s.cover
    local x, z = c[4] / 2 - 0.035, c[5] / 2 - 0.035
    -- seen from behind, left is +X of the model
    return { { x, c[2] + 0.018, c[3] + z }, { -x, c[2] + 0.018, c[3] + z }, { x, c[2] + 0.018, c[3] - z }, { -x, c[2] + 0.018, c[3] - z } }
end

--- Moves the part of a step. p = 0..1
local MOVE = {}
for i = 1, 4 do
    MOVE['screw' .. i] = function(p)
        local v = job.screws[i]
        set(job.o['screw' .. i], { v[1], v[2] + 0.045 * p, v[3] }, -900 * p)
        if p >= 1 and job.o['screw' .. i] then SetEntityVisible(job.o['screw' .. i], false, false) end
    end
end
local function cover(p)
    local c, k = job.s.cover, ease(p)
    local x = c[1] - (c[4] + 0.22) * k
    set(job.o.cover, { x, c[2] + 0.10 * math.sin(math.min(1, k * 2) * math.pi / 2), c[3] - 0.10 * k }, 0, -14 * k)
end
function MOVE.coverOff(p) cover(p) end
function MOVE.coverOn(p) cover(1 - p) end
local function slide(e, p) -- out of the cavity first, then to the side
    local m, a, b = job.s.motor, math.min(1, p / 0.55), math.max(0, (p - 0.55) / 0.45)
    set(e, { m[1] - 0.46 * ease(b), m[2] + 0.44 * ease(a), m[3] - (m[3] - 0.12) * ease(b) })
end
function MOVE.motorOut(p) slide(job.o.worn, p) end
function MOVE.motorIn(p) if p > 0 and not job.fresh then job.fresh = true if job.o.worn then SetEntityVisible(job.o.worn, false, false) end if job.o.new then SetEntityVisible(job.o.new, true, false) end end slide(job.o.new, 1 - p) end
local function fit(n, x) return function(p) local m = job.s.motor set(job.o['fit' .. n], { m[1] + x, m[2] + 0.10 + 0.05 * (1 - p), m[3] - 0.135 }, 900 * p) end end
MOVE.fitLeft, MOVE.fitRight = fit(1, 0.115), fit(2, -0.115)
function MOVE.test(p) set(job.o.drum, job.s.drum, 720 * p) end

--- The tool is in the picture while it works: driver at the screws, grip on the parts, tester at the button
local function tool(step, p)
    local v, model = nil, 'nzmw_tool_driver'
    local m, c = job.s.motor, job.s.cover
    local n = step:match('^screw(%d)$')
    if n then local s = job.screws[tonumber(n)] v = { s[1], s[2] + 0.15 + 0.045 * p, s[3] }
    elseif step == 'fitLeft' then v = { m[1] + 0.115, m[2] + 0.27, m[3] - 0.135 }
    elseif step == 'fitRight' then v = { m[1] - 0.115, m[2] + 0.27, m[3] - 0.135 }
    elseif step == 'test' then v, model = { job.s.button[1] + 0.02, job.s.button[2] + 0.10, job.s.button[3] - 0.22 }, 'nzmw_tool_tester'
    elseif step == 'motorOut' or step == 'motorIn' then
        local k = step == 'motorOut' and p or 1 - p
        local a, b = math.min(1, k / 0.55), math.max(0, (k - 0.55) / 0.45)
        v, model = { m[1] - 0.46 * ease(b), m[2] + 0.30 + 0.44 * ease(a), m[3] - (m[3] - 0.12) * ease(b) + 0.02 }, 'nzmw_tool_grip'
    end
    if job.toolModel ~= (v and model) then
        Site.Del(job.o.tool)
        job.o.tool, job.toolModel = nil, v and model or nil
        if v then
            local j = job
            local e = Site.Put(model, off(v), 0.0, false)
            if job ~= j then return Site.Del(e) end
            job.o.tool = e
        end
    end
    local e = job.o.tool
    if not v or not e then return end
    local w = off(v)
    SetEntityCoordsNoOffset(e, w.x, w.y, w.z, false, false, false)
    -- driver and grip point at the work, the tester stands upright
    if model == 'nzmw_tool_tester' then SetEntityRotation(e, 0.0, 0.0, job.h + 180.0, 2, true)
    else SetEntityRotation(e, 90.0, 0.0, job.h, 2, true) end
end

--- Where the hand goes for a step, and in which direction a drag runs
local function points()
    local s, m, c = job.s, job.s.motor, job.s.cover
    local pts = { test = off(s.button), fitLeft = off({ m[1] + 0.115, m[2] + 0.14, m[3] - 0.135 }), fitRight = off({ m[1] - 0.115, m[2] + 0.14, m[3] - 0.135 }) }
    for i = 1, 4 do pts['screw' .. i] = off(job.screws[i]) end
    pts.coverOff, pts.coverOn = off({ c[1], c[2] + 0.03, c[3] }), off({ c[1] - c[4] - 0.22, c[2] + 0.10, c[3] - 0.10 })
    pts.motorOut, pts.motorIn = off({ m[1], m[2] + 0.14, m[3] }), off({ m[1] - 0.46, m[2] + 0.44, 0.18 })
    return Work.Project(pts)
end

function Repair.Stop()
    if not Repair.active then return end
    local id, j = Repair.active, job
    Repair.active = nil
    job = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'repair' })
    Site.CameraOff(500)
    if j then for _, e in pairs(j.o) do Site.Del(e) end Site.Del(j.body) end
    World.Hide(id, false)
    SetEntityVisible(PlayerPedId(), true, false)
    U.stopPed()
    if j and not j.done and Site.inside then CreateThread(function() Site.Call('service:cancel') end) end
end

function Repair.Start(id)
    if Site.Busy() then return end
    local e = World.list[id]
    if not e then return end
    local r = Site.Try('service:start', { id = id })
    if not r then return end
    local s, d = C.Seats[e.item], C.Items[e.item]
    if not s then return Repair.Quick(id, r) end -- generators and coolers have no open back
    Repair.active = id
    local h0, at = e.h, Site.World(e.x, e.y, e.z)
    job = { id = id, s = s, h = h0, o = {}, screws = corners(s), body = Site.Put(d.model, at, h0) }
    local j = job
    if not j.body then return Repair.Stop() end
    j.o.cover, j.o.drum = Site.Put(d.model .. '_cover', at, h0, false), Site.Put(d.model .. '_drum', at, h0, false)
    j.o.worn, j.o.new = Site.Put('nzmw_motor_worn', at, h0, false), Site.Put('nzmw_motor', at, h0, false)
    if j.o.new then SetEntityVisible(j.o.new, false, false) end
    for i = 1, 4 do j.o['screw' .. i] = Site.Put('nzmw_screw', at, h0, false) end
    for i = 1, 2 do j.o['fit' .. i] = Site.Put('nzmw_bolt', at, h0, false) end
    if job ~= j then return end
    World.Hide(id, true)
    local function pose()
        set(j.o.drum, s.drum) set(j.o.worn, s.motor) set(j.o.new, s.motor) cover(0)
        for i = 1, 4 do MOVE['screw' .. i](0) end
        MOVE.fitLeft(1) MOVE.fitRight(1)
    end
    -- the camera stands where the player stands; the washer turns around on the spot
    local _, _, tall = Fit.Size(e.item)
    local front = vec3(at.x + math.sin(math.rad(h0)) * 0, at.y, at.z)
    local a = math.rad(h0)
    local dir = vec3(math.sin(a), -math.cos(a), 0.0) -- front of the washer
    local dist = 1.05 + tall * 0.75
    local side = vec3(math.cos(a), math.sin(a), 0.0)
    Site.Camera(vec3(front.x + dir.x * dist + side.x * 0.42, front.y + dir.y * dist + side.y * 0.42, at.z + tall * 0.72 + 0.12), vec3(at.x + side.x * 0.16, at.y + side.y * 0.16, at.z + tall * 0.44), 48.0, 700)
    SetEntityVisible(PlayerPedId(), false, false)
    local start = GetGameTimer()
    while job == j do
        local t = math.min(1.0, (GetGameTimer() - start) / 750)
        j.h = h0 + 180.0 * ease(t)
        SetEntityHeading(j.body, j.h % 360.0)
        pose()
        if t >= 1 then break end
        Wait(0)
    end
    if job ~= j then return end
    MOVE.motorIn(0) j.fresh = nil
    if j.o.new then SetEntityVisible(j.o.new, false, false) end
    Wait(60)
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'repair', data = { name = r.name, cond = r.cond, gain = r.gain, session = r.session, points = points(), steps = C.Repair, tier = d.tier } })
end

--- Other machines: the same kit, done with a progress line
function Repair.Quick(id, r)
    Site.Anim('mini@repair', 'fixing_a_ped')
    local ok = UI.progress('Servicing ' .. r.name, 9000)
    U.stopPed()
    if not ok then Site.Call('service:cancel') return end
    for n = 1, r.steps do
        local s = Site.Try('service:step', { id = id, n = n })
        if not s then return end
        Wait(O.repair.minStep * 1000 + 60)
        if s.done then UI.toast('Repair finished', ('%s is at %d%% condition.'):format(r.name, s.cond), 'success') end
    end
end

Laptop.Local['repair:move'] = function(d)
    local fn = job and MOVE[d.step]
    local p = math.max(0.0, math.min(1.0, tonumber(d.p) or 0.0))
    if fn then fn(p) end
    if job then tool(d.step, p) end
    return true
end
local SOUND = { turn = 'ratchet', drag = 'drop', hold = 'motor' }
Laptop.Local['repair:step'] = function(d)
    local n = tonumber(d.n) or 0
    local step = C.Repair[n]
    if not job or not step then return false end
    MOVE[step.id](1.0)
    Site.Del(job.o.tool)
    job.o.tool, job.toolModel = nil, nil
    if step.id == 'fitRight' or step.id == 'motorOut' then Site.Sound('drop', 0.5) else Site.Sound(SOUND[step.kind], 0.5) end
    local r = Site.Try('service:step', { id = job.id, n = n })
    if not r then Repair.Stop() return false end
    if r.done then job.done = true Site.Sound('done', 0.6) end
    return r
end
