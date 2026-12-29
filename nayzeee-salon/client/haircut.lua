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
    if not p then return nil, 0 end
    local d = p - f.top
    local side, depth = V.dot(d, f.right), -d.z
    if math.abs(side) > 0.14 then return nil, 0, p, f end
    local section = side < Hair.SPLIT[1][2] and 1 or side > Hair.SPLIT[3][1] and 3 or 2
    return section, depth / Config.Hair.metresPerCm, p, f
end

--- Walk both people to a styling chair and sit the client down.
function Haircut.seat(s, title)
    local chair = C.layout.chairs[s.station]
    local stand, me = Logic.offset(chair, 0.0, -0.85), PlayerPedId()
    Svc.goTo(stand, title)
    Svc.waitFor()
    Svc.place('seat', chair)
    SetEntityCoords(me, stand.x, stand.y, stand.z, false, false, false, false)
    SetEntityHeading(me, chair.w + 0.0)
    Wait(900)
    return chair
end

function Haircut.run(s)
    UI.open('cut', { request = UI.request(s.kind, s.req), remaining = { 100, 100, 100 } })
    Svc.bring(Route.chairs(C.layout.chairs[s.station]))
    local chair = Haircut.seat(s, ('Meet %s at chair %d'):format(s.name, s.station))
    local ped, cut = Svc.ped(), Logic.find(Config.Cuts, s.req.cut)
    local hair, sending, snips, remaining = { s.hair[1], s.hair[2], s.hair[3] }, false, 0, { 100, 100, 100 }
    Hair.preview(ped, hair, s.rgb)
    Haircut.view(ped)
    Anim(PlayerPedId(), 'cut')
    local inHand = 'scissors'
    Stage.setTool(inHand)
    Guide({ title = 'Cut freehand', hint = 'Click to snip where the blades are. There is no undo', value = false })
    Svc.loop(function()
        local section, len, p, f = Haircut.aim(ped)
        if p then Stage.moveTool(p + f.back * 0.03, vector3(0.0, 0.0, chair.w + 0.0)) end
        local cuts = section and len and len >= Config.Hair.minLength and hair[section] - len >= 0.3
        -- Thinning shears for the last few centimetres of a section
        local tool = section and hair[section] - cut.len[section] <= 4 and 'thinning_shears' or 'scissors'
        if tool ~= inHand and p then inHand = tool; Stage.setTool(tool) end
        if section and len > 0 then
            local a, b, d = Hair.SPLIT[section][1], Hair.SPLIT[section][2], len * Config.Hair.metresPerCm
            local l, r = Hair.point(f, a, d) + f.back * 0.004, Hair.point(f, b, d) + f.back * 0.004
            local short = len < cut.len[section] - Config.Hair.tolerance
            local c = not cuts and { 200, 200, 200 } or short and { 201, 91, 107 } or { 216, 169, 103 }
            DrawLine(l.x, l.y, l.z, r.x, r.y, r.z, c[1], c[2], c[3], 255)
        end
        local done = remaining[1] + remaining[2] + remaining[3] == 0
        Guide({ rows = { { 'Blades', section and len > 0 and ('%.0f cm'):format(len) or '--' }, { 'Target', section and ('%d cm'):format(cut.len[section]) or '--' } },
            title = done and 'All at length' or 'Cut freehand', hint = done and 'Press Enter to finish' or snips > 0 and 'Click to snip. Enter finishes' or 'Click to snip where the blades are. There is no undo' })
        if Stage.click and cuts and not sending then
            sending = true
            CreateThread(function()
                local r = Call('hair:snip', { s = section, len = len })
                if r then
                    Hair.active['local'] = nil   -- the server's lengths take over from here
                    hair, remaining, snips = r.hair, r.remaining, snips + 1
                    PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
                    UI.update({ remaining = remaining })
                end
                sending = false
            end)
        end
        if Stage.enter and not sending then
            if snips > 0 then return true end
            Toast('Make at least one cut first.')
        end
    end)
    Stage.setTool(nil)
end
