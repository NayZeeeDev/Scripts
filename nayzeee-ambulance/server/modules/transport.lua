--[[
    Stretchers, beds and transfusions.

    A stretcher is a networked prop made by the medic's client and registered here. Its state bag `str`:
      { by = source pushing it, patient = patient id, veh = netId of the ambulance it is in }
    Every action is one callback: ems:str (action, netId, arg) -> { ok, err }.
    Patients on a bed point: ems:bed (action 'lay' | 'leave', patientId, pointId).
    Transfusion: ems:iv:start (patientId); state bag `iv` on the patient (player or NPC) = { t = seconds, n = length, at } for every client nearby.
]]

local P, C = EMS.Patients, EMS.Const
local cfg = Config.Stretcher
local cots, tokens = {}, {}      -- cots[net] = { net, by, patient, veh, home, touched }

local function no(err, ...) return { ok = false, err = err or 'err.request', args = { ... } } end
local function ent(net)
    local e = net and NetworkGetEntityFromNetworkId(net) or 0
    return e ~= 0 and DoesEntityExist(e) and e or nil
end
local function pos(src) return GetEntityCoords(GetPlayerPed(src)) end

local function vehicleDef(e)
    local model = GetEntityModel(e)
    for name in pairs(Config.Attach.vehicles) do if joaat(name) == model then return name end end
end

local function sync(s)
    s.touched = os.time()
    local e = ent(s.net)
    if e then Entity(e).state:set('str', { by = s.by, patient = s.patient, veh = s.veh }, true) end
end

local function cotIn(veh)
    for _, s in pairs(cots) do if s.veh == veh then return s end end
end

local function placeOf(s) return s.veh and { kind = 'bay', net = s.net, veh = s.veh } or { kind = 'stretcher', net = s.net } end

local function drop(s)
    local p = s.patient and P.Get(s.patient)
    if p then P.SetPlace(p, nil) end
    cots[s.net] = nil
    local e = ent(s.net)
    if e then DeleteEntity(e) end
end

local function freeBed(pointId)
    for _, p in pairs(P.All()) do if p.on and p.on.kind == 'point' and p.on.point == pointId then return false end end
    return true
end

local function onStretcher(p)
    return p.on and (p.on.kind == 'stretcher' or p.on.kind == 'bay') and cots[p.on.net] or nil
end

-- nobody else is working on or moving this patient
local function mayMove(src, p)
    local s = p.busy and EMS.Treat.Of(src)
    return not p.busy or (s ~= nil and s.token == p.busy)
end

-- ── stretcher ───────────────────────────────────────────────────────────────

local actions = {}

-- pull one out of an ambulance: hands the client a one-time token to make the prop
function actions.take(src, _, vehNet)
    local v = ent(tonumber(vehNet))
    if not v or not vehicleDef(v) then return no() end
    if #(GetEntityCoords(v) - pos(src)) > 9.0 then return no('err.too_far') end
    local n = 0
    for _, s in pairs(cots) do if s.home == tonumber(vehNet) then n = n + 1 end end
    if n >= cfg.perVehicle then return no('stretcher.out') end
    local token = math.random(1, 2 ^ 30)
    tokens[src] = { token = token, veh = tonumber(vehNet), at = os.time() }
    return { ok = true, token = token }
end

function actions.register(src, net, token)
    local t, e = tokens[src], ent(net)
    tokens[src] = nil
    if not t or t.token ~= token or os.time() - t.at > 20 or not e or cots[net] then return no() end
    if NetworkGetEntityOwner(e) ~= src or GetEntityType(e) ~= 3 then return no() end
    cots[net] = { net = net, by = src, home = t.veh }
    sync(cots[net])
    return { ok = true }
end

local function cot(src, net, range)
    local s = cots[net]
    local e = s and ent(net)
    if not e then return nil, no() end
    if #(GetEntityCoords(e) - pos(src)) > (range or 4.0) then return nil, no('err.too_far') end
    if s.by and s.by ~= src and GetPlayerName(s.by) then return nil, no('stretcher.in_use') end
    return s
end

function actions.grab(src, net)
    local s, err = cot(src, net)
    if not s then return err end
    if s.veh then return no() end
    s.by = src
    sync(s)
    return { ok = true }
end

function actions.release(src, net)
    local s = cots[net]
    if s and s.by == src then s.by = nil sync(s) end
    return { ok = true }
end

function actions.lift(src, net, patientId)
    local s, err = cot(src, net, cfg.find + 3.0)
    if not s then return err end
    local p = P.Get(patientId)
    local at = p and P.Coords(p)
    if not p or not at or p.state == C.DEAD or p.src == src then return no() end
    if s.patient or s.veh then return no('stretcher.taken') end
    if onStretcher(p) then return no('stretcher.already') end
    if not mayMove(src, p) then return no('err.busy') end
    if #(at - pos(src)) > 4.0 or #(at - GetEntityCoords(ent(net))) > cfg.find + 1.0 then return no('stretcher.closer') end
    if p.state == C.HEALTHY and not p.npc and #p.injuries == 0 then return no('err.not_needed') end
    s.patient = p.id
    sync(s)
    P.SetPlace(p, placeOf(s))
    return { ok = true }
end

function actions.lower(src, net)
    local s, err = cot(src, net)
    if not s then return err end
    local p = s.patient and P.Get(s.patient)
    if s.veh or not p then return no() end
    if not mayMove(src, p) then return no('err.busy') end
    s.patient = nil
    sync(s)
    P.SetPlace(p, nil)
    return { ok = true }
end

function actions.load(src, net, vehNet)
    local s, err = cot(src, net, 6.0)
    if not s then return err end
    vehNet = tonumber(vehNet)
    local v = ent(vehNet)
    if s.veh or not v or not vehicleDef(v) then return no() end
    if #(GetEntityCoords(v) - pos(src)) > 9.0 then return no('err.too_far') end
    if cotIn(vehNet) then return no('stretcher.bay_full') end
    if not s.patient then        -- an empty one is simply put away
        drop(s)
        return { ok = true, stored = true }
    end
    s.veh, s.by = vehNet, nil
    sync(s)
    local p = P.Get(s.patient)
    if p then P.SetPlace(p, placeOf(s)) end
    return { ok = true }
end

function actions.unload(src, net)
    local s, err = cot(src, net, 9.0)
    if not s then return err end
    if not s.veh then return no() end
    s.veh, s.by = nil, src
    sync(s)
    local p = s.patient and P.Get(s.patient)
    if p then P.SetPlace(p, placeOf(s)) end
    return { ok = true }
end

-- stretcher <-> bed
function actions.toBed(src, net, pointId)
    local s, err = cot(src, net)
    if not s then return err end
    local p, pt = s.patient and P.Get(s.patient), EMS.Points.Check(src, pointId, nil, 5.0)
    if not p or not pt or not Config.Points[pt.type].bed or s.veh then return no() end
    if not freeBed(pt.id) then return no('bed.taken') end
    if not mayMove(src, p) then return no('err.busy') end
    s.patient = nil
    sync(s)
    P.SetPlace(p, { kind = 'point', type = pt.type, point = pt.id })
    return { ok = true }
end

local busy = {}
lib.callback.register('ems:str', function(src, action, net, arg)
    if type(actions[action]) ~= 'function' or not EMS.Can(src, 'transport') then return no('err.not_allowed') end
    local me = P.OfSource(src)
    if not me or me.state ~= C.HEALTHY then return no('err.you_are_down') end
    if busy[src] then return no('err.busy') end
    busy[src] = true
    local ok, res = pcall(actions[action], src, tonumber(net), arg)
    busy[src] = nil
    if not ok then print('^1[ems]^7 stretcher ' .. action .. ': ' .. tostring(res)) return no() end
    return res
end)

-- ── beds without a stretcher ────────────────────────────────────────────────

lib.callback.register('ems:bed', function(src, action, patientId, pointId)
    local own = P.OfSource(src)
    local p = patientId and P.Get(patientId) or own
    if not p then return no() end
    if action == 'leave' then
        if not p.on or p.on.kind == 'bay' then return no() end
        if p ~= own and not EMS.Can(src, 'transport') then return no('err.not_allowed') end
        if p == own and p.state ~= C.HEALTHY then return no('err.you_are_down') end
        if not mayMove(src, p) then return no('err.busy') end
        local s = onStretcher(p)
        if s then s.patient = nil sync(s) end
        P.SetPlace(p, nil)
        return { ok = true }
    end
    local pt = EMS.Points.Check(src, pointId, nil, 5.0)
    local at = P.Coords(p)
    if action ~= 'lay' or not pt or not at or not Config.Points[pt.type].bed or p.on then return no() end
    if not freeBed(pt.id) then return no('bed.taken') end
    if p ~= own then
        if not EMS.Can(src, 'transport') then return no('err.not_allowed') end
        if #(at - pt.coords) > 5.0 then return no('stretcher.closer') end
        if p.state == C.DEAD or (p.state == C.HEALTHY and #p.injuries == 0) then return no('err.not_needed') end
        if not mayMove(src, p) then return no('err.busy') end
    elseif p.state ~= C.HEALTHY then
        return no('err.you_are_down')
    end
    P.SetPlace(p, { kind = 'point', type = pt.type, point = pt.id })
    return { ok = true }
end)

EMS.Bus.On('points:changed', function()          -- a bed was deleted under somebody
    for _, p in pairs(P.All()) do
        if p.on and p.on.kind == 'point' and not EMS.Points.Get(p.on.point) then P.SetPlace(p, nil) end
    end
end)

-- ── transfusion ─────────────────────────────────────────────────────────────

local T = Config.Transfusion

lib.callback.register('ems:iv:start', function(src, patientId)
    local p = P.Get(patientId)
    local at = p and P.Coords(p)
    if not p or not at or not EMS.Can(src, 'firstaid') or not EMS.IsMedic(src) then return no('err.not_allowed') end
    if p.state ~= C.WOUNDED and p.state ~= C.HEALTHY then return no('err.arrest') end
    if not p.on then return no('iv.lie_down') end
    if p.iv then return no('iv.running') end
    if p.clock >= Config.Downed.clock * T.needClock then return no('err.not_needed') end
    if #(at - pos(src)) > T.distance + (p.on.kind == 'bay' and 2.0 or 0.0) then return no('err.too_far') end
    local items = { iv_kit = 1, blood_bag = 1 }
    local has, missing = EMS.Treat.HasItems(src, items)
    if not has then return no('err.missing_item', Bridge.ItemLabel(Config.Items[missing])) end
    EMS.Treat.TakeItems(src, items)
    p.iv = 0
    local function bag(value)
        if p.src then
            if GetPlayerName(p.src) then Player(p.src).state:set('iv', value, true) end
            return
        end
        local ped = P.Ped(p)
        if ped and ped ~= 0 and DoesEntityExist(ped) then Entity(ped).state:set('iv', value, true) end
    end
    bag({ t = 0, n = T.seconds })
    CreateThread(function()
        while P.Get(p.id) == p and p.on and p.state ~= C.DEAD and p.iv < T.seconds do
            Wait(1000)
            p.iv = p.iv + 1
            p.clock = math.min(Config.Downed.clock, p.clock + T.clockPerBag / T.seconds)
            if p.iv % 5 == 0 then bag({ t = p.iv, n = T.seconds }) P.Sync(p) end
        end
        local done = p.iv >= T.seconds
        p.iv = nil
        bag(nil)
        if done and GetPlayerName(src) then
            local pay = p.src ~= src and EMS.Treat.Pay(src, Config.Pay.transfusion * (p.npc and Config.Pay.npc or 1.0), 'ems-transfusion') or 0
            EMS.Notify(src, 'iv.done', 'success', pay)
        end
    end)
    return { ok = true }
end)

-- ── housekeeping ────────────────────────────────────────────────────────────

EMS.Bus.On('patient:removed', function(p)
    for _, s in pairs(cots) do if s.patient == p.id then s.patient = nil sync(s) end end
end)

-- a treated patient who may stand up gets off the stretcher by themselves (ems:bed 'leave'); a dead one stays on it

AddEventHandler('playerDropped', function()
    tokens[source], busy[source] = nil, nil
    for _, s in pairs(cots) do if s.by == source then s.by = nil sync(s) end end
end)

CreateThread(function()
    while true do
        Wait(15000)
        for net, s in pairs(cots) do
            local gone = not ent(net) or (s.veh and not ent(s.veh))
            if gone or (not s.patient and not s.by and not s.veh and os.time() - s.touched > cfg.abandon) then drop(s) end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res == EMS.Resource then for _, s in pairs(cots) do drop(s) end end
end)
