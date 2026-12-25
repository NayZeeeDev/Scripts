--[[
    Patients: the only place that changes health states and injuries. Everything a client asks for is checked here.

      EMS.Patients.Get(id)              id = 'p<source>' (player) or 'n<netId>' (practice / scene NPC)
      EMS.Patients.OfSource(src)        always exists for a loaded player
      EMS.Patients.OfNet(netId)         player ped or NPC ped -> patient | nil
      EMS.Patients.NewNpc(ped)          register a server-created ped as a patient
      EMS.Patients.Remove(p)            EMS.Patients.Ped(p) -> server ped handle     EMS.Patients.Coords(p) -> vector3
      EMS.Patients.Injure(p, type, region, severity) -> injury
      EMS.Patients.Down(p)              healthy -> wounded, starts the bleed-out clock
      EMS.Patients.Arrest(p) / Die(p)   EMS.Patients.Rosc(p) (pulse is back: arrest -> wounded)
      EMS.Patients.StandUp(p) -> bool   wounded + stabilised -> healthy (injuries stay)
      EMS.Patients.Heal(p)              full heal                EMS.Patients.AddClock(p, seconds)
      EMS.Patients.FinishStep(p, injuryId, step)   marks a treatment done; removes the injury after its last step
      EMS.Patients.SetPlace(p, on)      where the patient lies: nil or { kind = 'point'|'stretcher'|'bay', type, point, net }
      EMS.Patients.Stabilised(p) -> bool

    patient = { id, src, net, npc, state, clock, arrestClock, deadAt, rhythm, injuries = { ... }, on, busy }
    injury  = { id, type, region, severity (1-4), done = { [step] = score } }

    State bag `ems` (replicated, on the player or the NPC entity):
      { id, s = state, c = seconds left, run = clock running, x = clock speed, st = stabilised, on = place, inj = injuries, npc }
    Bus: 'patient:state' (p, old, new), 'patient:injured' (p, inj), 'patient:healed' (p)
]]

EMS.Patients = {}
local P = EMS.Patients
local C, U = EMS.Const, EMS.Util
local list, count = {}, 0
local ticking = false
local nextInjury = 0

-- ── lookup ──────────────────────────────────────────────────────────────────

function P.Get(id) return list[id or ''] end
function P.All() return list end
function P.OfSource(src) return list['p' .. tostring(src)] end

function P.Ped(p)
    if p.src then return GetPlayerPed(p.src) end
    return NetworkGetEntityFromNetworkId(p.net)
end

function P.Coords(p)
    local ped = P.Ped(p)
    return ped and ped ~= 0 and DoesEntityExist(ped) and GetEntityCoords(ped) or nil
end

function P.OfNet(net)
    net = tonumber(net)
    if not net then return nil end
    if list['n' .. net] then return list['n' .. net] end
    for _, p in pairs(list) do
        if p.src then
            local ped = GetPlayerPed(p.src)
            if ped ~= 0 and NetworkGetNetworkIdFromEntity(ped) == net then return p end
        end
    end
    return nil
end

-- ── sync ────────────────────────────────────────────────────────────────────

function P.Stabilised(p)
    for _, inj in ipairs(p.injuries) do if EMS.IsBleeding(inj) then return false end end
    return true
end

local function speed(p)
    local s, bleeding = 1.0, false
    for _, inj in ipairs(p.injuries) do
        if EMS.IsBleeding(inj) then
            bleeding = true
            s = s + Config.Injuries[inj.type].bleed * inj.severity
        end
    end
    return bleeding and s or 0.0
end

function P.Sync(p)
    local bag = {
        id = p.id, s = p.state, npc = p.npc or nil, on = p.on, inj = p.injuries,
        c = math.ceil(p.state == C.ARREST and p.arrestClock or p.clock),
        x = p.state == C.WOUNDED and speed(p) or (p.state == C.ARREST and not p.cpr and 1.0 or 0.0),
        st = P.Stabilised(p),
    }
    bag.run = bag.x > 0
    if p.src then
        Player(p.src).state:set('ems', bag, true)
    else
        local ped = P.Ped(p)
        if ped and ped ~= 0 and DoesEntityExist(ped) then Entity(ped).state:set('ems', bag, true) end
    end
end

local function setState(p, new)
    local old = p.state
    if old == new then return end
    p.state = new
    P.Sync(p)
    EMS.Bus.Emit('patient:state', p, old, new)
end

-- ── the clock: one thread, only while somebody is down ──────────────────────

local function startTick()
    if ticking then return end
    ticking = true
    CreateThread(function()
        local n = 0
        while true do
            Wait(1000)
            n = n + 1
            local active = false
            for _, p in pairs(list) do
                if p.state == C.WOUNDED then
                    active = true
                    p.clock = p.clock - speed(p)
                    if p.clock <= 0 then
                        p.clock = 0
                        if Config.Downed.arrestOnEmpty then P.Arrest(p) else P.Die(p) end
                    end
                elseif p.state == C.ARREST then
                    active = true
                    if not p.cpr then p.arrestClock = p.arrestClock - 1 end
                    if p.arrestClock <= 0 then P.Die(p) end
                end
                if n % 10 == 0 and (p.state == C.WOUNDED or p.state == C.ARREST) then P.Sync(p) end
            end
            if not active then break end
        end
        ticking = false
    end)
end

-- ── changes ─────────────────────────────────────────────────────────────────

function P.Injure(p, kind, region, severity)
    if not Config.Injuries[kind] or p.state == C.DEAD then return nil end
    region = C.RegionBone[region] and region or 'chest'
    if kind == 'fracture' and not C.Limb[region] then region = ({ 'l_arm', 'r_arm', 'l_leg', 'r_leg' })[math.random(4)] end
    if kind == 'internal' then region = 'abdomen' end
    severity = math.floor(U.clamp(tonumber(severity) or 1, 1, 4))
    for _, inj in ipairs(p.injuries) do        -- the same wound again gets worse instead of doubling
        if inj.type == kind and inj.region == region then
            inj.severity = math.max(inj.severity, severity)
            inj.done = {}
            P.Sync(p)
            return inj
        end
    end
    if #p.injuries >= Config.Damage.maxInjuries then return nil end
    nextInjury = nextInjury + 1
    local inj = { id = nextInjury, type = kind, region = region, severity = severity, done = {} }
    p.injuries[#p.injuries + 1] = inj
    P.Sync(p)
    EMS.Bus.Emit('patient:injured', p, inj)
    return inj
end

function P.Down(p)
    if p.state ~= C.HEALTHY then return end
    local cost = 0
    for _, inj in ipairs(p.injuries) do cost = cost + (inj.severity - 1) * Config.Downed.severityCost end
    p.clock = math.max(Config.Downed.minClock, Config.Downed.clock - cost)
    p.downAt = os.time()
    setState(p, C.WOUNDED)
    startTick()
end

function P.Arrest(p)
    if p.state ~= C.WOUNDED and p.state ~= C.HEALTHY then return end
    p.arrestClock = Config.Downed.arrest
    p.rhythm = math.random() < Config.Cpr.shockable and 'vf' or 'asystole'
    p.downAt = p.downAt or os.time()
    setState(p, C.ARREST)
    startTick()
end

function P.Rosc(p)
    if p.state ~= C.ARREST then return false end
    p.clock = math.max(p.clock, Config.Cpr.clockAfter)
    p.rhythm, p.cpr = 'sinus', nil
    setState(p, C.WOUNDED)
    return true
end

function P.Die(p)
    if p.state == C.DEAD then return end
    p.deadAt, p.cpr, p.rhythm = os.time(), nil, 'asystole'
    setState(p, C.DEAD)
end

function P.StandUp(p)
    if p.state ~= C.WOUNDED or not P.Stabilised(p) then return false end
    p.downAt = nil
    setState(p, C.HEALTHY)
    return true
end

function P.Heal(p)
    p.injuries, p.clock, p.cpr, p.rhythm, p.deadAt, p.downAt = {}, Config.Downed.clock, nil, 'sinus', nil, nil
    local old = p.state
    p.state = C.HEALTHY
    P.Sync(p)
    if old ~= C.HEALTHY then EMS.Bus.Emit('patient:state', p, old, C.HEALTHY) end
    EMS.Bus.Emit('patient:healed', p)
end

function P.AddClock(p, seconds)
    p.clock = math.min(Config.Downed.clock, p.clock + seconds)
    P.Sync(p)
end

function P.Injury(p, id)
    for i, inj in ipairs(p.injuries) do if inj.id == id then return inj, i end end
end

function P.FinishStep(p, injuryId, step, score)
    local inj, i = P.Injury(p, injuryId)
    if not inj then return false end
    inj.done[step] = score or 100
    if not EMS.NextStep(inj, p.npc) then table.remove(p.injuries, i) end
    P.Sync(p)
    if #p.injuries == 0 then EMS.Bus.Emit('patient:healed', p) end
    return true
end

function P.SetPlace(p, on)
    p.on = on
    P.Sync(p)
end

-- ── registration, saving ────────────────────────────────────────────────────

local function new(id) return { id = id, state = C.HEALTHY, clock = Config.Downed.clock, arrestClock = 0, rhythm = 'sinus', injuries = {} } end

function P.NewNpc(ped)
    local net = NetworkGetNetworkIdFromEntity(ped)
    local p = new('n' .. net)
    p.net, p.npc = net, true
    list[p.id] = p
    P.Sync(p)
    return p
end

function P.Remove(p)
    if not p then return end
    list[p.id] = nil
    if p.npc then
        local ped = P.Ped(p)
        if ped and ped ~= 0 and DoesEntityExist(ped) then DeleteEntity(ped) end
    end
    EMS.Bus.Emit('patient:removed', p)
end

local function save(p)
    if not p.identifier then return end
    MySQL.prepare('INSERT INTO ems_patients (identifier, state, clock, injuries) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE state = VALUES(state), clock = VALUES(clock), injuries = VALUES(injuries)',
        { p.identifier, p.state, math.floor(p.clock), json.encode(p.injuries) })
end

local function load(src)
    EMS.DB.Ready()
    if P.OfSource(src) or not GetPlayerName(src) then return end
    local p = new('p' .. src)
    p.src, p.identifier = src, Bridge.GetIdentifier(src)
    list[p.id] = p
    local row = p.identifier and MySQL.single.await('SELECT * FROM ems_patients WHERE identifier = ?', { p.identifier })
    if row then
        for _, inj in ipairs(json.decode(row.injuries or '[]') or {}) do
            local made = P.Injure(p, inj.type, inj.region, inj.severity)
            if made then
                made.done = {}
                for step, score in pairs(type(inj.done) == 'table' and inj.done or {}) do made.done[step] = score end
            end
        end
        if row.state == C.WOUNDED or row.state == C.ARREST then
            P.Down(p)
            p.clock = math.max(Config.Downed.minClock, row.clock)
        elseif row.state == C.DEAD then
            P.Die(p)
        end
    end
    P.Sync(p)
end

EMS.Bus.On('bridge:playerLoaded', function(src) CreateThread(function() load(src) end) end)

local function unload(src)
    local p = P.OfSource(src)
    if not p then return end
    save(p)
    list[p.id] = nil
    EMS.Bus.Emit('patient:removed', p)
end
EMS.Bus.On('bridge:playerUnloaded', unload)
AddEventHandler('playerDropped', function() unload(source) end)

CreateThread(function()
    EMS.DB.Ready()
    for _, id in ipairs(GetPlayers()) do if Bridge.IsLoaded(tonumber(id)) then load(tonumber(id)) end end
    while true do
        Wait(300000)
        for _, p in pairs(list) do save(p) end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= EMS.Resource then return end
    for _, p in pairs(list) do
        if p.src then save(p) Player(p.src).state:set('ems', nil, true)
        else P.Remove(p) end
    end
end)
