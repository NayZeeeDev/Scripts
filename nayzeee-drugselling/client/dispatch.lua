-- Police alerts through whatever dispatch the server runs. The server rolls the chance;
-- this only formats and sends the call from the seller's position.
local P = Config.Police

local function started(res) return GetResourceState(res) == 'started' end

local function streetName(c)
    local s1, s2 = GetStreetNameAtCoord(c.x, c.y, c.z)
    local a, b = GetStreetNameFromHashKey(s1), s2 ~= 0 and GetStreetNameFromHashKey(s2) or nil
    return b and b ~= '' and (a .. ' / ' .. b) or a
end

local function gender()
    return IsPedMale(PlayerPedId()) and 'male' or 'female'
end

local senders = {}

senders['cd_dispatch'] = function(d)
    local res = started('cd_dispatch3d') and 'cd_dispatch3d' or 'cd_dispatch'
    local info = exports[res]:GetPlayerInfo()
    TriggerServerEvent('cd_dispatch:AddNotification', {
        job_table = P.jobs, coords = d.coords, title = ('%s - %s'):format(P.code, d.title),
        message = ('A %s %s at %s'):format(info and info.sex or gender(), d.message:lower(), d.street),
        flash = 0, unique_id = info and info.unique_id or tostring(math.random(100000, 999999)), sound = 1,
        blip = { sprite = P.blip.sprite, scale = P.blip.scale, colour = P.blip.colour, flashes = false, text = d.title, time = P.blip.time, radius = 0 },
    })
end

senders['rcore_dispatch'] = function(d)
    TriggerServerEvent('rcore_dispatch:server:sendAlert', {
        code = P.code, default_priority = 'medium', coords = d.coords, job = P.jobs, text = d.message, type = 'alerts',
        blip_time = P.blip.time, blip = { sprite = P.blip.sprite, colour = P.blip.colour, scale = P.blip.scale, text = d.title, flashes = false, radius = 0 },
    })
end

-- wasabi_mdt calls are made on the server (server/core.lua); this only runs if the server
-- couldn't reach it and handed the alert back
senders['wasabi_mdt'] = function(d)
    local ok = pcall(function()
        exports.wasabi_mdt:CreateDispatch({ type = 'drugs', title = d.title, description = d.message, location = d.street, coords = d.coords, priority = 2 })
    end)
    if not ok then P.custom(d) end
end

senders['ps-dispatch'] = function(d)
    exports['ps-dispatch']:CustomAlert({
        coords = d.coords, message = d.title, dispatchCode = P.code, code = P.code, description = d.message, icon = 'fas fa-cannabis',
        priority = 2, radius = 0, sprite = P.blip.sprite, color = P.blip.colour, scale = P.blip.scale, length = P.blip.time, jobs = P.jobs,
    })
end

senders['qs-dispatch'] = function(d)
    TriggerServerEvent('qs-dispatch:server:CreateDispatchCall', {
        job = P.jobs, callLocation = d.coords, callCode = { code = P.code, snippet = d.title }, message = d.message, flashes = false,
        blip = { sprite = P.blip.sprite, scale = P.blip.scale, colour = P.blip.colour, flashes = false, text = d.title, time = P.blip.time * 60000 },
    })
end

senders['core_dispatch'] = function(d)
    exports['core_dispatch']:sendDrugSellAlert(d.coords, gender())
end

senders['custom'] = function(d) P.custom(d) end

local order = { 'wasabi_mdt', 'cd_dispatch', 'rcore_dispatch', 'ps-dispatch', 'qs-dispatch', 'core_dispatch' }
local function pick()
    if P.dispatch and P.dispatch ~= 'auto' then return P.dispatch end
    for _, name in ipairs(order) do
        if started(name) or (name == 'cd_dispatch' and started('cd_dispatch3d')) then return name end
    end
    return 'custom'
end

RegisterNetEvent('cs_drugselling:client:alert', function(data)
    local c = data.coords or GetEntityCoords(PlayerPedId())
    local d = { coords = vec3(c.x, c.y, c.z), title = data.title or 'Drug sale', message = data.message or 'Suspicious activity reported.',
                code = P.code, jobs = P.jobs, blip = P.blip }
    d.street = streetName(d.coords)
    local name = pick()
    local send = senders[name]
    if not send then return end
    local ok, err = pcall(send, d)
    if not ok and Config.Debug then print(('[nayzeee-drugselling] dispatch %s failed: %s'):format(name, err)) end
end)

-- wasabi_mdt: the server makes the call and only asks this client for the street name
RegisterNetEvent('cs_drugselling:client:alertStreet', function(token, c)
    if type(c) ~= 'vector3' and type(c) ~= 'table' then return end
    TriggerServerEvent('cs_drugselling:server:alertStreet', token, streetName(vec3(c.x, c.y, c.z)))
end)

-- people around you who could call it in (sent with each sale)
function CS.witnesses(radius)
    local me, n = GetEntityCoords(PlayerPedId()), 0
    for _, ped in ipairs(GetGamePool('CPed')) do
        if not IsPedAPlayer(ped) and not IsPedDeadOrDying(ped, true) and #(GetEntityCoords(ped) - me) < (radius or 25.0) then n = n + 1 end
    end
    return n
end
