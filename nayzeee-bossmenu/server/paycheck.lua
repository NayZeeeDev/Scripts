--[[ Replaces the framework paycheck. Active seconds build up while someone works, payday turns them into money.
     Each company books one ledger entry per payday, however many people were paid. ]]
Paycheck = { nextAt = 0 }

local function intervalSeconds() return Config.paycheck.intervalMinutes * 60 end

--- Pay for a number of active seconds.
function Paycheck.amount(salary, seconds)
    if seconds < Config.paycheck.minActiveMinutes * 60 then return 0 end
    if not Config.paycheck.prorate then return salary end
    return math.floor(salary * math.min(1, seconds / intervalSeconds()))
end

--- One row per online employee: what they earned so far and what payday brings if nothing changes.
local function getRows(job)
    local rows = {}
    local remaining = math.max(0, Paycheck.nextAt - os.time())
    for _, member in ipairs(Duty.staff(job.name)) do
        local player = Bridge.getPlayer(member.source)
        if player and player.id == member.id and player.job.name == job.name then
            local grade = job.grades[player.job.grade]
            local salary = Roster.salary(job, { id = member.id, grade = player.job.grade })
            local seconds = math.floor(Duty.accrual(job.name, member.id))
            local rate = member.isIdle and 0 or member.onDuty and 1 or Config.paycheck.offDutyRate
            rows[#rows + 1] = {
                source = member.source, citizenid = member.id, name = member.name, grade = player.job.grade,
                gradeLabel = grade and grade.label or '', salary = salary, seconds = seconds,
                status = member.isIdle and member.onDuty and 'idle' or member.onDuty and 'active' or 'off',
                earned = Paycheck.amount(salary, seconds),
                projected = Paycheck.amount(salary, math.min(intervalSeconds(), math.floor(seconds + remaining * rate))),
            }
        end
    end
    table.sort(rows, function(a, b)
        if a.grade ~= b.grade then return a.grade > b.grade end
        return a.name < b.name
    end)
    return rows
end

local function accrualQuery(job, row, seconds)
    return { 'UPDATE bossmenu_employees SET accrued_seconds = ? WHERE job = ? AND citizenid = ?', { seconds, job.name, row.citizenid } }
end

function Paycheck.payCompany(job)
    local due, total, queries = {}, 0, {}
    for _, row in ipairs(getRows(job)) do
        if row.earned > 0 then
            due[#due + 1] = row
            total = total + row.earned
            queries[#queries + 1] = accrualQuery(job, row, 0)
        end
    end
    if #due == 0 then return end

    local ok
    if job.societyPayroll then
        ok = Finance.move({ {
            job = job, amount = -total, type = 'payroll', reference = Finance.reference('PAY'),
            memo = ('Payroll for %d %s'):format(#due, #due == 1 and 'employee' or 'employees'),
        } }, queries)
    else
        ok = DB.transaction(queries)
    end
    if not ok then
        Inbox.push(job.name, 'payroll', 'warning', 'Payroll missed', ('The safe could not cover %s for %d staff. Their hours are kept.'):format(Utils.money(total), #due))
        for _, row in ipairs(due) do
            Main.notify(row.source, 'warning', 'Paycheck delayed', 'The company safe is too low. Your hours are saved for the next payday.')
        end
        return
    end

    local unpaid = 0
    for _, row in ipairs(due) do
        -- subtract instead of clearing: ticks that landed during the transaction still count
        Duty.setAccrual(job.name, row.citizenid, math.max(0, Duty.accrual(job.name, row.citizenid) - row.seconds))
        local player = Bridge.getPlayer(row.source)
        if player and player.id == row.citizenid and Bridge.addMoney(row.source, Config.playerAccount, row.earned, 'paycheck') then
            Main.notify(row.source, 'success', 'Paycheck', ('%s from %s.'):format(Utils.money(row.earned), job.label))
        else
            unpaid = unpaid + row.earned
            Duty.setAccrual(job.name, row.citizenid, row.seconds)
            DB.transaction({ accrualQuery(job, row, row.seconds) })
        end
    end
    if unpaid > 0 and job.societyPayroll then
        Finance.move({ { job = job, amount = unpaid, type = 'refund', memo = 'Payroll returned, employee left' } })
    end
end

function Paycheck.run()
    Paycheck.nextAt = os.time() + intervalSeconds()
    for _, job in pairs(Registry.jobs) do
        local ok, message = pcall(Paycheck.payCompany, job)
        if not ok then print(('^1[bossmenu] payroll for %s failed: %s^0'):format(job.name, message)) end
    end
end

function Paycheck.start()
    if not Config.paycheck.enabled then return end
    Paycheck.nextAt = os.time() + intervalSeconds()
    CreateThread(function()
        while true do
            Wait(5000)
            if os.time() >= Paycheck.nextAt then Paycheck.run() end
        end
    end)
end

Security.register('payroll:forecast', { permission = 'manageSalaries' }, function(ctx)
    local rows, total = getRows(ctx.job), 0
    for _, row in ipairs(rows) do
        row.source = nil
        row.editable = Security.outranks(ctx, row.grade)
        total = total + row.projected
    end
    return {
        enabled = Config.paycheck.enabled, rows = rows, total = total, balance = Banking.get(ctx.job.society),
        funded = ctx.job.societyPayroll, nextAt = Paycheck.nextAt, now = os.time(), minutes = Config.paycheck.intervalMinutes,
        grades = Main.describeGrades(ctx.job), bonusMax = Config.bonus.maxPerEmployee,
    }
end)

Security.register('payroll:bonus', { permission = 'manageSalaries', limit = { 3, 10 } }, function(ctx, data)
    local job = ctx.job
    local amount = Utils.toInt(data.amount, 1, Config.bonus.maxPerEmployee)
    if not amount then return false, ('A bonus can be up to %s each.'):format(Utils.money(Config.bonus.maxPerEmployee)) end
    local grade = data.target == 'grade' and Utils.toInt(data.grade, 0) or nil
    local recipients = {}
    for _, player in ipairs(Bridge.getPlayers()) do
        local isTarget = (data.target == 'employee' and player.id == data.citizenid) or (grade and player.job.grade == grade)
        if isTarget and player.job.name == job.name and Security.outranks(ctx, player.job.grade) then recipients[#recipients + 1] = player end
    end
    if #recipients == 0 then return false, 'Nobody below your rank matches. Bonuses reach online staff only.' end

    local total = amount * #recipients
    local label = grade and ('%s rank'):format(job.grades[grade] and job.grades[grade].label or 'Unknown') or recipients[1].name
    local memo = ('Bonus for %s%s'):format(label, Utils.toText(data.memo, 80) and (': ' .. Utils.toText(data.memo, 80)) or '')
    local ok, reason = Finance.move({ { job = job, amount = -total, type = 'bonus', actor = ctx, memo = memo, reference = Finance.reference('BON') } })
    if not ok then return false, reason end
    local unpaid = 0
    for _, player in ipairs(recipients) do
        if Bridge.addMoney(player.source, Config.playerAccount, amount, 'company bonus') then
            Main.notify(player.source, 'success', 'Bonus received', ('%s from %s.'):format(Utils.money(amount), job.label))
        else
            unpaid = unpaid + amount
        end
    end
    if unpaid > 0 then Finance.move({ { job = job, amount = unpaid, type = 'refund', actor = ctx, memo = 'Bonus returned, employee left' } }) end
    Audit.log(job.name, ctx, 'bonus', ('%s · %d x %s'):format(label, #recipients, Utils.money(amount)))
    Audit.checkVelocity(job.name, ctx, 'bonus', total)
    return { message = ('%s paid to %d %s.'):format(Utils.money(total - unpaid), #recipients, #recipients == 1 and 'employee' or 'employees') }
end)
