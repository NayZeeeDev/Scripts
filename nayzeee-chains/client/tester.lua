-----------------------------------------------------------------
-- Diamond tester: the first-person mini game
--
-- Table or counter in front of you: you lay the velvet pad on it and
-- stand. Nothing there: you kneel and lay it on the ground. The chain
-- lies out on the pad, a warm lamp over it, the tester in your hand.
-- Aim the probe with the mouse (scroll leans in), hold [LMB] on a
-- stone and keep it there (hands shake a little). The LED bar warms
-- up, then shows the reading the server gives: a full bar for
-- diamonds, the red MOISS light for moissanite, a few amber cells for
-- glass. Test every marked stone and the chain says what it is.
-----------------------------------------------------------------

Tester = { active = false }

local cfg = Config.Tester or {}
local TX = Config.Text
local UPV = vector3(0.0, 0.0, 1.0)
local PAD_HALF = vector3(0.25, 0.17, 0.006)     -- tools/testerkit: nzc_tester_pad
local VERDICT = {
    diamond = { TX.tester_diamond or 'Real diamonds', 'ok' },
    moissanite = { TX.tester_moiss or 'Moissanite', 'bad' },
    fake = { TX.tester_fake or 'Fake stones', 'bad' },
    none = { TX.tester_none_stones or 'No stones in it', 'meh' },
}
local KNEEL = { dict = 'amb@medic@standing@kneel@base', clip = 'base' }
local KNEEL_IN = { dict = 'amb@medic@standing@kneel@enter', clip = 'enter' }

local function norm(v) local l = #v; return l > 1e-6 and v / l or v end
local function cross(a, b) return vector3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) end
local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end

local function spawn(model, at)
    local hash = Util.loadModel(model, true)
    if not hash then return nil end
    local e = CreateObject(hash, at.x, at.y, at.z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityCollision(e, false, false)
    FreezeEntityPosition(e, true)
    return e
end

local function sound(name, set) PlaySoundFrontend(-1, name, set, true) end

-----------------------------------------------------------------
-- where: a table / counter in front of you, or the ground
-----------------------------------------------------------------

local function probeDown(from, ped, low)
    local h = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, from.x, from.y, low, 1 | 16, ped, 7)
    local _, hit, pos, normal = GetShapeTestResult(h)
    if hit == 1 then return pos, normal end
end

--- 'table' and the pad's centre on it, or 'ground' and a spot in front of you
local function surface(ped, fwd)
    local p = GetEntityCoords(ped)
    local feet = p.z - 1.0
    local g = probeDown(vector3(p.x, p.y, p.z), ped, p.z - 2.5)
    if g then feet = g.z end
    -- walk out from you: the first flat spot at table height, then far enough in that the pad fits on it
    for d = 0.30, 0.80, 0.05 do
        local at = p + fwd * d
        local pos, n = probeDown(vector3(at.x, at.y, feet + 1.35), ped, feet - 0.2)
        if pos and n.z > 0.85 then
            local height = pos.z - feet
            if height > 0.55 and height < 1.25 then
                local c = d + PAD_HALF.y + 0.02
                local cp = p + fwd * c
                local pos2, n2 = probeDown(vector3(cp.x, cp.y, feet + 1.35), ped, feet - 0.2)
                if pos2 and n2.z > 0.85 and math.abs(pos2.z - pos.z) < 0.04 then return 'table', pos2 end
                return 'table', pos
            elseif height > 0.25 then
                break -- something in the way that isn't a table
            end
        end
    end
    local at = p + fwd * 0.70
    local pos = probeDown(vector3(at.x, at.y, feet + 0.5), ped, feet - 0.5)
    return 'ground', pos or vector3(at.x, at.y, feet)
end

--- the pad rests on the highest point under it (sand, grass and kerbs don't poke through)
local function restHeight(ped, c, fwd, right)
    local z = c.z
    for _, a in ipairs({ -1.0, 0.0, 1.0 }) do for _, b in ipairs({ -1.0, 0.0, 1.0 }) do
        local q = c + right * (a * (PAD_HALF.x - 0.01)) + fwd * (b * (PAD_HALF.y - 0.01))
        local pos = probeDown(vector3(q.x, q.y, c.z + 0.12), ped, c.z - 0.12)
        if pos and pos.z > z then z = pos.z end
    end end
    return vector3(c.x, c.y, z + 0.002)
end

-----------------------------------------------------------------
-- the scene
-----------------------------------------------------------------

local function chainBox(key, letter)
    local d = Chains.def(key)
    if d and d.min and d.max then return vector3(d.min.x, d.min.y, d.min.z), vector3(d.max.x, d.max.y, d.max.z) end
    return GetModelDimensions(joaat(Chains.model(key, letter)))
end

--[[ Laying a chain down. Off the neck, a chain settles on the pad as low
     as its shape lets it, the side that faced out facing up. chainkit
     works that out from the mesh: which way is up (n), which way the
     pendant points (d), the height of its lowest point (b), the middle
     of its footprint (c), how long it is (l) and where the stones are
     (s). A prop added by hand has no mesh to read, so its box decides:
     its back-top and front-bottom edges are where it would touch.
     A chain that fits lies with the pendant toward you, a longer one
     across the pad, pendant to your left. ]]
local function v3(t) return vector3(t.x or t[1] or 0.0, t.y or t[2] or 0.0, t.z or t[3] or 0.0) end

local function layOf(def, mn, mx)
    local l = def and def.lay
    if l and l.n and l.d and l.c and l.b then
        return { n = norm(v3(l.n)), d = norm(v3(l.d)), b = l.b, c = v3(l.c), l = l.l or 0.0, spots = l.s or {} }
    end
    local ex, ey, ez = math.max(mx.x - mn.x, 0.02), math.max(mx.y - mn.y, 0.01), math.max(mx.z - mn.z, 0.01)
    local L = math.sqrt(ey * ey + ez * ez)
    return { n = vector3(0.0, ez / L, ey / L), d = vector3(0.0, ey / L, -ez / L), b = (mn.y * ez + mx.z * ey) / L,
        c = vector3((mn.x + mx.x) * 0.5, (mn.y + mx.y) * 0.5, (mn.z + mx.z) * 0.5), l = L, spots = {}, guess = true }
end

-- stones a chain without chainkit data gets: (x, t) over the box, t from its back-top (0) to its front-bottom (1)
local function guessSpots(mn, mx, long, n, lay)
    local ex, ey, ez = mx.x - mn.x, mx.y - mn.y, mx.z - mn.z
    local pts = {}
    if long then
        pts = { { 0.0, 0.92 }, { -0.42, 0.5 }, { 0.42, 0.5 }, { -0.3, 0.75 }, { 0.3, 0.75 }, { -0.4, 0.25 }, { 0.4, 0.25 } }
    else
        local m = math.max(n, 3)
        for i = 1, m do
            local a = math.rad((i - (m + 1) / 2) * 110 / (m - 1))
            pts[i] = { 0.43 * math.sin(a), 0.5 + 0.43 * math.cos(a) }
        end
    end
    local out = {}
    for i, p in ipairs(pts) do
        -- on the line between the touch points, lifted to the top of the links
        out[i] = vector3(p[1] * ex, mn.y + ey * p[2], mx.z - ez * p[2]) + lay.n * 0.005
    end
    return out
end

local function layout(key, letter, where, top, fwd, right, count)
    local padTop = top + UPV * (PAD_HALF.z * 2 + 0.0004)
    local def = Chains.def(key)
    local mn, mx = chainBox(key, letter)
    local lay = layOf(def, mn, mx)
    if Config.Debug then
        print(('[nayzeee-chains] tester: %s lies %s'):format(key, lay.guess and 'by its size (no chainkit data for it yet)' or 'by its mesh (chainkit)'))
    end
    local long = lay.l > PAD_HALF.y * 2 - 0.03
    -- the chain's own frame (K, D, N) onto the world (WK, WD, up)
    local N, D = lay.n, lay.d
    local K = cross(D, N)
    local WD = long and right * -1.0 or fwd * -1.0
    local WK = cross(WD, UPV)
    local function world(p) return WK * dot(p, K) + WD * dot(p, D) + UPV * dot(p, N) end
    local ax, ay, az = world(vector3(1.0, 0.0, 0.0)), world(vector3(0.0, 1.0, 0.0)), world(vector3(0.0, 0.0, 1.0))
    local mid = world(lay.c)
    local chainAt = padTop - vector3(mid.x, mid.y, 0.0) + UPV * (-lay.b + 0.0008)

    -- the stones: chainkit's (densest first), topped up with guesses if it found fewer than the test needs
    local n = math.max(1, math.floor(count or cfg.Stones or 3))
    local spots = {}
    for _, p in ipairs(lay.spots) do
        if #spots >= n then break end
        spots[#spots + 1] = v3(p)
    end
    if #spots < n then
        for _, p in ipairs(guessSpots(mn, mx, long, n, lay)) do
            if #spots >= n then break end
            local far = true
            for _, q in ipairs(spots) do if #(q - p) < 0.025 then far = false end end
            if far then spots[#spots + 1] = p end
        end
        local k = 0
        while #spots < n do k = k + 1; spots[#spots + 1] = spots[k] + vector3(0.01 * k, 0.0, 0.0) end
    end
    local stones = {}
    local reach = { x = PAD_HALF.x - 0.02, y = PAD_HALF.y - 0.02 }
    for i, p in ipairs(spots) do
        local w = chainAt + world(p)
        local off = w - padTop
        reach.x = math.max(reach.x, math.abs(dot(off, right)) + 0.03)
        reach.y = math.max(reach.y, math.abs(dot(off, fwd)) + 0.03)
        stones[i] = { pos = w, done = false }
    end
    -- how far the chain spreads from the pad's centre (for the camera); what's tucked under the pad doesn't count
    local spread = PAD_HALF.x
    for _, a in ipairs({ mn.x, mx.x }) do for _, b in ipairs({ mn.y, mx.y }) do for _, cc in ipairs({ mn.z, mx.z }) do
        local w = chainAt + world(vector3(a, b, cc))
        if w.z > padTop.z - 0.01 then
            local off = w - padTop
            spread = math.max(spread, math.abs(dot(off, right)), math.abs(dot(off, fwd)))
        end
    end end end
    return {
        where = where, fwd = fwd, right = right, top = top, padTop = padTop, chainAt = chainAt,
        axes = { ax, ay, az }, stones = stones, reach = reach, spread = math.min(spread, 0.32),
    }
end

local function finishScene(s)
    if s.cam then RenderScriptCams(false, true, 500, true, true); DestroyCam(s.cam, false) end
    for _, e in ipairs(s.ents) do Util.delete(e) end
    for _, e in pairs(s.leds) do Util.delete(e) end
    local ped = PlayerPedId()
    if s.where == 'ground' then
        StopAnimTask(ped, KNEEL.dict, KNEEL.clip, 2.0)
        ClearPedTasks(ped)
    end
    FreezeEntityPosition(ped, false)
    WornProps.hideSelf(false)
    NUI.send('tester:close')
    NUI.hint(nil)
    Tester.active = false
end

-----------------------------------------------------------------
-- the game
-----------------------------------------------------------------

function Tester.start(slot)
    if Tester.active or cfg.Enabled == false then return end
    if (Store and Store.open) or (Studio and Studio.open) or Hold.active() or Place.active() or Snatch.tug then
        return CB.Notify(TX.busy, 'error')
    end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) or IsEntityDead(ped) then return end
    Menu.close()
    local d = lib.callback.await('nzc:tester:begin', false, slot)
    if not d then return end
    Tester.active = true

    local f0 = GetEntityForwardVector(ped)
    local fwd = norm(vector3(f0.x, f0.y, 0.0))
    local right = vector3(fwd.y, -fwd.x, 0.0)
    local where, top = surface(ped, fwd)
    top = restHeight(ped, top, fwd, right)
    local s = { ents = {}, leds = {}, cam = nil, where = where }
    FreezeEntityPosition(ped, true)
    WornProps.hideSelf(true) -- your own chain doesn't hang into the view

    local ok, err = pcall(function()
        -- get down to it (or stay standing at a table)
        if where == 'ground' and Util.loadDict(KNEEL_IN.dict) and Util.loadDict(KNEEL.dict) then
            TaskPlayAnim(ped, KNEEL_IN.dict, KNEEL_IN.clip, 4.0, -4.0, -1, 2, 0.0, false, false, false)
            Wait(900)
            TaskPlayAnim(ped, KNEEL.dict, KNEEL.clip, 4.0, -4.0, -1, 1, 0.0, false, false, false)
            Wait(250)
        end
        local L = layout(d.key, d.letter, where, top, fwd, right, d.count)

        local pad = spawn('nzc_tester_pad', L.top)
        if pad then Util.setMatrix(pad, right, fwd, UPV, L.padTop); s.ents[#s.ents + 1] = pad end
        local chain = Util.spawnChain(d.key, d.letter, L.chainAt)
        if chain then
            FreezeEntityPosition(chain, true)
            Util.setMatrix(chain, L.axes[1], L.axes[2], L.axes[3], L.chainAt)
            s.ents[#s.ents + 1] = chain
        end
        local tester = spawn('nzc_tester', L.top)
        if not tester then error('the tester model isn\'t streaming (nayzeee-chains/stream)') end
        s.ents[#s.ents + 1] = tester
        for i, led in ipairs(TesterParts.leds) do
            local e = spawn(led.model, L.top)
            if e then SetEntityVisible(e, false, false); s.leds[i] = e end
        end

        -- the camera: from your eyes, down at the pad, wide enough for the whole chain (no depth of field: GTA's smears the pad's edges)
        local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
        local camPos = head + fwd * 0.10 + UPV * 0.02
        local look = L.padTop - fwd * 0.01
        local dist = #(look - camPos)
        local baseFov = math.max(30.0, math.min(60.0, math.deg(2.0 * math.atan((L.spread + 0.05) / dist))))
        s.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', camPos.x, camPos.y, camPos.z, 0.0, 0.0, 0.0, baseFov, false, 0)
        PointCamAtCoord(s.cam, look.x, look.y, look.z)
        SetCamActive(s.cam, true)
        RenderScriptCams(true, true, 700, true, true)
        local cf = norm(look - camPos)
        local cr = norm(cross(cf, UPV))
        local cu = cross(cr, cf)

        NUI.send('tester:open', { label = d.label, count = d.count, text = TX })
        NUI.hint(TX.hint_tester or '<kc>Mouse</kc> Aim  <kc>LMB</kc> Hold on a stone  <kc>Scroll</kc> Lean in  <kc>Backspace</kc> Stop', 'tester')

        -- aim (metres on the pad, from its centre), smoothed so the probe has weight
        local aim = { x = 0.04, y = -0.05 }
        local held = { x = aim.x, y = aim.y }
        local zoom = 1.0
        local holdMs = d.hold or 1400
        local progress, onStone, reading, readingAt, lit, litMoiss = 0.0, nil, nil, 0, 0, false
        local probing, doneCount = false, 0
        local last = GetGameTimer()
        local jit = (cfg.Jitter or 1.0) * 0.0016

        local function setLeds(n, moiss)
            for i = 1, 10 do if s.leds[i] then SetEntityVisible(s.leds[i], i <= n, false) end end
            if s.leds[11] then SetEntityVisible(s.leds[11], moiss, false) end
            if s.leds[12] then SetEntityVisible(s.leds[12], true, false) end -- power
        end
        setLeds(0, false)

        while Tester.active do
            local now = GetGameTimer()
            local dt = math.min(0.05, (now - last) / 1000.0)
            last = now
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push to talk
            SetEntityLocallyInvisible(PlayerPedId())
            HideHudAndRadarThisFrame()
            -- a warm jeweller's lamp over the pad, a cool fill from your side: the stones sparkle
            local lamp = L.padTop + UPV * 0.42 + fwd * 0.06
            DrawLightWithRange(lamp.x, lamp.y, lamp.z, 255, 236, 205, 1.1, 3.2)
            local fill = camPos - cf * 0.05 + cr * 0.25
            DrawLightWithRange(fill.x, fill.y, fill.z, 190, 220, 255, 1.0, 1.2)

            if IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 194) or IsDisabledControlJustPressed(0, 200) then
                TriggerServerEvent('nzc:tester:cancel')
                break
            end

            -- scroll: lean in / out
            if IsDisabledControlJustPressed(0, 241) then zoom = math.max(0.55, zoom - 0.08)
            elseif IsDisabledControlJustPressed(0, 242) then zoom = math.min(1.0, zoom + 0.08) end
            SetCamFov(s.cam, baseFov * zoom)

            -- the mouse moves the probe over the pad (as far as the stones are); a hand never holds perfectly still
            local mx, my = GetDisabledControlNormal(0, 1), GetDisabledControlNormal(0, 2)
            local sens = 0.045 * zoom
            aim.x = math.max(-L.reach.x, math.min(L.reach.x, aim.x + mx * sens))
            aim.y = math.max(-L.reach.y, math.min(L.reach.y, aim.y - my * sens))
            local k = math.min(1.0, dt * 16.0)
            held.x = held.x + (aim.x - held.x) * k
            held.y = held.y + (aim.y - held.y) * k
            local t = now / 1000.0
            local jx = jit * (math.sin(t * 2.3) * 0.6 + math.sin(t * 5.1 + 1.3) * 0.4)
            local jy = jit * (math.sin(t * 1.9 + 0.7) * 0.6 + math.sin(t * 4.3) * 0.4)
            local target = L.padTop + right * (held.x + jx) + fwd * (held.y + jy)

            -- the stone under the probe (flat distance)
            local hover, hoverD = nil, 0.0062
            for i, st in ipairs(L.stones) do
                if not st.done then
                    local dd = #(vector3(st.pos.x - target.x, st.pos.y - target.y, 0.0))
                    if dd < hoverD then hover, hoverD = i, dd end
                end
            end

            local pressing = IsDisabledControlPressed(0, 24)
            -- the tip rests on the stone while pressing, hovers otherwise
            local tipZ = (hover and L.stones[hover].pos.z or L.chainAt.z) + (pressing and 0.0004 or 0.012)
            local tip = vector3(target.x, target.y, tipZ)

            -- the tester: probe at the tip, body toward your right hand, the LED window facing you
            local hand = tip + cr * 0.075 + cu * 0.03 - cf * 0.07
            local Y = norm(tip - hand)
            local toCam = norm(camPos - tip)
            local Z = norm(toCam - Y * dot(toCam, Y))
            local X = cross(Y, Z)
            local tp = TesterParts.tip
            local origin = tip - (X * tp.x + Y * tp.y + Z * tp.z)
            Util.setMatrix(tester, X, Y, Z, origin)
            for i, e in pairs(s.leds) do
                local p = TesterParts.leds[i].pos
                Util.setMatrix(e, X, Y, Z, origin + X * p.x + Y * p.y + Z * p.z)
            end

            -- markers on the stones still to test: a soft teal glint
            for i, st in ipairs(L.stones) do
                if not st.done then
                    local p = st.pos + UPV * 0.004
                    local pulse = 0.0024 + 0.0008 * math.sin(t * 4.0 + i)
                    DrawMarker(28, p.x, p.y, p.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, pulse, pulse, pulse, 8, 175, 162, hover == i and 230 or 140, false, false, 2, false, nil, nil, false)
                end
            end

            if reading then
                -- show the reading for a moment: the bar runs up, a tick per cell
                local want = reading.bar
                local shown = math.min(want, math.floor((now - readingAt) / 55))
                if shown > lit then
                    lit = shown
                    sound('NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET')
                end
                if lit >= want and not litMoiss and reading.moiss and now - readingAt > want * 55 + 150 then litMoiss = true end
                setLeds(lit, litMoiss)
                if now - readingAt > 1700 then
                    reading, lit, litMoiss, progress = nil, 0, false, 0.0
                    setLeds(0, false)
                    if doneCount >= #L.stones then break end
                end
            elseif probing then
                -- waiting for the server
            elseif pressing and hover then
                if onStone ~= hover then onStone, progress = hover, 0.0 end
                progress = progress + dt * 1000.0 / holdMs
                -- the bar warms up while you hold
                local warm = math.floor(progress * 3)
                if warm > lit then lit = warm; sound('NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET') end
                setLeds(lit, false)
                local pq = math.floor(math.min(1.0, progress) * 40)
                if pq ~= s.pq then s.pq = pq; NUI.send('tester:hold', { p = pq / 40 }) end
                if progress >= 1.0 then
                    probing = true
                    local idx = onStone
                    CreateThread(function()
                        local r = lib.callback.await('nzc:tester:probe', false, d.id, idx)
                        probing = false
                        if not r then progress, lit = 0.0, 0; setLeds(0, false); return end
                        L.stones[idx].done = true
                        doneCount = doneCount + 1
                        reading, readingAt, lit = r, GetGameTimer(), 0
                        if r.bar >= 10 and not r.moiss then sound('Beep_Green', 'DLC_HEIST_HACKING_SNAKE_SOUNDS')
                        else sound('Beep_Red', 'DLC_HEIST_HACKING_SNAKE_SOUNDS') end
                        NUI.send('tester:stone', { done = doneCount, count = #L.stones, bar = r.bar, moiss = r.moiss })
                    end)
                end
            else
                if progress > 0 then
                    -- slipped off the stone (or let go): start that one again
                    if pressing and not hover and onStone then NUI.send('tester:slip') end
                    progress, onStone, lit = 0.0, nil, 0
                    setLeds(0, false)
                    s.pq = 0
                    NUI.send('tester:hold', { p = 0 })
                end
            end
            if (hover ~= nil) ~= s.aimOn then s.aimOn = hover ~= nil; NUI.send('tester:aim', { on = s.aimOn }) end
            Wait(0)
        end

        -- all stones tested: the item says so, the card says what it is
        if doneCount >= #L.stones and #L.stones > 0 then
            local r = lib.callback.await('nzc:tester:finish', false, d.id)
            if r and r.stones then
                local v = VERDICT[r.stones] or VERDICT.none
                NUI.send('tester:result', { title = v[1], tone = v[2], label = d.label })
                if v[2] == 'ok' then sound('CHALLENGE_UNLOCKED', 'HUD_AWARDS') else sound('ERROR', 'HUD_FRONTEND_DEFAULT_SOUNDSET') end
                local untilT = GetGameTimer() + 2600
                while GetGameTimer() < untilT do
                    SetEntityLocallyInvisible(PlayerPedId())
                    HideHudAndRadarThisFrame()
                    Wait(0)
                end
            end
        end
    end)
    if not ok then
        print('^1[nayzeee-chains] tester: ' .. tostring(err) .. '^0')
        TriggerServerEvent('nzc:tester:cancel')
    end
    finishScene(s)
end

-- using the tester item: which chain?
RegisterNetEvent('nzc:c:testerPick', function(list)
    if Tester.active then return end
    if #list == 1 then return SetTimeout(150, function() Tester.start(list[1].slot) end) end
    local options = {}
    for _, c in ipairs(list) do
        options[#options + 1] = {
            title = c.label, icon = c.worn and 'circle-check' or 'gem', iconColor = c.worn and '#08afa2' or nil,
            description = c.tested and (TX.tester_already or 'Tested: %s'):format((VERDICT[c.tested] or VERDICT.none)[1]) or (c.worn and (TX.menu_wearing or 'Wearing') or nil),
            onSelect = function() Tester.start(c.slot) end,
        }
    end
    lib.registerContext({ id = 'nzc_tester_pick', title = TX.tester_pick or 'Test which chain?', options = options })
    SetTimeout(150, function() lib.showContext('nzc_tester_pick') end)
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then Tester.active = false end
end)
