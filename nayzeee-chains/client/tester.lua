-----------------------------------------------------------------
-- Diamond tester: the first-person mini game
--
-- The chain lies on a black velvet pad in front of you, the tester
-- in your hand. Aim the probe with the mouse, hold [LMB] on a stone
-- and keep it there (hands shake a little). The LED bar warms up,
-- then shows the reading the server gives: a full bar for diamonds,
-- the red MOISS light for moissanite, a few amber cells for glass.
-- Test every marked stone and the chain says what it is.
-----------------------------------------------------------------

Tester = { active = false }

local cfg = Config.Tester or {}
local TX = Config.Text
local UPV = vector3(0.0, 0.0, 1.0)
local VERDICT = {
    diamond = { TX.tester_diamond or 'Real diamonds', 'ok' },
    moissanite = { TX.tester_moiss or 'Moissanite', 'bad' },
    fake = { TX.tester_fake or 'Fake stones', 'bad' },
    none = { TX.tester_none_stones or 'No stones in it', 'meh' },
}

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

--- place an entity by axes: right, forward, up and its origin
local function put(e, r, f, u, o)
    SetEntityMatrix(e, f.x, f.y, f.z, r.x, r.y, r.z, u.x, u.y, u.z, o.x, o.y, o.z)
end

local function sound(name, set) PlaySoundFrontend(-1, name, set, true) end

-----------------------------------------------------------------
-- the scene
-----------------------------------------------------------------

local function layout(ped, key, letter)
    local f0 = GetEntityForwardVector(ped)
    local fwd = norm(vector3(f0.x, f0.y, 0.0))
    local right = vector3(fwd.y, -fwd.x, 0.0)
    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
    local pad = head + fwd * 0.40 - UPV * 0.40
    local cam = head + fwd * 0.07 + UPV * 0.02

    -- the chain lies flat: a ring as worn, a long chain laid along the pad
    local d = Chains.def(key)
    local mn, mx
    if d and d.min and d.max then mn, mx = vector3(d.min.x, d.min.y, d.min.z), vector3(d.max.x, d.max.y, d.max.z)
    else mn, mx = GetModelDimensions(joaat(Chains.model(key, letter))) end
    local ex, ey, ez = mx.x - mn.x, mx.y - mn.y, mx.z - mn.z
    local long = ez > math.max(ex, ey) * 0.75
    -- chain axes in the world (model x / y / z)
    local cx, cy, cz = right, fwd, UPV
    if long then cy, cz = UPV * -1.0, fwd end -- model +z (up the chain) points away from you, model +y down into the pad
    local function world(p) return cx * p.x + cy * p.y + cz * p.z end
    local bottom = math.huge
    for _, a in ipairs({ mn.x, mx.x }) do for _, b in ipairs({ mn.y, mx.y }) do for _, c in ipairs({ mn.z, mx.z }) do
        local w = world(vector3(a, b, c)); if w.z < bottom then bottom = w.z end
    end end end
    local chainAt = pad + UPV * (-bottom + 0.0015)

    -- the stones to test: on the side of the chain nearest you (the pendant of a long chain)
    local stones = {}
    local n = math.max(1, math.floor(cfg.Stones or 3))
    if long then
        local pts = { vector3(0.0, 0.0, mn.z * 0.78), vector3(-ex * 0.28, 0.0, mx.z * 0.55), vector3(ex * 0.28, 0.0, mx.z * 0.55),
            vector3(0.0, 0.0, mn.z * 0.45), vector3(-ex * 0.36, 0.0, 0.0) }
        for i = 1, n do stones[i] = pts[(i - 1) % #pts + 1] end
    else
        local rx, ry = ex * 0.5 * 0.86, ey * 0.5 * 0.86
        for i = 1, n do
            local a = math.rad(-90 + (i - (n + 1) / 2) * (n > 1 and 70 / (n - 1) or 0) * 1.0)
            stones[i] = vector3(rx * math.cos(a), ry * math.sin(a), mx.z * 0.55)
        end
    end
    for i, p in ipairs(stones) do
        local w = chainAt + world(p)
        stones[i] = { pos = w, done = false }
    end
    return { fwd = fwd, right = right, pad = pad, cam = cam, chainAt = chainAt, axes = { cx, cy, cz }, stones = stones }
end

-----------------------------------------------------------------
-- the game
-----------------------------------------------------------------

local function finishScene(s)
    if s.cam then RenderScriptCams(false, true, 450, true, true); DestroyCam(s.cam, false) end
    for _, e in ipairs(s.ents) do Util.delete(e) end
    for _, e in pairs(s.leds) do Util.delete(e) end
    FreezeEntityPosition(PlayerPedId(), false)
    WornProps.hideSelf(false)
    NUI.send('tester:close')
    NUI.hint(nil)
    Tester.active = false
end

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

    local L = layout(ped, d.key, d.letter)
    local s = { ents = {}, leds = {}, cam = nil }
    FreezeEntityPosition(ped, true)
    WornProps.hideSelf(true) -- your own chain doesn't hang into the view

    local ok, err = pcall(function()
        local pad = spawn('nzc_tester_pad', L.pad)
        if pad then put(pad, L.right, L.fwd, UPV, L.pad); s.ents[#s.ents + 1] = pad end
        local chain = Util.spawnChain(d.key, d.letter, L.chainAt)
        if chain then
            FreezeEntityPosition(chain, true)
            put(chain, L.axes[1], L.axes[2], L.axes[3], L.chainAt)
            s.ents[#s.ents + 1] = chain
        end
        local tester = spawn('nzc_tester', L.pad)
        if not tester then error('the tester model isn\'t streaming (nayzeee-chains/stream)') end
        s.ents[#s.ents + 1] = tester
        for i, led in ipairs(TesterParts.leds) do
            local e = spawn(led.model, L.pad)
            if e then SetEntityVisible(e, false, false); s.leds[i] = e end
        end

        s.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', L.cam.x, L.cam.y, L.cam.z, 0.0, 0.0, 0.0, 42.0, false, 0)
        PointCamAtCoord(s.cam, L.pad.x, L.pad.y, L.pad.z + 0.01)
        SetCamActive(s.cam, true)
        RenderScriptCams(true, true, 650, true, true)
        NUI.send('tester:open', { label = d.label, count = d.count, text = TX })
        NUI.hint(TX.hint_tester or '<kc>Mouse</kc> Aim  <kc>LMB</kc> Hold on a stone  <kc>Backspace</kc> Stop', 'tester')

        -- aim (metres on the pad, from its centre), the bar and the reading
        local aim = { x = 0.03, y = -0.03 }
        local camPos = L.cam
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

            if IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 194) or IsDisabledControlJustPressed(0, 200) then
                TriggerServerEvent('nzc:tester:cancel')
                break
            end

            -- the mouse moves the probe over the pad; a hand never holds perfectly still
            local mx, my = GetDisabledControlNormal(0, 1), GetDisabledControlNormal(0, 2)
            aim.x = math.max(-0.10, math.min(0.10, aim.x + mx * 0.05))
            aim.y = math.max(-0.07, math.min(0.07, aim.y - my * 0.05))
            local t = now / 1000.0
            local jx = jit * (math.sin(t * 2.3) * 0.6 + math.sin(t * 5.1 + 1.3) * 0.4)
            local jy = jit * (math.sin(t * 1.9 + 0.7) * 0.6 + math.sin(t * 4.3) * 0.4)
            local target = L.pad + L.right * (aim.x + jx) + L.fwd * (aim.y + jy)

            -- the stone under the probe (flat distance)
            local hover, hoverD = nil, 0.0058
            for i, st in ipairs(L.stones) do
                if not st.done then
                    local dd = #(vector3(st.pos.x - target.x, st.pos.y - target.y, 0.0))
                    if dd < hoverD then hover, hoverD = i, dd end
                end
            end

            local pressing = IsDisabledControlPressed(0, 24)
            -- the tip rests on the stone while pressing, hovers otherwise
            local tipZ = (hover and L.stones[hover].pos.z or L.chainAt.z) + (pressing and 0.0004 or 0.010)
            local tip = vector3(target.x, target.y, tipZ)

            -- the tester: probe at the tip, body toward your right hand, the LED window facing you
            local hand = tip + L.right * 0.075 - L.fwd * 0.045 + UPV * 0.06
            local Y = norm(tip - hand)
            local toCam = norm(camPos - tip)
            local Z = norm(toCam - Y * dot(toCam, Y))
            local X = cross(Y, Z)
            local tp = TesterParts.tip
            local origin = tip - (X * tp.x + Y * tp.y + Z * tp.z)
            put(tester, X, Y, Z, origin)
            for i, e in pairs(s.leds) do
                local p = TesterParts.leds[i].pos
                put(e, X, Y, Z, origin + X * p.x + Y * p.y + Z * p.z)
            end

            -- markers on the stones still to test
            for _, st in ipairs(L.stones) do
                if not st.done then
                    local p = st.pos + UPV * 0.0035
                    DrawMarker(28, p.x, p.y, p.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0028, 0.0028, 0.0028, 8, 175, 162, 150, false, false, 2, false, nil, nil, false)
                end
            end

            if reading then
                -- show the reading for a moment: the bar runs up, a beep per cell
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
                Wait(2600)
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
