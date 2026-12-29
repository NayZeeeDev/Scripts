-- Police and EMS alerts (server). Everything is sent from here, so a modified game cannot drop its own alert.
local A = Adapters.dispatch

local function vec(c) return vector3(c.x + 0.0, c.y + 0.0, c.z + 0.0) end
local function minutes(s) return math.max(1, math.ceil(s / 60)) end

local function wasabi(a)
    return {
        type = a.type, title = ('%s - %s'):format(a.code, a.title), description = a.message, location = a.street or a.title,
        coords = { x = a.coords.x, y = a.coords.y, z = a.coords.z }, priority = ({ 4, 2, 1 })[a.priority], departments = a.jobs,
        senderName = a.sender
    }
end
-- CreateCall takes the MDT's own fields, 1 = urgent like here. CreateDispatch is for scripts written for wasabi_mdt.
A['nayzeee-mdt'] = function(a)
    -- no call ID = it has no department for these jobs, so the next one is asked
    return exports['nayzeee-mdt']:CreateCall({ jobs = a.jobs, code = a.code, title = a.title, message = a.message, priority = a.priority, coords = a.coords, street = a.street,
        caller = a.sender }) ~= nil
end
A['nayzeee-police'] = function(a)
    return exports['nayzeee-police']:CreateCall({ jobs = a.jobs, code = a.code, title = a.title, desc = a.message, priority = a.priority, coords = a.coords,
        street = a.street, sprite = a.blip.sprite, color = a.blip.color, source = 'nayzeee-bridge' }) ~= nil
end
A['wasabi_mdt'] = function(a) TriggerEvent('wasabi_mdt:createExternalDispatch', wasabi(a)) return true end

A['rcore_dispatch'] = function(a)
    TriggerEvent('rcore_dispatch:server:sendAlert', {
        code = a.code, default_priority = ({ 'high', 'medium', 'low' })[a.priority], coords = vec(a.coords), job = a.jobs,
        text = ('%s - %s'):format(a.title, a.message), type = 'alerts', blip_time = a.blip.seconds,
        blip = { sprite = a.blip.sprite, colour = a.blip.color, scale = a.blip.scale, text = a.title, flashes = a.priority == 1, radius = a.blip.radius }
    })
    return true
end

local function cd(a)
    TriggerEvent('cd_dispatch:AddNotification', {
        job_table = a.jobs, coords = vec(a.coords), title = ('%s - %s'):format(a.code, a.title), message = a.message,
        flash = a.priority == 1 and 1 or 0, unique_id = tostring(math.random(1000000, 9999999)), sound = 1,
        blip = { sprite = a.blip.sprite, scale = a.blip.scale, colour = a.blip.color, flashes = a.priority == 1, text = a.title,
            time = minutes(a.blip.seconds), radius = a.blip.radius }
    })
    return true
end
A['cd_dispatch'], A['cd_dispatch3d'] = cd, cd

A['qs-dispatch'] = function(a)
    TriggerEvent('qs-dispatch:server:CreateDispatchCall', {
        job = a.jobs, callLocation = vec(a.coords), callCode = { code = a.code, snippet = a.title }, message = a.message, flashes = a.priority == 1,
        blip = { sprite = a.blip.sprite, scale = a.blip.scale, colour = a.blip.color, flashes = a.priority == 1, text = a.title, time = a.blip.seconds * 1000 },
        otherData = a.street and { { text = a.street, icon = 'fas fa-location-dot' } } or {}
    })
    return true
end

A['core_dispatch'] = function(a)
    for _, job in ipairs(a.jobs) do
        exports.core_dispatch:addCall(a.code, a.title, { { icon = 'fa-circle-info', info = a.message } }, vec(a.coords), job, 5000,
            a.blip.sprite, a.blip.color, a.priority == 1)
    end
    return true
end

A['ps-dispatch'] = function(a)
    local data = {
        message = a.title, information = a.message, code = a.code, codeName = 'nayzeee_' .. a.type, icon = 'fas fa-bell', priority = a.priority,
        coords = vec(a.coords), street = a.street or '', jobs = a.jobs,
        alert = { radius = a.blip.radius, sprite = a.blip.sprite, color = a.blip.color, scale = a.blip.scale, length = minutes(a.blip.seconds),
            sound = 'Lose_1st', sound2 = 'GTAO_FM_Events_Soundset', offset = false, flash = a.priority == 1 }
    }
    if Core.Newer(GetResourceMetadata('ps-dispatch', 'version', 0) or '0', '3.0.0') then
        local targets = API.GetPlayersWithJob(a.jobs)
        data.addToList = true
        return #targets == 0 or exports['ps-dispatch']:SendTargetedAlert(targets, data) ~= false
    end
    TriggerEvent('ps-dispatch:server:notify', data)
    return true
end

local function internal(a)
    for _, src in ipairs(API.GetPlayersWithJob(a.jobs)) do TriggerClientEvent('nayzeee-bridge:alert', src, a) end
    return true
end
A['internal'] = internal

-- a = { title, message, code, coords, jobs, priority = 1-3 (1 = urgent), type, street, sender, blip = { sprite, color, scale, seconds, radius } }
-- src = the player it is about. Without coords their position is used. nil is fine when coords are given.
Core.Expose('SendDispatch', function(src, a)
    if type(a) ~= 'table' then return false end
    local coords = a.coords
    if not coords and Core.Src(src) then
        local ped = GetPlayerPed(tostring(src))
        coords = ped ~= 0 and GetEntityCoords(ped) or nil
    end
    if not coords then return false end
    local base, blip = Config.Dispatch.blip, a.blip or {}
    local alert = {
        title = tostring(a.title or 'Alert'), message = tostring(a.message or ''), code = tostring(a.code or '10-90'), type = tostring(a.type or 'alert'),
        coords = { x = coords.x, y = coords.y, z = coords.z }, street = a.street, sender = a.sender, jobs = type(a.jobs) == 'string' and { a.jobs } or a.jobs or Config.Dispatch.jobs,
        priority = math.max(1, math.min(3, math.floor(tonumber(a.priority) or 2))),
        blip = { sprite = blip.sprite or base.sprite, color = blip.color or base.color, scale = blip.scale or base.scale,
            seconds = blip.seconds or base.seconds, radius = (blip.radius or base.radius) + 0.0 }
    }
    -- one board gets it. When that one failed or does not take calls for these jobs, the next one that runs is asked.
    local boards = Core.All('dispatch')
    for _, name in ipairs(boards) do
        local ok, sent = Core.Try(name .. ' alert', A[name], alert)
        if ok and sent then return true end
    end
    return #boards > 0 and internal(alert)      -- none did: officers still get it
end)

-- Is this player police? The MDT or police script knows it. Without one it is a job of Config.Dispatch.jobs.
local MDT = { 'nayzeee-mdt', 'nayzeee-police', 'wasabi_mdt' }
Core.Expose('IsOfficer', function(src)
    src = Core.Src(src)
    if not src then return false end
    local asked = false
    for _, res in ipairs(MDT) do
        if Core.Started(res) then
            local ok, yes = Core.Try(res .. ' officer', function() return exports[res]:IsOfficer(src) end)
            if ok and yes == true then return true end
            asked = asked or ok
        end
    end
    return not asked and Core.JobMatches(API.GetJob(src), Config.Dispatch.jobs)
end)
