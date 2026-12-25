--[[
    nz_grid - rig assembly in the world. The panel on the left lists the steps; installing a part
    hands control to this file: the part moves into its seat, then every screw is tightened with
    the screwdriver while the camera looks at it. Per-frame work only happens during those steps.
]]

Bench = { active = nil }

local cam, abort
local held

function Bench.Abort()
    abort = true
    if Bench.active then
        Bench.active = nil
        SetNuiFocus(false, false)
        ClearPedTasks(PlayerPedId())
        SendNUIMessage({ action = 'bench' })
    end
    if cam then RenderScriptCams(false, true, 400, true, false) DestroyCam(cam, false) cam = nil end
    if held and DoesEntityExist(held) then DeleteEntity(held) end
    held = nil
    SendNUIMessage({ action = 'hints' })
end

local function rackEntity() return Bench.active and World.Entity(Bench.active) end

local function off(ent, v) return GetOffsetFromEntityInWorldCoords(ent, v[1] + 0.0, v[2] + 0.0, v[3] + 0.0) end

--- Moves the camera so that it looks at a point in rack space
local function look(at, from, fov, ms)
    local ent = rackEntity()
    if not ent then return end
    local p, t = off(ent, from), off(ent, at)
    -- never film from inside a wall: keep the camera in the room
    local s, o = Config.Shells[Grid.inside.shell].size, Grid.Origin()
    local x = math.max(o.x - s.w / 2 + 0.15, math.min(o.x + s.w / 2 - 0.15, p.x))
    local y = math.max(o.y - s.d / 2 + 0.15, math.min(o.y + s.d / 2 - 0.15, p.y))
    local n = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', x, y, p.z, 0.0, 0.0, 0.0, fov or 48.0, false, 2)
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
end

local function overview()
    local e = World.list[Bench.active]
    if not e then return end
    local _, _, h = Placement.Size(e.item)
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
    if Bench.active or Nui.open or not World.Entity(id) then return end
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
local function frame() for i = 1, #BLOCK do DisableControlAction(0, BLOCK[i], true) end end

local function wantsOut() return abort or not Grid.inside or IsDisabledControlJustPressed(0, 177) or IsEntityDead(PlayerPedId()) end

local function anim()
    local s = Config.Bench.screwdriver
    if Grid.LoadAnim(s.dict) then TaskPlayAnim(PlayerPedId(), s.dict, s.anim, 4.0, -4.0, -1, 49, 0.0, false, false, false) end
end

local function driver()
    local s = Config.Bench.screwdriver
    local hash = Grid.LoadModel(s.model)
    if not hash then return end
    local ped = PlayerPedId()
    held = CreateObjectNoOffset(hash, GetEntityCoords(ped), false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityCollision(held, false, false)
    AttachEntityToEntity(held, ped, GetPedBoneIndex(ped, s.bone), s.pos[1], s.pos[2], s.pos[3], s.rot[1], s.rot[2], s.rot[3], true, true, false, false, 2, true)
end

local function ease(t) return 1 - (1 - t) ^ 3 end

--- Shows one part (or a pair) sliding into its seat. Returns the objects, or nil when cancelled.
local function seat(slot, model, ms)
    local ent = rackEntity()
    local def = World.list[Bench.active]
    local mounts = Props.Mounts[Catalog.Items[def.item].model]
    local seats, objs = World.Seats(slot), {}
    local hash = Grid.LoadModel(model)
    if not hash then return nil end
    for i, name in ipairs(seats) do
        local o = CreateObjectNoOffset(hash, GetEntityCoords(ent), false, false, false)
        SetEntityCollision(o, false, false)
        objs[i] = { e = o, at = mounts[name] }
    end
    SetModelAsNoLongerNeeded(hash)
    local lift = slot:sub(1, 3) == 'gpu' and 0.16 or (slot == 'psu' or slot == 'cooling') and 0.02 or 0.12
    local pull = (slot == 'psu' or slot == 'cooling') and 0.45 or 0.10
    local start = GetGameTimer()
    while true do
        Wait(0) frame()
        if wantsOut() then for _, o in ipairs(objs) do DeleteEntity(o.e) end return nil end
        local t = (GetGameTimer() - start) / ms
        for i, o in ipairs(objs) do
            local k = ease(math.max(0.0, math.min(1.0, t * #objs - (i - 1))))
            local drop = math.max(0.0, (k - 0.55) / 0.45)
            AttachEntityToEntity(o.e, ent, 0, o.at[1] + 0.0, o.at[2] - pull * (1 - math.min(1.0, k / 0.6)), o.at[3] + lift * (1 - drop), 0.0, 0.0, 0.0, false, false, false, false, 2, true)
        end
        if t >= 1 then return objs end
    end
end

--- Tightens one screw. Returns its object, or nil when cancelled.
local function tighten(at, front, i, n, ms)
    local ent = rackEntity()
    local from = front and { at[1] - 0.10, at[2] - 0.42, at[3] + 0.16 } or { at[1] - 0.12, at[2] - 0.34, at[3] + 0.30 }
    look(at, from, 40.0, 450)
    local hash = Grid.LoadModel('nz_rack_screw')
    if not hash then return nil end
    local s = CreateObjectNoOffset(hash, GetEntityCoords(ent), false, false, false)
    SetEntityCollision(s, false, false)
    SetModelAsNoLongerNeeded(hash)
    local function set(d, spin)
        local y, z = front and at[2] - d or at[2], front and at[3] or at[3] + d
        AttachEntityToEntity(s, ent, 0, at[1] + 0.0, y + 0.0, z + 0.0, front and 90.0 or 0.0, 0.0, spin, false, false, false, false, 2, true)
    end
    set(0.012, 0.0)
    SendNUIMessage({ action = 'benchStep', step = 'screw', i = i, n = n, wait = true })
    -- wait for the player, then turn
    while not IsDisabledControlJustPressed(0, 38) and not IsDisabledControlJustPressed(0, 24) do
        Wait(0) frame()
        if wantsOut() then DeleteEntity(s) return nil end
    end
    SendNUIMessage({ action = 'benchStep', step = 'screw', i = i, n = n, ms = ms })
    PlaySoundFrontend(-1, 'SELECT', 'HUD_LIQUOR_STORE_SOUNDSET', true)
    local start = GetGameTimer()
    while true do
        Wait(0) frame()
        if wantsOut() then DeleteEntity(s) return nil end
        local t = math.min(1.0, (GetGameTimer() - start) / ms)
        set(0.012 * (1 - t), -t * 1440.0)
        if t >= 1 then return s end
    end
end

local working

--- Called from the panel. Runs the whole step and answers with true or false.
function Bench.Install(slot, serial, item)
    if not Bench.active or working then return false end
    working, abort = true, false
    local id = Bench.active
    local r = Grid.Call('bench:begin', { equip = id, slot = slot, serial = serial })
    if not r.ok then working = false Grid.Toast('error', nil, r.err) if Bench.active then send() end return false end
    local cat = Catalog.SlotCategory(slot)
    local def = Catalog.Items[item]
    local screws, front = Props.Screws[cat] or {}, Props.ScrewAxis[cat] == 'front'
    local perScrew = Config.Bench.screwSeconds * 1000 * Sim.Level('workbench', 1)
    local total = (Config.Bench.seconds[cat] + #screws * Config.Bench.screwSeconds) * 1000
    local scale = r.data.ms / total -- what the server allows for this workbench
    local ent = rackEntity()
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'hints', title = def.label, keys = #screws > 0 and { { 'E', 'Tighten', true }, { 'Backspace', 'Cancel' } } or { { 'Backspace', 'Cancel' } } })
    anim()

    local mounts = Props.Mounts[Catalog.Items[World.list[id].item].model]
    local seats = World.Seats(slot)
    local a = mounts[seats[1]]
    look(a, { a[1] - 0.35, a[2] - 0.95, a[3] + 0.45 }, 44.0, 500)
    local ms = Config.Bench.seconds[cat] * 1000 * scale
    SendNUIMessage({ action = 'benchStep', step = 'seat', ms = ms })
    local objs = ent and seat(slot, def.model, ms)
    local extra, done = {}, objs ~= nil
    if done and #screws > 0 then
        driver()
        -- a pair of power supplies shares the screws: one flange each
        for i, sc in ipairs(screws) do
            local base = mounts[seats[math.min(i, #seats)]]
            if #seats == 1 then base = a end
            local o = tighten({ base[1] + sc[1], base[2] + sc[2], base[3] + sc[3] }, front, i, #screws, perScrew * scale)
            if not o then done = false break end
            extra[#extra + 1] = o
        end
        if held then DeleteEntity(held) held = nil end
    end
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
    -- the real part arrives with the next room update; keep the animated one until then
    SetTimeout(ok and 700 or 0, function()
        for _, o in ipairs(objs or {}) do if DoesEntityExist(o.e) then DeleteEntity(o.e) end end
        for _, o in ipairs(extra) do if DoesEntityExist(o) then DeleteEntity(o) end end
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
