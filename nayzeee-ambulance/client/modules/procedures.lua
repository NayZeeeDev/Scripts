--[[
    The hands-on procedures in the world. Suturing and burn care are complete close-ups (web/views/suture.js, burn.js);
    the imaging procedures steer real props around the patient while the page draws the picture:

      extract   ultrasound probe on the body -> forceps close-up          web/views/extract.js
      xray      tube stand and light field over the limb -> lightbox      web/views/xray.js
      carm      C-arm rolls in, height and angle -> fluoroscopy           web/views/carm.js
]]

local G, U = EMS.Treat.Games, EMS.Util
G.suture = { view = 'suture' }
G.burn = { view = 'burn' }

local run = nil         -- the imaging procedure that is running: { ctx, mode, prop, ... }

local function pointOf(ped)
    local on = EMS.Bag(ped).on
    local p = type(on) == 'table' and on.point and EMS.Points.Get(on.point)
    return p and p.live and p or nil
end

local function open(view, ctx)
    EMS.UI.Open(view, { data = ctx.data, resume = ctx.resume, injury = ctx.injury })
end

local function done()
    if not run then return end
    local r = run
    run = nil
    if r.prop then EMS.Props.Delete(r.prop) end
    if r.reset then r.reset() end
end

-- the page switches what the mouse does in the world
EMS.UI.On('proc:mode', function(d) if run then run.mode = d.mode end end)
EMS.UI.On('proc:screen', function(d) if run then EMS.Screens.Set(d.key, d.data or nil, true) end end)

-- ── ultrasound: the probe follows the mouse on the body ─────────────────────

G.extract = {
    view = 'extract',
    run = function(ctx)
        local ped, region = ctx.ped, ctx.injury.region
        run = { ctx = ctx, mode = 'probe', reset = function() EMS.Screens.Set('us_cart', nil, true) end }
        local r = run
        EMS.View.Region(ped, region, 0.95)
        open('extract', ctx)
        r.prop = EMS.Props.Spawn('us_probe', GetEntityCoords(ped), { group = 'proc', collision = false })
        local along, side = 0.0, 0.0
        while run == r do
            local probing = r.mode == 'probe'
            if r.prop ~= 0 then SetEntityVisible(r.prop, probing, false) end
            if probing then
                local hit = EMS.View.OnBody(ped, region, 0.11)
                if hit then
                    local k = 1 - math.exp(-GetFrameTime() * 18)
                    along = U.lerp(along, U.clamp(hit.along, -0.16, 0.16), k)
                    side = U.lerp(side, U.clamp(hit.side, -0.13, 0.13), k)
                    local at = EMS.View.At(ped, region, along, side, 0.16)
                    if r.prop ~= 0 then
                        SetEntityCoordsNoOffset(r.prop, at.x, at.y, at.z, false, false, false)
                        local d = EMS.View.Axes(ped)
                        SetEntityRotation(r.prop, -90.0, 0.0, GetHeadingFromVector_2d(d.x, d.y), 2, true)
                    end
                    if not r.at or GetGameTimer() - r.at > 33 then
                        r.at = GetGameTimer()
                        EMS.UI.Send('extract', 'probe', { along = along, side = side })
                    end
                end
            end
            Wait(probing and 0 or 200)
        end
    end,
    stop = done,
}

-- ── X-ray: tube stand and light field ───────────────────────────────────────

local LIMB = { l_arm = { 61163, 18905 }, r_arm = { 28252, 57005 }, l_leg = { 63931, 14201 }, r_leg = { 36864, 52301 } }

local function square(c, d, s, w, l, col)
    local a, b = d * l, s * w
    local p = { c + a + b, c + a - b, c - a - b, c - a + b }
    for i = 1, 4 do
        local q = p[i % 4 + 1]
        DrawLine(p[i].x, p[i].y, p[i].z, q.x, q.y, q.z, col[1], col[2], col[3], 220)
    end
    DrawLine(c.x - a.x, c.y - a.y, c.z, c.x + a.x, c.y + a.y, c.z, col[1], col[2], col[3], 130)
    DrawLine(c.x - b.x, c.y - b.y, c.z, c.x + b.x, c.y + b.y, c.z, col[1], col[2], col[3], 130)
end

G.xray = {
    view = 'xray',
    run = function(ctx)
        local ped, region = ctx.ped, ctx.injury.region
        local bones = LIMB[region] or LIMB.l_arm
        local p = pointOf(ped)
        local tube = p and p.room and p.room.xray_tube or 0
        local rest = tube ~= 0 and GetEntityCoords(tube) or nil
        run = { ctx = ctx, mode = 'aim', reset = function()
            EMS.Screens.Set('lightbox', nil, true)
            if rest and DoesEntityExist(tube) then SetEntityCoordsNoOffset(tube, rest.x, rest.y, rest.z, false, false, false) end
        end }
        local r = run
        local function limb()
            local a, b = GetPedBoneCoords(ped, bones[1], 0.0, 0.0, 0.0), GetPedBoneCoords(ped, bones[2], 0.0, 0.0, 0.0)
            local d = b - a
            return (a + b) * 0.5, d / math.max(0.05, #d), #d
        end
        local mid = limb()
        EMS.Cam.TopDown(mid, 1.45, { heading = (function() local d = EMS.View.Axes(ped) return GetHeadingFromVector_2d(d.x, d.y) end)(), minHeight = 0.6, orbit = false, pan = false, zoom = false, fov = 45.0 })
        open('xray', ctx)
        local at = mid + vector3(0.18, 0.12, 0.0)
        while run == r do
            if r.mode == 'aim' then
                local hit = EMS.View.OnBody(ped, region, 0.08)
                local center, dir, len = limb()
                if hit then at = at + (vector3(hit.pos.x, hit.pos.y, center.z + 0.08) - at) * (1 - math.exp(-GetFrameTime() * 9)) end
                local off = vector3(at.x - center.x, at.y - center.y, 0.0)
                local good = #off < 0.035
                local flat = vector3(dir.x, dir.y, 0.0)
                flat = #flat > 0.1 and flat / #flat or EMS.View.Axes(ped)
                square(vector3(at.x, at.y, center.z + 0.08), flat, vector3(-flat.y, flat.x, 0.0), 0.10, len * 0.62, good and { 8, 175, 162 } or { 255, 240, 200 })
                DrawSpotLight(at.x, at.y, center.z + 0.95, 0.0, 0.0, -1.0, 255, 244, 214, 2.0, 5.0, 0.0, 14.0, 6.0)
                if rest then
                    -- the stand slides along the table's rail to stay over the field
                    local h = math.rad(p.heading)
                    local y = -(at.x - p.coords.x) * math.sin(h) + (at.y - p.coords.y) * math.cos(h)
                    y = U.clamp(y, -1.0, 1.0)
                    SetEntityCoordsNoOffset(tube, p.coords.x - 0.68 * math.cos(h) - y * math.sin(h), p.coords.y - 0.68 * math.sin(h) + y * math.cos(h), rest.z, false, false, false)
                end
                if not r.at or GetGameTimer() - r.at > 60 then
                    r.at = GetGameTimer()
                    EMS.UI.Send('xray', 'aim', { off = #off, ok = good })
                end
                Wait(0)
            else
                Wait(200)
            end
        end
    end,
    stop = done,
}
EMS.UI.On('xray:expose', function()
    PlaySoundFrontend(-1, 'Beep_Red', 'DLC_HEIST_HACKING_SNAKE_SOUNDS', true)
    if run then
        local c = GetEntityCoords(run.ctx.ped)
        CreateThread(function() for _ = 1, 6 do DrawLightWithRange(c.x, c.y, c.z + 1.0, 255, 255, 255, 4.0, 6.0) Wait(0) end end)
    end
end)
-- reading the film: the camera turns to the lightbox when the room has one
EMS.UI.On('xray:read', function()
    local p = run and pointOf(run.ctx.ped)
    local box = p and p.room and p.room.lightbox or 0
    if box ~= 0 then
        local f = GetEntityForwardVector(box)
        EMS.Cam.Orbit({ entity = box, offset = vector3(0.0, 0.0, 1.45) }, { dist = 1.5, yaw = math.deg(math.atan(f.y, f.x)), pitch = 2.0, orbit = false, pan = false, zoom = false, fov = 45.0 })
    end
end)

-- ── C-arm ───────────────────────────────────────────────────────────────────

local set = { h = 0.0, a = 0.0, roll = 0.0 }
EMS.UI.On('carm:set', function(d)
    set.h, set.a, set.roll = U.num(d.height, -30, 30) or 0, U.num(d.angle, -60, 60) or 0, U.num(d.roll, 0, 1) or 0
end)

G.carm = {
    view = 'carm',
    run = function(ctx)
        local ped = ctx.ped
        local p = pointOf(ped)
        local base = p and p.room and p.room.carm or 0
        local home = base ~= 0 and GetEntityCoords(base) or nil
        run = { ctx = ctx, mode = 'position', reset = function()
            EMS.Screens.Set('angio_monitor', nil, true)
            if home and DoesEntityExist(base) then SetEntityCoordsNoOffset(base, home.x, home.y, home.z, false, false, false) end
        end }
        local r = run
        set.h, set.a, set.roll = 0.0, 0.0, 0.0
        local yaw = p and p.heading + 200.0 or nil
        EMS.Cam.Orbit({ entity = ped, bone = 24816 }, { dist = 2.7, yaw = yaw, pitch = 24.0, orbit = false, pan = false, zoom = false, fov = 48.0 })
        open('carm', ctx)
        local arc = Config.Attach.carmArc
        if base ~= 0 then
            r.prop = EMS.Props.Spawn('carm_arc', { attach = { entity = base, bone = 0, pos = arc.pos, rot = vector3(0.0, 0.0, 0.0) } }, { group = 'proc', collision = false })
        end
        local h, a, roll = 0.0, 0.0, 0.0
        local rad = p and math.rad(p.heading) or 0.0
        while run == r do
            if base ~= 0 then
                local k = 1 - math.exp(-GetFrameTime() * 7)
                h, a, roll = U.lerp(h, set.h, k), U.lerp(a, set.a, k), U.lerp(roll, set.roll, k)
                local out = 0.85 * (1 - roll)           -- rolls in from beside the table
                SetEntityCoordsNoOffset(base, home.x + out * math.cos(rad), home.y + out * math.sin(rad), home.z, false, false, false)
                if r.prop ~= 0 then AttachEntityToEntity(r.prop, base, 0, arc.pos.x, arc.pos.y, arc.pos.z + h / 100, 0.0, a, 0.0, false, false, false, false, 2, true) end
            end
            Wait(r.mode == 'position' and 0 or 60)
        end
    end,
    stop = done,
}
-- the rest of the procedure happens at the groin: closer on the medic's hands
EMS.UI.On('carm:hands', function()
    if run then EMS.Cam.Orbit({ entity = run.ctx.ped, bone = 11816 }, { dist = 1.25, pitch = 34.0, orbit = false, pan = false, zoom = false, fov = 46.0 }) end
end)
