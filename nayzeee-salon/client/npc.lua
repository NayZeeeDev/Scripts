-- Walk-ins. One on-shift client (the host) creates and moves each ped; everyone
-- else sees it through normal entity sync.
Npc = {}

--- Points just outside and just inside the entrance, in walking order.
local function doorway(entering)
    local e = C.layout.entrance
    local out, inn = Logic.offset(e, 0.0, 1.3), Logic.offset(e, 0.0, -1.9)
    out.w, inn.w = nil, nil
    if entering then return out, inn end
    return inn, out
end

RegisterNetEvent('nz_salon:npc:spawn', function(c)
    if c.salon ~= C.id then return end   -- the server gives up on them after a while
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
    WalkTo(ped, Logic.offset(seat, 0.0, 0.75), 15000)
    if DoesEntityExist(ped) and Call('npc:seated', { id = c.id }, true) then Sit(ped, seat, Config.SeatHeight.waiting) end
end)

RegisterNetEvent('nz_salon:npc:leave', function(net, salon)
    if salon ~= C.id or not NetworkDoesNetworkIdExist(net) then return end
    local ped = NetworkGetEntityFromNetworkId(net)
    if ped == 0 or not Control(ped) then return end
    FreezeEntityPosition(ped, false)
    ClearPedTasks(ped)
    Wait(1200)
    local a, b = doorway(false)
    if #(GetEntityCoords(ped) - V.of(C.layout.entrance)) > 6.0 then WalkIn(ped, { a }) else WalkTo(ped, a, 15000) end
    WalkTo(ped, b, 6000)
    WalkTo(ped, C.layout.clientExit, 18000)
    if DoesEntityExist(ped) and Control(ped) then DeleteEntity(ped) end
end)

-- Consultation --------------------------------------------------------------------
local asking

Interact.add(function()
    if not C.working() or Svc.active or LocalPlayer.state.nzCarry or C.vac.holder == GetPlayerServerId(PlayerId()) then return end
    local out = {}
    for _, c in ipairs(C.clients) do
        if c.status == 'waiting' and c.seat then
            out[#out + 1] = { p = C.layout.waiting[c.seat], r = 1.9, title = 'Start the consultation', sub = c.mood, use = function()
                local v = Call('client:view', { id = c.id })
                if not v then return end
                asking = v.id
                C.busy = true; Interact.refresh()
                local r = UI.request(v.kind, v.req)
                r.client, r.mood = v.name, UI.mood(v.mood)
                UI.open('consult', { request = r, price = v.price }, true)
            end }
        end
    end
    return out
end)

--- Their mood moves while you talk, and they can still walk out.
Watch('clients', 'nzClients', function(list)
    if not asking or UI.screen ~= 'consult' then return end
    for _, c in ipairs(list) do
        if c.id == asking and c.status == 'waiting' then return UI.update({ request = { mood = UI.mood(c.mood) } }) end
    end
    asking, C.busy = nil, false
    UI.rest()
    Toast('They got tired of waiting and left.')
end)

UI.closers.consult = function() asking = nil; return true end
UI.on('decline', function()
    local id = asking
    asking = nil
    local ok, err = Call('client:decline', { id = id }, true)
    C.busy = false
    UI.rest()
    if not ok then return nil, err end
    return true, 'You turned this one down.'
end)
UI.on('accept', function()
    local id = asking
    asking = nil
    local s, err = Call('client:accept', { id = id }, true)
    if not s then asking = id; return nil, err end
    C.busy = false
    CreateThread(function() Svc.start(s) end)
    return true
end)
