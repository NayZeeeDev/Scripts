Bridge.define('qbx', function()
    local core = exports.qbx_core
    local bridge = {}

    local function fullName(charinfo, fallback)
        local info = Utils.decode(charinfo, {})
        local name = Utils.trim(('%s %s'):format(info.firstname or '', info.lastname or ''))
        return name ~= '' and name or fallback
    end

    function bridge.getPlayer(src)
        local player = core:GetPlayer(src)
        if not player or not player.PlayerData or not player.PlayerData.job then return nil end
        local data = player.PlayerData
        return {
            source = src,
            id = data.citizenid,
            name = fullName(data.charinfo, data.citizenid),
            job = { name = data.job.name, grade = tonumber(data.job.grade and data.job.grade.level) or 0, onDuty = data.job.onduty == true },
        }
    end

    function bridge.getMoney(src, account) return tonumber(core:GetMoney(src, account)) or 0 end
    function bridge.addMoney(src, account, amount, reason) return core:AddMoney(src, account, amount, reason) ~= false end

    function bridge.removeMoney(src, account, amount, reason)
        if bridge.getMoney(src, account) < amount then return false end
        return core:RemoveMoney(src, account, amount, reason) ~= false
    end

    function bridge.isFrameworkAdmin(src)
        for _, group in ipairs(Config.admin.groups) do
            if IsPlayerAceAllowed(src, group) then return true end
        end
        return false
    end

    -- player_groups holds every job a character has, not only the active one
    function bridge.getRoster(job)
        local list = {}
        local rows = DB.query([[SELECT g.citizenid, g.grade, p.charinfo FROM player_groups g
            JOIN players p ON p.citizenid = g.citizenid WHERE g.type = 'job' AND g.`group` = ?]], { job })
        for _, row in ipairs(rows) do
            list[#list + 1] = { id = row.citizenid, name = fullName(row.charinfo, row.citizenid), grade = tonumber(row.grade) or 0 }
        end
        return list
    end
    bridge.hasMultipleJobs = true

    function bridge.findCharacter(id)
        local row = DB.single('SELECT citizenid, charinfo, job FROM players WHERE citizenid = ?', { id })
        if not row then return nil end
        local job = Utils.decode(row.job, {})
        return {
            id = row.citizenid, name = fullName(row.charinfo, row.citizenid),
            job = job.name, grade = tonumber(job.grade and job.grade.level) or 0,
        }
    end

    function bridge.setJob(id, src, job, grade)
        local current = src and bridge.getPlayer(src) or nil
        local activeJob = current and current.job.name
        if not current then
            local character = bridge.findCharacter(id)
            activeJob = character and character.job
        end
        local hasThisJob = activeJob ~= job and DB.scalar(
            "SELECT 1 FROM player_groups WHERE citizenid = ? AND type = 'job' AND `group` = ?", { id, job }) ~= nil
        -- a rank change on a second job must not switch the player's active job
        if hasThisJob then return core:AddPlayerToJob(id, job, grade) ~= false end
        return core:SetJob(src or id, job, grade) ~= false
    end

    function bridge.dismiss(id, _, job)
        return core:RemovePlayerFromJob(id, job) ~= false
    end

    function bridge.setDuty(src, state)
        local player = bridge.getPlayer(src)
        if not player or player.job.onDuty == state then return end
        core:SetJobDuty(src, state)
    end

    local function normalize(raw)
        local jobs = {}
        for name, data in pairs(raw or {}) do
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

    function bridge.getJobs() return normalize(core:GetJobs()) end

    function bridge.jobQueries() return {} end

    local function unemployedJson()
        local shared = (core:GetJobs() or {})[Config.unemployed.job] or {}
        local grade = shared.grades and (shared.grades[Config.unemployed.grade] or shared.grades[tostring(Config.unemployed.grade)]) or {}
        return json.encode({
            name = Config.unemployed.job, label = shared.label or 'Civilian', type = shared.type or 'none',
            onduty = shared.defaultDuty == true, isboss = false, payment = grade.payment or 0,
            grade = { name = grade.name or 'Freelancer', level = Config.unemployed.grade },
        })
    end

    function bridge.removeJobQueries(name)
        return {
            { [[UPDATE players SET job = ? WHERE JSON_VALID(job) AND JSON_UNQUOTE(JSON_EXTRACT(job, '$.name')) = ?]], { unemployedJson(), name } },
            { "DELETE FROM player_groups WHERE type = 'job' AND `group` = ?", { name } },
        }
    end

    function bridge.migrateQueries(job, moves, grades)
        local level = "CAST(JSON_UNQUOTE(JSON_EXTRACT(job, '$.grade.level')) AS SIGNED)"
        local queries = {}
        for _, pair in ipairs(moves) do
            local grade = grades[pair.to]
            queries[#queries + 1] = {
                "UPDATE player_groups SET grade = ? WHERE type = 'job' AND `group` = ? AND grade = ?",
                { pair.to + Bridge.PARK, job, pair.from },
            }
            queries[#queries + 1] = {
                ([[UPDATE players SET job = JSON_SET(job, '$.grade.level', ?, '$.grade.name', ?, '$.payment', ?)
                   WHERE JSON_VALID(job) AND JSON_UNQUOTE(JSON_EXTRACT(job, '$.name')) = ? AND %s = ?]]):format(level),
                { pair.to + Bridge.PARK, grade.label, Bridge.frameworkSalary(grade), job, pair.from },
            }
        end
        queries[#queries + 1] = {
            "UPDATE player_groups SET grade = grade - ? WHERE type = 'job' AND `group` = ? AND grade >= ?",
            { Bridge.PARK, job, Bridge.PARK },
        }
        queries[#queries + 1] = {
            ([[UPDATE players SET job = JSON_SET(job, '$.grade.level', %s - ?)
               WHERE JSON_VALID(job) AND JSON_UNQUOTE(JSON_EXTRACT(job, '$.name')) = ? AND %s >= ?]]):format(level, level),
            { Bridge.PARK, job, Bridge.PARK },
        }
        return queries
    end

    function bridge.publishJob(job)
        local definition = (core:GetJobs() or {})[job.name] or { defaultDuty = Config.duty.defaultOnDuty, offDutyPay = false }
        definition.label = job.label
        if job.type ~= '' then definition.type = job.type end
        definition.grades = {}
        for number, grade in pairs(job.grades) do
            definition.grades[number] = {
                name = grade.label, payment = Bridge.frameworkSalary(grade), isboss = grade.bossAccess or nil,
            }
        end
        core:CreateJobs({ [job.name] = definition })
    end

    function bridge.unpublishJob(name) core:RemoveJob(name) end

    function bridge.getItems() return {} end -- Qbox always runs ox_inventory, which has its own list

    AddEventHandler('QBCore:Server:OnJobUpdate', function(src) Bridge.fire('jobChanged', src) end)
    AddEventHandler('QBCore:Server:SetDuty', function(src, state) Bridge.fire('dutyChanged', src, state) end)
    AddEventHandler('QBCore:Server:OnPlayerUnload', function(src) Bridge.fire('unloaded', src) end)

    return bridge
end)
