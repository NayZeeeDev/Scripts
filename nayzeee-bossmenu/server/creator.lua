Jobs = {}

local KINDS = { boss = true, stash = true, wardrobe = true, duty = true }
local MODES = { target = true, marker = true, npc = true, prop = true }
local KIND_LABELS = { boss = 'Boss menu', stash = 'Company stash', wardrobe = 'Wardrobe', duty = 'Clock in / out' }

--[[ Validation ------------------------------------------------------------]]

local function cleanAccent(raw)
    local triplet = Config.hexToTriplet(raw)
    if not triplet then return nil end
    local red, green, blue = triplet:match('(%d+) (%d+) (%d+)')
    return ('#%02x%02x%02x'):format(tonumber(red), tonumber(green), tonumber(blue))
end

--- Only plain https image links. Returns '' for "no logo" and nil for a link that is not allowed.
local function cleanLogo(raw)
    if raw == nil or raw == '' then return '' end
    if type(raw) ~= 'string' or #raw > 300 then return nil end
    local host = raw:match('^https://([%w%.%-]+)[/:]')
    if not host or raw:find('[%s"\'<>\\`%(%)]') then return nil end
    if #Config.logoHosts == 0 then return raw end
    for _, allowed in ipairs(Config.logoHosts) do
        if host:lower() == allowed:lower() then return raw end
    end
    return nil
end

--- Copy of a company with replaced grades, for building SQL before anything is live.
local function withGrades(job, grades)
    local copy = {}
    for key, value in pairs(job) do copy[key] = value end
    copy.grades = grades
    Registry.index(copy)
    return copy
end

local function append(list, more)
    for _, entry in ipairs(more) do list[#list + 1] = entry end
end

--- Pulls a company fresh from SQL into memory, the framework and every client.
local function republish(name)
    local job = Registry.reload(name)
    Bridge.publishJob(job)
    for _, point in pairs(job.points) do
        if point.kind == 'stash' then Inventory.register(point) end
    end
    Roster.invalidate(name)
    Registry.broadcastPoints()
    Registry.refreshPlayers(name)
    Live.push(name, 'company')
    return job
end

--[[ Grades ----------------------------------------------------------------]]

--- Every table that stores a grade number for a company.
local GRADE_COLUMNS = {
    { 'bossmenu_grades', 'grade' },
    { 'bossmenu_outfit_grades', 'grade' },
    { 'bossmenu_items', 'min_grade' },
    { 'bossmenu_points', 'min_grade' },
}

--- Queries that move everything from old grade numbers to new ones. Numbers are parked high first,
--- so swapping two grades never collides with a primary key.
local function getRenumberQueries(job, moves, grades)
    local queries = {}
    for _, column in ipairs(GRADE_COLUMNS) do
        for _, pair in ipairs(moves) do
            queries[#queries + 1] = {
                ('UPDATE %s SET %s = ? WHERE job = ? AND %s = ?'):format(column[1], column[2], column[2]),
                { pair.to + Bridge.PARK, job, pair.from },
            }
        end
        queries[#queries + 1] = {
            ('UPDATE %s SET %s = %s - ? WHERE job = ? AND %s >= ?'):format(column[1], column[2], column[2], column[2]),
            { Bridge.PARK, job, Bridge.PARK },
        }
    end
    append(queries, Bridge.migrateQueries(job, moves, grades))
    append(queries, Multijob.migrateQueries(job, moves))
    return queries
end

--- Waiting offline invites carry a grade number too.
local function getInviteQueries(job, moves)
    local queries = {}
    for _, row in ipairs(DB.query("SELECT id, payload FROM bossmenu_queue WHERE job = ? AND action = 'invite'", { job })) do
        local payload = Utils.decode(row.payload, {})
        for _, pair in ipairs(moves) do
            if payload.grade == pair.from then
                payload.grade = pair.to
                queries[#queries + 1] = { 'UPDATE bossmenu_queue SET payload = ? WHERE id = ?', { json.encode(payload), row.id } }
                break
            end
        end
    end
    return queries
end

--- Online staff also need the change applied to their live character.
local function moveOnlineStaff(jobName, moves)
    for _, player in ipairs(Bridge.getPlayers()) do
        local target = player.job.name == jobName and moves[player.job.grade]
        if target then Bridge.setJob(player.id, player.source, jobName, target) end
    end
end

local function cloneGrades(job)
    local grades = {}
    for number, grade in pairs(job.grades) do
        local copy = {}
        for key, value in pairs(grade) do copy[key] = value end
        grades[number] = copy
    end
    return grades
end

local function upsertGradeQuery(job, grade)
    return {
        [[INSERT INTO bossmenu_grades (job, grade, grade_key, label, salary, boss_access, permissions) VALUES (?, ?, ?, ?, ?, ?, ?)
          ON DUPLICATE KEY UPDATE grade_key = VALUES(grade_key), label = VALUES(label), salary = VALUES(salary),
          boss_access = VALUES(boss_access), permissions = VALUES(permissions)]],
        { job, grade.grade, grade.key, grade.label, grade.salary, grade.bossAccess and 1 or 0, json.encode(grade.permissions) },
    }
end

local function readGrade(job, data)
    local number = Utils.toInt(data.grade, 0, Config.maxGrade)
    if not number then return nil, ('The grade number must be between 0 and %d.'):format(Config.maxGrade) end
    local label = Utils.toText(data.label, 50)
    if not label then return nil, 'Give the rank a name.' end
    local salary = Utils.toInt(data.salary, 0, Config.salary.max)
    if not salary then return nil, ('Salary must be between 0 and %s.'):format(Utils.money(Config.salary.max)) end
    local permissions = {}
    for key, value in pairs(Permissions.sanitize(data.permissions)) do permissions[key] = value == true or nil end
    return { grade = number, label = label, salary = salary, permissions = permissions, bossAccess = data.bossAccess == true }
end

local function describeGradeChange(before, after, original)
    if not before then return ('Created %s (%d)'):format(after.label, after.grade) end
    local parts = {}
    if original ~= after.grade then parts[#parts + 1] = ('number %d to %d'):format(original, after.grade) end
    if before.label ~= after.label then parts[#parts + 1] = ('name %s to %s'):format(before.label, after.label) end
    if before.salary ~= after.salary then parts[#parts + 1] = ('salary %s to %s'):format(Utils.money(before.salary), Utils.money(after.salary)) end
    if before.bossAccess ~= after.bossAccess then parts[#parts + 1] = after.bossAccess and '+bossAccess' or '-bossAccess' end
    for _, entry in ipairs(Permissions.LIST) do
        local old, new = before.permissions[entry.key] == true, after.permissions[entry.key] == true
        if old ~= new then parts[#parts + 1] = (new and '+' or '-') .. entry.key end
    end
    return ('%s: %s'):format(after.label, #parts > 0 and table.concat(parts, ', ') or 'saved without changes')
end

function Jobs.saveGrade(ctx, data)
    return Security.withLock('company:' .. ctx.job.name, function()
        local job = Registry.get(ctx.job.name)
        if not job then return false, 'This company no longer exists.' end
        local grade, reason = readGrade(job, data)
        if not grade then return false, reason end
        local original = data.original ~= nil and Utils.toInt(data.original, 0) or nil
        local before = original and job.grades[original]
        if data.original ~= nil and not before then return false, 'That rank no longer exists.' end
        if not Security.outranks(ctx, grade.grade) or (original and not Security.outranks(ctx, original)) then
            return false, 'You can only change ranks below your own.'
        end
        local isMoving = original ~= nil and original ~= grade.grade
        local occupant = (not original or isMoving) and job.grades[grade.grade] or nil
        if occupant and not (isMoving and data.swap == true) then
            return false, ('Number %d is already used by %s.'):format(grade.grade, occupant.label)
        end

        grade.key = before and before.key or Utils.slug(grade.label)
        local grades = cloneGrades(job)
        if original then grades[original] = nil end
        if occupant then
            occupant = grades[grade.grade]
            occupant.grade = original
            grades[original] = occupant
        end
        grades[grade.grade] = grade

        local queries, pairsToMove, moves = {}, {}, { [grade.grade] = grade.grade }
        if isMoving then
            pairsToMove[1], moves = { from = original, to = grade.grade }, { [original] = grade.grade }
            if occupant then
                pairsToMove[2] = { from = grade.grade, to = original }
                moves[grade.grade] = original
            end
            append(queries, getRenumberQueries(job.name, pairsToMove, grades))
            append(queries, getInviteQueries(job.name, pairsToMove))
        end
        queries[#queries + 1] = upsertGradeQuery(job.name, grade)
        append(queries, Bridge.jobQueries(withGrades(job, grades)))
        if not DB.transaction(queries) then return false, 'The rank could not be saved. Nothing was changed.' end

        republish(job.name)
        moveOnlineStaff(job.name, moves)
        Audit.log(job.name, ctx, before and 'grade_edit' or 'grade_add', describeGradeChange(before, grade, original))
        Live.push(job.name, 'grades')
        Live.push(job.name, 'roster')
        return { message = ('%s saved.'):format(grade.label) }
    end)
end

local function countByGrade(jobName)
    local counts = {}
    for _, member in ipairs(Roster.list(jobName)) do counts[member.grade] = (counts[member.grade] or 0) + 1 end
    return counts
end

function Jobs.deleteGrade(ctx, data)
    return Security.withLock('company:' .. ctx.job.name, function()
        local job = Registry.get(ctx.job.name)
        local number = Utils.toInt(data.grade, 0)
        local grade = job and number and job.grades[number]
        if not grade then return false, 'That rank no longer exists.' end
        if not Security.outranks(ctx, number) then return false, 'You can only remove ranks below your own.' end
        if #Registry.sortedGrades(job) <= 1 then return false, 'A company needs at least one rank.' end
        Roster.invalidate(job.name)
        local moveTo = Utils.toInt(data.moveTo, 0)
        local hasTarget = moveTo ~= nil and moveTo ~= number and job.grades[moveTo] ~= nil and Security.outranks(ctx, moveTo)
        if (countByGrade(job.name)[number] or 0) > 0 and not hasTarget then
            return false, 'Pick the rank these employees should move to.'
        end

        local grades = cloneGrades(job)
        grades[number] = nil
        local queries = {
            { 'DELETE FROM bossmenu_grades WHERE job = ? AND grade = ?', { job.name, number } },
            { 'DELETE FROM bossmenu_outfit_grades WHERE job = ? AND grade = ?', { job.name, number } },
        }
        -- locks move up to the next rank, never down, so nothing opens up by accident
        local numbers, lockTo = Registry.sortedGrades(withGrades(job, grades)), nil
        for _, candidate in ipairs(numbers) do
            if candidate > number then lockTo = lockTo or candidate end
        end
        lockTo = lockTo or numbers[#numbers]
        for _, name in ipairs({ 'bossmenu_items', 'bossmenu_points' }) do
            queries[#queries + 1] = { ('UPDATE %s SET min_grade = ? WHERE job = ? AND min_grade = ?'):format(name), { lockTo, job.name, number } }
        end
        if hasTarget then
            local pairsToMove = { { from = number, to = moveTo, merge = true } }
            append(queries, Bridge.migrateQueries(job.name, pairsToMove, grades))
            append(queries, Multijob.migrateQueries(job.name, pairsToMove))
            append(queries, getInviteQueries(job.name, pairsToMove))
        end
        append(queries, Bridge.jobQueries(withGrades(job, grades)))
        if not DB.transaction(queries) then return false, 'The rank could not be removed. Nothing was changed.' end

        republish(job.name)
        if hasTarget then moveOnlineStaff(job.name, { [number] = moveTo }) end
        Audit.log(job.name, ctx, 'grade_delete', ('%s (%d)%s'):format(grade.label, number,
            hasTarget and (', staff moved to %s'):format(grades[moveTo].label) or ''))
        Live.push(job.name, 'grades')
        Live.push(job.name, 'roster')
        return { message = ('%s removed.'):format(grade.label) }
    end)
end

Security.register('grades:list', { permission = { 'viewStats', 'hireEmployees', 'promoteEmployees', 'manageSalaries' } }, function(ctx)
    local rows, counts = {}, countByGrade(ctx.job.name)
    for _, number in ipairs(Registry.sortedGrades(ctx.job)) do
        local grade = ctx.job.grades[number]
        local isTop = number == ctx.job.topGrade
        rows[#rows + 1] = {
            grade = number, label = grade.label, salary = grade.salary, isOwner = isTop,
            permissions = isTop and Permissions.all() or grade.permissions, active = isTop and #Permissions.LIST or Permissions.count(grade.permissions),
            bossAccess = isTop or grade.bossAccess, employees = counts[number] or 0,
            editable = ctx.isOwner and Security.outranks(ctx, number),
        }
    end
    return { rows = rows, canEdit = ctx.isOwner }
end)
Security.register('grades:save', { owner = true }, Jobs.saveGrade)
Security.register('grades:delete', { owner = true }, Jobs.deleteGrade)

--[[ Company settings ------------------------------------------------------]]

function Jobs.saveSettings(ctx, data)
    return Security.withLock('company:' .. ctx.job.name, function()
        local job = Registry.get(ctx.job.name)
        if not job then return false, 'This company no longer exists.' end
        local label = Utils.toText(data.label, 60)
        if not label then return false, 'Give the company a name.' end
        local accent = cleanAccent(data.accent)
        if not accent then return false, 'Enter a colour like #08afa2.' end
        local logo = cleanLogo(data.logo)
        if not logo then return false, 'Use a direct https link to an image.' end
        if logo ~= job.logo and job.logoLocked and not ctx.isAdmin then return false, 'The logo is locked by an administrator.' end
        local minutes = Utils.toInt(data.deliveryMinutes, 0, 10080)
        if not minutes then return false, 'Delivery time must be between 0 and 10,080 minutes.' end
        local stashId = Utils.toInt(data.defaultStash, 0) or 0
        if stashId ~= 0 and not (job.points[stashId] and job.points[stashId].kind == 'stash') then return false, 'Pick a stash that exists.' end

        local isLocked, society, jobType = job.logoLocked, job.society, job.type
        if ctx.isAdmin then
            if type(data.logoLocked) == 'boolean' then isLocked = data.logoLocked end
            if data.society ~= nil then
                if type(data.society) ~= 'string' or #data.society > 60 or not data.society:match('^[%w_%-]+$') then
                    return false, 'The society account can only use letters, numbers, - and _.'
                end
                society = data.society
            end
            if data.type ~= nil then jobType = type(data.type) == 'string' and data.type:lower():gsub('[^a-z0-9_]', ''):sub(1, 30) or '' end
        end

        local queries = { {
            [[UPDATE bossmenu_jobs SET label = ?, job_type = ?, society = ?, accent = ?, logo = ?, logo_locked = ?,
              default_stash = ?, delivery_minutes = ?, society_payroll = ? WHERE name = ?]],
            { label, jobType, society, accent, logo, isLocked and 1 or 0, stashId, minutes, data.societyPayroll == true and 1 or 0, job.name },
        } }
        if type(data.bossGrades) == 'table' then
            local allowed = {}
            for _, raw in ipairs(data.bossGrades) do allowed[Utils.toInt(raw, 0) or -1] = true end
            for number in pairs(job.grades) do
                -- a boss cannot change access for their own rank or anything above it
                if Security.outranks(ctx, number) then
                    queries[#queries + 1] = { 'UPDATE bossmenu_grades SET boss_access = ? WHERE job = ? AND grade = ?', { allowed[number] and 1 or 0, job.name, number } }
                end
            end
        end
        if label ~= job.label then
            local renamed = withGrades(job, job.grades)
            renamed.label = label
            append(queries, Bridge.jobQueries(renamed))
        end
        if not DB.transaction(queries) then return false, 'The settings could not be saved.' end
        if society ~= job.society then Banking.create(society, label) end

        local changes = {}
        for name, change in pairs({
            name = { job.label, label }, colour = { job.accent, accent }, logo = { job.logo, logo },
            ['logo lock'] = { job.logoLocked, isLocked }, society = { job.society, society }, ['default stash'] = { job.defaultStash, stashId },
            ['delivery time'] = { job.deliveryMinutes, minutes }, ['society payroll'] = { job.societyPayroll, data.societyPayroll == true },
        }) do
            if change[1] ~= change[2] then changes[#changes + 1] = name end
        end
        table.sort(changes)
        local updated = republish(job.name)
        Audit.log(job.name, ctx, 'settings', #changes > 0 and ('Changed ' .. table.concat(changes, ', ')) or 'Access list saved')
        return { message = 'Company settings saved.', job = Main.describeJob(updated) }
    end)
end

local function describeSettings(ctx, job)
    local bossGrades = {}
    for number, grade in pairs(job.grades) do
        if grade.bossAccess or number == job.topGrade then bossGrades[#bossGrades + 1] = number end
    end
    table.sort(bossGrades)
    local ranks = Main.describeGrades(job)
    for _, rank in ipairs(ranks) do
        rank.isOwner = rank.grade == job.topGrade
        rank.editable = Security.outranks(ctx, rank.grade) and not rank.isOwner
    end
    return {
        name = job.name, label = job.label, type = job.type, society = job.society, logo = job.logo, logoLocked = job.logoLocked,
        accent = job.accent ~= '' and job.accent or cleanAccent(Config.theme.accent), deliveryMinutes = job.deliveryMinutes,
        defaultStash = job.defaultStash, societyPayroll = job.societyPayroll, bossGrades = bossGrades,
        grades = ranks, stashes = Main.describeStashes(job), balance = Banking.get(job.society),
    }
end

Security.register('profile:get', { owner = true }, function(ctx)
    local job = ctx.job
    local result = describeSettings(ctx, job)
    result.summary = {
        orders = tonumber(DB.scalar("SELECT COUNT(*) FROM bossmenu_orders WHERE job = ? AND status <> 'cancelled'", { job.name })) or 0,
        employees = #Roster.list(job.name),
        payroll = math.abs(tonumber(DB.scalar("SELECT SUM(amount) FROM bossmenu_ledger WHERE job = ? AND type IN ('payroll', 'bonus')", { job.name })) or 0),
        revenue = Finance.revenue(job.name, false),
    }
    return result
end)
Security.register('profile:save', { owner = true, limit = { 4, 10 } }, Jobs.saveSettings)

--[[ Creating and deleting companies ---------------------------------------]]

Security.register('creator:jobs', { admin = true }, function()
    local rows = {}
    for name, job in pairs(Registry.jobs) do
        local points = 0
        for _ in pairs(job.points) do points = points + 1 end
        rows[#rows + 1] = {
            name = name, label = job.label, logo = job.logo, accent = Config.hexToTriplet(job.accent) or Config.theme.accentTriplet,
            grades = #Registry.sortedGrades(job), points = points, items = #job.items, society = job.society,
        }
    end
    table.sort(rows, function(a, b) return a.label:lower() < b.label:lower() end)
    return { rows = rows, suggestedPrefix = Banking.defaultSociety('') }
end)

Security.register('creator:create', { admin = true, limit = { 3, 10 } }, function(ctx, data)
    local name = type(data.name) == 'string' and Utils.trim(data.name):lower() or ''
    if not Utils.isJobName(name) then return false, 'The identifier needs 2 to 40 characters: a-z, 0-9, _ and -.' end
    if Config.ignoredJobs[name] or Registry.get(name) or Bridge.getJobs()[name] then return false, 'That identifier is already in use.' end
    local label = Utils.toText(data.label, 60)
    if not label then return false, 'Give the company a name.' end
    local accent = cleanAccent(data.accent) or cleanAccent(Config.theme.accent)
    local society = type(data.society) == 'string' and data.society:match('^[%w_%-]+$') and data.society:sub(1, 60) or Banking.defaultSociety(name)
    local job = {
        name = name, label = label, type = '', society = society, points = {}, items = {},
        grades = {
            [0] = { grade = 0, key = 'recruit', label = 'Recruit', salary = 0, bossAccess = false, permissions = {} },
            [1] = { grade = 1, key = 'boss', label = 'Boss', salary = 0, bossAccess = true, permissions = Permissions.all() },
        },
    }
    Registry.index(job)
    local queries = {
        { [[INSERT INTO bossmenu_jobs (name, label, society, accent, delivery_minutes, society_payroll) VALUES (?, ?, ?, ?, ?, ?)]],
            { name, label, society, accent, Config.store.deliveryMinutes, Config.paycheck.societyFunded and 1 or 0 } },
        { 'DELETE FROM bossmenu_removed_jobs WHERE name = ?', { name } },
        upsertGradeQuery(name, job.grades[0]), upsertGradeQuery(name, job.grades[1]),
    }
    append(queries, Bridge.jobQueries(job))
    if not DB.transaction(queries) then return false, 'The company could not be created.' end
    Banking.create(society, label)
    republish(name)
    Audit.log(name, ctx, 'job_create', label)
    return { name = name, message = ('%s created.'):format(label) }
end)

Security.register('creator:select', { admin = true }, function(ctx, data)
    if data.name == nil or data.name == '' then
        Security.sessions[ctx.src].job = nil
        return { cleared = true }
    end
    local job = Registry.get(data.name)
    if not job then return false, 'That company no longer exists.' end
    if not ctx.bypassRank then return false, 'Open the creator first.' end
    Security.sessions[ctx.src].job = job.name
    return { job = Main.describeJob(job) }
end)

--- Opens the full boss menu of the selected company without working there.
Security.register('creator:openCompany', { admin = true }, function(ctx)
    if not ctx.bypassRank or not ctx.job then return false, 'Pick a company first.' end
    local player = Bridge.getPlayer(ctx.src)
    Main.open(ctx.src, 'boss', ctx.job, player)
    return { opened = true }
end)

Security.register('creator:delete', { admin = true, limit = { 2, 10 } }, function(ctx, data)
    local job = ctx.job
    if not job then return false, 'Pick a company first.' end
    if data.confirm ~= job.name then return false, 'Type the identifier to confirm.' end
    return Security.withLock('company:' .. job.name, function()
        Duty.flush()
        local affected = {}
        for _, player in ipairs(Bridge.getPlayers()) do
            if player.job.name == job.name then affected[#affected + 1] = player end
        end
        local queries = {
            { 'DELETE FROM bossmenu_outfit_grades WHERE job = ?', { job.name } },
            { 'DELETE FROM bossmenu_jobs WHERE name = ?', { job.name } },
            { 'INSERT IGNORE INTO bossmenu_removed_jobs (name) VALUES (?)', { job.name } },
        }
        for _, name in ipairs({ 'grades', 'employees', 'attendance', 'shifts', 'items', 'orders', 'restock', 'outfits', 'points', 'inbox', 'inbox_reads', 'queue' }) do
            queries[#queries + 1] = { ('DELETE FROM bossmenu_%s WHERE job = ?'):format(name), { job.name } }
        end
        local isShared = false
        for name, other in pairs(Registry.jobs) do isShared = isShared or (name ~= job.name and other.society == job.society) end
        if Banking.adapter.atomic and not isShared then
            queries[#queries + 1] = { 'DELETE FROM bossmenu_accounts WHERE society = ?', { job.society } }
        end
        append(queries, Bridge.removeJobQueries(job.name))
        append(queries, Multijob.clearQueries(job.name))
        if not DB.transaction(queries) then return false, 'The company could not be deleted. Nothing was changed.' end

        for _, player in ipairs(affected) do
            Bridge.dismiss(player.id, player.source, job.name)
            Main.notify(player.source, 'warning', job.label, 'This company was closed.')
        end
        Audit.log(job.name, ctx, 'job_delete', job.label)
        for src, session in pairs(Security.sessions) do
            if session.job == job.name then
                session.job = nil
                if not session.admin then
                    Security.close(src)
                    TriggerClientEvent('bossmenu:forceClose', src)
                end
            end
        end
        Registry.jobs[job.name], Registry.staff[job.name] = nil, nil
        Bridge.unpublishJob(job.name)
        Registry.broadcastPoints()
        return { message = ('%s deleted.'):format(job.label) }
    end)
end)

--[[ Creator pages ---------------------------------------------------------]]

Security.register('creator:general', { admin = true }, function(ctx)
    if not ctx.job then return false, 'Pick a company first.' end
    return describeSettings(ctx, ctx.job)
end)

Security.register('creator:catalog', { admin = true }, function(ctx)
    if not ctx.job then return false, 'Pick a company first.' end
    return { items = ctx.job.items, grades = Main.describeGrades(ctx.job), deliveryMinutes = ctx.job.deliveryMinutes }
end)

--- Search instead of sending the whole item list: some servers have thousands.
Security.register('creator:searchItems', { admin = true, limit = { 20, 5 } }, function(_, data)
    local search = (Utils.toText(data.search, 40) or ''):lower()
    local matches = {}
    for name, label in pairs(Inventory.items()) do
        if name:lower():find(search, 1, true) or tostring(label):lower():find(search, 1, true) then
            matches[#matches + 1] = { name = name, label = tostring(label) }
        end
    end
    table.sort(matches, function(a, b) return a.name < b.name end)
    local first = {}
    for index = 1, math.min(20, #matches) do first[index] = matches[index] end
    return { items = first }
end)

Security.register('creator:saveItem', { admin = true }, function(ctx, data)
    local job = ctx.job
    if not job then return false, 'Pick a company first.' end
    local item = Utils.toText(data.item, 80)
    if not item or not item:match('^[%w_%-%.]+$') then return false, 'Enter the item name the inventory uses.' end
    local known = Inventory.items()
    if next(known) and not known[item] then return false, ('The inventory has no item called %s.'):format(item) end
    local label = Utils.toText(data.label, 80) or known[item] or item
    local category = (Utils.toText(data.category, 40) or 'general'):lower()
    local price = Utils.toInt(data.price, 0, Config.maxTransaction)
    if not price then return false, 'Enter a valid price.' end
    local minGrade = Utils.toInt(data.minGrade, 0)
    if not minGrade or not job.grades[minGrade] then return false, 'Pick a minimum rank.' end
    local minutes = -1
    if data.deliveryMinutes ~= nil and data.deliveryMinutes ~= '' then
        minutes = Utils.toInt(data.deliveryMinutes, 0, 10080)
        if not minutes then return false, 'Delivery time must be between 0 and 10,080 minutes.' end
    end
    local id = Utils.toInt(data.id, 1) or 0
    if DB.scalar('SELECT 1 FROM bossmenu_items WHERE job = ? AND item = ? AND id <> ?', { job.name, item, id }) then
        return false, 'That item is already in the catalog.'
    end
    if id > 0 then
        DB.update('UPDATE bossmenu_items SET item = ?, label = ?, category = ?, price = ?, min_grade = ?, delivery_minutes = ? WHERE id = ? AND job = ?',
            { item, label, category, price, minGrade, minutes, id, job.name })
    else
        DB.insert('INSERT INTO bossmenu_items (job, item, label, category, price, min_grade, delivery_minutes) VALUES (?, ?, ?, ?, ?, ?, ?)',
            { job.name, item, label, category, price, minGrade, minutes })
    end
    Registry.reload(job.name)
    Audit.log(job.name, ctx, 'item_save', ('%s at %s'):format(label, Utils.money(price)))
    Live.push(job.name, 'orders')
    return { message = ('%s saved.'):format(label) }
end)

Security.register('creator:deleteItem', { admin = true }, function(ctx, data)
    if not ctx.job then return false, 'Pick a company first.' end
    if DB.update('DELETE FROM bossmenu_items WHERE id = ? AND job = ?', { Utils.toInt(data.id, 1) or -1, ctx.job.name }) == 0 then
        return false, 'That item is already gone.'
    end
    Registry.reload(ctx.job.name)
    Audit.log(ctx.job.name, ctx, 'item_delete', Utils.toText(data.label, 80) or '')
    Live.push(ctx.job.name, 'orders')
    return { message = 'Item removed from the catalog.' }
end)

Security.register('creator:points', { admin = true }, function(ctx)
    if not ctx.job then return false, 'Pick a company first.' end
    local rows = {}
    for _, point in pairs(ctx.job.points) do rows[#rows + 1] = point end
    table.sort(rows, function(a, b) return a.id < b.id end)
    return { rows = rows, grades = Main.describeGrades(ctx.job), hasTarget = Config.detect('target') ~= 'none' }
end)

local function cleanModel(raw)
    local text = Utils.toText(raw, 60)
    return text and text:match('^[%w_%-]+$') and text or nil
end

Security.register('creator:savePoint', { admin = true }, function(ctx, data)
    local job = ctx.job
    if not job then return false, 'Pick a company first.' end
    if not KINDS[data.kind] or not MODES[data.mode] then return false, 'Pick what this point does and how it looks.' end
    local x, y, z = Utils.toCoord(data.x), Utils.toCoord(data.y), Utils.toCoord(data.z)
    if not x or not y or not z then return false, 'Place the point in the world first.' end
    local model = cleanModel(data.model)
    if (data.mode == 'npc' or data.mode == 'prop') and not model then return false, 'Enter a model name.' end
    local minGrade = Utils.toInt(data.minGrade, 0) or 0
    if not job.grades[minGrade] then minGrade = Registry.sortedGrades(job)[1] or 0 end
    local radius = math.max(0.5, math.min(5.0, tonumber(data.radius) or 1.2))
    local values = {
        data.kind, data.mode, Utils.toText(data.label, 50) or KIND_LABELS[data.kind], x, y, z, Utils.toCoord(data.heading) or 0.0, radius,
        model or '', data.mode == 'npc' and cleanModel(data.scenario) or '', minGrade,
        Utils.toInt(data.slots, 1, 500) or Config.stash.slots, Utils.toInt(data.weight, 1000, 100000000) or Config.stash.weight, job.name,
    }
    local id = Utils.toInt(data.id, 1)
    if id then
        values[#values + 1] = id
        DB.update([[UPDATE bossmenu_points SET kind = ?, mode = ?, label = ?, x = ?, y = ?, z = ?, heading = ?, radius = ?, model = ?,
            scenario = ?, min_grade = ?, slots = ?, weight = ? WHERE job = ? AND id = ?]], values)
    else
        DB.insert([[INSERT INTO bossmenu_points (kind, mode, label, x, y, z, heading, radius, model, scenario, min_grade, slots, weight, job)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)]], values)
    end
    republish(job.name)
    Audit.log(job.name, ctx, 'point_save', ('%s (%s)'):format(values[3], data.kind))
    return { message = ('%s placed.'):format(values[3]) }
end)

Security.register('creator:deletePoint', { admin = true }, function(ctx, data)
    local id = Utils.toInt(data.id, 1)
    local point = ctx.job and id and ctx.job.points[id]
    if not point then return false, 'That point is already gone.' end
    DB.transaction({
        { 'DELETE FROM bossmenu_points WHERE id = ? AND job = ?', { id, ctx.job.name } },
        { 'UPDATE bossmenu_jobs SET default_stash = 0 WHERE name = ? AND default_stash = ?', { ctx.job.name, id } },
    })
    republish(ctx.job.name)
    Audit.log(ctx.job.name, ctx, 'point_delete', ('%s (%s)'):format(point.label, point.kind))
    return { message = ('%s removed.'):format(point.label) }
end)

RegisterCommand(Config.admin.command, function(src)
    if src == 0 or not Main.ready then return end
    local player = Bridge.getPlayer(src)
    if not player then return end
    if not Bridge.isAdmin(src) then return Main.notify(src, 'error', nil, 'You are not allowed to do that.') end
    Security.open(src, { admin = true })
    Main.open(src, 'creator', nil, player)
end, false)

--[[ First start -----------------------------------------------------------]]

--- Brings jobs the framework already has under management. Existing rows are never overwritten.
function Jobs.importFramework()
    local known, removed = {}, {}
    for _, row in ipairs(DB.query('SELECT name FROM bossmenu_jobs')) do known[row.name] = true end
    for _, row in ipairs(DB.query('SELECT name FROM bossmenu_removed_jobs')) do removed[row.name] = true end
    if not Config.importFrameworkJobs then return removed end
    for name, job in pairs(Bridge.getJobs()) do
        if not known[name] and not removed[name] and not Config.ignoredJobs[name] and next(job.grades) then
            local top = -1
            for number in pairs(job.grades) do top = math.max(top, number) end
            local queries = { {
                'INSERT INTO bossmenu_jobs (name, label, job_type, society, accent, delivery_minutes, society_payroll) VALUES (?, ?, ?, ?, ?, ?, ?)',
                { name, Utils.toText(job.label, 60) or name, job.type or '', Banking.defaultSociety(name), '', Config.store.deliveryMinutes, Config.paycheck.societyFunded and 1 or 0 },
            } }
            for number, grade in pairs(job.grades) do
                local isBoss = grade.isBoss or number == top
                queries[#queries + 1] = upsertGradeQuery(name, {
                    grade = number, key = grade.key, label = Utils.toText(grade.label, 50) or ('Rank ' .. number),
                    salary = math.max(0, math.min(Config.salary.max, math.floor(grade.salary))), bossAccess = isBoss,
                    permissions = isBoss and Permissions.all() or {},
                })
            end
            if DB.transaction(queries) then print(('[bossmenu] imported %s with its existing ranks and salaries'):format(name)) end
        end
    end
    return removed
end
