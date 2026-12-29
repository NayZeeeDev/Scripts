Bridge.define('esx', function()
    local ESX = exports['es_extended']:getSharedObject()
    local bridge = {}

    local function getName(xPlayer)
        if xPlayer.getName then return xPlayer.getName() end
        return xPlayer.name
    end

    function bridge.getPlayer(src)
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer or not xPlayer.job then return nil end
        return {
            source = src,
            id = xPlayer.identifier,
            name = getName(xPlayer),
            job = { name = xPlayer.job.name, grade = tonumber(xPlayer.job.grade) or 0, onDuty = xPlayer.job.onDuty },
        }
    end

    local function accountName(account)
        return account == 'cash' and 'money' or account
    end

    function bridge.getMoney(src, account)
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer then return 0 end
        local data = xPlayer.getAccount(accountName(account))
        return data and data.money or 0
    end

    function bridge.addMoney(src, account, amount, reason)
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer then return false end
        xPlayer.addAccountMoney(accountName(account), amount, reason)
        return true
    end

    function bridge.removeMoney(src, account, amount, reason)
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer then return false end
        local data = xPlayer.getAccount(accountName(account))
        if not data or data.money < amount then return false end
        xPlayer.removeAccountMoney(accountName(account), amount, reason)
        return true
    end

    function bridge.isFrameworkAdmin(src)
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer then return false end
        local group = xPlayer.getGroup()
        for _, allowed in ipairs(Config.admin.groups) do
            if group == allowed then return true end
        end
        return false
    end

    local function rowName(row)
        local name = Utils.trim(('%s %s'):format(row.firstname or '', row.lastname or ''))
        return name ~= '' and name or row.identifier
    end

    function bridge.getRoster(job)
        local list = {}
        for _, row in ipairs(DB.query('SELECT identifier, firstname, lastname, job_grade FROM users WHERE job = ?', { job })) do
            list[#list + 1] = { id = row.identifier, name = rowName(row), grade = tonumber(row.job_grade) or 0 }
        end
        return list
    end

    function bridge.findCharacter(id)
        local row = DB.single('SELECT identifier, firstname, lastname, job, job_grade FROM users WHERE identifier = ?', { id })
        if not row then return nil end
        return { id = row.identifier, name = rowName(row), job = row.job, grade = tonumber(row.job_grade) or 0 }
    end

    function bridge.setJob(id, src, job, grade)
        if src then
            local xPlayer = ESX.GetPlayerFromId(src)
            if not xPlayer then return false end
            xPlayer.setJob(job, grade)
        end
        -- written straight away for online players too, so a crash before the next framework save cannot undo it
        DB.update('UPDATE users SET job = ?, job_grade = ? WHERE identifier = ?', { job, grade, id })
        return true
    end

    function bridge.dismiss(id, src, job)
        local character = src and bridge.getPlayer(src) or nil
        local current = character and character.job.name
        if not character then
            local row = bridge.findCharacter(id)
            current = row and row.job
        end
        if current ~= job then return true end
        return bridge.setJob(id, src, Config.unemployed.job, Config.unemployed.grade)
    end

    function bridge.setDuty(src, state)
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer or xPlayer.job.onDuty == nil or xPlayer.job.onDuty == state then return end
        xPlayer.setJob(xPlayer.job.name, xPlayer.job.grade, state)
    end

    function bridge.getJobs()
        local jobs = {}
        for _, row in ipairs(DB.query('SELECT name, label FROM jobs')) do
            jobs[row.name] = { label = row.label, type = '', grades = {} }
        end
        for _, row in ipairs(DB.query('SELECT job_name, grade, name, label, salary FROM job_grades')) do
            local job = jobs[row.job_name]
            if job then
                job.grades[tonumber(row.grade)] = {
                    key = row.name, label = row.label, salary = tonumber(row.salary) or 0, isBoss = row.name == 'boss',
                }
            end
        end
        return jobs
    end

    function bridge.jobQueries(job)
        local queries = {
            { 'INSERT INTO jobs (name, label) VALUES (?, ?) ON DUPLICATE KEY UPDATE label = VALUES(label)', { job.name, job.label } },
        }
        local numbers = {}
        for number, grade in pairs(job.grades) do
            numbers[#numbers + 1] = number
            local salary = Bridge.frameworkSalary(grade)
            queries[#queries + 1] = {
                'UPDATE job_grades SET name = ?, label = ?, salary = ? WHERE job_name = ? AND grade = ?',
                { grade.key, grade.label, salary, job.name, number },
            }
            queries[#queries + 1] = {
                [[INSERT INTO job_grades (job_name, grade, name, label, salary, skin_male, skin_female)
                  SELECT ?, ?, ?, ?, ?, '{}', '{}' FROM DUAL
                  WHERE NOT EXISTS (SELECT 1 FROM job_grades WHERE job_name = ? AND grade = ?)]],
                { job.name, number, grade.key, grade.label, salary, job.name, number },
            }
        end
        if #numbers == 0 then return queries end
        local values = { job.name }
        for _, number in ipairs(numbers) do values[#values + 1] = number end
        queries[#queries + 1] = {
            'DELETE FROM job_grades WHERE job_name = ? AND grade NOT IN ' .. DB.placeholders(#numbers), values,
        }
        return queries
    end

    function bridge.removeJobQueries(name)
        return {
            { 'UPDATE users SET job = ?, job_grade = ? WHERE job = ?', { Config.unemployed.job, Config.unemployed.grade, name } },
            { 'DELETE FROM job_grades WHERE job_name = ?', { name } },
            { 'DELETE FROM jobs WHERE name = ?', { name } },
        }
    end

    function bridge.migrateQueries(job, moves)
        local queries = {}
        for _, pair in ipairs(moves) do
            queries[#queries + 1] = { 'UPDATE users SET job_grade = ? WHERE job = ? AND job_grade = ?', { pair.to + Bridge.PARK, job, pair.from } }
            if not pair.merge then
                queries[#queries + 1] = { 'UPDATE job_grades SET grade = ? WHERE job_name = ? AND grade = ?', { pair.to + Bridge.PARK, job, pair.from } }
            end
        end
        queries[#queries + 1] = { 'UPDATE users SET job_grade = job_grade - ? WHERE job = ? AND job_grade >= ?', { Bridge.PARK, job, Bridge.PARK } }
        queries[#queries + 1] = { 'UPDATE job_grades SET grade = grade - ? WHERE job_name = ? AND grade >= ?', { Bridge.PARK, job, Bridge.PARK } }
        return queries
    end

    local function refresh()
        if ESX.RefreshJobs then ESX.RefreshJobs() end
    end

    bridge.publishJob = refresh
    bridge.unpublishJob = refresh

    function bridge.getItems()
        local items = {}
        local ok, rows = pcall(DB.query, 'SELECT name, label FROM items')
        if not ok then return items end
        for _, row in ipairs(rows) do items[row.name] = row.label end
        return items
    end

    AddEventHandler('esx:setJob', function(src) Bridge.fire('jobChanged', src) end)
    AddEventHandler('esx:playerLogout', function(src) Bridge.fire('unloaded', src) end)

    return bridge
end)
