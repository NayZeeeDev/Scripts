--[[ Blood donation: the recliner session. The gauge and the squeezing are web/views/donation.js. ]]

local point = nil
local bags = {}        -- [pointId] = props of a running session, on every client nearby

local function fail(r) EMS.UI.Toast({ type = 'error', message = EMS.L(r and r.err or 'err.request', table.unpack(r and r.args or {})) }) end

local function run(p, r)
    if not r or not r.ok then return fail(r) end
    point = p
    Wait(600)
    local ped = PlayerPedId()
    EMS.Cam.Orbit({ entity = ped, bone = 24818 }, { dist = 1.9, front = true, pitch = 14.0, orbit = false, pan = false, zoom = false, fov = 44.0 })
    EMS.UI.Open('donation', r)
    EMS.UI.OnClose('donation', function()
        point = nil
        EMS.View.Stop()
        TriggerServerEvent('ems:donation:stop')
    end)
end

EMS.UI.On('donation:finish', function()
    local r = lib.callback.await('ems:donation:finish', false)
    if r and r.ok then EMS.UI.Toast({ type = 'success', message = EMS.L('donation.thanks', r.pay) }) else fail(r) end
    return r
end)

local function donorNear(p)
    local best
    for _, pl in ipairs(GetActivePlayers()) do
        local ped = GetPlayerPed(pl)
        if ped ~= PlayerPedId() and #(GetEntityCoords(ped) - p.coords) < 2.5 then best = GetPlayerServerId(pl) end
    end
    return best
end

EMS.Points.On('donation', { options = function(p) return {
    { name = 'ems_donate_' .. p.id, label = EMS.L('donation.start'), icon = 'drop', distance = 2.2, order = 1,
        canInteract = function() return EMS.IsUp() and not point and not Config.Donation.needMedic end,
        onSelect = function() run(p, lib.callback.await('ems:donation:start', false, p.id)) end },
    { name = 'ems_donate_offer_' .. p.id, label = EMS.L('donation.offer'), icon = 'drop', distance = 2.2, order = 2,
        canInteract = function() return EMS.IsUp() and EMS.IsMedic() and donorNear(p) ~= nil end,
        onSelect = function()
            local r = lib.callback.await('ems:donation:offer', false, donorNear(p), p.id)
            if r.ok then EMS.UI.Toast({ type = 'info', message = EMS.L('donation.asked') }) else fail(r) end
        end },
} end })

RegisterNetEvent('ems:donation:ask', function(pointId, pay)
    local p = EMS.Points.Get(pointId)
    if not p then return end
    EMS.UI.Prompt('donate', { key = 'Y', label = EMS.L('donation.accept', pay) })
    local stop, yes = GetGameTimer() + 20000, false
    while GetGameTimer() < stop and not yes do
        if IsControlJustPressed(0, 246) and not IsNuiFocused() then yes = true end
        Wait(0)
    end
    EMS.UI.HidePrompt('donate')
    if yes then run(p, lib.callback.await('ems:donation:accept', false)) end
end)

-- the mixer beside the chair with the bag that fills up
RegisterNetEvent('ems:donation:scene', function(pointId, donor, on)
    local old = bags[pointId]
    if old then
        bags[pointId] = nil
        for _, e in pairs(old.props) do EMS.Props.Delete(e) end
    end
    local p = EMS.Points.Get(pointId)
    if not on or not p or not p.live then return end
    local s = { props = {} }
    bags[pointId] = s
    local r = math.rad(p.heading)
    local at = p.coords + vector3(0.62 * math.cos(r) - 0.15 * math.sin(r), 0.62 * math.sin(r) + 0.15 * math.cos(r), 0.0)
    s.props.mixer = EMS.Props.Spawn('blood_mixer', at, { group = 'donation', heading = p.heading, collision = false })
    CreateThread(function()
        local t0, last = GetGameTimer(), nil
        while bags[pointId] == s do
            local want = ({ 0, 25, 50, 75, 100 })[math.min(5, math.floor((GetGameTimer() - t0) / 1000 / Config.Donation.seconds * 4 + 1.5))]
            if want ~= last then
                last = want
                local before = s.props.bag
                s.props.bag = EMS.Props.Spawn('bloodbag_' .. want, { attach = { entity = s.props.mixer, bone = 0, pos = vector3(-0.15, 0.0, 0.326), rot = vector3(90.0, 0.0, -90.0) } }, { group = 'donation', collision = false })
                if before then EMS.Props.Delete(before) end
                if bags[pointId] ~= s then EMS.Props.Delete(s.props.bag) end
            end
            EMS.Screens.Set('blood_mixer', { ml = math.min(Config.Donation.volume, math.floor((GetGameTimer() - t0) / 1000 / Config.Donation.seconds * Config.Donation.volume)) })
            Wait(1000)
        end
        if not next(bags) then EMS.Screens.Set('blood_mixer', nil) end
    end)
end)
