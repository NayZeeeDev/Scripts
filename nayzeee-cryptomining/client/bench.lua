--[[
    nayzeee-cryptomining - rig assembly in the world. The panel on the left lists the steps; installing a part
    hands control to this file, which plays the steps from shared/assembly.lua in close-up: latch,
    clips, seating, cooler and every single screw. Per-frame work only happens during those steps.
]]

Bench = { active = nil }

local cam, abort, job
local faded = {} -- equipment that was made transparent for the current step

local function unfade()
    for id in pairs(faded) do World.Fade(id) end
    faded = {}
end

function Bench.Abort()
    abort = true
    if Bench.active then
        Bench.active = nil
        SetNuiFocus(false, false)
        ClearPedTasks(PlayerPedId())
        SendNUIMessage({ action = 'bench' })
    end
    unfade()
    if cam then RenderScriptCams(false, true, 400, true, false) DestroyCam(cam, false) cam = nil end
    SendNUIMessage({ action = 'hints' })
end

local function rackEntity() return Bench.active and World.Entity(Bench.active) end

local function off(ent, v) return GetOffsetFromEntityInWorldCoords(ent, v[1] + 0.0, v[2] + 0.0, v[3] + 0.0) end

--- Glides to a viewpoint in rack space
local function look(at, from, fov, ms)
    local ent = rackEntity()
    if not ent then return end
    local p, t = off(ent, from), off(ent, at)
    -- never film from inside a wall: keep the camera in the room
    local s, o = Config.Shells[Grid.inside.shell].size, Grid.Origin()
    local x = math.max(o.x - s.w / 2 + 0.15, math.min(o.x + s.w / 2 - 0.15, p.x))
    local y = math.max(o.y - s.d / 2 + 0.15, math.min(o.y + s.d / 2 - 0.15, p.y))
    local n = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', x, y, p.z, 0.0, 0.0, 0.0, fov or 48.0, false, 2)
    SetCamNearClip(n, 0.03)
    PointCamAtCoord(n, t.x, t.y, t.z)
    if cam then
        SetCamActiveWithInterp(n, cam, ms or 600, 1, 1)
        local old = cam
        SetTimeout((ms or 600) + 50, function() DestroyCam(old, false) end)
    else
        SetCamActive(n, true)
        RenderScriptCams(true, true, ms or 600, true, false)
    end
    cam = n
    return vector3(x, y, p.z), t
end

--- Close-up of a point on the rack. The viewpoint is worked out from the frame and everything that is
--- already mounted (shared/view.lua). What still stands in between, the frame itself or a rack next to
--- it, turns transparent for this step only.
local function focus(at, wide, lean, fov, far)
    local id, e = Bench.active, World.list[Bench.active]
    if not e then return end
    unfade()
    local model = Catalog.Items[e.item].model
    local from, blocked = View.Best(at, View.Solids(model, e.parts, job and job.slot), wide, lean, far)
    if not from then return end
    if blocked > 0 then faded[id] = true World.Fade(id, 110, true) end
    local p, t = look(at, from, fov, 480)
    -- anything else of the room between the camera and the seat
    local tries = 0
    while p and tries < 4 do
        tries = tries + 1
        local ray = StartExpensiveSynchronousShapeTestLosProbe(p.x, p.y, p.z, t.x, t.y, t.z, 16, PlayerPedId(), 4)
        local _, hit, _, _, ent = GetShapeTestResult(ray)
        if hit ~= 1 and hit ~= true then break end
        local other
        for oid in pairs(World.list) do if oid ~= id and World.Entity(oid) == ent then other = oid end end
        if not other or faded[other] then break end
        faded[other] = true
        World.Fade(other, 60)
        SetEntityCollision(ent, false, false) -- so that the next probe looks past it
        SetTimeout(50, function() if DoesEntityExist(ent) then SetEntityCollision(ent, true, true) end end)
    end
end

local function overview()
    local e = World.list[Bench.active]
    if not e then return end
    local _, _, h = Placement.Size(e.item)
    unfade()
    look({ 0.18, 0.0, h * 0.42 }, { -0.75, -1.75, h * 0.62 + 0.45 }, 52.0, 700)
end

local function send()
    local d = Grid.Try('bench:open', { equip = Bench.active })
    if not d then return false end
    d.action = nil
    SendNUIMessage({ action = 'bench', data = d })
    return true
end

function Bench.Open(id)
    if Grid.Busy() or not World.Entity(id) then return end
    Bench.active, abort = id, false
    if not send() then Bench.active = nil return end
    local ped, ent = PlayerPedId(), World.Entity(id)
    TaskTurnPedToFaceEntity(ped, ent, 600)
    overview()
    SetNuiFocus(true, true)
end

function Bench.Close()
    if not Bench.active then return end
    Bench.Abort()
    CreateThread(function() Grid.Call('bench:cancel') end)
end

-- controls that must not fire while hands are busy
local BLOCK = { 24, 25, 30, 31, 21, 22, 23, 36, 37, 44, 140, 141, 142, 200, 199, 177, 38, 257, 263, 264 }
local function frame()
    for i = 1, #BLOCK do DisableControlAction(0, BLOCK[i], true) end
    SetEntityLocallyInvisible(PlayerPedId()) -- the camera looks over the shoulder; keep the own arms out of the picture
end

local function wantsOut() return abort or not Grid.inside or IsDisabledControlJustPressed(0, 177) or IsEntityDead(PlayerPedId()) end

local function anim()
    local s = Config.Bench.screwdriver
    if Grid.LoadAnim(s.dict) then TaskPlayAnim(PlayerPedId(), s.dict, s.anim, 4.0, -4.0, -1, 49, 0.0, false, false, false) end
end

-- ── one job: the part, its small parts and everything that has to go afterwards ─────

local function spawn(model)
    local hash = Grid.LoadModel(model)
    if not hash then return nil end
    local e = CreateObjectNoOffset(hash, GetEntityCoords(job.ent), false, false, false)
    SetEntityCollision(e, false, false)
    SetModelAsNoLongerNeeded(hash)
    job.objs[#job.objs + 1] = e
    return e
end

local function attach(e, x, y, z, rx, ry, rz)
    AttachEntityToEntity(e, job.ent, 0, x + 0.0, y + 0.0, z + 0.0, (rx or 0) + 0.0, (ry or 0) + 0.0, (rz or 0) + 0.0, false, false, false, false, 2, true)
end

local function hide(key) job.hidden[#job.hidden + 1] = key World.Show(job.id, key, false) end

local function ease(t) return 1 - (1 - t) ^ 3 end

--- Runs one step: hovers until the player presses the key (when `wait`), then plays draw(0..1).
local function play(ms, wait, draw)
    local n = job.step
    local base = { action = 'benchStep', cat = job.cat, i = n, n = #job.steps }
    if wait then
        base.wait = true
        SendNUIMessage(base)
        repeat
            Wait(0) frame()
            if wantsOut() then return false end
            draw(0.0, math.sin(GetGameTimer() / 260.0) * 0.006)
        until IsDisabledControlJustPressed(0, 38) or IsDisabledControlJustPressed(0, 24)
        PlaySoundFrontend(-1, 'SELECT', 'HUD_LIQUOR_STORE_SOUNDSET', true)
    end
    base.wait, base.ms = nil, math.floor(ms)
    SendNUIMessage(base)
    local start = GetGameTimer()
    while true do
        Wait(0) frame()
        if wantsOut() then return false end
        local t = math.min(1.0, (GetGameTimer() - start) / ms)
        draw(t, 0.0)
        if t >= 1 then return true end
    end
end

local STEP = {}

--- How a part travels from the hand to its seat. k = 0 in the hand .. 1 seated; returns the offset and the tilt
local MOVE = {
    -- straight down for the last stretch, nothing slides over the contacts
    default = function(k, lift, pull)
        local over, down = ease(math.min(1.0, k / 0.55)), math.max(0.0, (k - 0.55) / 0.45)
        return 0.0, -pull * (1 - over), lift * (1 - down * down * (3 - 2 * down)), 0.0
    end,
    -- a memory module stands in the slot, waits a moment and is pressed home
    ram = function(k, lift, pull)
        local over, down, press = ease(math.min(1.0, k / 0.45)), math.min(1.0, math.max(0.0, (k - 0.45) / 0.30)), math.max(0.0, (k - 0.86) / 0.14)
        return 0.0, -pull * (1 - over), (lift - 0.006) * (1 - down * down * (3 - 2 * down)) + 0.006 * (1 - press), 0.0
    end,
    -- the drive slides into its connector at an angle, then it is laid down
    m2 = function(k, lift, pull)
        local over, slide, down = ease(math.min(1.0, k / 0.45)), math.min(1.0, math.max(0.0, (k - 0.45) / 0.25)), math.max(0.0, (k - 0.75) / 0.25)
        local a, out = 20.0 * (1 - down * down * (3 - 2 * down)), 0.012 * (1 - slide)
        local s, c = math.sin(math.rad(a)), math.cos(math.rad(a))
        return -0.04 + (0.04 + out) * c, -pull * (1 - over), (0.04 + out) * s + lift * (1 - over), -a
    end,
}

--- The part hovers over its seat, then goes in. A pair goes in one after the other.
function STEP.place(s, ms)
    local front = job.slot == 'psu' or job.slot == 'cooling'
    local lift = job.cat == 'gpu' and 0.16 or front and 0.02 or 0.10
    local pull = front and 0.40 or 0.06
    local a = job.mounts[job.seats[1]]
    local gpu, move = job.cat == 'gpu', MOVE[job.cat] or MOVE.default
    focus({ a[1], a[2] - (gpu and 0.12 or 0.0), a[3] + (gpu and 0.09 or 0.03) }, gpu and 0.02 or 0.05, gpu and 25 or 32, 44.0, front and { 0.64, 0.80 } or { 0.52, 0.64, 0.80 })
    local objs = {}
    local function add(model, at)
        local e = spawn(model)
        if e then objs[#objs + 1] = { e = e, at = at } end
        return e ~= nil
    end
    if job.cat == 'ram' then -- the kit is two modules, each has its own slot
        for _, x in ipairs({ -Props.RamGap, Props.RamGap }) do if not add('nz_ram_stick', { a[1] + x, a[2], a[3] }) then return false end end
    else
        for _, name in ipairs(job.seats) do if not add(job.def.model, job.mounts[name]) then return false end end
    end
    return play(ms, not s.auto, function(t, bob)
        for i, o in ipairs(objs) do
            local k = math.max(0.0, math.min(1.0, t * #objs - (i - 1)))
            local x, y, z, tilt = move(k, lift + (i - 1) * 0.03, pull)
            attach(o.e, o.at[1] + x, o.at[2] + y, o.at[3] + z + bob * (1 - k), 0, tilt)
        end
    end)
end

--- The processor socket: first the lever, then the load plate; the other way round when it closes
function STEP.latch(s, ms)
    local at, arm = job.mounts.latch_slot, job.mounts.lever_slot
    focus({ at[1], at[2] - 0.03, at[3] }, 0.03, 38, 40.0)
    if not job.latch then hide('latch') hide('lever') job.latch, job.lever = spawn('nz_cpu_latch'), spawn('nz_cpu_lever') end
    if not job.latch or not job.lever then return false end
    local function soft(k) k = math.max(0.0, math.min(1.0, k)) return k * k * (3 - 2 * k) end
    return play(ms, true, function(t)
        local k = s.open and t or 1 - t
        attach(job.lever, arm[1], arm[2], arm[3], Props.Open.lever * soft(k / 0.5))
        attach(job.latch, at[1], at[2], at[3], Props.Open.latch * soft((k - 0.5) / 0.5))
    end)
end

--- Both levers of the memory slots tilt outwards or snap back
function STEP.clips(s, ms)
    local a, b = job.mounts.clip_slot_1, job.mounts.clip_slot_2
    focus({ a[1], (a[2] + b[2]) / 2, a[3] }, 0.03, 40, 40.0)
    if not job.clips then hide('clip1') hide('clip2') job.clips = { spawn('nz_ram_clips'), spawn('nz_ram_clips') } end
    if #job.clips < 2 then return false end
    return play(ms, true, function(t)
        local k = Props.Open.clips * (s.open and ease(t) or 1 - t * t)
        attach(job.clips[1], a[1], a[2], a[3], k)
        attach(job.clips[2], b[1], b[2], b[3], k, 0, 180.0)
    end)
end

function STEP.cooler(_, ms)
    local at = job.mounts.cooler_slot
    focus(at, 0.04, 34, 42.0)
    local e = spawn('nz_cpu_cooler')
    if not e then return false end
    return play(ms, true, function(t, bob) attach(e, at[1], at[2], at[3] + 0.11 * (1 - ease(t)) + bob * (1 - t)) end)
end

local DRIVER = 0.1779 -- from the middle of the grip to the screw head
local BASE = { mobo = { 'mb_slot' }, cooler = { 'cooler_slot' }, m2 = { 'm2_slot' }, psu = { 'psu_slot_1', 'psu_slot_2' }, cooling = { 'cool_slot' } }

function STEP.screw(s, ms)
    local b, o = job.mounts[BASE[s.set][s.unit]], Props.Screws[s.set][s.index]
    local at, front = { b[1] + o[1], b[2] + o[2], b[3] + o[3] }, Props.ScrewAxis[s.set] == 'front'
    focus(at, 0.012, front and 15 or 35, 40.0, { 0.34, 0.42, 0.52 })
    local screw = spawn('nz_rack_screw')
    if not job.driver then job.driver = spawn(Config.Bench.screwdriver.model) end
    if not screw or not job.driver then return false end
    local ok = play(ms, true, function(t, bob)
        local out, turn = 0.012 * (1 - t), t * 1440.0
        local reach = out + DRIVER + math.abs(bob)
        if front then -- the heads look at the player: turning around the depth axis
            attach(screw, at[1], at[2] - out, at[3], 90.0 + turn, -90.0, 90.0)
            attach(job.driver, at[1], at[2] - reach, at[3], turn - 90.0, 90.0, 90.0)
        else
            attach(screw, at[1], at[2], at[3] + out, 0, 0, -turn)
            attach(job.driver, at[1], at[2], at[3] + reach, 180.0, 0, -turn)
        end
    end)
    return ok
end

--- A pea of compound in the middle of the processor
function STEP.paste(_, ms)
    local m = job.mounts.cpu_slot
    local at = { m[1], m[2], m[3] + Props.Size.nz_cpu_chip[3] }
    focus(at, 0.02, 42, 36.0, { 0.34, 0.42 })
    local e = spawn('nz_paste_syringe')
    if not e then return false end
    local ok = play(ms, true, function(t, bob)
        local r = 0.007 * math.sin(math.min(1.0, t) * math.pi)
        attach(e, at[1] + math.cos(t * 12.6) * r, at[2] + math.sin(t * 12.6) * r, at[3] + 0.002 + (t <= 0 and 0.03 + bob or 0.0), 12.0, 0, 0)
    end)
    if DoesEntityExist(e) then DeleteEntity(e) end
    return ok
end

--- Riser into its socket below the card
function STEP.riser(_, ms)
    local at = job.mounts[job.seats[1]]
    focus({ at[1], at[2] - 0.05, at[3] }, 0.02, 30, 42.0)
    local e = spawn('nz_riser_cable')
    if not e then return false end
    return play(ms, false, function(t) attach(e, at[1], at[2], at[3] - 0.012 + 0.07 * (1 - ease(t)), 0, 0, 0) end)
end

--- Power cable into the back of the card
function STEP.plug(_, ms)
    local at = job.mounts[job.seats[1]]
    local d = Props.Size[job.def.model]
    local e = spawn('nz_meter_probe')
    if not e then return false end
    local ok = play(ms, false, function(t) attach(e, at[1], at[2] - d[2] * 0.30, at[3] + d[3] + 0.002 + 0.06 * (1 - ease(t)), 0, 0, 0) end)
    if DoesEntityExist(e) then DeleteEntity(e) end
    return ok
end

local working

--- Called from the panel. Runs every step of the part and answers with true or false.
function Bench.Install(slot, serial, item)
    if not Bench.active or working then return false end
    working, abort = true, false
    local id = Bench.active
    local r = Grid.Call('bench:begin', { equip = id, slot = slot, serial = serial })
    if not r.ok then working = false Grid.Toast('error', nil, r.err) if Bench.active then send() end return false end
    local cat, ent = Catalog.SlotCategory(slot), World.Entity(id)
    local steps = Assembly.Steps(cat)
    local mine = { id = id, ent = ent, slot = slot, cat = cat, def = Catalog.Items[item], steps = steps, objs = {}, hidden = {}, step = 0,
        seats = World.Seats(slot), mounts = Props.Mounts[Catalog.Items[World.list[id].item].model] }
    job = mine
    local scale = r.data.ms / Assembly.Seconds(cat) -- what the server allows for this workbench
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'hints', title = mine.def.label, keys = cat == 'gpu' and { { 'Backspace', 'Cancel' } } or { { 'E', 'Next move', true }, { 'Backspace', 'Cancel' } } })
    anim()

    local done = ent ~= nil
    for i, s in ipairs(steps) do
        if not done then break end
        mine.step = i
        done = STEP[s.kind](s, s.seconds * scale)
    end
    if mine.driver and DoesEntityExist(mine.driver) then DeleteEntity(mine.driver) end
    unfade()
    job = nil
    SendNUIMessage({ action = 'hints' })
    SendNUIMessage({ action = 'benchStep' })
    StopAnimTask(PlayerPedId(), Config.Bench.screwdriver.dict, Config.Bench.screwdriver.anim, 2.0)

    local ok = false
    if done then
        local f = Grid.Call('bench:finish', { token = r.data.token, equip = id })
        ok = f.ok
        if not ok then Grid.Toast('error', nil, f.err) end
    else
        Grid.Call('bench:cancel')
    end
    -- the real parts arrive with the next room update; keep the animated ones until then
    SetTimeout(ok and 700 or 0, function()
        for _, e in ipairs(mine.objs) do if DoesEntityExist(e) then DeleteEntity(e) end end
        for _, key in ipairs(mine.hidden) do World.Show(id, key, true) end
    end)
    working = false
    if Bench.active == id and Grid.inside then
        SetNuiFocus(true, true)
        overview()
        if not send() then Bench.Close() end
    end
    return ok
end

--- Somebody else changed the room, or a delivery arrived: refresh an open, idle panel
local queued
function Bench.Refresh()
    if queued or not Bench.active then return end
    queued = true
    SetTimeout(900, function()
        queued = false
        if Bench.active and not working and not send() then Bench.Close() end
    end)
end

function Bench.Remove(slot)
    if not Bench.active or working then return false end
    local ok = Grid.Try('bench:remove', { equip = Bench.active, slot = slot }) ~= nil
    if Bench.active and not send() then Bench.Close() end
    return ok
end
