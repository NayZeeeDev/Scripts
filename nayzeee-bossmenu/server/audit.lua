-- Append-only audit trail, velocity alerts and the company inbox.
Audit = {}
Inbox = {}

local windows = {}

--- actor is a request context, a player, or nil for the system.
function Audit.log(job, actor, action, details, options)
    options = options or {}
    DB.insert([[INSERT INTO bossmenu_audit (job, action, severity, actor_id, actor_name, target_id, target_name, details)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)]], {
        job, action, options.severity or 'info',
        actor and actor.id or '', actor and actor.name or 'System',
        options.targetId or '', options.targetName or '', (details or ''):sub(1, 255),
    })
    Live.push(job, 'audit')
end

--- Online players of a company who may see alerts: the owner grade and grades with boss access.
local function getOwners(job)
    local owners = {}
    local company = Registry.get(job)
    if not company then return owners end
    for _, player in ipairs(Bridge.getPlayers()) do
        local grade = player.job.name == job and company.grades[player.job.grade]
        if grade and (grade.bossAccess or player.job.grade == company.topGrade) then owners[#owners + 1] = player end
    end
    return owners
end

--- Stores a company message and shows it to owners who are online. Owners who are offline get it on login.
--- isForAll also shows it to every other online employee.
function Inbox.push(job, kind, severity, title, message, isForAll)
    title, message = title:sub(1, 80), message:sub(1, 255)
    local id = DB.insert('INSERT INTO bossmenu_inbox (job, kind, severity, title, message, created_at) VALUES (?, ?, ?, ?, ?, ?)',
        { job, kind, severity, title, message, os.time() })
    if isForAll then
        for _, member in ipairs(Duty.staff(job)) do Main.notify(member.source, severity, title, message) end
    else
        for _, owner in ipairs(getOwners(job)) do Main.notify(owner.source, severity, title, message) end
    end
    Live.push(job, 'inbox')
    return id
end

function Inbox.unread(job, citizenId)
    return tonumber(DB.scalar([[SELECT COUNT(*) FROM bossmenu_inbox WHERE job = ? AND id >
        COALESCE((SELECT last_read FROM bossmenu_inbox_reads WHERE job = ? AND citizenid = ?), 0)]], { job, job, citizenId })) or 0
end

--- Flags one large move, or several smaller ones that add up inside the window.
function Audit.checkVelocity(job, actor, kind, amount)
    local limit = kind == 'order' and Config.alerts.singleOrder or Config.alerts.singleWithdrawal
    local key = ('%s:%s'):format(job, actor.id)
    local now, total, recent = os.time(), amount, {}
    for _, entry in ipairs(windows[key] or {}) do
        if now - entry.at < Config.alerts.windowMinutes * 60 then
            recent[#recent + 1] = entry
            total = total + entry.amount
        end
    end
    recent[#recent + 1] = { at = now, amount = amount }
    windows[key] = recent

    local reason
    if amount >= limit then
        reason = ('%s moved %s in a single %s.'):format(actor.name, Utils.money(amount), kind)
    elseif total >= Config.alerts.windowTotal then
        reason = ('%s moved %s within %d minutes.'):format(actor.name, Utils.money(total), Config.alerts.windowMinutes)
        windows[key] = {}
    end
    if not reason then return false end
    Audit.log(job, actor, 'alert', reason, { severity = 'alert' })
    Inbox.push(job, 'alert', 'warning', 'Unusual spending', reason)
    return true
end

Security.register('audit:list', { owner = true }, function(ctx, data)
    local size = 40
    local page = Utils.toInt(data.page, 1, 100000) or 1
    local where, values = 'job = ?', { ctx.job.name }
    local search = Utils.toText(data.search, 60)
    if search then
        where = where .. ' AND (actor_name LIKE ? OR target_name LIKE ? OR details LIKE ? OR action LIKE ?)'
        for _ = 1, 4 do values[#values + 1] = DB.like(search) end
    end
    if data.alertsOnly == true then where = where .. " AND severity = 'alert'" end
    local total = tonumber(DB.scalar('SELECT COUNT(*) FROM bossmenu_audit WHERE ' .. where, values)) or 0
    values[#values + 1] = size
    values[#values + 1] = (page - 1) * size
    local rows = DB.query([[SELECT id, action, severity, actor_name AS actor, target_name AS target, details,
        UNIX_TIMESTAMP(created_at) AS at FROM bossmenu_audit WHERE ]] .. where .. ' ORDER BY id DESC LIMIT ? OFFSET ?', values)
    return { rows = rows, total = total, page = page, pages = math.max(1, math.ceil(total / size)) }
end)

Security.register('inbox:list', {}, function(ctx)
    local lastRead = tonumber(DB.scalar('SELECT last_read FROM bossmenu_inbox_reads WHERE job = ? AND citizenid = ?', { ctx.job.name, ctx.id })) or 0
    local rows = DB.query('SELECT id, kind, severity, title, message, created_at AS at FROM bossmenu_inbox WHERE job = ? ORDER BY id DESC LIMIT 100', { ctx.job.name })
    for _, row in ipairs(rows) do row.unread = row.id > lastRead end
    return { rows = rows }
end)

Security.register('inbox:read', {}, function(ctx)
    local newest = tonumber(DB.scalar('SELECT MAX(id) FROM bossmenu_inbox WHERE job = ?', { ctx.job.name })) or 0
    DB.query('INSERT INTO bossmenu_inbox_reads (job, citizenid, last_read) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE last_read = VALUES(last_read)',
        { ctx.job.name, ctx.id, newest })
    return { unread = 0 }
end)
