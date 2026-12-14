--[[
    NAYZEEE TATTOO - Client: customer side

    Prompts the server sends ('ask'):
      consent  start a consultation with this artist?
      tone     which skin tone version of a clothing-pack design (index)
      approve  look at the stencil / sketch in the mirror camera, accept or reject
      pay      agree to the price before the needle starts

    Appearance events (applied by the customer's own client so everyone sees them):
      cust:preview (design, stacks)   cust:ink (stacks)   cust:clear
      cust:final (design, opacity, clientSave)
      cust:progress (pct)             live progress on the customer's HUD
]]

local mirror = nil

-- ═══════════════════════════════════════════════════════════════════════════
-- MIRROR CAMERA (placement check)
-- ═══════════════════════════════════════════════════════════════════════════

local function startMirror(zoneId)
    local zone = NZT.Zone(zoneId)
    if not zone or mirror then return end
    local cfg = Config.MirrorCamera
    local ped = PlayerPedId()
    local o = NZT.Vec(zone.offset)
    local bone = GetPedBoneCoords(ped, zone.bone, o.x, o.y, o.z)
    -- look from where the artist stands (zone.stand), a bit further out
    local side = NZT.RotateOffset(NZT.Vec(zone.stand), GetEntityHeading(ped))
    local len = math.sqrt(side.x * side.x + side.y * side.y)
    if len < 0.01 then side = GetEntityForwardVector(ped) len = 1.0 end
    local dir = vector3(side.x / len, side.y / len, 0.0)
    local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    mirror = { cam = cam, t0 = GetGameTimer() }
    local m = mirror
    local function place()
        local t = (GetGameTimer() - m.t0) / 1000.0
        local a = math.rad(math.sin(t * 0.6) * cfg.orbit)
        local c, s = math.cos(a), math.sin(a)
        local d = vector3(dir.x * c - dir.y * s, dir.x * s + dir.y * c, 0.0)
        local focus = GetPedBoneCoords(ped, zone.bone, o.x, o.y, o.z)
        local p = focus + d * cfg.distance + vector3(0.0, 0.0, cfg.height)
        SetCamCoord(cam, p.x, p.y, p.z)
        PointCamAtCoord(cam, focus.x, focus.y, focus.z)
        SetCamFov(cam, cfg.fov)
    end
    place()
    RenderScriptCams(true, true, 600, true, true)
    CreateThread(function()
        while mirror == m do
            place()
            Wait(0)
        end
    end)
    return bone
end

local function stopMirror()
    if not mirror then return end
    local cam = mirror.cam
    mirror = nil
    RenderScriptCams(false, true, 600, true, true)
    SetTimeout(700, function() if DoesCamExist(cam) then DestroyCam(cam, false) end end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- ASK
-- ═══════════════════════════════════════════════════════════════════════════

local function money(n) return ('$%s'):format(tostring(math.floor(n or 0)):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')) end

RegisterNetEvent(NZT.Event('ask'), function(id, kind, d, timeout)
    local result
    if kind == 'consent' then
        local text = ('%s wants to tattoo your %s · %s.'):format(d.artist, d.zone:lower(), d.workflow)
        if d.design then text = text .. (' Design: %s (%s).'):format(d.design, money(d.price)) end
        result = NZT.UI.Confirm({ title = 'Tattoo consultation', text = text, confirm = 'Let\'s do it', cancel = 'No thanks', icon = 'palette', timeout = timeout })
    elseif kind == 'approve' then
        local session = LocalPlayer.state.nztSession
        local zoneId = d.zone
        startMirror(zoneId)
        result = NZT.UI.Confirm({
            title = 'Check the placement',
            text = ('Here is %s on your %s. Happy with where it sits?'):format(d.design, (NZT.Zone(zoneId) and NZT.Zone(zoneId).label or 'skin'):lower()),
            confirm = 'Looks good', cancel = 'Move it', icon = 'eye', timeout = timeout, placement = true,
        })
        stopMirror()
        if not session then result = nil end
    elseif kind == 'tone' then
        -- clothing-pack design drawn in several skin tones: pick the one that matches
        local items = {}
        for i, label in ipairs(d.tones or {}) do
            items[#items + 1] = { id = i, label = label, icon = 'user', desc = ('%s · skin tone'):format(d.design) }
        end
        result = NZT.UI.Menu({ title = 'Pick your skin tone', sub = ('%s is drawn in %d tones'):format(d.design, #items), icon = 'palette', items = items })
        result = tonumber(result) or 1
    elseif kind == 'pay' then
        result = NZT.UI.Confirm({
            title = 'Pay for your tattoo',
            text = ('%s · %s from your %s. %s starts the needle once you agree.'):format(d.design, money(d.price), d.account == 'cash' and 'cash' or 'bank', d.artist),
            confirm = ('Pay %s'):format(money(d.price)), cancel = 'Not now', icon = 'card', timeout = timeout,
        })
    end
    TriggerServerEvent(NZT.Event('answer'), id, result)
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- APPEARANCE
-- ═══════════════════════════════════════════════════════════════════════════

RegisterNetEvent(NZT.Event('cust:preview'), function(design, stacks, progress) NZT.Look.Preview(design, stacks, progress) end)
RegisterNetEvent(NZT.Event('cust:ink'), function(stacks, progress) NZT.Look.Ink(stacks, progress) end)
RegisterNetEvent(NZT.Event('cust:clear'), function() NZT.Look.Clear() end)
RegisterNetEvent(NZT.Event('cust:final'), function(design, opacity, clientSave)
    NZT.Look.Final(design, opacity, clientSave)
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- HUD + FLINCH
-- ═══════════════════════════════════════════════════════════════════════════

local lastProgress, flinchUntil = 0, 0

RegisterNetEvent(NZT.Event('cust:progress'), function(pct)
    local s = NZT.CustomerSession
    if not s then return end
    if pct > lastProgress then flinchUntil = GetGameTimer() + 900 end
    lastProgress = pct
    NZT.UI.Send('hudAction', { label = 'Getting inked', pct = pct, status = 'skin' })
    if Config.Workflow.needle.customerFlinch and not IsGameplayCamShaking() then
        ShakeGameplayCam('HAND_SHAKE', 0.08)
        SetTimeout(900, function()
            if GetGameTimer() >= flinchUntil then StopGameplayCamShaking(false) end
        end)
    end
end)

function NZT.CustomerHud(view)
    local steps = {}
    local nextFound = false
    for _, id in ipairs(NZT.Flow[view.workflow] or {}) do
        local state = 'locked'
        if view.done[id] then state = 'done'
        elseif view.busy == id then state = 'active' nextFound = true
        elseif not nextFound then state = 'next' nextFound = true end
        steps[#steps + 1] = { id = id, label = NZT.StepLabel[id], icon = NZT.StepIcon[id], state = state }
    end
    NZT.UI.Hud({
        mode = 'customer',
        title = 'In the chair',
        sub = ('Artist · %s'):format(view.artistName or ''),
        zone = NZT.Zone(view.zone) and NZT.Zone(view.zone).label or view.zone,
        workflow = NZT.WorkflowLabel[view.workflow],
        design = view.design,
        steps = steps,
        action = view.busy and { label = NZT.StepLabel[view.busy], status = view.busy == 'needle' and 'skin' or 'work', pct = view.busy == 'needle' and (view.progress or 0) or nil }
            or { label = 'Relax - the artist is setting up', status = 'wait' },
        keys = { { key = 'G', label = 'Change pose' }, { key = 'X', label = 'Stand up (ends the session)' } },
    })
end

AddEventHandler(NZT.Event('internal:customerEnded'), function()
    lastProgress = 0
    StopGameplayCamShaking(true)
    stopMirror()
end)
