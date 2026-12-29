-- When the person in the chair is this player: walk there, sit down and watch it
-- happen from a camera of your own.
local mine, before

local function watch(key, point)
    local ped = PlayerPedId()
    if key == 'hands' then
        local pos, rot = Nails.view(ped, 0.34)
        return Stage.open(pos, rot, 50.0)
    end
    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
    local fwd, side = V.heading(key == 'lie' and point.w + 180.0 or point.w), V.heading(point.w - 90.0)
    local pos = key == 'lie' and head + side * 0.9 + vector3(0.0, 0.0, 0.75) or head + fwd * 0.95 + side * 0.55 + vector3(0.0, 0.0, 0.18)
    Stage.open(pos, Stage.lookRot(pos, head), 45.0)
end

local function done()
    mine = nil
    Guide(nil)
    Stage.close()
    C.busy = false
    local me = PlayerPedId()
    FreezeEntityPosition(me, false)
    ClearPedTasks(me)
end

RegisterNetEvent('nz_salon:book:start', function(b)
    if b.salon ~= C.id then return end
    mine = b
    local ped = PlayerPedId()
    before = { GetPedDrawableVariation(ped, 2), GetPedTextureVariation(ped, 2) }
    UI.rest()
    C.busy = true
    Interact.refresh()
    Guide({ title = ('%s is ready for you'):format(b.stylist), hint = 'Backspace twice leaves, with a full refund' })
    CreateThread(function()
        local sure = 0
        while mine == b do
            Wait(0)
            if Stage.cam then DisableAllControlActions(0); HideHudAndRadarThisFrame() end
            if IsControlJustPressed(0, 194) or IsDisabledControlJustPressed(0, 194) then
                if GetGameTimer() < sure then CreateThread(function() Call('book:cancel') end); sure = 0
                else sure = GetGameTimer() + 3000; Toast('Press Backspace again to leave the chair.') end
            end
        end
    end)
    local kind = ({ cut = 'chairs', dye = 'basins', nails = 'desks' })[b.kind]
    WalkIn(ped, Route[kind](C.layout[kind][b.kind == 'dye' and b.basin or b.station]), function() return mine == b and not b.posed end)
end)

RegisterNetEvent('nz_salon:pose', function(key, point)
    if not mine then return end
    mine.posed = true
    if key == 'seat' then Sit(PlayerPedId(), point, Config.SeatHeight.chairs) else Pose(PlayerPedId(), key, point) end
    Wait(500)
    if mine then watch(key, point) end
end)

--- The booking was refunded, whatever stage it was at.
RegisterNetEvent('nz_salon:book:release', function()
    if not mine then return end
    if mine.kind == 'cut' then SetPedComponentVariation(PlayerPedId(), 2, before[1], before[2], 0) end
    done()
end)

RegisterNetEvent('nz_salon:book:done', function(r)
    if r.look.hair then Looks.applyHair(PlayerPedId(), r.look.hair, true) end
    Guide({ title = 'All finished', hint = 'Take a look at yourself' })
    Wait(5500)   -- the reveal
    done()
    C.busy = true
    UI.open('results', Svc.result(r), true)
end)

UI.on('tip', function(d)
    local ok, err = Call('book:tip', { amount = d.amount }, true)
    if not ok then return nil, err end
    return { result = { tips = false, tip = d.amount } }, 'Your stylist got the whole tip.'
end)
