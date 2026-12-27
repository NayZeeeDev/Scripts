-- Walk-ins. One on-shift client (the host) creates and moves each ped; everyone
-- else sees it through normal entity sync.
Npc = {}

--- Points a walk-in passes through between the street and the lounge.
local function throughDoor(outside)
    local d = C.layout.door
    local out = Logic.offset(d, 0.9, 1.2, 0); local inn = Logic.offset(d, 0.9, -1.4, 0)
    out.z, inn.z = C.layout.reception.z, C.layout.reception.z
    out.w, inn.w = nil, nil
    if outside then return out, inn end
    return inn, out
end

--- The door's heading points at the street. If the lounge turns out to be on
--- that side, the order is swapped so nobody walks through the wall twice.
local function doorway(entering)
    local a, b = throughDoor(true)
    local r = C.layout.reception
    if Logic.dist(a, r) < Logic.dist(b, r) then a, b = b, a end   -- a is outside, b inside
    if entering then return a, b end
    return b, a
end

RegisterNetEvent('nz_salon:npc:spawn', function(c)
    local hash = joaat(c.look.g == 'f' and 'mp_f_freemode_01' or 'mp_m_freemode_01')
    if not LoadModel(hash) then return end
    local s = C.layout.clientSpawn
    local ped = CreatePed(4, hash, s.x + 0.0, s.y + 0.0, s.z + 0.0, s.w + 0.0, true, true)
    SetModelAsNoLongerNeeded(hash)
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCanRagdoll(ped, false)
    SetEntityInvincible(ped, true)
    SetPedDefaultComponentVariation(ped)
    Looks.dress(ped, c.look)
    local till = GetGameTimer() + 4000
    while not NetworkGetEntityIsNetworked(ped) and GetGameTimer() < till do Wait(50) end
    if not Call('npc:spawned', { id = c.id, net = NetworkGetNetworkIdFromEntity(ped) }, true) then DeleteEntity(ped); return end
    local a, b = doorway(true)
    WalkTo(ped, a, 25000)
    WalkTo(ped, b, 8000)
    local seat = C.layout.waiting[c.seat]
    if not DoesEntityExist(ped) then return end
    WalkTo(ped, Logic.offset(seat, 0.0, 0.55), 15000)
    if DoesEntityExist(ped) and Call('npc:seated', { id = c.id }, true) then Sit(ped, seat, Config.SeatHeight.waiting) end
end)

RegisterNetEvent('nz_salon:npc:leave', function(net)
    if not NetworkDoesNetworkIdExist(net) then return end
    local ped = NetworkGetEntityFromNetworkId(net)
    if ped == 0 or not Control(ped) then return end
    FreezeEntityPosition(ped, false)
    ClearPedTasks(ped)
    Wait(1200)
    local a, b = doorway(false)
    WalkTo(ped, a, 15000)
    WalkTo(ped, b, 6000)
    WalkTo(ped, C.layout.clientExit, 18000)
    if DoesEntityExist(ped) and Control(ped) then DeleteEntity(ped) end
end)

Watch('clients', 'nzClients')

Interact.add(function()
    if not C.duty or Svc.active or LocalPlayer.state.nzCarry then return end
    local out = {}
    for _, c in ipairs(C.clients) do
        if c.status == 'waiting' and c.seat then
            out[#out + 1] = { p = C.layout.waiting[c.seat], r = 1.9, tag = 'Client', title = 'See what they want', sub = c.mood, use = function()
                local v = Call('client:view', { id = c.id })
                if not v then return end
                C.busy = true; Interact.refresh()
                UI.send('consult', v)
                UI.focus(true)
            end }
        end
    end
    return out
end)

UI.on('consult:close', function() C.busy = false; UI.focus(false) end)
UI.on('consult:accept', function(d)
    local s, err = Call('client:accept', { id = d.id }, true)
    if not s then return { err = err } end
    C.busy = false
    UI.focus(false)
    CreateThread(function() Svc.start(s) end)
    return { ok = true }
end)
