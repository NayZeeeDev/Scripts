--[[
    NAYZEEE TATTOO - Client: artist workflow

    Target a seated player → "Tattoo consultation" (zone, workflow, design) →
    the customer consents → the session menu walks through the steps:

      Thermal stencil : Sanitize & shave → Stencil gel → Press & peel (tattoo_stencil) → Needle
      Freehand        : Sanitize & shave → Rough sketch (light marker) → Detail pass (dark marker) → Needle

    Every physical step: walk to the zone's stand point, blend into the
    first-person bone camera, hold the step's prop, play its animation and 3D
    sound, then report to the server, which validates and advances the session.

    Needle: hold Left-Click to ink. Progress only moves while held; the buzz
    switches from idle to on-skin, the camera micro-shakes, and every
    Config.Workflow.needle.wipeEvery % the artist wipes with vaseline and a
    paper towel. X pauses (progress is kept).
]]

NZT.Artist = {}
local Artist = NZT.Artist

local working = false
local LMB, KEY_STOP = 24, 73

-- ═══════════════════════════════════════════════════════════════════════════
-- HELPERS
-- ═══════════════════════════════════════════════════════════════════════════

local function session() return NZT.ArtistSession end

local function customerPed(s)
    local player = GetPlayerFromServerId(s.customer)
    if player == -1 then return nil end
    local ped = GetPlayerPed(player)
    return ped ~= 0 and ped or nil
end

local function serverIdOf(ped)
    local idx = NetworkGetPlayerIndexFromPed(ped)
    return idx ~= -1 and GetPlayerServerId(idx) or nil
end

local function playAnim(key)
    local a = Config.Anims[key]
    if not a then return end
    lib.requestAnimDict(a.dict)
    TaskPlayAnim(PlayerPedId(), a.dict, a.clip, 4.0, 4.0, -1, a.flag or 49, 0.0, false, false, false)
end

local function stopAnim(key)
    local a = Config.Anims[key]
    if a then StopAnimTask(PlayerPedId(), a.dict, a.clip, 2.0) end
end

local function notifyRes(res, title)
    if res and res.ok then return true end
    NZT.UI.Notify('error', title or 'Tattoo', res and res.error or 'No answer from the server')
    return false
end

-- multi-area pieces: the area a progress value falls in (matches the server)
local function areaInfo(s, progress)
    local list = s.areas or { s.zone }
    local n = #list
    local i = math.min(n, math.floor((progress or 0) * n / 100 + 0.0001) + 1)
    return i, list[i], n
end

local function zoneText(s)
    local list = s.areas or { s.zone }
    local out = {}
    for i, id in ipairs(list) do out[i] = NZT.Zone(id) and NZT.Zone(id).label or id end
    local text = table.concat(out, ' + ')
    if s.tone then text = ('%s · %s tone'):format(text, s.tone) end
    return text
end

local function poseAllows(s, zoneId)
    local seat = Player(s.customer).state.nztSeat
    return seat ~= nil and NZT.PoseAllowsZone(seat.pose, zoneId)
end

-- walk to the zone's stand point and face the bone
local function approach(s, ped, zoneId)
    local zone = NZT.Zone(zoneId or s.zone)
    if not (Config.Workflow.walkToZone and zone and ped) then return end
    local me = PlayerPedId()
    local o = NZT.Vec(zone.offset)
    local bone = GetPedBoneCoords(ped, zone.bone, o.x, o.y, o.z)
    local off = NZT.RotateOffset(NZT.Vec(zone.stand), GetEntityHeading(ped))
    local my = GetEntityCoords(me)
    local dest = vector3(bone.x + off.x, bone.y + off.y, my.z)
    local face = math.deg(math.atan(-(bone.x - dest.x), bone.y - dest.y))
    if #(my - dest) > 0.25 then
        TaskGoStraightToCoord(me, dest.x, dest.y, dest.z, 1.0, 6000, face, 0.15)
        local deadline = GetGameTimer() + 6000
        while #(GetEntityCoords(me) - dest) > 0.3 and GetGameTimer() < deadline do Wait(50) end
    end
    ClearPedTasks(me)
    SetEntityHeading(me, face)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- HUD
-- ═══════════════════════════════════════════════════════════════════════════

local function stepStates(s)
    local out, nextFound = {}, false
    for _, id in ipairs(NZT.Flow[s.workflow] or {}) do
        local state = 'locked'
        if s.done[id] then state = 'done'
        elseif s.busy == id then state = 'active' nextFound = true
        elseif not nextFound then state = 'next' nextFound = true end
        out[#out + 1] = { id = id, label = NZT.StepLabel[id], icon = NZT.StepIcon[id], state = state }
    end
    return out
end

local function nextStep(s)
    for _, id in ipairs(NZT.Flow[s.workflow] or {}) do
        if not s.done[id] then return id end
    end
end

local function hud(s, action, keys)
    NZT.UI.Hud({
        mode = 'artist',
        title = 'Tattoo session',
        sub = ('Customer · %s'):format(s.customerName or ''),
        zone = zoneText(s),
        workflow = NZT.WorkflowLabel[s.workflow],
        design = s.design,
        steps = stepStates(s),
        action = action,
        keys = keys,
    })
end

function NZT.ArtistHud(s)
    if working then return end
    local n = nextStep(s)
    hud(s, { label = n and ('Next · %s'):format(NZT.StepLabel[n]) or 'Done', status = 'wait' },
        { { key = 'E', label = 'Target the customer to continue' } })
end

-- ═══════════════════════════════════════════════════════════════════════════
-- STEP RUNNER
-- ═══════════════════════════════════════════════════════════════════════════

local function begin(s, step, extra)
    local res = lib.callback.await(NZT.Event('step:begin'), false, s.id, step, extra)
    if not notifyRes(res, NZT.StepLabel[step]) then return nil end
    return res.session or s
end

local function finish(s, step)
    return lib.callback.await(NZT.Event('step:finish'), false, s.id, step)
end

local function abort(s) TriggerServerEvent(NZT.Event('step:abort'), s.id) end

local function enterWork(s, zoneId)
    local ped = customerPed(s)
    if not ped then return nil end
    approach(s, ped, zoneId)
    NZT.Cam.Start(ped, zoneId or s.zone)
    Wait(Config.Camera.transition)
    return ped
end

local function leaveWork()
    NZT.Props.DropAll()
    NZT.Cam.Stop()
    ClearPedTasks(PlayerPedId())
end

local function timed(label, icon, ms)
    return NZT.UI.Progress({ label = label, icon = icon, duration = ms,
        abort = function() return not session() end })
end

-- ── Shared A: sanitize & shave ──────────────────────────────────────────────
local function runPrep(s)
    s = begin(s, 'prep') if not s then return end
    if not enterWork(s) then abort(s) return end
    hud(s, { label = 'Sanitizing with green soap', status = 'work' }, { { key = 'X', label = 'Stop' } })

    NZT.Props.Hold('spray')
    playAnim('spray')
    NZT.Audio.Start('spray')
    local ok = timed('Spraying green soap', 'drop', Config.Workflow.prep.spray)
    stopAnim('spray')
    NZT.Props.Drop('spray')

    if ok then
        hud(s, { label = 'Shaving the area', status = 'work' }, { { key = 'X', label = 'Stop' } })
        NZT.Props.Hold('razor')
        playAnim('shave')
        NZT.Audio.Start('shave')
        ok = timed('Shaving with a disposable razor', 'scissors', Config.Workflow.prep.shave)
        NZT.Audio.Stop('shave')
        stopAnim('shave')
    end
    leaveWork()
    if not ok then abort(s) return end
    if notifyRes(finish(s, 'prep')) then NZT.UI.Notify('success', 'Skin prepped', 'Clean, shaved and ready') end
end

-- ── Workflow 1: stencil gel ─────────────────────────────────────────────────
local function runGel(s)
    s = begin(s, 'gel') if not s then return end
    if not enterWork(s) then abort(s) return end
    hud(s, { label = 'Applying stencil gel', status = 'work' }, { { key = 'X', label = 'Stop' } })
    NZT.Props.Hold('gel')
    playAnim('gel')
    NZT.Audio.Start('gel')
    local ok = timed('Applying stencil gel', 'flask', Config.Workflow.gel.duration)
    stopAnim('gel')
    leaveWork()
    if not ok then abort(s) return end
    notifyRes(finish(s, 'gel'))
end

-- ── Workflow 1: press & peel ────────────────────────────────────────────────
local function pickStencil(s)
    local zone = NZT.Zone(s.zone)
    local slots = exports.ox_inventory:Search('slots', Config.Items.stencil) or {}
    if #slots == 0 then
        NZT.UI.Notify('error', 'No stencil', 'Print one at the thermal printer first')
        return nil
    end
    local items = {}
    for _, slot in ipairs(slots) do
        local md = slot.metadata or {}
        local e = md.key and NZT.Catalog.Get(md.key)
        local fits = (e and NZT.Catalog.Fits(e, s.zone)) or (not e and md.zone == zone.gta)
        items[#items + 1] = {
            id = slot.slot, icon = 'file', label = md.design or md.label or 'Stencil',
            desc = ('%s · %s'):format(md.collection or '', (md.zone or ''):gsub('ZONE_', ''):gsub('_', ' '):lower()),
            disabled = not fits, tag = fits and nil or 'Wrong zone', glyph = md.glyph,
        }
    end
    return NZT.UI.Menu({ title = 'Press & peel', sub = ('Pick the stencil for the %s'):format(zone.label:lower()), icon = 'file', items = items })
end

local function runStencil(s, slot)
    slot = slot or pickStencil(s)
    if not slot then return end
    s = begin(s, 'stencil', { slot = slot }) if not s then return end
    if not enterWork(s) then abort(s) return end
    hud(s, { label = 'Pressing the stencil', status = 'work' }, { { key = 'X', label = 'Stop' } })
    NZT.Props.Hold('stencil')
    playAnim('peel')
    local ok = timed('Press firmly, then peel', 'file', Config.Workflow.stencil.peelTime)
    NZT.Audio.Start('peel')
    stopAnim('peel')
    NZT.Props.Drop('stencil')
    if not ok then leaveWork() abort(s) return end
    hud(s, { label = 'Customer is checking the placement in the mirror', status = 'wait' }, {})
    local res = finish(s, 'stencil')
    leaveWork()
    if notifyRes(res) then
        if res.accepted then NZT.UI.Notify('success', 'Placement approved', 'The needle stage is unlocked') end
    end
end

-- ── Workflow 2: freehand sketch passes ──────────────────────────────────────
local function runSketch(s, step)
    local pass = step == 'sketchLight' and 'light' or 'dark'
    s = begin(s, step) if not s then return end
    if not enterWork(s) then abort(s) return end
    hud(s, { label = pass == 'light' and 'Rough sketch · light marker' or 'Detail pass · dark marker', status = 'work' },
        { { key = 'LMB', label = 'Hold & follow the guide' }, { key = 'Wheel', label = 'Zoom' }, { key = 'Esc', label = 'Stop' } })
    NZT.Props.Hold('marker')
    playAnim('sketch')

    local fh = Config.Workflow.freehand
    local ok
    if fh.mode == 'skillcheck' then
        ok = true
        for _, diff in ipairs(fh.skillcheck[pass]) do
            NZT.Audio.Start('marker')
            local hit = lib.skillCheck({ diff }, fh.skillcheck.keys)
            NZT.Audio.Stop('marker')
            if not hit then ok = false break end
            Wait(250)
        end
        if not ok then NZT.UI.Notify('error', 'Line slipped', 'Steady hand - try the pass again') end
    else
        NZT.Cam.Look(false)
        local holding = false
        NZT.UI.OnTraceHold = function(h)
            if h == holding then return end
            holding = h
            if h then NZT.Audio.Start('marker') else NZT.Audio.Stop('marker') end
        end
        ok = NZT.UI.Trace({ glyph = s.design and s.design.glyph or 'rose', pass = pass, seconds = fh.traceSeconds, tolerance = fh.tolerance,
                            label = s.design and s.design.label or 'Custom design' })
        NZT.UI.OnTraceHold = nil
        NZT.Audio.Stop('marker')
        NZT.Cam.Look(true)
    end
    stopAnim('sketch')
    NZT.Props.Drop('marker')
    if not ok then leaveWork() abort(s) return end
    if step == 'sketchDark' and fh.customerApproval then
        hud(s, { label = 'Customer is checking the sketch in the mirror', status = 'wait' }, {})
    end
    local res = finish(s, step)
    leaveWork()
    if notifyRes(res) and res.accepted ~= false then
        NZT.UI.Notify('success', pass == 'light' and 'Rough sketch done' or 'Linework locked in',
            pass == 'light' and 'Go over it with the dark marker' or 'The needle stage is unlocked')
    end
end

-- ── Needle ──────────────────────────────────────────────────────────────────
local function runNeedle(s)
    hud(s, { label = 'Waiting for the customer to pay', status = 'wait' }, {})
    s = begin(s, 'needle') if not s then NZT.ArtistHud(session() or s) return end
    local areaIdx, area, areaCount = areaInfo(s, s.progress)
    local ped = enterWork(s, area)
    if not ped then abort(s) return end

    local cfg = Config.Workflow.needle
    local keys = { { key = 'LMB', label = 'Hold to tattoo' }, { key = 'Mouse', label = 'Look' }, { key = 'Wheel', label = 'Zoom' }, { key = 'X', label = 'Pause' } }

    -- gloves on, machine in hand, ink caps next to the customer
    NZT.Audio.Start('gloves')
    Wait(700)
    NZT.Props.Hold('machine')
    local tray
    if Config.InkTray then
        local o = NZT.RotateOffset(NZT.Vec(Config.InkTray.offset), GetEntityHeading(ped))
        local c = GetEntityCoords(ped)
        tray = NZT.Props.Place(Config.InkTray.model, vector3(c.x + o.x, c.y + o.y, c.z + (Config.InkTray.offset.z or 0.0)), 0.0, { ground = true })
    end
    playAnim('needle')
    NZT.Audio.Start('machine', 'idle')
    NZT.Props.MachineFx(true, false)

    local progress = s.progress or 0
    local rate = 100.0 / cfg.seconds
    local nextWipe = (math.floor(progress / cfg.wipeEvery) + 1) * cfg.wipeEvery
    local nextReport = progress + cfg.reportEvery
    local holding, last, lastHud = false, GetGameTimer(), 0
    local result = 'paused'

    local function setHolding(h)
        if h == holding then return end
        holding = h
        NZT.Audio.Layer('machine', h and 'skin' or 'idle')
        NZT.Cam.Shake(h and 'skin' or 'idle')
        NZT.Props.MachineFx(true, h)
    end

    while true do
        local now = GetGameTimer()
        local dt = (now - last) / 1000.0
        last = now
        if not session() then result = 'ended' break end
        if IsControlJustPressed(0, KEY_STOP) or IsDisabledControlJustPressed(0, KEY_STOP) then result = 'paused' break end

        local want = IsDisabledControlPressed(0, LMB)
        setHolding(want)
        if holding then progress = math.min(100.0, progress + rate * dt) end

        if progress >= nextReport or progress >= 100.0 then
            TriggerServerEvent(NZT.Event('needle:progress'), s.id, progress)
            nextReport = progress + cfg.reportEvery
        end

        if progress >= 100.0 then result = 'done' break end

        -- multi-area piece: this area is done, move round the chair to the next one
        local i, nextArea = areaInfo(s, progress)
        if i ~= areaIdx then
            setHolding(false)
            TriggerServerEvent(NZT.Event('needle:progress'), s.id, progress)
            nextReport = progress + cfg.reportEvery
            local label = NZT.Zone(nextArea).label:lower()
            if not poseAllows(s, nextArea) then
                NZT.UI.Notify('info', 'Next area', ('Ask the customer to change pose so you can reach the %s'):format(label))
                result = 'paused'
                break
            end
            stopAnim('needle')
            hud(s, { label = ('Moving to the %s'):format(label), status = 'wait', pct = progress }, keys)
            NZT.Cam.Stop()
            approach(s, ped, nextArea)
            NZT.Cam.Start(ped, nextArea)
            Wait(Config.Camera.transition)
            if not session() then result = 'ended' break end
            areaIdx, area = i, nextArea
            playAnim('needle')
            last = GetGameTimer()
        end

        -- automatic wipe: vaseline + paper towel
        if progress >= nextWipe then
            setHolding(false)
            stopAnim('needle')
            NZT.Props.Hold('towel')
            playAnim('wipe')
            NZT.Audio.Start('wipe')
            hud(s, { label = 'Wiping excess ink · fresh vaseline', status = 'wipe', pct = progress }, keys)
            local ok = timed('Wiping and re-applying vaseline', 'drop', cfg.wipeTime)
            stopAnim('wipe')
            NZT.Props.Drop('towel')
            nextWipe = nextWipe + cfg.wipeEvery
            if not ok then result = session() and 'paused' or 'ended' break end
            playAnim('needle')
            last = GetGameTimer()
        end

        if now - lastHud > 90 then
            lastHud = now
            local where = areaCount > 1 and (' · %s (%d/%d)'):format(NZT.Zone(area).label, areaIdx, areaCount) or ''
            NZT.UI.Send('hudAction', {
                label = (holding and 'Needle on skin' or 'Hovering · hold Left-Click to ink') .. where,
                status = holding and 'skin' or 'idle', pct = progress,
            })
        end
        Wait(0)
    end

    setHolding(false)
    NZT.Props.MachineFx(false)
    NZT.Audio.Stop('machine')
    stopAnim('needle')
    if tray then NZT.Props.Remove(tray) end
    leaveWork()

    if result == 'done' then
        hud(s, { label = 'Finishing up', status = 'work', pct = 100 }, {})
        local res = finish(s, 'needle')
        notifyRes(res)
    elseif result == 'paused' then
        TriggerServerEvent(NZT.Event('needle:progress'), s.id, progress)
        abort(s)
        NZT.UI.Notify('info', 'Needle paused', ('%d%% done - continue from the session menu'):format(math.floor(progress)))
    end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- MENUS
-- ═══════════════════════════════════════════════════════════════════════════

local RUN = {
    prep = runPrep, gel = runGel, stencil = runStencil,
    sketchLight = function(s) runSketch(s, 'sketchLight') end,
    sketchDark = function(s) runSketch(s, 'sketchDark') end,
    needle = runNeedle,
}

local function guarded(fn, ...)
    if working then return end
    working = true
    local ok, err = pcall(fn, ...)
    working = false
    if not ok then
        NZT.Warn('step failed: ' .. tostring(err))
        NZT.Props.DropAll()
        NZT.Cam.Stop()
    end
    local s = session()
    if s then NZT.ArtistHud(s) end
end

function Artist.SessionMenu()
    local s = session()
    if not s or working then return end
    local n = nextStep(s)
    local items = {}
    for _, st in ipairs(stepStates(s)) do
        local right
        if st.id == 'needle' then
            if s.progress and s.progress > 0 then right = ('%d%%'):format(math.floor(s.progress))
            elseif s.price then right = ('$%d'):format(s.price) end
        end
        items[#items + 1] = {
            id = st.id, label = st.label, icon = st.icon,
            desc = st.state == 'done' and 'Done' or (st.id == n and 'Ready' or 'Locked'),
            disabled = st.id ~= n, tag = st.state == 'done' and 'Done' or nil, tone = st.state == 'done' and 'ok' or nil, right = right,
        }
    end
    items[#items + 1] = { id = '__cancel', label = 'End session', icon = 'x', desc = 'Stop and release the customer', danger = true }
    local pick = NZT.UI.Menu({
        title = 'Tattoo session',
        sub = ('%s · %s · %s'):format(s.customerName or '', NZT.Zone(s.zone).label, NZT.WorkflowLabel[s.workflow]),
        icon = 'syringe', items = items, design = s.design,
    })
    if not pick then return end
    if pick == '__cancel' then
        local sure = NZT.UI.Confirm({ title = 'End the session?', text = 'Supplies already used are not refunded.', confirm = 'End session', cancel = 'Keep going', danger = true, icon = 'alert' })
        if sure then TriggerServerEvent(NZT.Event('session:cancel'), s.id) end
        return
    end
    if RUN[pick] then guarded(RUN[pick], s) end
end

function Artist.Consult(targetPed)
    if working or session() then return end
    local sid = serverIdOf(targetPed)
    if not sid then return end
    local seat = Player(sid).state.nztSeat
    if not seat then NZT.UI.Notify('error', 'Consultation', 'They need to sit in a tattoo chair first') return end
    local pose = NZT.Pose(seat.pose)

    -- 1. zone
    local zones = {}
    for _, id in ipairs(Config.ZoneOrder) do
        local z = Config.Zones[id]
        local ok = NZT.PoseAllowsZone(seat.pose, id)
        zones[#zones + 1] = { id = id, label = z.label, icon = z.icon, disabled = not ok,
            desc = ok and z.gta:gsub('ZONE_', ''):gsub('_', ' '):lower() or ('Not reachable while they %s'):format(pose and pose.label:lower() or 'sit') }
    end
    local zoneId = NZT.UI.Menu({ title = 'Consultation', sub = 'Where is the tattoo going?', icon = 'palette', items = zones })
    if not zoneId then return end

    -- 2. workflow
    local canFree = Bridge.Grade() >= (Config.Job.freehandGrade or 0)
    local workflow = NZT.UI.Menu({ title = 'Consultation', sub = ('%s · how do you want to work?'):format(Config.Zones[zoneId].label), icon = 'palette', items = {
        { id = 'stencil', label = 'Thermal stencil', icon = 'file', desc = 'Print a catalog design, gel, press & peel' },
        { id = 'freehand', label = 'Freehand custom', icon = 'edit', desc = 'Sketch it on skin with markers · high tier',
          disabled = not canFree, tag = not canFree and ('Grade %d+'):format(Config.Job.freehandGrade) or nil },
    } })
    if not workflow then return end

    -- 3. freehand design
    local designKey
    if workflow == 'freehand' then
        local items = {}
        for _, e in ipairs(NZT.Catalog.list) do
            if e.freehand and NZT.Catalog.Fits(e, zoneId) then
                items[#items + 1] = { id = e.key, label = e.label, icon = e.type == 'addon' and 'shirt' or 'palette', glyph = e.glyph,
                    desc = ('%s · %s%s'):format(e.collection, e.type == 'addon' and 'clothing pack' or 'overlay',
                        e.areas and (' · %d areas'):format(#e.areas) or ''),
                    right = ('$%d'):format(NZT.Catalog.Price(e, 'freehand')) }
            end
        end
        if #items == 0 then NZT.UI.Notify('error', 'Freehand', 'No freehand designs for this zone (set freehand = true in the catalog)') return end
        designKey = NZT.UI.Menu({ title = 'Freehand design', sub = Config.Zones[zoneId].label, icon = 'edit', items = items })
        if not designKey then return end
    end

    NZT.UI.Notify('info', 'Consultation', 'Waiting for the customer to agree...')
    local res = lib.callback.await(NZT.Event('session:consult'), false, sid, zoneId, workflow, designKey)
    if notifyRes(res, 'Consultation') then
        NZT.UI.Notify('success', 'Session started', 'Target the customer to open the session menu')
    end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- TARGETS + ITEM
-- ═══════════════════════════════════════════════════════════════════════════

function Artist.Targets()
    Bridge.Target.Players({
        { name = 'nzt_consult', label = 'Tattoo consultation', icon = 'palette', distance = Config.Workflow.interactDistance,
          canInteract = function(entity)
              if session() or working or NZT.Chair.Seated() or not Bridge.IsArtist() then return false end
              local sid = serverIdOf(entity)
              if not sid then return false end
              local st = Player(sid).state
              return st.nztSeat and not st.nztSession
          end,
          onSelect = function(entity) CreateThread(function() Artist.Consult(entity) end) end },
        { name = 'nzt_session', label = 'Tattoo session', icon = 'syringe', distance = Config.Workflow.interactDistance,
          canInteract = function(entity)
              local s = session()
              return s and not working and serverIdOf(entity) == s.customer
          end,
          onSelect = function() CreateThread(Artist.SessionMenu) end },
    })
end

-- ox_inventory: client = { export = 'nayzeee-tattoo.useStencil' }
exports('useStencil', function(_, slot)
    local s = session()
    if not s then
        NZT.UI.Notify('info', 'Tattoo stencil', 'Press it onto a customer during a session')
        return
    end
    if nextStep(s) ~= 'stencil' then
        NZT.UI.Notify('error', 'Not yet', ('Do "%s" first'):format(NZT.StepLabel[nextStep(s) or ''] or '?'))
        return
    end
    CreateThread(function() guarded(runStencil, s, slot and slot.slot) end)
end)

function Artist.Busy() return working end
