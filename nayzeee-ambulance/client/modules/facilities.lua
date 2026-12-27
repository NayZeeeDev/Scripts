--[[ Hospital points: duty, stash, garage, helipad, check-in kiosk, medics' queue, lobby board, pharmacy. ]]

local function toast(r)
    if not r or not r.ok then EMS.UI.Toast({ type = 'error', message = EMS.L(r and r.err or 'err.request', table.unpack(r and r.args or {})) }) return false end
    return true
end
local function await(name, ...) return lib.callback.await(name, false, ...) end

EMS.Points.On('duty', { options = function(p) return {
    { name = 'ems_duty_' .. p.id, label = EMS.L('duty.toggle'), icon = 'clock', distance = 2.0,
        canInteract = function() return EMS.IsUp() and Bridge.IsMedic() end, onSelect = function() toast(await('ems:duty', p.id)) end },
} end })

EMS.Points.On('stash', { options = function(p) return {
    { name = 'ems_stash_' .. p.id, label = EMS.L('point.stash'), icon = 'box', distance = 2.0,
        canInteract = function() return EMS.IsUp() and EMS.Can('stash') end, onSelect = function() toast(await('ems:stash', p.id)) end },
} end })

-- ── garage and helipad ──────────────────────────────────────────────────────

local function takeVehicle(p, model)
    local r = await('ems:vehicle:take', p.id, model)
    if not toast(r) then return end
    local stop = GetGameTimer() + 5000
    while not NetworkDoesEntityExistWithNetworkId(r.net) and GetGameTimer() < stop do Wait(50) end
    local veh = NetworkGetEntityFromNetworkId(r.net)
    if veh == 0 then return end
    TaskWarpPedIntoVehicle(PlayerPedId(), veh, -1)
    Bridge.Vehicle.GiveKeys(veh, r.plate)
    Bridge.Vehicle.SetFuel(veh, 100.0)
end

local function vehiclePoint(kind)
    return {
        options = function(p) return {
            { name = 'ems_garage_' .. p.id, label = EMS.L(kind == 'garage' and 'garage.open' or 'helipad.open'), icon = kind == 'garage' and 'ambulance' or 'heli', distance = 2.6,
                canInteract = function() return EMS.IsUp() and EMS.Can(kind) end,
                onSelect = function()
                    local list, menu = p.data.vehicles or Config.Points[kind].vehicles, {}
                    if #list == 1 then return takeVehicle(p, list[1]) end
                    for _, model in ipairs(list) do
                        local label = GetLabelText(GetDisplayNameFromVehicleModel(joaat(model)))
                        menu[#menu + 1] = { title = label ~= 'NULL' and label or model, icon = kind == 'garage' and 'truck-medical' or 'helicopter', onSelect = function() takeVehicle(p, model) end }
                    end
                    lib.registerContext({ id = 'ems_garage', title = EMS.L('point.' .. kind), options = menu })
                    lib.showContext('ems_garage')
                end },
        } end,
        -- driving up to it: E puts the vehicle away
        spawned = function(p)
            p.near = lib.points.new({ coords = p.data.spawn and vector3(p.data.spawn.x, p.data.spawn.y, p.data.spawn.z) or p.coords, distance = 8.0,
                nearby = function()
                    local inside = cache.vehicle and cache.seat == -1 and EMS.Can(kind)
                    if inside then
                        for _, m in ipairs(p.data.vehicles or Config.Points[kind].vehicles) do if GetEntityModel(cache.vehicle) == joaat(m) then inside = 1 end end
                    end
                    local show = inside == 1
                    if show ~= p.prompt then
                        p.prompt = show
                        if show then EMS.UI.Prompt('garage' .. p.id, { key = 'E', label = EMS.L('garage.store') }) else EMS.UI.HidePrompt('garage' .. p.id) end
                    end
                    if show and IsControlJustPressed(0, 38) then toast(await('ems:vehicle:store', p.id)) end
                end,
                onExit = function() p.prompt = false EMS.UI.HidePrompt('garage' .. p.id) end })
        end,
        removed = function(p) if p.near then p.near:remove() p.near = nil end EMS.UI.HidePrompt('garage' .. p.id) p.prompt = false end,
    }
end
EMS.Points.On('garage', vehiclePoint('garage'))
EMS.Points.On('helipad', vehiclePoint('helipad'))

-- ── check-in ────────────────────────────────────────────────────────────────

local desk = nil

EMS.Points.On('checkin', { options = function(p) return {
    { name = 'ems_checkin_' .. p.id, label = EMS.L('checkin.open'), icon = 'ticket', distance = 2.0, order = 1,
        canInteract = function() return EMS.IsUp() end,
        onSelect = function()
            local r = await('ems:checkin:info', p.id)
            if not toast(r) then return end
            desk = p.id
            EMS.UI.Open('checkin', r)
        end },
    { name = 'ems_queue_' .. p.id, label = EMS.L('queue.open'), icon = 'users', distance = 2.0, order = 2,
        canInteract = function() return EMS.IsUp() and EMS.Can('queue') end, onSelect = function() EMS.OpenQueue() end },
} end,
    spawned = function() EMS.Screens.Set('kiosk', { idle = true }) end,
    removed = function() EMS.Screens.Set('kiosk', nil) end,
})

EMS.UI.On('checkin:take', function(d)
    local r = await('ems:checkin:take', desk, d.reason)
    if r.ok and r.ai then
        EMS.UI.Close('checkin')
        CreateThread(function()
            if not r.bed then EMS.Anim.Play(PlayerPedId(), 'amb@world_human_stand_impatient@male@no_sign@base', 'base', { flag = 1 }) end
            EMS.UI.Progress(EMS.L('checkin.being_treated'), r.ai * 1000, { cancel = false })
            if not r.bed then EMS.Anim.Stop(PlayerPedId()) end
        end)
    elseif r.ok then
        PlaySoundFrontend(-1, 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET', true)
    end
    return r
end)

function EMS.OpenQueue()
    local r = await('ems:queue:list')
    if toast(r) then EMS.UI.Open('queue', r) end
end
EMS.UI.On('queue:action', function(d)
    local r = await('ems:queue:action', d.id, d.action, d.room)
    toast(r)
    return await('ems:queue:list')
end)
RegisterNetEvent('ems:queue:changed', function() if EMS.UI.IsOpen('queue') then EMS.UI.Send('queue', 'list', await('ems:queue:list')) end end)

-- ── lobby board ─────────────────────────────────────────────────────────────

local boards, showing = {}, nil       -- boards[pointId] = department
RegisterNetEvent('ems:board', function(dept, data) if showing == dept then EMS.Screens.Set('tv_board', data) end end)
EMS.Points.On('board', {
    spawned = function(p)
        boards[p.id], showing = p.department, p.department
        EMS.Screens.Set('tv_board', await('ems:board', p.department))
    end,
    removed = function(p)
        boards[p.id] = nil
        if not next(boards) then showing = nil EMS.Screens.Set('tv_board', nil) end
    end,
})

-- ── pharmacy ────────────────────────────────────────────────────────────────

local counter = nil
EMS.Points.On('pharmacy', { options = function(p) return {
    { name = 'ems_pharmacy_' .. p.id, label = EMS.L('pharmacy.open'), icon = 'pill', distance = 2.2,
        canInteract = function() return EMS.IsUp() end,
        onSelect = function()
            local r = await('ems:pharmacy:open', p.id)
            if not toast(r) then return end
            counter = p.id
            EMS.UI.Open('pharmacy', r)
        end },
} end })
EMS.UI.On('pharmacy:buy', function(d)
    local r = await('ems:pharmacy:buy', counter, d.cart, d.account)
    if toast(r) then EMS.UI.Toast({ type = 'success', message = EMS.L('pharmacy.bought', r.total) }) end
    return r
end)
