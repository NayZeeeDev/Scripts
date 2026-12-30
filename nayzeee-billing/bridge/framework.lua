--[[
    NAYZEEE BILLING - Framework (server)
    Everything framework-specific comes from nayzeee-bridge (ESX, QBCore, Qbox, or its custom/server.lua).
    The rest of billing only calls Framework.* below, so this file is the only place that talks to the bridge.
]]

NZBridge.Require('1.0.0',
    'GetPlayer', 'GetIdentifier', 'GetName', 'GetJob', 'GetJobs', 'GetSource', 'GetFramework',
    'GetMoney', 'AddMoney', 'RemoveMoney', 'IsAdmin', 'GetGroups',
    'GetCharacter', 'SearchCharacters', 'GetEmployees',
    'GetBankMoney', 'AddBankMoney', 'RemoveBankMoney',
    'RegisterUsableItem', 'OnPlayerLoaded', 'Notify')

local B = NZBridge
local CENTS = true      -- billing keeps two decimals ($12.70)

Framework = { Name = B.GetFramework() }

function Framework.GetPlayer(source) return B.GetPlayer(tonumber(source)) end
function Framework.GetIdentifier(source) return B.GetIdentifier(tonumber(source)) end
function Framework.GetName(source) return B.GetName(tonumber(source)) or 'Unknown' end
function Framework.GetSource(identifier) return identifier and B.GetSource(identifier) or nil end

-- { name, label, grade, gradeLabel, isBoss, onDuty }. A framework without duty counts as on duty.
function Framework.GetJob(source)
    local j = B.GetJob(tonumber(source))
    if not j then return nil end
    j.onDuty = j.dutyKnown == false or j.onDuty ~= false
    return j
end

function Framework.GetMoney(source, account) return tonumber(B.GetMoney(tonumber(source), account)) or 0 end
function Framework.AddMoney(source, account, amount, reason) return B.AddMoney(tonumber(source), account, amount, reason, CENTS) == true end
function Framework.RemoveMoney(source, account, amount, reason) return B.RemoveMoney(tonumber(source), account, amount, reason, CENTS) == true end

-- Config.Admin.Groups on top of the bridge's own admins (Config.AdminGroups / ACE nayzeee.admin)
function Framework.IsAdminGroup(source)
    if B.IsAdmin(source) then return true end
    local groups = B.GetGroups(source) or {}
    for _, g in ipairs(Config.Admin.Groups or {}) do
        if groups[g] then return true end
    end
    return false
end

local jobsCache, jobsAt = nil, 0
local function jobs()
    if not jobsCache or GetGameTimer() - jobsAt > 10000 then
        jobsCache, jobsAt = B.GetJobs() or {}, GetGameTimer()
    end
    return jobsCache
end

function Framework.GetJobLabel(job)
    local j = jobs()[job]
    return j and j.label or nil
end

-- Every job as { [name] = { label, bossGrade (lowest boss grade or nil), maxGrade } } (society auto-detection)
function Framework.GetJobs()
    jobsCache = nil
    local out = {}
    for name, job in pairs(jobs()) do
        local boss, max
        for key, g in pairs(job.grades or {}) do
            local n = tonumber(key)
            if n then
                max = math.max(max or n, n)
                if g.isBoss then boss = math.min(boss or n, n) end
            end
        end
        out[name] = { label = job.label or name, bossGrade = boss, maxGrade = max or 0 }
    end
    return out
end

--  ██████╗ ███████╗███████╗██╗     ██╗███╗   ██╗███████╗
-- ██╔═══██╗██╔════╝██╔════╝██║     ██║████╗  ██║██╔════╝
-- ██║   ██║█████╗  █████╗  ██║     ██║██╔██╗ ██║█████╗
-- ██║   ██║██╔══╝  ██╔══╝  ██║     ██║██║╚██╗██║██╔══╝
-- ╚██████╔╝██║     ██║     ███████╗██║██║ ╚████║███████╗
--  ╚═════╝ ╚═╝     ╚═╝     ╚══════╝╚═╝╚═╝  ╚═══╝╚══════╝

function Framework.SearchCharacters(query, limit)
    local out = {}
    for _, c in ipairs(B.SearchCharacters(query, limit or 10) or {}) do
        out[#out + 1] = { identifier = c.identifier, name = c.name }
    end
    return out
end

function Framework.GetCharacterName(identifier)
    if not identifier then return nil end
    local c = B.GetCharacter(tostring(identifier))
    return c and c.name or nil
end

-- who is a text: the identifier, online or not
function Framework.GetOfflineBank(identifier) return tonumber(B.GetBankMoney(tostring(identifier))) end
function Framework.AddOfflineBank(identifier, amount, reason)
    return B.AddBankMoney(tostring(identifier), amount, reason or 'Billing', CENTS) == true
end

-- The bridge never takes more than the balance. Refund claw-backs and Config.Overdue.AllowNegative may,
-- so only for those this keeps its own single query (offline characters only, like before).
local NEGATIVE = {
    esx = { 'users', 'accounts', 'identifier' },
    qbcore = { 'players', 'money', 'citizenid' },
    qbox = { 'players', 'money', 'citizenid' },
}
function Framework.RemoveOfflineBank(identifier, amount, allowNegative, reason)
    identifier = tostring(identifier)
    if B.RemoveBankMoney(identifier, amount, reason or 'Billing', CENTS) then return true end
    local t = NEGATIVE[Framework.Name]
    if not allowNegative or not t or B.GetSource(identifier) then return false end
    local sql = ("UPDATE %s SET %s = JSON_SET(%s, '$.bank', ROUND(JSON_EXTRACT(%s, '$.bank') - ?, 2)) WHERE %s = ? AND JSON_VALID(%s)")
        :format(t[1], t[2], t[2], t[2], t[3], t[2])
    return (MySQL.update.await(sql, { amount, identifier }) or 0) == 1
end

-- Everyone with this job, online or not: { identifier, name, grade, gradeLabel, isBoss, online }
function Framework.GetSocietyMembers(job)
    local out = {}
    for _, e in ipairs(B.GetEmployees(job) or {}) do
        out[#out + 1] = { identifier = e.identifier, name = e.name, grade = tonumber(e.grade) or 0,
            gradeLabel = e.gradeLabel or '', isBoss = e.isBoss == true, online = e.online == true }
    end
    return out
end

-- ██╗████████╗███████╗███╗   ███╗███████╗
-- ██║╚══██╔══╝██╔════╝████╗ ████║██╔════╝
-- ██║   ██║   █████╗  ██╔████╔██║███████╗
-- ██║   ██║   ██╔══╝  ██║╚██╔╝██║╚════██║
-- ██║   ██║   ███████╗██║ ╚═╝ ██║███████║
-- ╚═╝   ╚═╝   ╚══════╝╚═╝     ╚═╝╚══════╝

function Framework.RegisterUsableItem(name, cb)
    B.RegisterUsableItem(name, function(source, item)
        cb(source, item and item.metadata or {})
    end)
end

-- Also runs for players who are already in when billing (re)starts
function Framework.OnPlayerLoaded(cb) B.OnPlayerLoaded(function(source) if source then cb(source) end end) end
