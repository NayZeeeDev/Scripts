Finance = {}

local HISTORY_PAGE = 40
local CSV_LIMIT = 2000
local TYPES = {
    deposit = 'Deposit', withdraw = 'Withdrawal', payroll = 'Payroll', bonus = 'Bonus', order = 'Store order',
    refund = 'Refund', transfer_in = 'Transfer in', transfer_out = 'Transfer out', external = 'External',
}
local REVENUE_TYPES = "('deposit', 'transfer_in', 'external')"

function Finance.reference(prefix)
    local alphabet, code = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789', {}
    for index = 1, 8 do
        local position = math.random(#alphabet)
        code[index] = alphabet:sub(position, position)
    end
    return prefix .. '-' .. table.concat(code)
end

local function ledgerQuery(leg)
    return {
        'INSERT INTO bossmenu_ledger (job, type, amount, actor_id, actor_name, memo, reference) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { leg.job.name, leg.type, leg.amount, leg.actor and leg.actor.id or '', leg.actor and leg.actor.name or 'System',
            (leg.memo or ''):sub(1, 160), leg.reference or '' },
    }
end

--- Balances and ledger share one transaction, so either everything is written or nothing is.
local function moveAtomic(legs, extra)
    local queries = {}
    for _, leg in ipairs(legs) do
        local build = leg.amount < 0 and Banking.adapter.removeQuery or Banking.adapter.addQuery
        queries[#queries + 1] = build(leg.job.society, math.abs(leg.amount))
        queries[#queries + 1] = ledgerQuery(leg)
    end
    for _, query in ipairs(extra or {}) do queries[#queries + 1] = query end
    return DB.transaction(queries)
end

local function apply(leg, amount)
    local method = amount < 0 and Banking.adapter.remove or Banking.adapter.add
    local ok, done = pcall(method, leg.job.society, math.abs(amount), leg.memo)
    return ok and done == true
end

--- External banking keeps its own balances: debit first, credit second, then record. Any failure is undone.
local function moveExternal(legs, extra)
    local done = {}
    local function undo()
        for _, leg in ipairs(done) do
            if not apply(leg, -leg.amount) then
                print(('^1[bossmenu] could not undo %d on %s, please correct it by hand^0'):format(leg.amount, leg.job.society))
            end
        end
        return false
    end
    table.sort(legs, function(a, b) return a.amount < b.amount end)
    for _, leg in ipairs(legs) do
        if not apply(leg, leg.amount) then return undo() end
        done[#done + 1] = leg
    end
    local queries = {}
    for _, leg in ipairs(legs) do queries[#queries + 1] = ledgerQuery(leg) end
    for _, query in ipairs(extra or {}) do queries[#queries + 1] = query end
    if not DB.transaction(queries) then return undo() end
    return true
end

local function lockAll(keys, index, action)
    if not keys[index] then return action() end
    return Security.withLock('society:' .. keys[index], function() return lockAll(keys, index + 1, action) end)
end

--[[ The only place society money changes.
     legs: { { job, amount (signed), type, actor, memo, reference }, ... }
     extra: queries that must succeed or fail together with the move.
     Returns true, or false and a reason.                                  ]]
function Finance.move(legs, extra)
    local keys, seen = {}, {}
    for _, leg in ipairs(legs) do
        if not seen[leg.job.society] then
            seen[leg.job.society] = true
            keys[#keys + 1] = leg.job.society
        end
    end
    table.sort(keys) -- fixed order, so two opposite transfers can never deadlock
    local ok, reason = lockAll(keys, 1, function()
        for _, leg in ipairs(legs) do
            if leg.amount < 0 and Banking.get(leg.job.society) < -leg.amount then return false, 'The safe does not hold that much.' end
        end
        local move = Banking.adapter.atomic and moveAtomic or moveExternal
        if not move(legs, extra) then return false, 'The payment failed. No money was moved.' end
        return true
    end)
    if not ok then return false, reason end
    for _, leg in ipairs(legs) do Live.push(leg.job.name, 'finance') end
    return true
end

--[[ Reading ---------------------------------------------------------------]]

local function midnight()
    return os.time({ year = os.date('%Y'), month = os.date('%m'), day = os.date('%d'), hour = 0 })
end

local LEDGER_COLUMNS = 'id, type, amount, actor_name AS actor, memo, reference, UNIX_TIMESTAMP(created_at) AS at'

local function normalizeRows(rows)
    for _, row in ipairs(rows) do row.amount, row.at = tonumber(row.amount), tonumber(row.at) end
    return rows
end

function Finance.recent(job, limit)
    return normalizeRows(DB.query('SELECT ' .. LEDGER_COLUMNS .. ' FROM bossmenu_ledger WHERE job = ? ORDER BY id DESC LIMIT ?', { job, limit }))
end

function Finance.revenue(job, isToday)
    local sql = 'SELECT SUM(amount) FROM bossmenu_ledger WHERE job = ? AND amount > 0 AND type IN ' .. REVENUE_TYPES
    if isToday then return tonumber(DB.scalar(sql .. ' AND created_at >= FROM_UNIXTIME(?)', { job, midnight() })) or 0 end
    return tonumber(DB.scalar(sql, { job })) or 0
end

local function buildFilter(job, data)
    local where, values = 'job = ?', { job }
    local search = Utils.toText(data.search, 60)
    if search then
        local id = tonumber((search:gsub('^#', '')))
        where = where .. ' AND (actor_name LIKE ? OR memo LIKE ? OR reference LIKE ? OR type LIKE ? OR id = ?)'
        for _ = 1, 3 do values[#values + 1] = DB.like(search) end
        values[#values + 1] = DB.like((search:gsub('%s+', '_')))
        values[#values + 1] = id and math.tointeger(id) or 0
    end
    if type(data.type) == 'string' and TYPES[data.type] then
        where = where .. ' AND type = ?'
        values[#values + 1] = data.type
    end
    local function addDate(raw, operator, offset)
        local year, month, day = tostring(raw or ''):match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
        if not year then return end
        where = where .. (' AND created_at %s FROM_UNIXTIME(?)'):format(operator)
        values[#values + 1] = os.time({ year = year, month = month, day = tonumber(day) + offset, hour = 0 })
    end
    addDate(data.from, '>=', 0)
    addDate(data.to, '<', 1)
    return where, values
end

local CATEGORY = {
    deposit = 'deposits', external = 'deposits', refund = 'orders', order = 'orders', withdraw = 'withdrawals',
    payroll = 'payroll', bonus = 'payroll', transfer_in = 'transfers', transfer_out = 'transfers',
}

Security.register('finance:overview', { permission = { 'viewTransactions', 'depositFunds', 'withdrawFunds' } }, function(ctx)
    local first = midnight() - 6 * 86400
    local days = {}
    for index = 0, 6 do
        days[index + 1] = { day = os.date('%Y-%m-%d', first + index * 86400 + 43200), inflow = {}, outflow = {} }
    end
    if ctx.permissions.viewTransactions then
        local rows = DB.query([[SELECT FLOOR((UNIX_TIMESTAMP(created_at) - ?) / 86400) AS slot, type, amount > 0 AS incoming, SUM(amount) AS total
            FROM bossmenu_ledger WHERE job = ? AND created_at >= FROM_UNIXTIME(?) GROUP BY slot, type, incoming]], { first, ctx.job.name, first })
        for _, row in ipairs(rows) do
            local day = days[math.min(7, (math.tointeger(tonumber(row.slot)) or 0) + 1)]
            local side = Utils.toBool(row.incoming) and day.inflow or day.outflow
            local category = CATEGORY[row.type] or 'withdrawals'
            if row.type == 'external' and side == day.outflow then category = 'withdrawals' end
            side[category] = (side[category] or 0) + math.abs(tonumber(row.total) or 0)
        end
    end
    local businesses = {}
    for name, job in pairs(Registry.jobs) do
        if name ~= ctx.job.name and job.society ~= ctx.job.society then businesses[#businesses + 1] = { name = name, label = job.label } end
    end
    table.sort(businesses, function(a, b) return a.label < b.label end)
    return { balance = Banking.get(ctx.job.society), days = days, businesses = businesses, types = TYPES, quickAmounts = Config.quickAmounts }
end)

Security.register('finance:history', { permission = 'viewTransactions' }, function(ctx, data)
    local page = Utils.toInt(data.page, 1, 100000) or 1
    local where, values = buildFilter(ctx.job.name, data)
    local totals = DB.single([[SELECT COUNT(*) AS total, SUM(IF(amount > 0, amount, 0)) AS incoming, SUM(IF(amount < 0, amount, 0)) AS outgoing
        FROM bossmenu_ledger WHERE ]] .. where, values)
    local total = tonumber(totals.total) or 0
    values[#values + 1] = HISTORY_PAGE
    values[#values + 1] = (page - 1) * HISTORY_PAGE
    return {
        rows = normalizeRows(DB.query('SELECT ' .. LEDGER_COLUMNS .. ' FROM bossmenu_ledger WHERE ' .. where .. ' ORDER BY id DESC LIMIT ? OFFSET ?', values)),
        total = total, page = page, pages = math.max(1, math.ceil(total / HISTORY_PAGE)),
        incoming = tonumber(totals.incoming) or 0, outgoing = math.abs(tonumber(totals.outgoing) or 0),
    }
end)

local function csvCell(value)
    local text = tostring(value)
    -- a leading = + - @ would run as a formula when the file is opened in a spreadsheet
    if text:find('^[=+%-@]') then text = "'" .. text end
    return '"' .. text:gsub('"', '""') .. '"'
end

Security.register('finance:export', { permission = 'viewTransactions', limit = { 3, 10 } }, function(ctx, data)
    local where, values = buildFilter(ctx.job.name, data)
    values[#values + 1] = CSV_LIMIT
    local rows = normalizeRows(DB.query('SELECT ' .. LEDGER_COLUMNS .. ' FROM bossmenu_ledger WHERE ' .. where .. ' ORDER BY id DESC LIMIT ?', values))
    if #rows == 0 then return false, 'Nothing to copy with these filters.' end
    local lines = { 'ID,Date,Type,Amount,Name,Memo,Reference' }
    for _, row in ipairs(rows) do
        lines[#lines + 1] = table.concat({
            row.id, os.date('%Y-%m-%d %H:%M', row.at), csvCell(TYPES[row.type] or row.type), row.amount,
            csvCell(row.actor), csvCell(row.memo), csvCell(row.reference),
        }, ',')
    end
    return { csv = table.concat(lines, '\n'), count = #rows, limited = #rows == CSV_LIMIT }
end)

--[[ Moving money ----------------------------------------------------------]]

Security.register('finance:deposit', { permission = 'depositFunds', limit = { 5, 5 } }, function(ctx, data)
    local amount = Utils.toInt(data.amount, 1, Config.maxTransaction)
    if not amount then return false, 'Enter a valid amount.' end
    if not Bridge.removeMoney(ctx.src, Config.playerAccount, amount, 'company deposit') then
        return false, ('You do not have %s.'):format(Utils.money(amount))
    end
    local ok, reason = Finance.move({ { job = ctx.job, amount = amount, type = 'deposit', actor = ctx, memo = Utils.toText(data.memo, 120) } })
    if not ok then
        Bridge.addMoney(ctx.src, Config.playerAccount, amount, 'company deposit returned')
        return false, reason
    end
    Audit.log(ctx.job.name, ctx, 'deposit', Utils.money(amount))
    return { balance = Banking.get(ctx.job.society), message = ('%s deposited.'):format(Utils.money(amount)) }
end)

Security.register('finance:withdraw', { permission = 'withdrawFunds', limit = { 5, 5 } }, function(ctx, data)
    local amount = Utils.toInt(data.amount, 1, Config.maxTransaction)
    if not amount then return false, 'Enter a valid amount.' end
    local memo = Utils.toText(data.memo, 120)
    local ok, reason = Finance.move({ { job = ctx.job, amount = -amount, type = 'withdraw', actor = ctx, memo = memo } })
    if not ok then return false, reason end
    if not Bridge.addMoney(ctx.src, Config.playerAccount, amount, 'company withdrawal') then
        Finance.move({ { job = ctx.job, amount = amount, type = 'refund', actor = ctx, memo = 'Withdrawal returned' } })
        return false, 'The payout failed. The money is back in the safe.'
    end
    Audit.log(ctx.job.name, ctx, 'withdraw', Utils.money(amount) .. (memo and (' · ' .. memo) or ''))
    Audit.checkVelocity(ctx.job.name, ctx, 'withdrawal', amount)
    return { balance = Banking.get(ctx.job.society), message = ('%s withdrawn.'):format(Utils.money(amount)) }
end)

Security.register('finance:transfer', { permission = 'withdrawFunds', limit = { 4, 10 } }, function(ctx, data)
    local amount = Utils.toInt(data.amount, 1, Config.maxTransaction)
    if not amount then return false, 'Enter a valid amount.' end
    local target = type(data.target) == 'string' and Registry.get(data.target)
    if not target then return false, 'Pick a business to pay.' end
    if target.name == ctx.job.name or target.society == ctx.job.society then return false, 'That business uses the same safe.' end
    local memo = Utils.toText(data.memo, 120) or 'Business transfer'
    local reference = Finance.reference('TX')
    local ok, reason = Finance.move({
        { job = ctx.job, amount = -amount, type = 'transfer_out', actor = ctx, memo = ('To %s: %s'):format(target.label, memo), reference = reference },
        { job = target, amount = amount, type = 'transfer_in', actor = ctx, memo = ('From %s: %s'):format(ctx.job.label, memo), reference = reference },
    })
    if not ok then return false, reason end
    Audit.log(ctx.job.name, ctx, 'transfer', ('%s to %s · %s'):format(Utils.money(amount), target.label, reference))
    Audit.log(target.name, ctx, 'transfer', ('%s from %s · %s'):format(Utils.money(amount), ctx.job.label, reference))
    Inbox.push(target.name, 'transfer', 'success', 'Transfer received', ('%s paid %s. %s'):format(ctx.job.label, Utils.money(amount), memo))
    Audit.checkVelocity(ctx.job.name, ctx, 'transfer', amount)
    return { balance = Banking.get(ctx.job.society), reference = reference, message = ('%s sent to %s.'):format(Utils.money(amount), target.label) }
end)

--[[ For other resources: fines, shop sales, invoices and so on -------------]]

local function externalMove(jobName, amount, memo)
    local job = Registry.get(jobName)
    if not Main.ready or not job or not amount then return false end
    local ok = Finance.move({ { job = job, amount = amount, type = 'external', actor = { id = '', name = GetInvokingResource() or 'System' }, memo = Utils.toText(memo, 120) } })
    return ok
end

exports('AddSocietyMoney', function(job, amount, memo) return externalMove(job, Utils.toInt(amount, 1), memo) end)
exports('RemoveSocietyMoney', function(job, amount, memo)
    local value = Utils.toInt(amount, 1)
    return externalMove(job, value and -value, memo)
end)
exports('GetSocietyBalance', function(job)
    local company = Registry.get(job)
    return company and Banking.get(company.society) or 0
end)
