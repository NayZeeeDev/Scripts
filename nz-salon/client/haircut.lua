-- Freehand cut in three sections. Each snip is permanent.
Haircut = {}

--- Behind the chair, over the client's shoulder.
function Haircut.view(ped, ms)
    local f = Hair.frame(ped)
    local target = f.top - vector3(0.0, 0.0, 0.14)
    local pos = f.top + f.back * 0.92 + f.right * 0.16 + vector3(0.0, 0.0, 0.12)
    Stage.open(pos, Stage.lookRot(pos, target), 46.0, ms)
end

--- Section under the cursor and the length the blades would leave, in cm.
function Haircut.aim(ped)
    local f = Hair.frame(ped)
    local p = Stage.onPlane(f.top + f.back * 0.04, f.back)
    if not p then return end
    local d = p - f.top
    local side, depth = V.dot(d, f.right), -d.z
    if math.abs(side) > 0.14 then return nil, nil, p, f end
    local section = side < Hair.SPLIT[1][2] and 1 or side > Hair.SPLIT[3][1] and 3 or 2
    return section, depth / Config.Hair.metresPerCm, p, f
end

--- Walk both people to a styling chair and sit the client down.
function Haircut.seat(s)
    local chair = C.layout.chairs[s.station]
    s.arrived = false
    CreateThread(function()
        local ped = Svc.ped()
        if s.net and ped ~= 0 and Control(ped) then WalkIn(ped, Logic.offset(chair, 0.85, 0.0), 14000) end
        s.arrived = true
    end)
    local stand = Logic.offset(chair, 0.0, -0.85)
    Svc.goTo(stand, ('Meet %s at chair %d'):format(s.name, s.station), 'Backspace twice cancels the service')
    while not s.arrived do Svc.check(); Wait(100) end
    s.poseStation = 'chair'
    Svc.place('seat', chair, Config.SeatHeight.chairs)
    local me = PlayerPedId()
    SetEntityCoords(me, stand.x, stand.y, stand.z, false, false, false, false)
    SetEntityHeading(me, chair.w + 0.0)
    Wait(900)
    return chair
end

function Haircut.run(s)
    Haircut.seat(s)
    local ped, cut = Svc.ped(), Logic.find(Config.Cuts, s.req.cut)
    local hair, sending, snips = { s.hair[1], s.hair[2], s.hair[3] }, false, 0
    Hair.preview(ped, hair, s.rgb)
    Haircut.view(ped)
    Anim(PlayerPedId(), 'cut')
    Stage.setTool('scissors')
    Svc.hud({ step = 1, steps = 1, title = 'Cut each section to length', hint = 'Click to snip at the blade line. Enter when you are done', bars = { len = hair, target = cut.len }, strip = false })
    Svc.loop(function()
        local section, len, p, f = Haircut.aim(ped)
        if p then Stage.moveTool(p + f.back * 0.03, vector3(0.0, 0.0, f and C.layout.chairs[s.station].w or 0.0)) end
        local cuts = section and len and len >= Config.Hair.minLength and hair[section] - len >= 0.3
        if section and len and len > 0 then
            local a, b = Hair.SPLIT[section][1], Hair.SPLIT[section][2]
            local d = len * Config.Hair.metresPerCm
            local l, r = Hair.point(f, a, d) + f.back * 0.004, Hair.point(f, b, d) + f.back * 0.004
            DrawLine(l.x, l.y, l.z, r.x, r.y, r.z, cuts and 8 or 200, cuts and 175 or 200, cuts and 162 or 200, 255)
        end
        Svc.hud({ strip = { { 'Blade', section and len and len > 0 and ('%.1f cm'):format(len) or '--' }, { 'Target', section and ('%d cm'):format(cut.len[section]) or '--' } }, section = section or false })
        if Stage.click and cuts and not sending then
            sending = true
            CreateThread(function()
                local r = Call('hair:snip', { s = section, len = len })
                if r then
                    Hair.active['local'] = nil   -- the server's lengths take over from here
                    hair = r.hair
                    snips = snips + 1
                    PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
                    Svc.hud({ bars = { len = hair, target = cut.len } })
                end
                sending = false
            end)
        end
        if Stage.enter and not sending then
            if snips > 0 then return true end
            Toast('Make at least one cut first.', 'warn')
        end
    end)
    Stage.setTool(nil)
end
