-- Alerts other scripts send to a dispatch script, turned into calls here (server).
-- Two ways in:  the server event a dispatch script listens to (Config.Dispatch.listen)
--               the exports of a dispatch script you do not run (Config.Dispatch.answerFor)
Alerts = { Convert = {} }

local JOBS = { leo = 'police', police = 'police', sheriff = 'police', bcso = 'police', lspd = 'police', sasp = 'police', ems = 'ems', ambulance = 'ems', doctor = 'ems', medic = 'ems' }
-- which board: nil when the alert is for somebody else, a mechanic for example
function Alerts.Service(jobs)
    if jobs == nil then return 'police' end
    if type(jobs) == 'string' then jobs = { jobs } end
    if type(jobs) ~= 'table' then return nil end
    local police, ems, any
    for k, v in pairs(jobs) do
        local job = type(v) == 'string' and v or type(k) == 'string' and v and k or nil
        any = any or job
        local d = job and Config.Departments[job]
        local s = d and d.service or job and JOBS[job:lower()]
        if s == 'police' then police = true elseif s == 'ems' then ems = true end
    end
    if not any then return 'police' end
    return police and ems and 'all' or ems and 'ems' or police and 'police' or nil
end

local function text(v) return type(v) == 'string' and v ~= '' and v or nil end
local C = Alerts.Convert

C['cd_dispatch:AddNotification'] = function(o)
    return { jobs = o.job_table, title = text(o.title), message = text(o.message), coords = o.coords, priority = (o.flash == 1 or o.flash == true) and 1 or 2 }
end

C['ps-dispatch:server:notify'] = function(o)
    local about = {}
    for _, v in ipairs({ o.information, o.vehicle, o.color, o.weapon, o.name }) do if text(v) then about[#about + 1] = v end end
    local p = tonumber(o.priority) or 2
    return { jobs = o.jobs, code = text(o.code), title = text(o.message), message = table.concat(about, ', '), coords = o.coords, street = text(o.street), plate = text(o.plate), priority = p <= 1 and 1 or 2 }
end

C['rcore_dispatch:server:sendAlert'] = function(o)
    return { jobs = o.job, code = text(o.code), title = type(o.blip) == 'table' and text(o.blip.text) or text(o.text), message = text(o.text), coords = o.coords, priority = o.default_priority, street = text(o.street) }
end

C['qs-dispatch:server:CreateDispatchCall'] = function(o)
    local code = type(o.callCode) == 'table' and o.callCode or {}
    return { jobs = o.job, code = text(code.code), title = text(code.snippet) or text(o.message), message = text(o.message), coords = o.callLocation, priority = o.flashes and 1 or 2 }
end

C['SendAlert:police'] = function(o)          -- origen_police
    return { jobs = o.job, title = text(o.title), message = text(o.message), coords = o.coords, priority = 2 }
end

C['nzm:alert'] = function(o)                 -- the exports answered in client/alerts.lua
    return { jobs = o.jobs, code = text(o.code), title = text(o.title), message = text(o.message), coords = o.coords, street = text(o.street), plate = text(o.plate), priority = o.priority }
end

-- ═══════════════════════════════════════════════════════════
--  SERVER EXPORTS OF DISPATCH SCRIPTS THAT ARE NOT RUNNING
-- ═══════════════════════════════════════════════════════════
local function answer(res, name, fn)
    if not (Config.Dispatch.answerFor or {})[res] then return end
    AddEventHandler(('__cfx_export_%s_%s'):format(res, name), function(set)
        if not Started(res) then set(function(...) local args = table.pack(...) return Alerts.In(fn(table.unpack(args, 1, args.n))) end) end
    end)
end

answer('lb-tablet', 'AddDispatch', function(o)
    local at = type(o.location) == 'table' and o.location or {}
    return { jobs = o.job, code = o.code, title = o.title, message = o.description, coords = at.coords, street = text(at.label), priority = o.priority }
end)
answer('wasabi_mdt', 'CreateDispatch', function(o)
    return { jobs = o.departments, code = o.code, title = o.title, message = o.description, coords = o.coords, street = text(o.location), priority = tonumber(o.priority), caller = text(o.senderName) }
end)
answer('nn_dispatch', 'SendAlert', function(o)
    return { jobs = o.jobs, code = o.code, title = o.title, message = o.message, coords = o.coords, priority = (tonumber(o.priority) or 2) + 1 }
end)
answer('kibra-dispatch', 'SendAlert', function(src, title, code, _, jobs)
    local ped = GetPlayerPed(src)
    return { jobs = jobs, code = code, title = title, coords = ped ~= 0 and GetEntityCoords(ped) or nil }
end)
answer('tk_dispatch', 'addCall', function(o)
    return { jobs = o.jobs, code = o.code, title = o.title, message = o.message, coords = o.coords, priority = tonumber(tostring(o.priority or 2):match('%d')) }
end)
answer('op-policejob', 'CreateDispatch', function(o)
    return { jobs = o.job, code = o.code, title = o.header, message = o.desc, coords = o.coords, street = text(o.street), priority = o.priority }
end)
answer('op-policejob', 'SendDispatchAlert', function(header, desc, priority, coords, code, job)
    return { jobs = job, code = code, title = header, message = desc, coords = coords, priority = priority }
end)
