--[[
    The examination: the one third-eye option on a patient. It shows all eight regions with what was found and what to do,
    and every treatment starts from here. The other options only move or lift the patient.
]]

local C = EMS.Const
local open = nil          -- { ped, id }

local function idOf(ped)
    local bag = EMS.Bag(ped)
    if bag.id then return bag.id end
    if IsPedAPlayer(ped) then return 'p' .. GetPlayerServerId(NetworkGetPlayerIndexFromPed(ped)) end
    return nil
end

local function isPatient(ped)
    local b = EMS.Bag(ped)
    return b.id ~= nil and (b.s ~= C.HEALTHY or #(b.inj or {}) > 0 or b.on ~= nil)
end

-- why a step cannot start right now, for the label next to its button
local function blockedBy(bag, step)
    local def = Config.Treatments[step]
    if not EMS.Can(def.perm) then return EMS.L('err.not_allowed') end
    if bag.s == C.ARREST then return EMS.L('err.arrest') end
    if not EMS.WhereOk(bag.on, def.where) then return EMS.L('err.where_' .. def.where) end
    for key, n in pairs(def.items) do
        if not Bridge.Inv.Has(Config.Items[key] or key, n) then return EMS.L('err.missing_item', Bridge.Inv.Label(Config.Items[key] or key)) end
    end
    return nil
end

local function payload(ped, bag)
    local injuries = {}
    for _, inj in ipairs(bag.inj or {}) do
        local steps = {}
        for i, step in ipairs(EMS.StepsLeft(inj, bag.npc)) do
            steps[i] = { id = step, block = i == 1 and blockedBy(bag, step) or nil }
        end
        injuries[#injuries + 1] = { id = inj.id, type = inj.type, region = inj.region, severity = inj.severity, bleeding = EMS.IsBleeding(inj), steps = steps }
    end
    local canUp = bag.s == C.WOUNDED and bag.st
    for _, inj in ipairs(bag.inj or {}) do if inj.severity > Config.Downed.helpUpMax then canUp = false end end
    local iv = IsPedAPlayer(ped) and Player(GetPlayerServerId(NetworkGetPlayerIndexFromPed(ped))).state.iv or not IsPedAPlayer(ped) and Entity(ped).state.iv or nil
    return {
        state = bag.s, left = bag.c, run = bag.run, speed = bag.x, stable = bag.st, injuries = injuries, npc = bag.npc,
        name = not bag.npc and GetPlayerName(NetworkGetPlayerIndexFromPed(ped)) or EMS.L('exam.practice'),
        cpr = bag.s == C.ARREST and EMS.Can('firstaid'), helpUp = canUp and EMS.Can('firstaid'),
        iv = bag.on ~= nil and bag.s ~= C.ARREST and bag.s ~= C.DEAD and not iv and EMS.IsMedic()
            and (bag.c or 0) < Config.Downed.clock * Config.Transfusion.needClock,
        ivRunning = iv and iv.n - iv.t or nil,
    }
end

local function points(ped)
    local out = {}
    for region, id in pairs(C.RegionBone) do
        local b = GetPedBoneCoords(ped, id, 0.0, 0.0, 0.0)
        local ok, x, y = GetScreenCoordFromWorldCoord(b.x, b.y, b.z)
        out[region] = ok and { x = x, y = y } or nil
    end
    return out
end

local function stop()
    if not open then return end
    open = nil
    EMS.UI.Close('exam')
    EMS.View.Stop()
end

function EMS.Examine(ped)
    local id = idOf(ped)
    if not id or open or EMS.Treat.Active() or not EMS.IsUp() then return end
    open = { ped = ped, id = id }
    local mine = open
    EMS.View.Body(ped)
    EMS.UI.Open('exam', payload(ped, EMS.Bag(ped)))
    EMS.UI.OnClose('exam', function() if open == mine then open = nil EMS.View.Stop() end end)
    CreateThread(function()
        local n = 0
        while open == mine do
            if not DoesEntityExist(ped) or #(GetEntityCoords(PlayerPedId()) - GetEntityCoords(ped)) > Config.Procedures.distance + 1.5 then return stop() end
            EMS.UI.Send('exam', 'points', points(ped))
            n = n + 1
            Wait(n < 12 and 80 or 400)      -- quick while the camera moves in
        end
    end)
end

EMS.Bus.On('bag:changed', function(ped, bag)
    if open and open.ped == ped then EMS.UI.Send('exam', 'state', payload(ped, bag)) end
end)

-- run something the exam started, then come back to it while there is still something to do
local function leaveAnd(fn)
    local o = open
    if not o then return end
    stop()
    CreateThread(function()
        Wait(150)
        fn(o)
        Wait(300)
        if DoesEntityExist(o.ped) and isPatient(o.ped) and EMS.Bag(o.ped).s ~= C.DEAD and EMS.IsUp()
            and #(GetEntityCoords(PlayerPedId()) - GetEntityCoords(o.ped)) < Config.Procedures.distance then EMS.Examine(o.ped) end
    end)
end

local function result(r)
    if not r or not r.ok then EMS.UI.Toast({ type = 'error', message = EMS.L(r and r.err or 'err.request', table.unpack(r and r.args or {})) }) end
end

EMS.UI.On('exam:treat', function(d)
    leaveAnd(function(o)
        for _, inj in ipairs(EMS.Bag(o.ped).inj or {}) do
            if inj.id == d.injury then return EMS.Treat.Start(o.id, inj, d.step) end
        end
    end)
end)
EMS.UI.On('exam:cpr', function() leaveAnd(function(o) EMS.Cpr.Start(o.ped, o.id) end) end)
EMS.UI.On('exam:up', function() leaveAnd(function(o)
    EMS.Anim.Play(PlayerPedId(), 'anim@heists@narcotics@trash', 'pickup', { flag = 1 })
    if EMS.UI.Progress(EMS.L('exam.help_up'), 1800) then result(lib.callback.await('ems:helpUp', false, o.id)) end
    EMS.Anim.Stop(PlayerPedId())
end) end)
EMS.UI.On('exam:iv', function() leaveAnd(function(o)
    local ok = GetVehiclePedIsIn(PlayerPedId(), false) ~= 0
    if not ok then EMS.Anim.Play(PlayerPedId(), 'anim@gangops@facility@servers@bodysearch@', 'player_search', { flag = 49 }) end
    if EMS.UI.Progress(EMS.L('exam.iv'), 5000) then result(lib.callback.await('ems:iv:start', false, o.id)) end
    if not ok then EMS.Anim.Stop(PlayerPedId()) end
end) end)

-- ── options on people ───────────────────────────────────────────────────────

local function ready(ped) return EMS.IsUp() and not EMS.Treat.Active() and not open and isPatient(ped) end

local options = {
    { name = 'ems_exam', label = EMS.L('exam.examine'), icon = 'heart', distance = 2.6, order = 1,
        canInteract = function(ped) return ready(ped) and EMS.Can('firstaid') end, onSelect = function(ped) EMS.Examine(ped) end },
    { name = 'ems_lift', label = EMS.L('stretcher.lift'), icon = 'bed', distance = 2.6, order = 2,
        canInteract = function(ped) return ready(ped) and EMS.Can('transport') and not EMS.Bag(ped).on and EMS.Stretcher.Free(ped) ~= nil end,
        onSelect = function(ped) EMS.Stretcher.Lift(ped, idOf(ped)) end },
    { name = 'ems_lay', label = EMS.L('bed.lay'), icon = 'bed', distance = 2.6, order = 3,
        canInteract = function(ped) return ready(ped) and EMS.Can('transport') and not EMS.Bag(ped).on and EMS.Beds.Near(ped) ~= nil end,
        onSelect = function(ped) EMS.Beds.Lay(ped, idOf(ped)) end },
    { name = 'ems_off', label = EMS.L('bed.take_off'), icon = 'arrow', distance = 2.8, order = 4,
        canInteract = function(ped)
            local on = EMS.Bag(ped).on
            return ready(ped) and EMS.Can('transport') and on ~= nil and on.kind ~= 'bay' and on.type ~= 'donation'
        end,
        onSelect = function(ped) result(lib.callback.await('ems:bed', false, 'leave', idOf(ped))) end },
}
Bridge.Target.Player(options)
local npc = {}
for i, o in ipairs(options) do npc[i] = { name = o.name .. '_npc', label = o.label, icon = o.icon, distance = o.distance, order = o.order, canInteract = o.canInteract, onSelect = o.onSelect } end
Bridge.Target.Ped(npc)
