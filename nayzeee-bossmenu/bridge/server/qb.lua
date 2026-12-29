Bridge.define('qb', function()
    local QBCore = exports['qb-core']:GetCoreObject()
    local bridge = {}

    local JOB_NAME = "JSON_UNQUOTE(JSON_EXTRACT(job, '$.name'))"
    local JOB_LEVEL = "CAST(JSON_UNQUOTE(JSON_EXTRACT(job, '$.grade.level')) AS SIGNED)"

    local function sharedJobs()
        -- fetched again on purpose: the core object is a copy and jobs change at runtime
        return exports['qb-core']:GetCoreObject().Shared.Jobs or {}
    end

    local function fullName(charinfo, fallback)
        local info = Utils.decode(charinfo, {})
        local name = Utils.trim(('%s %s'):format(info.firstname or '', info.lastname or ''))
        return name ~= '' and name or fallback
    end

    local function fromPlayer(player)
        if not player or not player.PlayerData or not player.PlayerData.job then return nil end
        local data = player.PlayerData
        return {
            source = data.source,
            id = data.citizenid,
            name = fullName(data.charinfo, data.name or data.citizenid),
            job = { name = data.job.name, grade = tonumber(data.job.grade and data.job.grade.level) or 0, onDuty = data.job.onduty == true },
        }
    end

    function bridge.getPlayer(src)
        return fromPlayer(QBCore.Functions.GetPlayer(src))
    end

    function bridge.getMoney(src, account)
        local player = QBCore.Functions.GetPlayer(src)
        return player and tonumber(player.PlayerData.money[account]) or 0
    end

    function bridge.addMoney(src, account, amount, reason)
        local player = QBCore.Functions.GetPlayer(src)
        if not player then return false end
        return player.Functions.AddMoney(account, amount, reason) ~= false
    end

    function bridge.removeMoney(src, account, amount, reason)
        local player = QBCore.Functions.GetPlayer(src)
        if not player or (tonumber(player.PlayerData.money[account]) or 0) < amount then return false end
        return player.Functions.RemoveMoney(account, amount, reason) ~= false
    end

    function bridge.isFrameworkAdmin(src)
        for _, group in ipairs(Config.admin.groups) do
            if QBCore.Functions.HasPermission(src, group) then return true end
        end
        return false
    end

    function bridge.getRoster(job)
        local list = {}
        local rows = DB.query(([[SELECT citizenid, charinfo, %s AS level FROM players
            WHERE JSON_VALID(job) AND %s = ?]]):format(JOB_LEVEL, JOB_NAME), { job })
        for _, row in ipairs(rows) do
            list[#list + 1] = { id = row.citizenid, name = fullName(row.charinfo, row.citizenid), grade = tonumber(row.level) or 0 }
        end
        return list
    end

    function bridge.findCharacter(id)
        local row = DB.single('SELECT citizenid, charinfo, job FROM players WHERE citizenid = ?', { id })
        if not row then return nil end
        local job = Utils.decode(row.job, {})
        return {
            id = row.citizenid,
            name = fullName(row.charinfo, row.citizenid),
            job = job.name,
            grade = tonumber(job.grade and job.grade.level) or 0,
        }
    end

    --- The JSON a player row holds for a job, built from whatever the framework currently knows.
    local function jobJson(name, level)
        local shared = sharedJobs()[name] or {}
        local grades = shared.grades or {}
        local grade = grades[tostring(level)] or grades[level] or {}
        return json.encode({
            name = name,
            label = shared.label or name,
            type = shared.type or 'none',
            onduty = shared.defaultDuty == true,
            isboss = grade.isboss == true,
            payment = grade.payment or 0,
            grade = { name = grade.name or 'No Grades', level = level },
        })
    end

    function bridge.setJob(id, src, job, grade)
        if src then
            local player = QBCore.Functions.GetPlayer(src)
            if not player or not player.Functions.SetJob(job, tostring(grade)) then return false end
        end
        DB.update('UPDATE players SET job = ? WHERE citizenid = ?', { jobJson(job, grade), id })
        return true
    end

    function bridge.dismiss(id, src, job)
        local current
        if src then
            local player = bridge.getPlayer(src)
            current = player and player.job.name
        else
            local character = bridge.findCharacter(id)
            current = character and character.job
        end
        if current ~= job then return true end
        return bridge.setJob(id, src, Config.unemployed.job, Config.unemployed.grade)
    end

    function bridge.setDuty(src, state)
        local player = QBCore.Functions.GetPlayer(src)
        if not player or player.PlayerData.job.onduty == state then return end
        player.Functions.SetJobDuty(state)
        TriggerClientEvent('QBCore:Client:SetDuty', src, state)
    end

    local function normalizeJobs(raw)
        local jobs = {}
        for name, data in pairs(raw) do
            local job = { label = data.label or name, type = data.type or '', grades = {} }
            for level, grade in pairs(data.grades or {}) do
                local number = tonumber(level)
                if number then
                    job.grades[number] = {
                        key = Utils.slug(grade.name or level), label = grade.name or tostring(level),
                        salary = tonumber(grade.payment) or 0, isBoss = grade.isboss == true,
                    }
                end
            end
            jobs[name] = job
        end
        return jobs
    end

    function bridge.getJobs()
        return normalizeJobs(sharedJobs())
    end

    function bridge.jobQueries() return {} end

    function bridge.removeJobQueries(name)
        return {
            { ('UPDATE players SET job = ? WHERE JSON_VALID(job) AND %s = ?'):format(JOB_NAME),
                { jobJson(Config.unemployed.job, Config.unemployed.grade), name } },
        }
    end

    function bridge.migrateQueries(job, moves, grades)
        local queries = {}
        for _, pair in ipairs(moves) do
            local grade = grades[pair.to]
            queries[#queries + 1] = {
                ([[UPDATE players SET job = JSON_SET(job, '$.grade.level', ?, '$.grade.name', ?, '$.payment', ?)
                   WHERE JSON_VALID(job) AND %s = ? AND %s = ?]]):format(JOB_NAME, JOB_LEVEL),
                { pair.to + Bridge.PARK, grade.label, Bridge.frameworkSalary(grade), job, pair.from },
            }
        end
        queries[#queries + 1] = {
            ([[UPDATE players SET job = JSON_SET(job, '$.grade.level', %s - ?)
               WHERE JSON_VALID(job) AND %s = ? AND %s >= ?]]):format(JOB_LEVEL, JOB_NAME, JOB_LEVEL),
            { Bridge.PARK, job, Bridge.PARK },
        }
        return queries
    end

    --- Framework job definition. Unknown fields the server owner added (offDutyPay and so on) are kept.
    local function buildJob(job, existing)
        local definition = existing or { defaultDuty = Config.duty.defaultOnDuty, offDutyPay = false }
        definition.label = job.label
        if job.type ~= '' then definition.type = job.type end
        definition.grades = {}
        for number, grade in pairs(job.grades) do
            definition.grades[tostring(number)] = {
                name = grade.label,
                payment = Bridge.frameworkSalary(grade),
                isboss = grade.bossAccess or nil,
            }
        end
        return definition
    end

    function bridge.publishJob(job)
        local existing = sharedJobs()[job.name]
        local definition = buildJob(job, existing)
        if existing then
            exports['qb-core']:UpdateJob(job.name, definition)
        else
            exports['qb-core']:AddJob(job.name, definition)
        end
    end

    function bridge.unpublishJob(name)
        exports['qb-core']:RemoveJob(name)
    end

    function bridge.getItems()
        local items = {}
        for name, item in pairs(exports['qb-core']:GetCoreObject().Shared.Items or {}) do
            items[item.name or name] = item.label or name
        end
        return items
    end

    AddEventHandler('QBCore:Server:OnJobUpdate', function(src) Bridge.fire('jobChanged', src) end)
    AddEventHandler('QBCore:Server:SetDuty', function(src, state) Bridge.fire('dutyChanged', src, state) end)
    AddEventHandler('QBCore:Server:OnPlayerUnload', function(src) Bridge.fire('unloaded', src) end)

    return bridge
end)
