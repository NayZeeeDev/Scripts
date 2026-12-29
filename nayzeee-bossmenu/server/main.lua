Main = { ready = false }
Registry = { jobs = {}, staff = {} }
Roster = {}
Live = {}

local ROSTER_CACHE_SECONDS = 20
local rosterCache = {}
local pendingHires = {}

--[[ Notifications and live updates ----------------------------------------]]

function Main.notify(src, kind, title, message, life)
    TriggerClientEvent('bossmenu:notify', src, { type = kind, title = title, message = message, life = life })
end

--- Tells every open menu of a company that a topic changed. The UI refetches only what it is showing.
function Live.push(job, topic)
    for src, session in pairs(Security.sessions) do
        if session.job == job then TriggerClientEvent('bossmenu:push', src, { topic = topic }) end
    end
end

--[[ Registry: companies, grades, points and staff overlays ----------------]]

function Registry.get(name) return Registry.jobs[name] end

function Registry.sortedGrades(job)
    local numbers = {}
    for number in pairs(job.grades) do numbers[#numbers + 1] = number end
    table.sort(numbers)
    return numbers
end

function Registry.index(job)
    local numbers = Registry.sortedGrades(job)
    job.topGrade = numbers[#numbers] or -1
end

function Registry.staffRecord(job, citizenId)
    return Registry.staff[job] and Registry.staff[job][citizenId]
end

function Registry.point(id)
    for _, job in pairs(Registry.jobs) do
        if job.points[id] then return job.points[id], job end
    end
    return nil
end

local function toPoint(row)
    return {
        id = row.id, job = row.job, kind = row.kind, mode = row.mode, label = row.label,
        x = tonumber(row.x), y = tonumber(row.y), z = tonumber(row.z), heading = tonumber(row.heading),
        radius = tonumber(row.radius), model = row.model, scenario = row.scenario,
        minGrade = tonumber(row.min_grade) or 0, slots = tonumber(row.slots), weight = tonumber(row.weight),
    }
end

--- Reads one company back from SQL. Called after every change so memory never drifts from the database.
function Registry.reload(name)
    local row = DB.single('SELECT * FROM bossmenu_jobs WHERE name = ?', { name })
    if not row then
        Registry.jobs[name], Registry.staff[name] = nil, nil
        return nil
    end
    local job = {
        name = row.name, label = row.label, type = row.job_type, society = row.society, accent = row.accent,
        logo = row.logo, logoLocked = Utils.toBool(row.logo_locked), defaultStash = tonumber(row.default_stash) or 0,
        deliveryMinutes = tonumber(row.delivery_minutes) or Config.store.deliveryMinutes,
        societyPayroll = Utils.toBool(row.society_payroll), grades = {}, points = {}, items = {},
    }
    for _, grade in ipairs(DB.query('SELECT * FROM bossmenu_grades WHERE job = ?', { name })) do
        local number = tonumber(grade.grade)
        job.grades[number] = {
            grade = number, key = grade.grade_key, label = grade.label, salary = tonumber(grade.salary) or 0,
            bossAccess = Utils.toBool(grade.boss_access), permissions = Utils.decode(grade.permissions, {}),
        }
    end
    for _, point in ipairs(DB.query('SELECT * FROM bossmenu_points WHERE job = ?', { name })) do
        job.points[point.id] = toPoint(point)
    end
    for _, item in ipairs(DB.query('SELECT * FROM bossmenu_items WHERE job = ? ORDER BY category, label', { name })) do
        job.items[#job.items + 1] = {
            id = item.id, item = item.item, label = item.label, category = item.category,
            price = tonumber(item.price) or 0, minGrade = tonumber(item.min_grade) or 0,
            deliveryMinutes = tonumber(item.delivery_minutes) or -1,
        }
    end
    local staff = {}
    for _, member in ipairs(DB.query('SELECT citizenid, salary, permissions FROM bossmenu_employees WHERE job = ?', { name })) do
        staff[member.citizenid] = { salary = tonumber(member.salary) or -1, permissions = Utils.decode(member.permissions, nil) }
    end
    Registry.index(job)
    Registry.jobs[name], Registry.staff[name] = job, staff
    return job
end

--- Points without anything a client does not need to know.
local function getPublicPoints()
    local list = {}
    for _, job in pairs(Registry.jobs) do
        for _, point in pairs(job.points) do list[#list + 1] = point end
    end
    return list
end

function Registry.broadcastPoints(target)
    TriggerClientEvent('bossmenu:points', target or -1, getPublicPoints())
end

function Registry.refreshPlayers(jobName)
    for _, player in ipairs(Bridge.getPlayers()) do
        if player.job.name == jobName then Main.pushSelf(player.source) end
    end
end

--[[ Roster -----------------------------------------------------------------]]

function Roster.invalidate(job) rosterCache[job] = nil end

local function getStoredRoster(job)
    local cached = rosterCache[job]
    if cached and os.time() - cached.at < ROSTER_CACHE_SECONDS then return cached.rows end
    local rows, seen = {}, {}
    for _, source in ipairs({ Bridge.getRoster(job), Multijob.members(job) }) do
        for _, row in ipairs(source) do
            if not seen[row.id] then
                seen[row.id] = true
                rows[#rows + 1] = row
            end
        end
    end
    rosterCache[job] = { at = os.time(), rows = rows }
    return rows
end

--- Everyone employed right now. Online state wins over the database, which frameworks only save now and then.
function Roster.list(job)
    local online, members, seen = {}, {}, {}
    for _, player in ipairs(Bridge.getPlayers()) do online[player.id] = player end
    local keepsSecondJobs = Bridge.hasMultipleJobs or Multijob.adapter ~= nil
    for _, row in ipairs(getStoredRoster(job)) do
        local live = online[row.id]
        local isActive = live and live.job.name == job
        if not live or isActive or keepsSecondJobs then
            seen[row.id] = true
            members[#members + 1] = {
                id = row.id, name = live and live.name or row.name, grade = isActive and live.job.grade or row.grade,
                source = live and live.source or nil, isActive = isActive or false,
            }
        end
    end
    for id, live in pairs(online) do
        if live.job.name == job and not seen[id] then
            members[#members + 1] = { id = id, name = live.name, grade = live.job.grade, source = live.source, isActive = true }
        end
    end
    return members
end

--- Fresh lookup used before every action, never from cache.
function Roster.member(job, citizenId)
    if type(citizenId) ~= 'string' then return nil end
    Roster.invalidate(job)
    for _, member in ipairs(Roster.list(job)) do
        if member.id == citizenId then return member end
    end
    return nil
end

function Roster.salary(job, member)
    local record = Registry.staffRecord(job.name, member.id)
    if record and record.salary >= 0 then return record.salary, true end
    local grade = job.grades[member.grade]
    return grade and grade.salary or 0, false
end

function Main.ensureStaffRow(job, player)
    DB.query([[INSERT INTO bossmenu_employees (job, citizenid, name, last_seen) VALUES (?, ?, ?, NOW())
        ON DUPLICATE KEY UPDATE name = VALUES(name), last_seen = NOW()]], { job, player.id, player.name })
    Registry.staff[job] = Registry.staff[job] or {}
    Registry.staff[job][player.id] = Registry.staff[job][player.id] or { salary = -1 }
end

--- Drops custom pay and personal permissions, so nobody gets old rights back when they return.
function Main.forgetStaff(job, citizenId)
    DB.query('DELETE FROM bossmenu_employees WHERE job = ? AND citizenid = ?', { job, citizenId })
    if Registry.staff[job] then Registry.staff[job][citizenId] = nil end
    Duty.forgetAccrual(job, citizenId)
    Roster.invalidate(job)
end

--[[ Opening menus ----------------------------------------------------------]]

--- Small state the client needs to know which points to show. Carries nothing sensitive.
function Main.pushSelf(src)
    local player = Bridge.getPlayer(src)
    if not player then return end
    local job = Registry.get(player.job.name)
    local access = Security.access(player)
    TriggerClientEvent('bossmenu:self', src, {
        job = player.job.name,
        grade = player.job.grade,
        canOpen = access and access.canOpen or false,
        isManaged = job ~= nil,
        onDuty = Duty.isOnDuty(src),
        accent = job and Config.hexToTriplet(job.accent) or Config.theme.accentTriplet,
    })
end

function Main.describeGrades(job)
    local list = {}
    for _, number in ipairs(Registry.sortedGrades(job)) do
        list[#list + 1] = { grade = number, label = job.grades[number].label }
    end
    return list
end

function Main.describeStashes(job)
    local list = {}
    for _, point in pairs(job.points) do
        if point.kind == 'stash' then list[#list + 1] = { id = point.id, label = point.label } end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

local function getUiConfig()
    return {
        version = Config.version, currency = Config.currency, framework = Bridge.name, banking = Banking.name,
        inventory = Inventory.name, imagePath = Inventory.imagePath, quickAmounts = Config.quickAmounts,
        salaryMax = Config.salary.max, bonusMax = Config.bonus.maxPerEmployee, permissions = Permissions.LIST,
        accentPresets = Config.accentPresets, danger = Config.theme.dangerTriplet, defaultAccent = Config.theme.accentTriplet,
        paycheckEnabled = Config.paycheck.enabled, paycheckMinutes = Config.paycheck.intervalMinutes,
        maxGrade = Config.maxGrade, hireDistance = Config.hire.distance, points = {
            npcModel = Config.points.npcModel, npcScenario = Config.points.npcScenario, propModel = Config.points.propModel,
            slots = Config.stash.slots, weight = Config.stash.weight,
        },
    }
end

function Main.describeJob(job)
    return { name = job.name, label = job.label, logo = job.logo, accent = Config.hexToTriplet(job.accent) or Config.theme.accentTriplet }
end

--- mode: 'boss' | 'wardrobe' | 'creator'
function Main.open(src, mode, job, player)
    local ctx, reason = Security.context(src)
    if not ctx then return Main.notify(src, 'error', nil, reason) end
    local grade = job and job.grades[player.job.grade]
    TriggerClientEvent('bossmenu:open', src, {
        mode = mode, config = getUiConfig(), job = job and Main.describeJob(job) or nil,
        me = {
            id = player.id, name = player.name, grade = ctx.bypassRank and Config.maxGrade + 1 or ctx.grade,
            gradeLabel = ctx.bypassRank and 'Administrator' or grade and grade.label or '',
            isAdmin = ctx.isAdmin, isOwner = ctx.isOwner, asAdmin = ctx.bypassRank == true,
            permissions = ctx.permissions, onDuty = Duty.isOnDuty(src),
            canToggleDuty = job ~= nil and player.job.name == job.name,
        },
        unread = job and mode == 'boss' and Inbox.unread(job.name, player.id) or 0,
    })
end

local function openBoss(src, player, coords)
    local access = Security.access(player)
    if not access or not access.canOpen then return Main.notify(src, 'error', nil, 'Your rank cannot open this menu.') end
    Security.open(src, { job = player.job.name, coords = coords })
    Main.open(src, 'boss', access.job, player)
end

local POINT_ACTIONS = {
    boss = function(src, player, point) openBoss(src, player, vector3(point.x, point.y, point.z)) end,
    stash = function(src, _, point)
        if Inventory.open(src, point) then return end
        Main.notify(src, 'error', nil, 'This inventory cannot open company stashes.')
    end,
    wardrobe = function(src, player, point, job)
        Security.open(src, { job = player.job.name, coords = vector3(point.x, point.y, point.z), wardrobe = true })
        Main.open(src, 'wardrobe', job, player)
    end,
    duty = function(src) Duty.toggle(src) end,
}

RegisterNetEvent('bossmenu:usePoint', function(pointId)
    local src = source
    if not Main.ready or type(pointId) ~= 'number' then return end
    if Security.isFlooding(src, 'usePoint', 8, 5) then return end
    local player = Bridge.getPlayer(src)
    local point, job = Registry.point(pointId)
    if not player or not point or player.job.name ~= point.job then return end
    if Security.distanceTo(src, point) > Config.interactDistance + point.radius + 1.5 then return end
    if player.job.grade < point.minGrade then
        return Main.notify(src, 'warning', nil, 'Your rank cannot use this.')
    end
    POINT_ACTIONS[point.kind](src, player, point, job)
end)

RegisterNetEvent('bossmenu:closed', function() Security.close(source) end)

if Config.menuCommand then
    RegisterCommand(Config.menuCommand, function(src)
        local player = src > 0 and Main.ready and Bridge.getPlayer(src)
        if player then openBoss(src, player, nil) end
    end, false)
end

--[[ Offline queue ----------------------------------------------------------]]

function Main.queue(citizenId, job, action, payload, days)
    local expires = days and os.time() + days * 86400 or 0
    return DB.insert('INSERT INTO bossmenu_queue (citizenid, job, action, payload, expires_at) VALUES (?, ?, ?, ?, ?)',
        { citizenId, job, action, json.encode(payload), expires })
end

--- Reaches a player now if they are online, otherwise on their next login.
function Main.tell(member, job, kind, title, message)
    if member.source then return Main.notify(member.source, kind, title, message) end
    Main.queue(member.id, job, 'notice', { kind = kind, title = title, message = message })
end

local sendHirePrompt

local function processQueue(player)
    local rows = DB.query('SELECT id, job, action, payload, expires_at FROM bossmenu_queue WHERE citizenid = ? ORDER BY id', { player.id })
    for _, row in ipairs(rows) do
        local payload = Utils.decode(row.payload, {})
        local expired = tonumber(row.expires_at) > 0 and tonumber(row.expires_at) < os.time()
        if row.action == 'notice' then
            Main.notify(player.source, payload.kind, payload.title, payload.message)
        end
        if row.action == 'invite' and not expired and not pendingHires[player.source] then
            sendHirePrompt(player, row.job, Utils.toInt(payload.grade, 0) or -1, { id = payload.byId, name = payload.byName }, row.id)
        end
        if row.action == 'notice' or expired then DB.query('DELETE FROM bossmenu_queue WHERE id = ?', { row.id }) end
    end
end

RegisterNetEvent('bossmenu:ready', function()
    local src = source
    if Security.isFlooding(src, 'ready', 3, 30) then return end
    while not Main.ready do Wait(250) end
    local player = Bridge.getPlayer(src)
    if not player then return end
    Duty.load(src, player)
    Registry.broadcastPoints(src)
    Main.pushSelf(src)
    Wait(6000) -- let the spawn screen clear before anything is shown
    player = Bridge.getPlayer(src)
    if not player then return end
    processQueue(player)
    local access = Security.access(player)
    if not access or not access.canOpen then return end
    local unread = Inbox.unread(player.job.name, player.id)
    if unread == 0 then return end
    Main.notify(src, 'info', 'While you were away', ('%d new company %s in your inbox.'):format(unread, unread == 1 and 'message' or 'messages'))
end)

--[[ Hiring -----------------------------------------------------------------]]

local function hire(player, job, grade, by)
    return Security.withLock('staff:' .. player.id, function()
        if not job.grades[grade] then return false, 'That rank no longer exists.' end
        if Bridge.setJob(player.id, player.source, job.name, grade) == false then return false, 'The framework refused the job change.' end
        Multijob.set(player.id, job.name, grade)
        Main.forgetStaff(job.name, player.id)
        Main.ensureStaffRow(job.name, player)
        Audit.log(job.name, by, 'hire', ('Hired as %s'):format(job.grades[grade].label), { targetId = player.id, targetName = player.name })
        Inbox.push(job.name, 'hire', 'success', 'New employee', ('%s joined as %s, invited by %s.'):format(player.name, job.grades[grade].label, by.name))
        Live.push(job.name, 'roster')
        return true
    end)
end

function sendHirePrompt(player, jobName, grade, by, queueId, inviterSource)
    local job = Registry.get(jobName)
    if not job or not job.grades[grade] then
        if queueId then DB.query('DELETE FROM bossmenu_queue WHERE id = ?', { queueId }) end
        return
    end
    pendingHires[player.source] = {
        id = player.id, job = jobName, grade = grade, by = by, queueId = queueId,
        inviterSource = inviterSource, expires = os.time() + Config.hire.promptSeconds + 2,
    }
    local current = Registry.get(player.job.name)
    TriggerClientEvent('bossmenu:hirePrompt', player.source, {
        company = job.label, rank = job.grades[grade].label, salary = job.grades[grade].salary, by = by.name,
        leaving = current and current.name ~= jobName and not Bridge.hasMultipleJobs and current.label or nil,
        seconds = Config.hire.promptSeconds, currency = Config.currency, accent = Config.hexToTriplet(job.accent) or Config.theme.accentTriplet,
    })
end

RegisterNetEvent('bossmenu:hireAnswer', function(accepted)
    local src = source
    local invite = pendingHires[src]
    if not invite then return end
    pendingHires[src] = nil
    if os.time() > invite.expires then return end
    local player = Bridge.getPlayer(src)
    if not player or player.id ~= invite.id then return end
    if invite.queueId then DB.query('DELETE FROM bossmenu_queue WHERE id = ?', { invite.queueId }) end
    local job = Registry.get(invite.job)
    if not job then return end

    if accepted ~= true then
        if invite.inviterSource then Main.notify(invite.inviterSource, 'info', nil, ('%s declined the invite.'):format(player.name)) end
        return
    end
    if invite.inviterSource then
        local inviter = Bridge.getPlayer(invite.inviterSource)
        local isNear = inviter and inviter.id == invite.by.id
            and Utils.distance(GetEntityCoords(GetPlayerPed(src)), GetEntityCoords(GetPlayerPed(invite.inviterSource))) <= Config.hire.distance * 2
        if not isNear then return Main.notify(src, 'warning', nil, 'You moved too far away from the person hiring you.') end
    end
    local ok, reason = hire(player, job, invite.grade, invite.by)
    if not ok then return Main.notify(src, 'error', nil, reason) end
    Main.notify(src, 'success', job.label, ('You are now %s.'):format(job.grades[invite.grade].label))
end)

Security.register('employees:nearby', { permission = 'hireEmployees' }, function(ctx)
    local list = {}
    local origin = GetEntityCoords(GetPlayerPed(ctx.src))
    for _, player in ipairs(Bridge.getPlayers()) do
        local distance = Utils.distance(origin, GetEntityCoords(GetPlayerPed(player.source)))
        if player.source ~= ctx.src and distance <= Config.hire.distance and player.job.name ~= ctx.job.name then
            local company = Registry.get(player.job.name)
            list[#list + 1] = {
                serverId = player.source, name = player.name, distance = math.floor(distance * 10 + 0.5) / 10,
                job = company and company.label or 'Unemployed',
            }
        end
    end
    table.sort(list, function(a, b) return a.distance < b.distance end)
    return { players = list }
end)

local function checkHireGrade(ctx, raw)
    local grade = Utils.toInt(raw, 0)
    if not grade or not ctx.job.grades[grade] then return nil, 'Pick a rank first.' end
    if not Security.outranks(ctx, grade) then return nil, 'You can only hire into ranks below your own.' end
    return grade
end

Security.register('employees:invite', { permission = 'hireEmployees', limit = { 4, 10 } }, function(ctx, data)
    local grade, reason = checkHireGrade(ctx, data.grade)
    if not grade then return false, reason end
    local target = Bridge.getPlayer(Utils.toInt(data.serverId, 1) or -1)
    if not target or target.source == ctx.src then return false, 'That player is not available.' end
    if target.job.name == ctx.job.name then return false, 'They already work here.' end
    local distance = Utils.distance(GetEntityCoords(GetPlayerPed(ctx.src)), GetEntityCoords(GetPlayerPed(target.source)))
    if distance > Config.hire.distance then return false, 'They are too far away.' end
    local pending = pendingHires[target.source]
    if pending and os.time() <= pending.expires then return false, 'They are already answering an invite.' end
    sendHirePrompt(target, ctx.job.name, grade, { id = ctx.id, name = ctx.name }, nil, ctx.src)
    return { message = ('Invite sent to %s.'):format(target.name) }
end)

Security.register('employees:inviteOffline', { permission = 'hireEmployees', limit = { 4, 10 } }, function(ctx, data)
    local grade, reason = checkHireGrade(ctx, data.grade)
    if not grade then return false, reason end
    local citizenId = Utils.toText(data.citizenid, 80)
    if not citizenId then return false, 'Enter a citizen ID.' end
    if Bridge.getPlayerById(citizenId) then return false, 'They are online. Invite them in person.' end
    local character = Bridge.findCharacter(citizenId)
    if not character then return false, 'No character with that ID.' end
    if Roster.member(ctx.job.name, character.id) then return false, 'They already work here.' end
    DB.query("DELETE FROM bossmenu_queue WHERE citizenid = ? AND job = ? AND action = 'invite'", { character.id, ctx.job.name })
    Main.queue(character.id, ctx.job.name, 'invite', { grade = grade, byId = ctx.id, byName = ctx.name }, Config.hire.offlineInviteDays)
    Audit.log(ctx.job.name, ctx, 'invite', ('Offline invite as %s'):format(ctx.job.grades[grade].label), { targetId = character.id, targetName = character.name })
    return { message = ('%s gets the invite on their next login.'):format(character.name) }
end)

--[[ Staff ------------------------------------------------------------------]]

Security.register('employees:list', { permission = { 'viewStats', 'hireEmployees', 'fireEmployees', 'promoteEmployees', 'manageSalaries' } }, function(ctx)
    local job, hours, seen = ctx.job, {}, {}
    Duty.flush(30)
    for _, row in ipairs(DB.query('SELECT citizenid, SUM(seconds) AS total FROM bossmenu_attendance WHERE job = ? GROUP BY citizenid', { job.name })) do
        hours[row.citizenid] = tonumber(row.total) or 0
    end
    for _, row in ipairs(DB.query('SELECT citizenid, UNIX_TIMESTAMP(last_seen) AS seen FROM bossmenu_employees WHERE job = ?', { job.name })) do
        seen[row.citizenid] = tonumber(row.seen)
    end
    local rows = {}
    for _, member in ipairs(Roster.list(job.name)) do
        local grade = job.grades[member.grade]
        local record = Registry.staffRecord(job.name, member.id)
        local salary, isCustom = Roster.salary(job, member)
        rows[#rows + 1] = {
            citizenid = member.id, name = member.name, serverId = member.source, online = member.source ~= nil,
            onDuty = member.isActive and Duty.isOnDuty(member.source) or false,
            idle = member.isActive and Duty.isIdle(member.source) or false,
            grade = member.grade, gradeLabel = grade and grade.label or 'Unknown rank', salary = salary, customSalary = isCustom,
            overrides = record and record.permissions or nil, seconds = hours[member.id] or 0, lastSeen = seen[member.id],
            editable = Security.outranks(ctx, member.grade),
        }
    end
    return { rows = rows, grades = Main.describeGrades(job), societyPayroll = job.societyPayroll }
end)

Security.register('employees:detail', { permission = { 'viewStats', 'manageSalaries', 'promoteEmployees' } }, function(ctx, data)
    local member = Roster.member(ctx.job.name, data.citizenid)
    if not member then return false, 'They no longer work here.' end
    Duty.flush(30)
    local week = os.date('%Y-%m-%d', os.time() - 6 * 86400)
    local since = DB.single('SELECT UNIX_TIMESTAMP(hired_at) AS at FROM bossmenu_employees WHERE job = ? AND citizenid = ?', { ctx.job.name, member.id })
    return {
        hiredAt = since and tonumber(since.at) or nil,
        weekSeconds = tonumber(DB.scalar('SELECT SUM(seconds) FROM bossmenu_attendance WHERE job = ? AND citizenid = ? AND day >= ?', { ctx.job.name, member.id, week })) or 0,
        shifts = DB.query([[SELECT clock_in AS clockIn, clock_out AS clockOut, active_seconds AS active, idle_seconds AS idle
            FROM bossmenu_shifts WHERE job = ? AND citizenid = ? ORDER BY clock_in DESC LIMIT 10]], { ctx.job.name, member.id }),
    }
end)

--- Shared opening of every staff action: fresh lookup, rank guard, one action per person at a time.
local function withMember(ctx, citizenId, action)
    if type(citizenId) ~= 'string' then return false, 'Pick an employee first.' end
    return Security.withLock('staff:' .. citizenId, function()
        local member = Roster.member(ctx.job.name, citizenId)
        if not member then return false, 'They no longer work here.' end
        if not Security.outranks(ctx, member.grade) then return false, 'You can only manage ranks below your own.' end
        return action(member)
    end)
end

local function changeGrade(ctx, member, grade)
    local job = ctx.job
    if not job.grades[grade] then return false, 'That rank does not exist.' end
    if not Security.outranks(ctx, grade) then return false, 'You can only promote up to the rank below your own.' end
    if grade == member.grade then return false, 'They already have that rank.' end
    local isPromotion = grade > member.grade
    local before = job.grades[member.grade]
    if Bridge.setJob(member.id, member.source, job.name, grade) == false then return false, 'The framework refused the rank change.' end
    Multijob.set(member.id, job.name, grade)
    Roster.invalidate(job.name)
    local label = job.grades[grade].label
    Audit.log(job.name, ctx, isPromotion and 'promote' or 'demote',
        ('%s to %s'):format(before and before.label or 'Unknown', label), { targetId = member.id, targetName = member.name })
    Main.tell(member, job.name, isPromotion and 'success' or 'info', job.label, ('Your rank is now %s.'):format(label))
    Live.push(job.name, 'roster')
    return { message = ('%s is now %s.'):format(member.name, label) }
end

Security.register('employees:shift', { permission = 'promoteEmployees' }, function(ctx, data)
    local step = data.direction == 'up' and 1 or data.direction == 'down' and -1 or nil
    if not step then return false, 'Pick a direction.' end
    return withMember(ctx, data.citizenid, function(member)
        local numbers = Registry.sortedGrades(ctx.job)
        for index, number in ipairs(numbers) do
            if number == member.grade then
                local target = numbers[index + step]
                if not target then return false, step == 1 and 'They already have the highest rank.' or 'They already have the lowest rank.' end
                return changeGrade(ctx, member, target)
            end
        end
        return changeGrade(ctx, member, numbers[1]) -- stranded on a rank that no longer exists
    end)
end)

Security.register('employees:setGrade', { permission = 'promoteEmployees' }, function(ctx, data)
    local grade = Utils.toInt(data.grade, 0)
    if not grade then return false, 'Pick a rank first.' end
    return withMember(ctx, data.citizenid, function(member) return changeGrade(ctx, member, grade) end)
end)

local function saveStaffField(job, member, column, stored, field, value)
    DB.query(('INSERT INTO bossmenu_employees (job, citizenid, name, %s) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE %s = VALUES(%s)')
        :format(column, column, column), { job.name, member.id, member.name, stored })
    Registry.staff[job.name] = Registry.staff[job.name] or {}
    local record = Registry.staff[job.name][member.id] or { salary = -1 }
    record[field] = value
    Registry.staff[job.name][member.id] = record
end

Security.register('employees:salary', { permission = 'manageSalaries' }, function(ctx, data)
    local isReset = data.reset == true
    local salary = isReset and -1 or Utils.toInt(data.salary, 0, Config.salary.max)
    if not salary then return false, ('Salary must be between 0 and %s.'):format(Utils.money(Config.salary.max)) end
    return withMember(ctx, data.citizenid, function(member)
        local before = Roster.salary(ctx.job, member)
        saveStaffField(ctx.job, member, 'salary', salary, 'salary', salary)
        local after = Roster.salary(ctx.job, member)
        Audit.log(ctx.job.name, ctx, 'salary', ('%s to %s%s'):format(Utils.money(before), Utils.money(after), isReset and ' (rank default)' or ''),
            { targetId = member.id, targetName = member.name })
        Main.tell(member, ctx.job.name, 'info', ctx.job.label, ('Your salary is now %s per paycheck.'):format(Utils.money(after)))
        Live.push(ctx.job.name, 'roster')
        return { message = ('%s now earns %s.'):format(member.name, Utils.money(after)) }
    end)
end)

Security.register('employees:permissions', { owner = true }, function(ctx, data)
    local overrides = Permissions.sanitize(data.overrides)
    return withMember(ctx, data.citizenid, function(member)
        local stored = next(overrides) and json.encode(overrides) or ''
        saveStaffField(ctx.job, member, 'permissions', stored, 'permissions', next(overrides) and overrides or nil)
        local parts = {}
        for _, entry in ipairs(Permissions.LIST) do
            if overrides[entry.key] ~= nil then parts[#parts + 1] = (overrides[entry.key] and '+' or '-') .. entry.key end
        end
        Audit.log(ctx.job.name, ctx, 'permissions', #parts > 0 and table.concat(parts, ' ') or 'Overrides cleared',
            { targetId = member.id, targetName = member.name })
        if member.source then Main.pushSelf(member.source) end
        Live.push(ctx.job.name, 'roster')
        return { message = ('Permissions saved for %s.'):format(member.name) }
    end)
end)

Security.register('employees:fire', { permission = 'fireEmployees' }, function(ctx, data)
    return withMember(ctx, data.citizenid, function(member)
        if member.source == ctx.src then return false, 'You cannot fire yourself.' end
        local job = ctx.job
        if Bridge.dismiss(member.id, member.source, job.name) == false then return false, 'The framework refused the job change.' end
        Multijob.remove(member.id, job.name)
        Main.forgetStaff(job.name, member.id)
        Audit.log(job.name, ctx, 'fire', member.source and 'Dismissed while online' or 'Dismissed while offline',
            { targetId = member.id, targetName = member.name })
        Inbox.push(job.name, 'fire', 'info', 'Employee dismissed', ('%s was let go by %s.'):format(member.name, ctx.name))
        Main.tell(member, job.name, 'warning', job.label, 'You no longer work here.')
        Live.push(job.name, 'roster')
        return { message = ('%s no longer works here.'):format(member.name) }
    end)
end)

--[[ Dashboard --------------------------------------------------------------]]

function Main.activity(job, days)
    Duty.flush(30)
    local noon = os.time({ year = os.date('%Y'), month = os.date('%m'), day = os.date('%d'), hour = 12 })
    local first = os.date('%Y-%m-%d', noon - (days - 1) * 86400)
    local byDay = {}
    for _, row in ipairs(DB.query([[SELECT DATE_FORMAT(day, '%Y-%m-%d') AS label, COUNT(*) AS people, SUM(seconds) AS total
        FROM bossmenu_attendance WHERE job = ? AND day >= ? AND seconds > 0 GROUP BY day]], { job, first })) do
        byDay[row.label] = row
    end
    local list = {}
    for offset = days - 1, 0, -1 do
        local label = os.date('%Y-%m-%d', noon - offset * 86400)
        local row = byDay[label]
        list[#list + 1] = { day = label, count = row and tonumber(row.people) or 0, seconds = row and tonumber(row.total) or 0 }
    end
    return list
end

Security.register('dashboard:get', {}, function(ctx)
    local job, can = ctx.job, ctx.permissions
    local result = { quickAmounts = Config.quickAmounts }
    if can.viewStats or can.depositFunds or can.withdrawFunds or can.viewTransactions then
        result.balance = Banking.get(job.society)
    end
    if can.viewTransactions then result.recent = Finance.recent(job.name, 40) end
    if not can.viewStats then return result end
    local members, online = Roster.list(job.name), {}
    for _, member in ipairs(members) do
        if member.source and member.isActive then
            local grade = job.grades[member.grade]
            online[#online + 1] = {
                serverId = member.source, citizenid = member.id, name = member.name, gradeLabel = grade and grade.label or '',
                onDuty = Duty.isOnDuty(member.source), idle = Duty.isIdle(member.source),
            }
        end
    end
    result.stats = { employees = #members, ranks = #Registry.sortedGrades(job), revenueToday = Finance.revenue(job.name, true) }
    result.activity = Main.activity(job.name, 14)
    result.online = online
    return result
end)

--[[ Framework events -------------------------------------------------------]]

function Bridge.hooks.jobChanged(src)
    if not Main.ready then return end
    CreateThread(function()
        Wait(100) -- the framework finishes writing its own state first
        local player = Bridge.getPlayer(src)
        if not player then return end
        Duty.load(src, player)
        Main.pushSelf(src)
        local session = Security.sessions[src]
        if session and not session.admin and session.job ~= player.job.name then
            Security.close(src)
            TriggerClientEvent('bossmenu:forceClose', src)
        end
        if Registry.get(player.job.name) then
            Roster.invalidate(player.job.name)
            Live.push(player.job.name, 'roster')
        end
    end)
end

local function unload(src)
    pendingHires[src] = nil
    Duty.unload(src)
    Security.forget(src)
end

Bridge.hooks.unloaded = unload
AddEventHandler('playerDropped', function() unload(source) end)
