-- Characters who may be offline, all the jobs somebody holds, and removing jobs and grades (server)
-- who = a source (number) or an identifier (text), see the README.
local function esx() return Core.Framework == 'esx' end
local function qbox() return Core.Framework == 'qbox' end
local function ready() return Core.Framework ~= 'none' and not Core.Alone end
local function rows(sql, params) return MySQL.query.await(sql, params) or {} end
local function update(sql, params) return MySQL.update.await(sql, params) or 0 end
local NONE = 'unemployed'

local JOB_NAME = "JSON_UNQUOTE(JSON_EXTRACT(job, '$.name'))"
local ESX_ROW = 'SELECT identifier, firstname, lastname, dateofbirth, sex, job, job_grade FROM users WHERE '
local QB_ROW = 'SELECT citizenid, charinfo, job, gang FROM players WHERE '

-- a job in the shape of GetJob, from what the framework knows about it
local function jobOf(name, grade, jobs)
    if type(name) ~= 'string' then return nil end
    local j = (jobs or API.GetJobs())[name]
    grade = math.floor(tonumber(grade) or 0)
    local g = j and j.grades[grade] or {}
    return { name = name, label = j and j.label or name, grade = grade, gradeLabel = g.label or '', gradeName = g.name or tostring(grade),
        isBoss = g.isBoss == true, onDuty = false, dutyKnown = false }
end

local function sex(v)
    v = tostring(v or ''):lower()
    if v == 'm' or v == '0' or v == 'male' then return 'male' end
    if v == 'f' or v == '1' or v == 'female' then return 'female' end
end

local function fromRow(r, jobs)
    if esx() then
        return { identifier = r.identifier, name = Core.Trim((r.firstname or '') .. ' ' .. (r.lastname or '')), firstname = r.firstname, lastname = r.lastname,
            dob = r.dateofbirth, gender = sex(r.sex), job = jobOf(r.job, r.job_grade, jobs), online = false }
    end
    local c, j, g = Core.Json(r.charinfo), Core.Job(Core.Json(r.job)), Core.Job(Core.Json(r.gang))
    if j then      -- names as they are now, not as they were when it was saved
        local known = (jobs or API.GetJobs())[j.name]
        if known then j = jobOf(j.name, j.grade, jobs) end
        j.onDuty = false
    end
    return { identifier = r.citizenid, name = Core.Trim((c.firstname or '') .. ' ' .. (c.lastname or '')), firstname = c.firstname, lastname = c.lastname,
        dob = c.birthdate, gender = sex(c.gender), phone = c.phone and tostring(c.phone) or nil, job = j, gang = g, online = false }
end

local function saved(id)
    if not ready() then return nil end
    return rows((esx() and ESX_ROW .. 'identifier' or QB_ROW .. 'citizenid') .. ' = ? LIMIT 1', { id })[1]
end

local function character(who)
    local id, src = who, nil
    if type(who) == 'string' then src = API.GetSource(who) else src = Core.Src(who) end
    if src then
        local p = API.GetPlayer(src)
        if p then p.online = true end
        return p
    end
    local r = type(id) == 'string' and id ~= '' and saved(id)
    return r and fromRow(r) or nil
end
-- the shape of GetPlayer plus online. source is only there when they are online.
Core.Expose('GetCharacter', character)

-- part of a name, a whole identifier, or a whole phone number (QBCore, Qbox)
Core.Expose('SearchCharacters', function(query, limit)
    query = Core.Trim(query)
    if query == '' or not ready() then return {} end
    limit = math.max(1, math.min(100, math.floor(tonumber(limit) or 20)))
    local like, list = '%' .. query:gsub('[%%_\\]', '\\%0') .. '%', nil
    if esx() then
        list = rows(ESX_ROW .. "CONCAT(COALESCE(firstname, ''), ' ', COALESCE(lastname, '')) LIKE ? OR identifier = ? ORDER BY lastname LIMIT ?", { like, query, limit })
    else
        list = rows(QB_ROW .. [[LOWER(CONCAT(COALESCE(JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.firstname')), ''), ' ', COALESCE(JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.lastname')), ''))) LIKE LOWER(?)
            OR citizenid = ? OR JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.phone')) = ? LIMIT ?]], { like, query, query, limit })
    end
    local out, jobs = {}, API.GetJobs()
    for i, r in ipairs(list) do
        out[i] = fromRow(r, jobs)
        local src = API.GetSource(out[i].identifier)
        if src then
            out[i].online, out[i].source = true, src
            out[i].job = API.GetJob(src) or out[i].job
        end
    end
    return out
end)

-- ═══════════════════════════════════════════════════════════
--  SEVERAL JOBS   Qbox has them itself, others with a multijob script
--    jobs(id, src) → { [job] = grade }     members(job) → { [identifier] = grade }     set(id, job, grade)     remove(id, job)
-- ═══════════════════════════════════════════════════════════
local M = Adapters.multijob

-- reads a multijob script that only tells what one player holds
local function reader(res, method, bySource)
    return {
        jobs = function(id, src)
            local arg = id
            if bySource then arg = src end
            if not arg then return nil end
            local out = {}
            for key, r in pairs(exports[res][method](nil, arg) or {}) do
                if type(r) == 'table' then
                    local name = r.job or r.name or r.job_name
                    if name then out[name] = tonumber(r.grade or r.job_grade) or 0 end
                elseif type(key) == 'string' then out[key] = tonumber(r) or 0 end
            end
            return out
        end
    }
end
M['nayzeee-multijob'] = reader('nayzeee-multijob', 'GetPlayerJobs', true)
M['esx_multijob'] = reader('esx_multijob', 'GetPlayerJobs')
M['qb-multijob'] = reader('qb-multijob', 'GetPlayerJobs', true)

local function path(job) return '$."' .. job .. '"' end
M['ps-multijob'] = {
    jobs = function(id)
        local r = rows('SELECT jobdata FROM multijobs WHERE citizenid = ? LIMIT 1', { id })[1]
        return r and Core.Json(r.jobdata) or {}
    end,
    members = function(job)
        local out = {}
        for _, r in ipairs(rows('SELECT citizenid, JSON_UNQUOTE(JSON_EXTRACT(jobdata, ?)) AS grade FROM multijobs WHERE JSON_VALID(jobdata) AND JSON_EXTRACT(jobdata, ?) IS NOT NULL', { path(job), path(job) })) do
            out[r.citizenid] = tonumber(r.grade) or 0
        end
        return out
    end,
    set = function(id, job, grade) exports['ps-multijob']:AddJob(id, job, grade) return true end,
    -- not its own RemoveJob: that one makes somebody unemployed who is working in another job
    remove = function(id, job) update('UPDATE multijobs SET jobdata = JSON_REMOVE(jobdata, ?) WHERE citizenid = ? AND JSON_VALID(jobdata)', { path(job), id }) return true end
}

-- { [job] = grade } without the active one being special. nil when somebody has one job only
local function held(id, src)
    if qbox() then
        local p = src and Core.RawPlayer(src)
        if p and p.PlayerData and p.PlayerData.jobs then return p.PlayerData.jobs end
        local out = {}
        for _, r in ipairs(rows("SELECT `group` AS name, grade FROM player_groups WHERE citizenid = ? AND type = 'job'", { id })) do out[r.name] = tonumber(r.grade) or 0 end
        return out
    end
    local name, a = Core.Pick('multijob')
    if not a or not a.jobs then return nil end
    local ok, list = Core.Try(name .. ' jobs', a.jobs, id, src)
    return ok and list or nil
end

-- every job somebody holds, the active one first: { { name, label, grade, ..., active } }
Core.Expose('GetAllJobs', function(who)
    local c = character(who)
    if not c then return {} end
    local out, jobs = {}, API.GetJobs()
    if c.job then c.job.active = true out[1] = c.job end
    for name, grade in pairs(held(c.identifier, c.source) or {}) do
        if (not c.job or name ~= c.job.name) and jobs[name] then
            local j = jobOf(name, grade, jobs)
            j.active = false
            out[#out + 1] = j
        end
    end
    table.sort(out, function(a, b) if a.active ~= b.active then return a.active end return a.name < b.name end)
    return out
end)

-- everyone with this job, online or not, also when they are working in another one: { { identifier, name, grade, gradeLabel, isBoss, active, online, source } }
Core.Expose('GetEmployees', function(job)
    local out, seen, jobs = {}, {}, API.GetJobs()
    if type(job) ~= 'string' or not ready() then return out end
    local function add(id, name, grade, active, src)
        if seen[id] then return end
        seen[id] = true
        local j = jobOf(job, grade, jobs)
        out[#out + 1] = { identifier = id, name = name, grade = j.grade, gradeLabel = j.gradeLabel, isBoss = j.isBoss, active = active, online = src ~= nil, source = src }
    end
    local here = {}      -- who is online: what the database says about them can be old
    for _, p in ipairs(API.GetPlayers()) do
        here[p.identifier] = p
        if p.job and p.job.name == job then add(p.identifier, p.name, p.job.grade, true, p.source)
        elseif qbox() then
            local grade = (held(p.identifier, p.source) or {})[job]
            if grade then add(p.identifier, p.name, grade, false, p.source) end
        end
    end
    local found
    if esx() then found = rows(ESX_ROW .. 'job = ?', { job })
    else found = rows(QB_ROW .. 'JSON_VALID(job) AND ' .. JOB_NAME .. ' = ?', { job }) end
    for _, r in ipairs(found) do
        local c = fromRow(r, jobs)
        if not here[c.identifier] then add(c.identifier, c.name, c.job.grade, true) end
    end
    local others = {}
    if qbox() then
        for _, r in ipairs(rows("SELECT citizenid, grade FROM player_groups WHERE type = 'job' AND `group` = ?", { job })) do
            if not here[r.citizenid] then others[r.citizenid] = r.grade end
        end
    else
        local name, a = Core.Pick('multijob')
        if a and a.members then
            local ok, list = Core.Try(name .. ' members', a.members, job)
            others = ok and list or others
        end
    end
    for id, grade in pairs(others) do
        if not seen[id] then
            local p = here[id]
            local r = not p and saved(id)
            if p then add(id, p.name, grade, false, p.source) elseif r then add(id, fromRow(r, jobs).name, grade, false) end
        end
    end
    table.sort(out, function(a, b) if a.grade ~= b.grade then return a.grade > b.grade end return a.name < b.name end)
    return out
end)

-- ═══════════════════════════════════════════════════════════
--  GIVING AND TAKING JOBS
-- ═══════════════════════════════════════════════════════════
local function gradeOf(name, grade)      -- the number, or nil when the job has no such grade
    local j = type(name) == 'string' and API.GetJobs()[name]
    grade = math.floor(tonumber(grade) or 0)
    return j and j.grades[grade] and grade or nil
end

-- the job of a QBCore player the way it is saved
local function qbJob(name, grade)
    local j = Core.RawJob(name) or {}
    local g = (j.grades or {})[tostring(grade)] or (j.grades or {})[grade] or {}
    return json.encode({ name = name, label = j.label or name, type = j.type or 'none', onduty = j.defaultDuty == true, isboss = g.isboss == true, payment = g.payment or 0,
        grade = { name = g.name or 'No Grades', level = grade } })
end

local function setSaved(id, name, grade)
    grade = gradeOf(name, grade)
    if not grade then return false end
    if esx() then
        update('UPDATE users SET job = ?, job_grade = ? WHERE identifier = ?', { name, grade, id })
        return true
    end
    if qbox() then
        local ok, done = Core.Try('set job', function() return exports.qbx_core:SetJob(id, name, grade) end)
        return ok and done ~= false
    end
    update('UPDATE players SET job = ? WHERE citizenid = ?', { qbJob(name, grade), id })
    local multi, a = Core.Pick('multijob')      -- it only hears about people who are online
    if a and a.set and name ~= NONE then Core.Try(multi .. ' set', a.set, id, name, grade) end
    return true
end

-- true when they have the job now. Works offline with an identifier.
Core.Expose('SetJob', function(who, name, grade)
    if type(who) ~= 'string' then return Core.SetJob(who, name, grade) end
    local src = API.GetSource(who)
    if src then return Core.SetJob(src, name, grade) end
    if saved(who) then return setSaved(who, name, grade) end
    return tonumber(who) ~= nil and Core.SetJob(who, name, grade)      -- a source that was written as text
end)

local function hire(id, src, name, grade) if src then return Core.SetJob(src, name, grade) end return setSaved(id, name, grade) end

-- Gives a job, or changes the grade, and leaves the job they are working in alone.
-- Where somebody can only have one job it works when they have none, or when it is that one.
Core.Expose('AddToJob', function(who, name, grade)
    local c = character(who)
    grade = c and gradeOf(name, grade)
    if not grade or name == NONE then return false end
    if qbox() then
        local ok, done = Core.Try('add to job', function() return exports.qbx_core:AddPlayerToJob(c.identifier, name, grade) end)
        return ok and done ~= false
    end
    local active = c.job and c.job.name
    if active == name or not active or active == NONE then return hire(c.identifier, c.source, name, grade) end
    local multi, a = Core.Pick('multijob')
    if not a or not a.set then return false end
    local ok, done = Core.Try(multi .. ' set', a.set, c.identifier, name, grade)
    return ok and done ~= false
end)

-- Takes one job away. Unemployed when it was the active one. true when they do not have it afterwards.
Core.Expose('RemoveFromJob', function(who, name)
    local c = character(who)
    if not c or type(name) ~= 'string' or name == NONE or not name:match('^[%w_%-]+$') then return false end
    if qbox() then
        local ok, done = Core.Try('remove from job', function() return exports.qbx_core:RemovePlayerFromJob(c.identifier, name) end)
        return ok and done ~= false
    end
    local multi, a = Core.Pick('multijob')
    if a and a.remove then Core.Try(multi .. ' remove', a.remove, c.identifier, name)
    elseif a and (held(c.identifier, c.source) or {})[name] and (not c.job or c.job.name ~= name) then return false end      -- that script cannot be told
    if not c.job or c.job.name ~= name then return true end
    return hire(c.identifier, c.source, NONE, 0)
end)

-- ═══════════════════════════════════════════════════════════
--  REMOVING JOBS AND GRADES   Money in the job account is not touched.
-- ═══════════════════════════════════════════════════════════
local function run(queries)
    local list = {}
    for i, q in ipairs(queries) do list[i] = { query = q[1], values = q[2] } end
    return #list == 0 or MySQL.transaction.await(list) == true
end
local function usable(name)
    if not ready() or type(name) ~= 'string' or name == NONE or not name:match('^[%w_%-]+$') then return nil end
    if Core.Started('jobs_creator') then return nil end      -- it is the owner of its jobs
    return API.GetJobs()[name]
end

-- Everyone who has it becomes unemployed.
-- QBCore and Qbox read their job files again when the server starts: a job in there comes back.
Core.Expose('DeleteJob', function(name)
    if not usable(name) then return false end
    for _, p in ipairs(API.GetPlayers()) do
        if qbox() then
            if p.job and p.job.name == name or (held(p.identifier, p.source) or {})[name] then Core.Try('remove from job', function() exports.qbx_core:RemovePlayerFromJob(p.identifier, name) end) end
        elseif p.job and p.job.name == name then Core.SetJob(p.source, NONE, 0) end
    end
    if esx() then
        if not run({
            { 'UPDATE users SET job = ?, job_grade = 0 WHERE job = ?', { NONE, name } },
            { 'DELETE FROM job_grades WHERE job_name = ?', { name } },
            { 'DELETE FROM jobs WHERE name = ?', { name } }
        }) then return false end
        Core.RefreshEsxJobs()
        return true
    end
    local queries = { { 'UPDATE players SET job = ? WHERE JSON_VALID(job) AND ' .. JOB_NAME .. ' = ?', { qbJob(NONE, 0), name } } }
    if qbox() then queries[2] = { "DELETE FROM player_groups WHERE type = 'job' AND `group` = ?", { name } }
    elseif Core.Pick('multijob') == 'ps-multijob' then
        queries[2] = { 'UPDATE multijobs SET jobdata = JSON_REMOVE(jobdata, ?) WHERE JSON_VALID(jobdata) AND JSON_EXTRACT(jobdata, ?) IS NOT NULL', { path(name), path(name) } }
    end
    if not run(queries) then return false end
    return Core.DropJob(name) ~= false
end)

-- UPDATE ... SET grade = CASE grade WHEN old THEN new ... END
local function case(column, moves)
    local sql, values = { 'CASE ' .. column }, {}
    for old, new in pairs(moves) do
        sql[#sql + 1] = 'WHEN ? THEN ?'
        values[#values + 1] = old
        values[#values + 1] = new
    end
    sql[#sql + 1] = 'ELSE ' .. column .. ' END'
    return table.concat(sql, ' '), values
end
local function with(values, ...)
    for _, v in ipairs({ ... }) do values[#values + 1] = v end
    return values
end

-- moves = { [3] = 4, [2] = false }: grade 3 gets the number 4, grade 2 goes away. Who had it gets the next lower grade that
-- is left (or the lowest). Everyone moves along, online or not. false when two grades would get the same number.
Core.Expose('ChangeGrades', function(name, moves)
    local job = usable(name)
    if not job or type(moves) ~= 'table' then return false end
    local want = {}
    for old, new in pairs(moves) do
        old = tonumber(old)
        if new ~= false then new = tonumber(new) if not new or new < 0 or new > 999 or new % 1 ~= 0 then return false end end
        if not old or not job.grades[old] then return false end
        want[old] = new
    end
    local olds, stays, taken = {}, {}, {}      -- stays: [old] = new number
    for old in pairs(job.grades) do olds[#olds + 1] = old end
    table.sort(olds)
    for _, old in ipairs(olds) do
        local new = want[old]
        if new == nil then new = old end
        if new ~= false then
            if taken[new] then return false end
            taken[new], stays[old] = true, math.floor(new)
        end
    end
    if not next(stays) then return false end
    local people, last = {}, nil      -- people: [old] = new, only what changes
    for _, old in ipairs(olds) do last = last or stays[old] end      -- the lowest one that is left
    for _, old in ipairs(olds) do
        last = stays[old] or last
        if last ~= old then people[old] = last end
    end
    if not next(people) then return true end

    local online = {}
    for _, p in ipairs(API.GetPlayers()) do
        local grade = p.job and p.job.name == name and p.job.grade or qbox() and (held(p.identifier, p.source) or {})[name]
        if grade and people[grade] then online[#online + 1] = { p.source, p.identifier, people[grade] } end
    end
    local queries = {}
    local function add(sql, values) queries[#queries + 1] = { sql, values } end
    if esx() then
        for _, old in ipairs(olds) do if not stays[old] then add('DELETE FROM job_grades WHERE job_name = ? AND grade = ?', { name, old }) end end
        local parked = {}      -- first out of the way: 1 to 2 while 2 is still there
        for old, new in pairs(stays) do if old ~= new then parked[old] = new + 10000 end end
        if next(parked) then
            local c, v = case('grade', parked)
            add('UPDATE job_grades SET grade = ' .. c .. ' WHERE job_name = ?', with(v, name))
            add('UPDATE job_grades SET grade = grade - 10000 WHERE job_name = ? AND grade >= 10000', { name })
        end
        local c, v = case('job_grade', people)
        add('UPDATE users SET job_grade = ' .. c .. ' WHERE job = ?', with(v, name))
        if not run(queries) then return false end
        Core.RefreshEsxJobs()
    else
        local raw = Core.RawJob(name)
        local grades = {}
        for key, g in pairs(raw.grades) do
            local new = stays[tonumber(key)]
            if new then grades[qbox() and new or tostring(new)] = g end
        end
        raw.grades = grades
        if Core.PublishJob(name, raw, true) == false then return false end
        for _, r in ipairs(rows('SELECT citizenid, job FROM players WHERE JSON_VALID(job) AND ' .. JOB_NAME .. ' = ?', { name })) do
            local j = Core.Json(r.job)
            local new = people[tonumber(type(j.grade) == 'table' and j.grade.level) or 0]
            if new then
                local g = grades[new] or grades[tostring(new)] or {}
                j.grade, j.payment, j.isboss = { name = g.name or 'No Grades', level = new }, g.payment or 0, g.isboss == true
                add('UPDATE players SET job = ? WHERE citizenid = ?', { json.encode(j), r.citizenid })
            end
        end
        if qbox() then
            local c, v = case('grade', people)
            add('UPDATE player_groups SET grade = ' .. c .. " WHERE type = 'job' AND `group` = ?", with(v, name))
        elseif Core.Pick('multijob') == 'ps-multijob' then
            for id, grade in pairs(M['ps-multijob'].members(name)) do
                if people[grade] then add('UPDATE multijobs SET jobdata = JSON_SET(jobdata, ?, ?) WHERE citizenid = ?', { path(name), people[grade], id }) end
            end
        end
        if not run(queries) then return false end
    end
    for _, p in ipairs(online) do
        if qbox() then Core.Try('change grade', function() exports.qbx_core:AddPlayerToJob(p[2], name, p[3]) end)
        else Core.SetJob(p[1], name, p[3]) end
    end
    return true
end)

-- ═══════════════════════════════════════════════════════════
--  BANK MONEY OF SOMEBODY WHO MAY BE OFFLINE
-- ═══════════════════════════════════════════════════════════
local function bankRow()      -- table, column with the money, column with the identifier
    if esx() then return 'users', 'accounts', 'identifier' end
    return 'players', 'money', 'citizenid'
end

-- nil when nobody has this identifier
Core.Expose('GetBankMoney', function(who)
    local id, src = Core.Who(who)
    if src then return API.GetMoney(src, 'bank') end
    if type(who) ~= 'string' or not id or not ready() then return nil end
    local t, col, key = bankRow()
    local r = rows(('SELECT %s AS data FROM %s WHERE %s = ? LIMIT 1'):format(col, t, key), { id })[1]
    return r and (tonumber(Core.Json(r.data).bank) or 0) or nil
end)

local function move(who, amount, reason, cents, sign)
    local id, src = Core.Who(who)
    if src then
        if sign > 0 then return API.AddMoney(src, 'bank', amount, reason, cents) end
        return API.RemoveMoney(src, 'bank', amount, reason, cents)
    end
    amount = Core.Money(amount, cents)
    if type(who) ~= 'string' or not id or not amount or not ready() then return false end
    local t, col, key = bankRow()
    local now = ("CAST(COALESCE(JSON_UNQUOTE(JSON_EXTRACT(%s, '$.bank')), '0') AS DECIMAL(20, 2))"):format(col)
    -- one query, so two payments at the same time cannot overwrite each other
    -- written as 5010 and not as 5010.00: Lua would show that as 5010.0
    local new = "TRIM(TRAILING '.' FROM TRIM(TRAILING '0' FROM CAST(CAST(" .. now .. " + ? AS DECIMAL(20, 2)) AS CHAR)))"
    local sql = ("UPDATE %s SET %s = JSON_MERGE_PATCH(%s, CONCAT('{\"bank\":', %s, '}')) WHERE %s = ? AND JSON_VALID(%s)"):format(t, col, col, new, key, col)
    if sign > 0 then return update(sql, { amount, id }) > 0 end
    return update(sql .. ' AND ' .. now .. ' >= ?', { -amount, id, amount }) > 0
end
-- false when there is no such character, or not enough money
Core.ExposeFor('AddBankMoney', function(who, amount, reason, cents) return move(who, amount, reason, cents, 1) end)
Core.ExposeFor('RemoveBankMoney', function(who, amount, reason, cents) return move(who, amount, reason, cents, -1) end)

-- ═══════════════════════════════════════════════════════════
--  LICENCES   { drive = true, weapon = true }. The names are those of the server: 'drive' on ESX (user_licenses), 'driver' on QBCore and Qbox.
-- ═══════════════════════════════════════════════════════════
local function hasTable(name) return #rows('SELECT TABLE_NAME FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?', { name }) > 0 end

Core.Expose('GetLicences', function(who)
    local id, src = Core.Who(who)
    local out = {}
    if not id or not ready() then return out end
    if esx() then
        if not hasTable('user_licenses') then return out end
        for _, r in ipairs(rows('SELECT type FROM user_licenses WHERE owner = ?', { id })) do out[r.type] = true end
        return out
    end
    local list
    if src then list = API.GetMetadata(src, 'licences')
    else
        local r = rows('SELECT metadata FROM players WHERE citizenid = ? LIMIT 1', { id })[1]
        list = r and Core.Json(r.metadata).licences
    end
    for kind, on in pairs(type(list) == 'table' and list or {}) do if on == true then out[kind] = true end end
    return out
end)

Core.Expose('SetLicence', function(who, kind, on)
    local id, src = Core.Who(who)
    if not id or type(kind) ~= 'string' or kind == '' or not ready() then return false end
    if esx() then
        if not hasTable('user_licenses') or not src and not saved(id) then return false end
        update('DELETE FROM user_licenses WHERE owner = ? AND type = ?', { id, kind })
        if on then MySQL.insert.await('INSERT INTO user_licenses (type, owner) VALUES (?, ?)', { kind, id }) end
        return true
    end
    if src then
        local list = API.GetMetadata(src, 'licences') or {}
        list[kind] = on == true
        return API.SetMetadata(src, 'licences', list)
    end
    local r = rows('SELECT metadata FROM players WHERE citizenid = ? LIMIT 1', { id })[1]
    if not r then return false end
    local meta = Core.Json(r.metadata)
    meta.licences = type(meta.licences) == 'table' and meta.licences or {}
    meta.licences[kind] = on == true
    return update('UPDATE players SET metadata = ? WHERE citizenid = ?', { json.encode(meta), id }) > 0
end)
