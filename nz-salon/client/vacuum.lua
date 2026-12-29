-- The shared cordless vacuum. Its state is global, so each client draws it in
-- the holder's hand and stands the extension where it was left.
local parts, shownFor = {}, nil

local function clear() for _, o in pairs(parts) do DeleteEntity(o) end; parts = {} end

local function mine() return C.vac.holder == GetPlayerServerId(PlayerId()) end

local function sync()
    clear()
    local v = C.vac
    if not C.near then return end
    if not v.holder then   -- resting on its charging dock
        local d = C.layout.dock
        parts.body = Props.spawn('vac_body', Logic.offset(d, 0, 0.10, 0.80), d.w)
        parts.ext = Props.spawn('vac_extension', Logic.offset(d, 0, 0.10, 0.80), d.w)
        for _, o in pairs(parts) do FreezeEntityPosition(o, true) end
        return
    end
    local p = GetPlayerFromServerId(v.holder)
    if p == -1 then return end
    parts.body = Props.hold(GetPlayerPed(p), 'vac_body')
    if v.mode == 'floor' then
        parts.ext = Props.hold(GetPlayerPed(p), 'vac_extension')
    elseif v.ext then
        parts.ext = Props.spawn('vac_extension', { x = v.ext.x, y = v.ext.y, z = v.ext.z + 0.78 }, 0.0)
        if parts.ext then FreezeEntityPosition(parts.ext, true) end
    end
end

--- Suction loop: exists only while this player holds the vacuum.
local running = false
local function work()
    if running then return end
    running = true
    CreateThread(function()
        local on, sending = false, false
        while mine() do
            Wait(0)
            local ped = PlayerPedId()
            DisableControlAction(0, 24, true); DisableControlAction(0, 25, true); DisableControlAction(0, 140, true)
            DisableControlAction(0, 141, true); DisableControlAction(0, 142, true); DisableControlAction(0, 257, true)
            local hold = IsDisabledControlPressed(0, 24) and not IsNuiFocused()
            if hold ~= on then
                on = hold
                if on then Anim(ped, 'vacuum') else StopAnim(ped, 'vacuum') end
            end
            if on and not sending then
                local me, best, at = GetEntityCoords(ped), 1.7, nil
                for _, p in ipairs(C.piles) do
                    if (p.k == 's') == (C.vac.mode == 'hand') then
                        local d = #(me.xy - vector2(p.x, p.y))
                        if d < best then best, at = d, p.id end
                    end
                end
                if at then
                    sending = true
                    CreateThread(function() Call('vac:clean', { id = at }, true); Wait(Config.Mess.cleanGap); sending = false end)
                end
            end
        end
        StopAnim(PlayerPedId(), 'vacuum')
        running = false
    end)
end

Watch('vac', 'nzVac', function()
    CreateThread(sync)
    if mine() then work() end
end)

-- Rebuild when someone walks into range.
CreateThread(function()
    while true do
        if C.near ~= shownFor then shownFor = C.near; sync() end
        Wait(1000)
    end
end)

Interact.add(function()
    if not C.duty or Svc.active or LocalPlayer.state.nzCarry then return end
    local out, L = {}, C.layout
    if not C.vac.holder then
        return { { p = L.dock, tag = 'Vacuum', title = 'Pick up the vacuum', use = function() Anim(PlayerPedId(), 'pickup', true); Call('vac:dock') end } }
    end
    if not mine() then return end
    local seat, floor = 0, 0
    for _, p in ipairs(C.piles) do if p.k == 's' then seat = seat + 1 else floor = floor + 1 end end
    if C.vac.mode == 'floor' then
        out[1] = { p = L.dock, tag = 'Vacuum', title = 'Put the vacuum on charge', first = true, use = function() Call('vac:dock') end }
        out[2] = { p = L.door, r = Config.Radius.salon, tag = 'Vacuum', key = 'LMB', title = 'Hold to vacuum', sub = ('%d on the floor, %d on the chairs'):format(floor, seat), altText = 'Take off the extension', alt = function() Call('vac:mode') end }
    else
        out[1] = { p = C.vac.ext, r = 2.2, first = true, tag = 'Vacuum', title = 'Attach the extension', sub = 'Hold left click at a chair to clean the seat', alt = function() Call('vac:mode') end }
        out[2] = { p = L.door, r = Config.Radius.salon, tag = 'Vacuum', key = 'LMB', title = 'Hold at a chair seat', sub = ('%d on the chairs'):format(seat), altText = 'Attach the extension', alt = function() Call('vac:mode') end }
    end
    return out
end)

AddEventHandler('onResourceStop', function(name) if name == GetCurrentResourceName() then clear() end end)
