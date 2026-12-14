--[[
    NAYZEEE TATTOO - Server: seats & sessions

    SEATS
      'seat:take' (stationId, seatIndex, poseId) → { ok, error? }
      'seat:pose' (poseId)                       → { ok, error? }
      'seat:leave'                                (event)
      Player(src).state.nztSeat = { station, seat, pose } (replicated)

    SESSIONS (one artist ↔ one seated customer)
      'session:consult' (customer, zoneId, workflow, designKey?) → { ok, error?, session? }
      'step:begin'      (sid, step, extra)  → { ok, error?, session? }
      'step:finish'     (sid, step, extra)  → { ok, error?, accepted?, session? }
      'step:abort'      (sid)               (event)
      'needle:progress' (sid, pct)          (event, live ink darkening on the customer)
      'session:cancel'  (sid)               (event, artist or customer)
      Player(src).state.nztSession = { id, role = 'artist' | 'customer' }

    Every step is validated here: order, distance, pose, items, money, and a
    minimum duration so a modified client cannot skip the work.

    ASK (server → customer prompt, answered with 'answer')
      NZT.Ask(src, kind, payload, timeoutSec) → result | nil   (must run in a thread)
        kinds: 'consent' | 'approve' | 'pay'
]]

local seats = {}          -- 'station:index' → src
local sessions = {}       -- id → session
local byPlayer = {}       -- src → session id
local nextId = 0

local function notify(src, kind, title, text)
    TriggerClientEvent(NZT.Event('notify'), src, { type = kind, title = title, text = text })
end

local function ped(src) return GetPlayerPed(src) end
local function pos(src) return GetEntityCoords(ped(src)) end

-- ═══════════════════════════════════════════════════════════════════════════
-- ASK
-- ═══════════════════════════════════════════════════════════════════════════

local asks, askSeq = {}, 0

function NZT.Ask(src, kind, payload, timeout)
    askSeq = askSeq + 1
    local id = askSeq
    local p = promise.new()
    asks[id] = { p = p, src = src }
    timeout = timeout or 45
    TriggerClientEvent(NZT.Event('ask'), src, id, kind, payload, timeout)
    SetTimeout(timeout * 1000 + 2500, function()
        if asks[id] then asks[id] = nil p:resolve(nil) end
    end)
    return Citizen.Await(p)
end

RegisterNetEvent(NZT.Event('answer'), function(id, result)
    local a = asks[id]
    if a and a.src == source then
        asks[id] = nil
        a.p:resolve(result)
    end
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- SEATS
-- ═══════════════════════════════════════════════════════════════════════════

local function seatKey(station, seat) return ('%s:%s'):format(station, seat) end

local function freeSeat(src)
    local st = Player(src).state.nztSeat
    if st then
        local k = seatKey(st.station, st.seat)
        if seats[k] == src then seats[k] = nil end
    end
    Player(src).state:set('nztSeat', false, true)
end

lib.callback.register(NZT.Event('seat:take'), function(src, stationId, seatIndex, poseId)
    local seat = NZT.Seat(stationId, seatIndex)
    local pose = NZT.Pose(poseId)
    if not (seat and pose) then return { ok = false, error = 'Unknown seat or pose' } end
    if pose.seat ~= seat.type then return { ok = false, error = 'That pose does not fit this seat' } end
    if #(pos(src) - NZT.Vec(seat.coords)) > 3.0 then return { ok = false, error = 'Move closer to the seat' } end
    local k = seatKey(stationId, seatIndex)
    if seats[k] and seats[k] ~= src and GetPlayerPed(seats[k]) ~= 0 then return { ok = false, error = 'Someone is already sitting there' } end
    if byPlayer[src] and sessions[byPlayer[src]] and sessions[byPlayer[src]].artist == src then
        return { ok = false, error = 'Finish your session first' }
    end
    freeSeat(src)
    seats[k] = src
    Player(src).state:set('nztSeat', { station = stationId, seat = seatIndex, pose = poseId }, true)
    return { ok = true }
end)

lib.callback.register(NZT.Event('seat:pose'), function(src, poseId)
    local st = Player(src).state.nztSeat
    local pose = NZT.Pose(poseId)
    if not (st and pose) then return { ok = false, error = 'You are not seated' } end
    local seat = NZT.Seat(st.station, st.seat)
    if not seat or pose.seat ~= seat.type then return { ok = false, error = 'That pose does not fit this seat' } end
    local sid = byPlayer[src]
    if sid and sessions[sid] and sessions[sid].busy then return { ok = false, error = 'Hold still - the artist is working' } end
    Player(src).state:set('nztSeat', { station = st.station, seat = st.seat, pose = poseId }, true)
    return { ok = true }
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- SESSIONS
-- ═══════════════════════════════════════════════════════════════════════════

-- multi-area pieces: which area a progress value falls in (1-based) and where it starts
local function areaAt(s, pct)
    local list = s.areas or { s.zone }
    local n = #list
    local i = math.min(n, math.floor((pct or 0) * n / 100 + 0.0001) + 1)
    return i, list[i], (i - 1) * 100 / n
end

local function setDesign(s, design)
    s.design = design
    s.tone = nil
    s.areas = design and NZT.Catalog.Areas(design, s.zone) or { s.zone }
end

local function view(s)
    local d = s.design
    local labels = d and NZT.Catalog.ToneLabels(d)
    local _, area = areaAt(s, s.progress)
    return {
        id = s.id, artist = s.artist, customer = s.customer,
        artistName = s.artistName, customerName = s.customerName,
        zone = s.zone, workflow = s.workflow,
        design = d and { key = d.key, label = d.label, glyph = d.glyph, type = d.type, collection = d.collection } or nil,
        done = s.done, approved = s.approved, paid = s.paid, price = s.price,
        busy = s.busy and s.busy.step or nil, progress = s.progress,
        areas = s.areas, area = area, tone = labels and labels[s.tone or 1] or nil,
    }
end

local function push(s)
    local v = view(s)
    TriggerClientEvent(NZT.Event('session:update'), s.artist, v)
    TriggerClientEvent(NZT.Event('session:update'), s.customer, v)
end

-- full design for the customer's own client (needs hashes / drawables to preview)
local function designPayload(d, s)
    return {
        key = d.key, type = d.type, name = d.name, label = d.label, collection = d.collection, zone = d.zone,
        hashMale = d.hashMale, hashFemale = d.hashFemale, component = d.component,
        male = d.male, female = d.female, stencil = d.stencil, steps = d.steps, tones = d.tones,
        lock = d.lock, glyph = d.glyph, tone = s and s.tone or nil,
    }
end

-- clothing-pack designs made in several skin tones: the customer picks theirs
local function pickTone(s)
    local labels = NZT.Catalog.ToneLabels(s.design)
    if not labels then s.tone = nil return end
    if #labels == 1 then s.tone = 1 return end
    local answer = NZT.Ask(s.customer, 'tone', { design = s.design.label, tones = labels }, 30)
    s.tone = math.floor(NZT.Clamp(tonumber(answer) or 1, 1, #labels))
end

local function finalStacks()
    return math.max(1, math.floor((Config.Workflow.needle.finalOpacity or 0.1) * 10 + 0.5))
end

local function endSession(s, reason, keepPreview)
    if not sessions[s.id] then return end
    sessions[s.id] = nil
    for _, p in ipairs({ s.artist, s.customer }) do
        if byPlayer[p] == s.id then byPlayer[p] = nil end
        if GetPlayerPed(p) ~= 0 then Player(p).state:set('nztSession', false, true) end
    end
    NZT.Sound.StopAll(s.artist)
    if not keepPreview and s.previewing then TriggerClientEvent(NZT.Event('cust:clear'), s.customer) end
    TriggerClientEvent(NZT.Event('session:ended'), s.artist, s.id, reason)
    TriggerClientEvent(NZT.Event('session:ended'), s.customer, s.id, reason)
    NZT.Debug('session', s.id, 'ended:', reason)
end

local function sessionFor(src, sid, role)
    local s = sessions[tonumber(sid) or -1]
    if not s then return nil end
    if role == 'artist' and s.artist ~= src then return nil end
    if role == 'customer' and s.customer ~= src then return nil end
    if role == nil and s.artist ~= src and s.customer ~= src then return nil end
    return s
end

NZT.Sound.CanEmit = function(src)
    local sid = byPlayer[src]
    local s = sid and sessions[sid]
    return (s and s.artist == src) or NZT.Items.IsPrinting(src)
end

-- ── consultation ────────────────────────────────────────────────────────────
lib.callback.register(NZT.Event('session:consult'), function(src, customer, zoneId, workflow, designKey)
    customer = tonumber(customer)
    local job = Bridge.GetJob(src)
    if not Bridge.IsArtistJob(job) then return { ok = false, error = 'Only on-duty artists can tattoo' } end
    if byPlayer[src] then return { ok = false, error = 'You already have a session running' } end
    if not customer or customer == src or GetPlayerPed(customer) == 0 then return { ok = false, error = 'No customer' } end
    if byPlayer[customer] then return { ok = false, error = 'That customer is already being tattooed' } end
    if not NZT.Flow[workflow] then return { ok = false, error = 'Unknown workflow' } end
    if workflow == 'freehand' and Bridge.JobGrade(job) < (Config.Job.freehandGrade or 0) then
        return { ok = false, error = 'Freehand work needs a higher grade' }
    end

    local seat = Player(customer).state.nztSeat
    if not seat then return { ok = false, error = 'The customer must be seated at a station' } end
    local zone = NZT.Zone(zoneId)
    if not zone then return { ok = false, error = 'Unknown body zone' } end
    if not NZT.PoseAllowsZone(seat.pose, zoneId) then return { ok = false, error = 'The customer\'s pose does not expose that zone' } end
    if #(pos(src) - pos(customer)) > Config.Workflow.interactDistance + 2.0 then return { ok = false, error = 'Get closer to the customer' } end

    local design
    if workflow == 'freehand' then
        design = NZT.Catalog.Get(designKey)
        if not (design and design.freehand) then return { ok = false, error = 'Pick a freehand design' } end
        if not NZT.Catalog.Fits(design, zoneId) then return { ok = false, error = 'That design does not fit this zone' } end
        local g = Bridge.GetGender(customer)
        if g and not NZT.Catalog.ForGender(design, g) then return { ok = false, error = 'That design is not available for this customer' } end
    end

    -- lock both players while the customer decides
    byPlayer[src] = -1
    local answer = NZT.Ask(customer, 'consent', {
        artist = Bridge.GetName(src), zone = zone.label, workflow = NZT.WorkflowLabel[workflow],
        design = design and design.label or nil,
        price = design and NZT.Catalog.Price(design, workflow) or nil,
    }, 30)
    byPlayer[src] = nil
    if answer ~= true then return { ok = false, error = 'The customer declined' } end
    if byPlayer[customer] or byPlayer[src] then return { ok = false, error = 'Session conflict, try again' } end

    nextId = nextId + 1
    local s = {
        id = nextId, artist = src, customer = customer,
        artistName = Bridge.GetName(src), customerName = Bridge.GetName(customer),
        artistId = Bridge.GetIdentifier(src),
        zone = zoneId, workflow = workflow,
        price = design and NZT.Catalog.Price(design, workflow) or nil,
        done = {}, approved = false, paid = false, progress = 0, created = os.time(),
    }
    setDesign(s, design)
    sessions[s.id] = s
    byPlayer[src], byPlayer[customer] = s.id, s.id
    Player(src).state:set('nztSession', { id = s.id, role = 'artist' }, true)
    Player(customer).state:set('nztSession', { id = s.id, role = 'customer' }, true)
    if design then pickTone(s) end
    if not sessions[s.id] then return { ok = false, error = 'Session ended' } end
    push(s)
    return { ok = true, session = view(s) }
end)

-- ── step helpers ────────────────────────────────────────────────────────────
local function nextStep(s)
    for _, step in ipairs(NZT.Flow[s.workflow]) do
        if not s.done[step] then return step end
    end
    return nil
end

local function minDuration(step)
    local w = Config.Workflow
    if step == 'prep' then return (w.prep.spray + w.prep.shave) * 0.7 / 1000 end
    if step == 'gel' then return w.gel.duration * 0.7 / 1000 end
    if step == 'stencil' then return w.stencil.peelTime * 0.7 / 1000 end
    if step == 'sketchLight' or step == 'sketchDark' then
        return w.freehand.mode == 'trace' and w.freehand.traceSeconds * 0.6 or 2.0
    end
    if step == 'needle' then return w.needle.minSeconds end
    return 0
end

local function checkPresence(s)
    if GetPlayerPed(s.customer) == 0 then return 'The customer left' end
    local seat = Player(s.customer).state.nztSeat
    if not seat then return 'The customer is not seated' end
    local _, area = areaAt(s, s.progress)
    if not NZT.PoseAllowsZone(seat.pose, area) then
        return ('Ask the customer to change pose - the %s is not exposed'):format(NZT.Zone(area).label:lower())
    end
    if #(pos(s.artist) - pos(s.customer)) > Config.Workflow.interactDistance + 1.5 then return 'Get closer to the customer' end
    return nil
end

local function charge(s)
    if s.paid or not Config.Billing.enabled then s.paid = true return true end
    local price = s.price or (s.design and NZT.Catalog.Price(s.design, s.workflow)) or 0
    s.price = price
    if price <= 0 then s.paid = true return true end
    local answer = NZT.Ask(s.customer, 'pay', { price = price, design = s.design.label, account = Config.Billing.account, artist = s.artistName }, 30)
    if answer ~= true then return false, 'The customer did not agree to pay' end
    if not Bridge.RemoveMoney(s.customer, Config.Billing.account, price, 'tattoo-session') then
        return false, 'The customer cannot afford it'
    end
    local cut = math.floor(price * (Config.Billing.artistCut or 0))
    if cut > 0 then Bridge.AddMoney(s.artist, 'bank', cut, 'tattoo-commission') end
    Bridge.AddSocietyMoney(Config.Billing.society, price - cut)
    s.paid = true
    notify(s.customer, 'success', 'Paid', ('$%d for %s'):format(price, s.design.label))
    if cut > 0 then notify(s.artist, 'success', 'Commission', ('$%d added to your bank'):format(cut)) end
    return true
end

-- ── begin ───────────────────────────────────────────────────────────────────
lib.callback.register(NZT.Event('step:begin'), function(src, sid, step, extra)
    local s = sessionFor(src, sid, 'artist')
    if not s then return { ok = false, error = 'No session' } end
    if s.busy then return { ok = false, error = 'Already working' } end
    if nextStep(s) ~= step then return { ok = false, error = ('Do "%s" first'):format(NZT.StepLabel[nextStep(s) or ''] or '?') } end
    local why = checkPresence(s)
    if why then return { ok = false, error = why } end

    if step == 'stencil' then
        local design, err = NZT.Items.ReadStencil(src, extra and extra.slot)
        if not design then return { ok = false, error = err } end
        if not NZT.Catalog.Fits(design, s.zone) then return { ok = false, error = 'This stencil is for a different body zone' } end
        local g = Bridge.GetGender(s.customer)
        if g and not NZT.Catalog.ForGender(design, g) then return { ok = false, error = 'This design is not available for this customer' } end
        if not NZT.Items.TakeStencil(src, extra.slot) then return { ok = false, error = 'Could not take the stencil' } end
        setDesign(s, design)
        s.price = NZT.Catalog.Price(design, s.workflow)
        s.busy = { step = step, at = GetGameTimer() } -- hold the session while the customer picks a tone
        pickTone(s)
        s.busy = nil
        if not sessions[s.id] then return { ok = false, error = 'Session ended' } end
    elseif step == 'needle' and not s.needleStarted then
        if not s.approved then return { ok = false, error = 'The customer has not approved the placement' } end
        local missing = NZT.Items.Missing(src, 'needle')
        if missing then return { ok = false, error = ('You need %s'):format(missing) } end
        local paid, err = charge(s)
        if not paid then return { ok = false, error = err } end
    end

    -- a paused needle resumes without using up a second set of supplies
    local resuming = step == 'needle' and s.needleStarted
    if Config.StepItems[step] and not resuming then
        local ok, missing = NZT.Items.Consume(src, step)
        if not ok then return { ok = false, error = ('You need %s'):format(missing) } end
    end

    s.busy = { step = step, at = GetGameTimer() }
    if step == 'needle' then
        if not resuming then
            s.needleStarted = true
            s.progress, s.stacks, s.carried = 0, 1, 0
        end
        s.previewing = true
        TriggerClientEvent(NZT.Event('cust:preview'), s.customer, designPayload(s.design, s), s.stacks or 1, s.progress or 0)
    end
    push(s)
    return { ok = true, session = view(s) }
end)

-- ── finish ──────────────────────────────────────────────────────────────────
lib.callback.register(NZT.Event('step:finish'), function(src, sid, step)
    local s = sessionFor(src, sid, 'artist')
    if not (s and s.busy and s.busy.step == step) then return { ok = false, error = 'Nothing to finish' } end
    local elapsed = (GetGameTimer() - s.busy.at) / 1000 + (step == 'needle' and (s.carried or 0) or 0)
    if elapsed < minDuration(step) then
        NZT.Warn(('player %d finished "%s" in %.1fs (min %.1fs)'):format(src, step, elapsed, minDuration(step)))
        return { ok = false, error = 'Too fast - take your time' }
    end
    local why = checkPresence(s)
    if why then s.busy = nil push(s) return { ok = false, error = why } end

    -- placement approval (stencil pressed, or freehand dark pass inked)
    local needsApproval = step == 'stencil' or (step == 'sketchDark' and Config.Workflow.freehand.customerApproval)
    if needsApproval then
        s.previewing = true
        TriggerClientEvent(NZT.Event('cust:preview'), s.customer, designPayload(s.design, s), 1)
        local answer = NZT.Ask(s.customer, 'approve', { design = s.design.label, zone = s.zone, artist = s.artistName }, Config.Workflow.stencil.approvalTimeout)
        if not sessions[s.id] then return { ok = false, error = 'Session ended' } end
        s.busy = nil
        if answer ~= true then
            s.previewing = false
            TriggerClientEvent(NZT.Event('cust:clear'), s.customer)
            if step == 'stencil' then
                if Config.Workflow.stencil.returnOnReject then NZT.Items.GiveStencil(src, s.design, s.artistName) end
                setDesign(s, nil)
                s.price = nil
            else
                s.done.sketchLight, s.done.sketchDark = nil, nil -- redraw from scratch
            end
            push(s)
            notify(src, 'error', 'Placement rejected', answer == nil and 'The customer did not answer' or 'The customer wants it changed')
            return { ok = true, accepted = false, session = view(s) }
        end
        s.approved = true
    end

    if step == 'needle' then
        if (s.progress or 0) < 95 then s.busy = nil push(s) return { ok = false, error = 'The tattoo is not finished' } end
        s.done.needle = true
        s.busy = nil
        local opacity = Config.Workflow.needle.finalOpacity
        local ok, how = NZT.Appearance.Persist(s.customer, s.design, {
            gender = Bridge.GetGender(s.customer), opacity = opacity, workflow = s.workflow,
            artist = s.artistId, bodyZone = s.zone, tone = s.tone, areas = s.areas,
        })
        TriggerClientEvent(NZT.Event('cust:final'), s.customer, designPayload(s.design, s), opacity, how == 'client')
        NZT.Sound.Play(src, 'complete', { netId = NetworkGetNetworkIdFromEntity(ped(s.customer)) })
        notify(s.customer, 'success', 'Fresh ink', ('%s is done - keep it clean'):format(s.design.label))
        notify(src, 'success', 'Tattoo complete', ('%s on %s'):format(s.design.label, s.customerName))
        if not ok then NZT.Warn('could not save tattoo: ' .. tostring(how)) end
        endSession(s, 'complete', true)
        return { ok = true, accepted = true, complete = true }
    end

    s.done[step] = true
    s.busy = nil
    push(s)
    return { ok = true, accepted = true, session = view(s) }
end)

RegisterNetEvent(NZT.Event('step:abort'), function(sid)
    local s = sessionFor(source, sid, 'artist')
    if not (s and s.busy) then return end
    if s.busy.step == 'needle' then
        -- keep progress and worked time: the artist can resume without paying or consuming again
        s.carried = (s.carried or 0) + (GetGameTimer() - s.busy.at) / 1000
    end
    s.busy = nil
    NZT.Sound.StopAll(s.artist)
    push(s)
end)

-- needle progress → live darkening on the customer
RegisterNetEvent(NZT.Event('needle:progress'), function(sid, pct)
    local s = sessionFor(source, sid, 'artist')
    if not (s and s.busy and s.busy.step == 'needle') then return end
    pct = NZT.Clamp(tonumber(pct) or 0, 0, 100)
    -- never faster than minSeconds of work for 100%
    local elapsed = (GetGameTimer() - s.busy.at) / 1000 + (s.carried or 0)
    local maxPct = elapsed / Config.Workflow.needle.minSeconds * 100 + 2
    if pct > maxPct then pct = maxPct end
    -- multi-area pieces: no ink on an area the customer's pose does not expose
    local _, area, from = areaAt(s, pct)
    local seat = Player(s.customer).state.nztSeat
    if not (seat and NZT.PoseAllowsZone(seat.pose, area)) then
        pct = math.min(pct, from)
        if s.blockedArea ~= area then
            s.blockedArea = area
            notify(s.customer, 'info', 'Change pose', ('Press G and pick a pose that shows your %s'):format(NZT.Zone(area).label:lower()))
        end
    else
        s.blockedArea = nil
    end
    if pct <= (s.progress or 0) then return end
    s.progress = math.min(100, pct)
    local stacks = 1 + math.floor(s.progress / 100 * (finalStacks() - 1) + 0.0001)
    if stacks > (s.stacks or 1) or s.design.type == 'addon' then
        s.stacks = math.max(stacks, s.stacks or 1)
        TriggerClientEvent(NZT.Event('cust:ink'), s.customer, s.stacks, s.progress)
    end
    TriggerClientEvent(NZT.Event('cust:progress'), s.customer, s.progress)
end)

-- ── cancel ──────────────────────────────────────────────────────────────────
RegisterNetEvent(NZT.Event('session:cancel'), function(sid)
    local src = source
    local s = sessionFor(src, sid)
    if not s then return end
    local other = src == s.artist and s.customer or s.artist
    notify(other, 'error', 'Session cancelled', src == s.artist and 'The artist stopped the session' or 'The customer stopped the session')
    endSession(s, 'cancelled')
end)

RegisterNetEvent(NZT.Event('seat:leave'), function()
    local src = source
    local sid = byPlayer[src]
    local s = sid and sessions[sid]
    if s and s.customer == src then
        notify(s.artist, 'error', 'Session cancelled', 'The customer got up')
        endSession(s, 'customer left')
    end
    freeSeat(src)
end)

lib.callback.register(NZT.Event('session:get'), function(src)
    local sid = byPlayer[src]
    local s = sid and sessions[sid]
    return s and view(s) or nil
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- CLEANUP
-- ═══════════════════════════════════════════════════════════════════════════

AddEventHandler('playerDropped', function()
    local src = source
    for id, a in pairs(asks) do
        if a.src == src then asks[id] = nil a.p:resolve(nil) end
    end
    local sid = byPlayer[src]
    local s = sid and sessions[sid]
    if s then
        local other = src == s.artist and s.customer or s.artist
        notify(other, 'error', 'Session cancelled', 'The other player left')
        endSession(s, 'dropped')
    end
    byPlayer[src] = nil
    for k, v in pairs(seats) do if v == src then seats[k] = nil end end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= NZT.Resource then return end
    for _, id in ipairs(GetPlayers()) do
        local p = tonumber(id)
        Player(p).state:set('nztSeat', false, true)
        Player(p).state:set('nztSession', false, true)
    end
end)
