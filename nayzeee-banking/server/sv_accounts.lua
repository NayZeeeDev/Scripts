if BankLocked then return end

-- ═══════════════════════════════════════════════════════════
--  ACCOUNTS · TRANSFERS · HISTORY
-- ═══════════════════════════════════════════════════════════

local function serialiseAccount(acc)
    return {
        id       = acc.id,
        number   = acc.account_number,
        type     = acc.type,
        label    = acc.label,
        balance  = acc.balance,
        frozen   = Bank.flag(acc.frozen),
        owner    = acc.owner,
        role     = acc.role or 'owner',
        can      = {
            deposit  = Bank.flag(acc.can_deposit, true),
            withdraw = Bank.flag(acc.can_withdraw, true),
            transfer = Bank.flag(acc.can_transfer, true)
        },
        meta     = acc.meta and json.decode(acc.meta) or {}
    }
end

-- ── the cashflow chart: money in and out by day, week and month ──
--  Every bucket is keyed the same way in Lua and in SQL (a date string), so a
--  day, week or month with nothing in it still gets its bar, at zero.

local DAYS, WEEKS, MONTHS = 14, 12, 12

--- Noon on a date, so stepping by days never trips over a clock change.
local function noon(t) return os.time({ year = t.year, month = t.month, day = t.day, hour = 12 }) end

local function fill(rows, buckets, index)
    for _, r in ipairs(rows or {}) do
        local b = buckets[index[r.k] or 0]
        if b then
            if r.direction == 'in' then b.income = tonumber(r.total) or 0
            else b.spending = tonumber(r.total) or 0 end
        end
    end
    return buckets
end

local function cashflow(accountId)
    local today = os.date('*t')
    local out = {}

    -- daily: the last two weeks
    local days, dayIndex = {}, {}
    for i = DAYS - 1, 0, -1 do
        local t = noon(today) - i * 86400
        days[#days + 1] = { key = os.date('%Y-%m-%d', t), label = i == 0 and 'Today' or os.date('%d', t):gsub('^0', ''),
            full = os.date('%A %d %B', t), income = 0, spending = 0 }
        dayIndex[days[#days].key] = #days
    end
    out.daily = fill(MySQL.query.await([[
        SELECT DATE_FORMAT(created_at, '%Y-%m-%d') AS k, direction, SUM(amount) AS total
        FROM nz_bank_transactions WHERE account_id = ? AND created_at >= ?
        GROUP BY k, direction]], { accountId, days[1].key }), days, dayIndex)

    -- weekly: twelve weeks, each starting on a Monday
    local monday = noon(today) - ((today.wday + 5) % 7) * 86400
    local weeks, weekIndex = {}, {}
    for i = WEEKS - 1, 0, -1 do
        local t = monday - i * 7 * 86400
        local finish = t + 6 * 86400
        weeks[#weeks + 1] = { key = os.date('%Y-%m-%d', t), label = i == 0 and 'This wk' or os.date('%d %b', t):gsub('^0', ''),
            full = ('%s to %s'):format(os.date('%d %b', t):gsub('^0', ''), os.date('%d %b', finish):gsub('^0', '')),
            income = 0, spending = 0 }
        weekIndex[weeks[#weeks].key] = #weeks
    end
    out.weekly = fill(MySQL.query.await([[
        SELECT DATE_FORMAT(DATE_SUB(DATE(created_at), INTERVAL WEEKDAY(created_at) DAY), '%Y-%m-%d') AS k,
               direction, SUM(amount) AS total
        FROM nz_bank_transactions WHERE account_id = ? AND created_at >= ?
        GROUP BY k, direction]], { accountId, weeks[1].key }), weeks, weekIndex)

    -- monthly: the last twelve months, by calendar month
    local months, monthIndex = {}, {}
    for i = MONTHS - 1, 0, -1 do
        local t = os.time({ year = today.year, month = today.month - i, day = 1, hour = 12 })
        months[#months + 1] = { key = os.date('%Y-%m', t), label = os.date('%b', t), full = os.date('%B %Y', t),
            income = 0, spending = 0 }
        monthIndex[months[#months].key] = #months
    end
    out.monthly = fill(MySQL.query.await([[
        SELECT DATE_FORMAT(created_at, '%Y-%m') AS k, direction, SUM(amount) AS total
        FROM nz_bank_transactions WHERE account_id = ? AND created_at >= ?
        GROUP BY k, direction]], { accountId, months[1].key .. '-01' }), months, monthIndex)

    return out
end

local function monthTotals(accountId)
    local row = MySQL.single.await([[
        SELECT
          COALESCE(SUM(CASE WHEN direction = 'in'  THEN amount END), 0) AS income,
          COALESCE(SUM(CASE WHEN direction = 'out' THEN amount END), 0) AS spending
        FROM nz_bank_transactions
        WHERE account_id = ? AND created_at >= DATE_FORMAT(NOW(), '%Y-%m-01')
    ]], { accountId })
    return tonumber(row and row.income) or 0, tonumber(row and row.spending) or 0
end

-- ═══════════════════════════════════════════════════════════
--  MAIN PAYLOAD
-- ═══════════════════════════════════════════════════════════
--- Read an optional part of the payload without letting it take the
--- whole thing down. A feature that errors comes back nil, which the
--- UI already treats as "not available", instead of leaving the
--- player looking at "your account is still being set up".
local function optional(name, fn, ...)
    local ok, result = pcall(fn, ...)
    if ok then return result end

    Console.log('error', '%s failed and was left out of the payload: %s', name, tostring(result))
    return nil
end

function Bank.buildPayload(src, context)
    local xPlayer = Bank.getPlayer(src)
    if not xPlayer then return nil end

    local identifier = xPlayer.identifier
    Bank.ensurePlayer(xPlayer)

    local societies = Bank.societyJobs(xPlayer)
    local accounts = Bank.getAccessible(identifier, societies)
    local personal = Bank.getPersonal(identifier)
    local savings  = Bank.getSavings(identifier)

    local list = {}
    for _, a in ipairs(accounts) do list[#list + 1] = serialiseAccount(a) end

    local income, spending = monthTotals(personal.id)

    local settings = MySQL.single.await('SELECT * FROM nz_bank_settings WHERE identifier = ?', { identifier }) or {}
    local credit   = MySQL.single.await('SELECT * FROM nz_bank_credit WHERE identifier = ?', { identifier }) or {}

    return {
        context   = context or 'bank',
        player    = {
            name  = Bank.fullName(xPlayer),
            jobs  = Bank.jobsFor(xPlayer),
            job   = xPlayer.job.label or xPlayer.job.name,
            grade = xPlayer.job.grade_label or '',
            cash  = Bank.getCash(xPlayer)
        },
        accounts  = list,
        primary   = personal and personal.id or nil,
        savingsId = savings and savings.id or nil,
        summary   = {
            balance  = personal and personal.balance or 0,
            savings  = savings and savings.balance or 0,
            income   = income,
            spending = spending
        },
        cashflow  = cashflow(personal.id),
        cards     = Bank.getCardsForPlayer(identifier, societies),
        loans     = optional('loans', Bank.getLoanState, identifier)
                    or { active = {}, defaulted = 0, defaultedOwed = 0 },
        credit    = {
            score = credit.score or Config.Credit.starting,
            band  = Bank.creditBand(credit.score or Config.Credit.starting),
            onTime = credit.on_time or 0,
            late   = credit.late or 0,
            report = optional('credit report', Bank.creditReport, identifier)
        },
        savings   = Bank.getSavingsState(identifier),
        tier      = optional('account tiers', Bank.tierState, identifier, personal),
        overdraft = optional('overdraft', Bank.getOverdraftState, identifier, personal),
        bills     = Bank.getBills(identifier),
        scheduled = optional('scheduled transfers', Bank.getScheduled, identifier),
        market    = optional('the market', Bank.getMarketState, identifier),
        payroll   = societies[1] and optional('payroll', Bank.getPayroll, societies[1]) or nil,
        settings  = {
            directDeposit = Bank.flag(settings.direct_deposit, true),
            autoPayBills  = Bank.flag(settings.auto_pay_bills, false),
            autoPayLoans  = Bank.flag(settings.auto_pay_loans, true),
            notifications = Bank.flag(settings.notifications, true)
        },
        config    = {
            serverName      = Config.ServerName,
            ui              = Bank.uiConfig(),
            intro           = Config.Intro,
            features        = {
                cards   = Config.Cards.enabled,
                savings = Config.Savings.enabled,
                loans   = Config.Loans.enabled,
                bills   = Config.Bills.enabled,
                market  = Config.Market.enabled,
                overdraft  = Config.Overdraft and Config.Overdraft.enabled or false,
                statements = Config.Statements and Config.Statements.enabled or false,
                business   = not Config.Phone or Config.Phone.business ~= false,
                tiers      = Bank.tiersOn and Bank.tiersOn() or false,
            },
            pocketCap       = Config.Pocket and Config.Pocket.cap or 0,
            digitalAt       = Config.Digital and Config.Digital.threshold or 0,
            currency        = Config.Currency,
            currencyRight   = Config.CurrencyRight or false,
            paper           = (Config.Paper and Config.Paper.enabled and Bank.inventory() ~= 'esx') or false,
            statementFee    = (Config.Statements and Config.Statements.fee) or 0,
            expressThreshold= (Config.Cards.express and Config.Cards.express.threshold) or 0,
            numberChangeCost= Config.Accounts.numberChangeCost or 0,
            payrollMode     = Config.Payroll.mode,
            hours           = Config.WorkingHours.enabled and {
                open = Config.WorkingHours.openHour, close = Config.WorkingHours.closeHour } or nil,
            transferFee     = Config.Accounts.transferFee,
            maxSharedMembers= Config.Accounts.maxSharedMembers,
            sharedCost      = Config.Accounts.sharedCreationCost,
            cardPrice       = Config.Cards.price,
            cardLimits      = Config.Cards.limitOptions,
            cardSkins       = Config.Cards.skins,
            maxCards        = Config.Cards.maxPerAccount,
            loanTiers       = Config.Loans.tiers,
            savingsRate     = Config.Savings.interestRate,
            intervals       = Bank.scheduleIntervals,
            statementPeriods= Bank.periodList and Bank.periodList() or {},
            atmMax          = Config.ATM.maxWithdraw,
            jointCardLimit  = Config.Cards.member.limit,
            cardTypes       = Config.CardTypes,
            creditCards     = {
                minPaymentPct = Config.CreditCards.minPaymentPct,
                dueMinutes    = Config.CreditCards.dueMinutes,
                lateFee       = Config.CreditCards.lateFee
            },
            version         = GetResourceMetadata(GetCurrentResourceName(), 'version', 0)
        }
    }
end

--- At a machine only the card's own account is on screen, the way a real ATM
--- works. That is also what lets someone else's card (and its PIN) work there.
local function atmView(src, payload)
    local atm = Bank.atmSession(src)
    if not atm or not atm.accountId then return payload end

    local acc = Bank.getAccountById(atm.accountId)
    if not acc then return payload end
    local view = serialiseAccount(acc)
    if atm.foreign then view.owner, view.role = nil, 'card' end

    -- the overdraft line belongs to the player's personal account; show it only for that one
    if atm.foreign or acc.id ~= payload.primary then payload.overdraft = nil end
    payload.accounts = { view }

    -- your own card also reaches your own savings, like a real machine;
    -- someone else's card reaches nothing of yours
    if atm.foreign then
        payload.cards, payload.payees = {}, {}
        -- an empty savings record rather than none, so the screen has something to read
        payload.savings, payload.savingsId = { open = false, balance = 0, rate = 0, goal = 0 }, nil
        payload.summary.savings = 0
    elseif payload.savingsId and payload.savingsId ~= acc.id then
        local sav = Bank.getAccountById(payload.savingsId)
        if sav then payload.accounts[2] = serialiseAccount(sav) end
    end

    -- the chart and the month's figures describe the account the card is on
    if acc.id ~= payload.primary then
        payload.cashflow = optional('cashflow', cashflow, acc.id) or payload.cashflow
        local okTotals, income, spending = pcall(monthTotals, acc.id)
        if okTotals then payload.summary.income, payload.summary.spending = income, spending end
    end

    payload.primary = acc.id
    payload.summary.balance = acc.balance
    return payload
end

Bank.callback('nz_bank:getData', function(src, context)
    local payload = Bank.buildPayload(src, context)
    if not payload then return nil end
    payload.payees = optional('payees', Bank.getPayees, Bank.getPlayer(src).identifier) or {}
    if context == 'atm' then payload = atmView(src, payload) end
    return payload
end)

--- Who may move this account's money from where the player is standing:
--- their own access, or the card in the ATM they are at.
local function moneyAccess(src, accountId, point)
    local atm = point == 'atm' and Bank.atmSession(src) or nil
    -- a machine with a card in it works on that card's account, plus your own
    -- savings when the card is yours
    if atm and atm.accountId and Bank.id(accountId) ~= atm.accountId then
        local xPlayer = Bank.getPlayer(src)
        local sav = not atm.foreign and xPlayer and Bank.getSavings(xPlayer.identifier)
        if not sav or sav.id ~= Bank.id(accountId) then
            return nil, nil, 'This machine only works on the card\'s account.'
        end
    end
    local acc, perms = Bank.access(src, accountId)
    if not acc then acc, perms = Bank.cardAccess(src, accountId) end
    if not acc then return nil, nil, 'You cannot use this account.' end
    return acc, perms, nil, atm
end

-- ═══════════════════════════════════════════════════════════
--  DEPOSIT / WITHDRAW
-- ═══════════════════════════════════════════════════════════
Bank.callback('nz_bank:deposit', function(src, accountId, amount, fromMachine)
    local xPlayer = Bank.getPlayer(src)
    amount = Bank.round(amount)
    if not xPlayer or amount <= 0 then return { ok = false, msg = 'Enter a valid amount.' } end

    local point, why = Bank.cashPoint(src)
    if not point then return { ok = false, msg = why } end
    -- a machine that lost its session must not carry on as a branch counter
    if fromMachine and point ~= 'atm' then return { ok = false, msg = 'The machine lost your session. Take your card and start again.' } end

    local acc, perms, err = moneyAccess(src, accountId, point)
    if not acc then return { ok = false, msg = err } end
    if not perms.deposit then return { ok = false, msg = 'You do not have deposit rights here.' } end
    if Bank.flag(acc.frozen) then return { ok = false, msg = 'This account is frozen.' } end

    if acc.type == 'savings' and (acc.balance + amount) > Bank.savingsCap(acc.owner) then
        return { ok = false, msg = 'That exceeds the savings limit.' }
    end

    if Bank.getCash(xPlayer) < amount then
        return { ok = false, msg = 'You are not carrying that much cash.' }
    end
    if not Bank.removeCash(xPlayer, amount) then
        return { ok = false, msg = 'Could not take the cash.' }
    end

    local ok = Bank.credit(accountId, amount, {
        category = 'deposit',
        label    = acc.type == 'savings' and 'Savings deposit' or 'Account deposit',
        actor    = xPlayer.identifier,
        actorName= Bank.fullName(xPlayer)
    })
    if not ok then
        -- the cash is already out of their pockets: back into them, or, if it
        -- will not fit, into the account after all, never nowhere
        if Bank.addCash(xPlayer, amount) == false then
            Bank.creditOwed(accountId, amount, { category = 'deposit', label = 'Deposit (cash would not fit back)' })
            return { ok = false, msg = 'Deposit failed and the cash would not fit back, so it went into the account.' }
        end
        return { ok = false, msg = 'Deposit failed. Cash returned.' }
    end

    if acc.type == 'savings' then Bank.trackSavings(acc.id, amount, 0) end

    Bank.log('deposit', 'Deposit',
        ('**%s** deposited **%s%s** into %s'):format(Bank.fullName(xPlayer), Config.Currency, amount, acc.label))

    local done = ('Deposited %s%s.'):format(Config.Currency, amount)
    -- at a branch the money is in the account already; the teller still takes the
    -- notes off the counter and counts them, and says so when they are done
    -- (an ATM screen says so: a machine near a branch never hands over to the teller)
    if point == 'bank' and not fromMachine and Bank.tellerOn and Bank.tellerOn() then
        return { ok = true, msg = 'The teller is counting your deposit.', teller = { kind = 'deposit', amount = amount, done = done } }
    end
    return { ok = true, msg = done }
end)

--- A withdrawal at a cash point the caller has already found. `dry` runs every
--- check and moves nothing: a branch withdrawal is checked when it is asked for
--- and only happens once the player picks the cash up off the counter.
function Bank.withdrawAt(src, xPlayer, accountId, amount, point, dry)
    local fromATM = point == 'atm'

    local acc, perms, err, atm = moneyAccess(src, accountId, point)
    if not acc then return { ok = false, msg = err } end
    if not perms.withdraw then return { ok = false, msg = 'You do not have withdrawal rights here.' } end
    if Bank.flag(acc.frozen) then return { ok = false, msg = 'This account is frozen.' } end

    if acc.type == 'savings' and Bank.vaultOn and Bank.vaultOn() then
        return { ok = false, msg = 'Money in the Vault cannot be taken out as cash.' }
    end
    local pocket = Config.Pocket and Config.Pocket.cap or 0
    if pocket > 0 and Bank.getCash(xPlayer) + amount > pocket then
        local room = math.max(0, pocket - Bank.getCash(xPlayer))
        return { ok = false, msg = room > 0
            and ('You can only carry %s%s in cash. Take out %s%s or less.'):format(Config.Currency, pocket, Config.Currency, room)
            or ('You are already carrying the most cash allowed (%s%s).'):format(Config.Currency, pocket) }
    end

    local cap = Config.Accounts.withdrawLimits[acc.type] or 0
    if cap > 0 and amount > cap then
        return { ok = false, msg = ('Single withdrawals here are capped at %s%s.'):format(Config.Currency, cap) }
    end

    local fee = 0
    if fromATM then
        if amount > Config.ATM.maxWithdraw then
            return { ok = false, msg = ('ATMs release up to %s%s at a time.'):format(Config.Currency, Config.ATM.maxWithdraw) }
        end
        fee = Bank.round(amount * Config.ATM.withdrawFee)
    end
    if acc.type == 'savings' then
        fee = fee + Bank.round(amount * Config.Savings.withdrawFee)
    end

    if dry then
        -- savings and the overdraft line count only where they would really cover it
        local room = Bank.overdraftHeadroom and Bank.overdraftHeadroom(acc) or 0
        if not Config.Accounts.allowNegative and acc.balance + room < amount + fee then
            return { ok = false, msg = 'Not enough in the account.' }
        end
        return { ok = true }
    end

    -- someone else's card spends inside that card's daily limit
    if atm and atm.foreign and atm.cardId then
        local within, limitWhy = Bank.serial(Bank.cardKey(atm.cardId), Bank.spendOnCard, atm.cardId, amount)
        if not within then
            return { ok = false, msg = limitWhy == 'limit' and 'That would break the daily limit on this card.'
                or 'This card was declined.' }
        end
    end

    -- one row for what left the account; the fee is named on it rather than
    -- logged again on its own, which made statements count it twice
    local wlabel = fromATM and 'ATM withdrawal' or 'Account withdrawal'
    if fee > 0 then wlabel = ('%s (incl. %s%s fee)'):format(wlabel, Config.Currency, fee) end
    local ok, res = Bank.debit(accountId, amount + fee, {
        category = 'withdraw',
        label    = wlabel,
        actor    = xPlayer.identifier,
        actorName= Bank.fullName(xPlayer)
    })
    local spent = atm and atm.foreign and atm.cardId
    if not ok then
        if spent then Bank.unspendOnCard(atm.cardId, amount) end
        return { ok = false, msg = res == 'insufficient' and 'Not enough in the account.' or 'Withdrawal failed.' }
    end

    -- no room for the cash (a full inventory): the money goes back in the account
    if not Bank.addCash(xPlayer, amount) then
        if spent then Bank.unspendOnCard(atm.cardId, amount) end
        Bank.creditOwed(accountId, amount + fee, { category = 'withdraw', label = 'Withdrawal reversed' })
        return { ok = false, msg = 'You have no room for the cash. Nothing was taken.' }
    end


    Bank.log('withdraw', 'Withdrawal',
        ('**%s** withdrew **%s%s** from %s%s'):format(
            Bank.fullName(xPlayer), Config.Currency, amount, acc.label, fromATM and ' (ATM)' or ''))

    return { ok = true, msg = ('Withdrew %s%s.'):format(Config.Currency, amount), fee = fee }
end

Bank.callback('nz_bank:withdraw', function(src, accountId, amount, fromMachine)
    local xPlayer = Bank.getPlayer(src)
    amount = Bank.round(amount)
    if not xPlayer or amount <= 0 then return { ok = false, msg = 'Enter a valid amount.' } end

    -- the ATM fee and cap follow where the player really is, not what the client says
    local point, why = Bank.cashPoint(src)
    if not point then return { ok = false, msg = why } end
    if fromMachine and point ~= 'atm' then return { ok = false, msg = 'The machine lost your session. Take your card and start again.' } end

    -- at a branch the teller counts it out and the player picks it up (sv_teller.lua).
    -- A request from an ATM screen never does: the machine pays out itself, and
    -- a Fleeca wall unit sits well inside a branch's range.
    if point == 'bank' and not fromMachine and Bank.tellerOn and Bank.tellerOn() then
        local check = Bank.withdrawAt(src, xPlayer, accountId, amount, point, true)
        if not check.ok then return check end
        return Bank.tellerHold(src, accountId, amount)
    end

    return Bank.withdrawAt(src, xPlayer, accountId, amount, point)
end)

-- ═══════════════════════════════════════════════════════════
--  TRANSFER
-- ═══════════════════════════════════════════════════════════
function Bank.doTransfer(fromId, toNumber, amount, actorId, actorName, label)
    amount = Bank.round(amount)
    if amount < Config.Accounts.minTransfer then return false, 'Amount is too small.' end
    if amount > Config.Accounts.maxTransfer then return false, 'Amount is too large.' end

    local target = Bank.getAccountByNumber(toNumber)
    if not target then return false, 'No account with that number.' end
    if target.id == Bank.id(fromId) then return false, 'That is the same account.' end
    if Bank.flag(target.frozen) then return false, 'The receiving account is frozen.' end

    -- savings has a ceiling however the money arrives, not just as cash
    if target.type == 'savings' and (target.balance + amount) > Bank.savingsCap(target.owner) then
        return false, 'That would take the savings account over its limit.'
    end

    local fee = Bank.round(amount * Config.Accounts.transferFee)

    -- the number and name go on the row too, so "pay them again"
    -- has something to work from later
    local tlabel = label or ('Transfer to %s'):format(target.label)
    if fee > 0 then tlabel = Bank.cut(('%s (incl. %s%s fee)'):format(tlabel, Config.Currency, fee), 90) end
    local ok, res = Bank.debit(fromId, amount + fee, {
        category = 'transfer',
        label    = tlabel,
        actor    = actorId,
        actorName= actorName,
        counterparty     = target.account_number,
        counterpartyName = target.label
    })
    if not ok then
        return false, res == 'insufficient' and 'Not enough in the account.'
            or res == 'locked' and 'Money in the Vault is locked and cannot be sent.' or 'Transfer failed.'
    end

    local credited = Bank.credit(target.id, amount, {
        category = 'transfer',
        label    = ('Transfer from %s'):format(actorName or 'account'),
        actor    = actorId,
        actorName= actorName
    })
    if not credited then
        -- roll the money back to the sender
        Bank.creditOwed(fromId, amount + fee, { category = 'transfer', label = 'Transfer reversed' })
        return false, 'The receiving account rejected the transfer.'
    end


    -- ping the receiver if they are online
    if target.type == 'personal' or target.type == 'savings' then
        local rx = ESX.GetPlayerFromIdentifier(target.owner)
        if rx then
            Bank.notify(rx.source, 'Money received',
                ('%s%s from %s'):format(Config.Currency, amount, actorName or 'a transfer'), 'success')
        end
    end

    Bank.log('transfer', 'Transfer',
        ('**%s** sent **%s%s** to `%s` (%s)'):format(actorName or 'System', Config.Currency, amount, toNumber, target.label))

    return true, ('Sent %s%s to %s.'):format(Config.Currency, amount, target.label)
end

Bank.callback('nz_bank:transfer', function(src, accountId, toNumber, amount, note)
    local xPlayer = Bank.getPlayer(src)
    if not xPlayer then return { ok = false, msg = 'Player not found.' } end

    local acc, perms = Bank.access(src, accountId)
    local viaCard
    if not acc then acc, perms, viaCard = Bank.cardAccess(src, accountId) end   -- a card and PIN at an ATM
    if not acc then return { ok = false, msg = 'You cannot use this account.' } end
    if not perms.transfer then return { ok = false, msg = 'You do not have transfer rights here.' } end

    -- checked before the card's limit is touched, so a bad amount cannot move it
    amount = Bank.round(amount)
    if amount < Config.Accounts.minTransfer then return { ok = false, msg = 'Amount is too small.' } end
    if amount > Config.Accounts.maxTransfer then return { ok = false, msg = 'Amount is too large.' } end

    -- someone else's card sends inside that card's daily limit, like a withdrawal
    if viaCard and viaCard.cardId then
        local within, why = Bank.serial(Bank.cardKey(viaCard.cardId), Bank.spendOnCard, viaCard.cardId, amount)
        if not within then
            return { ok = false, msg = why == 'limit' and 'That would break the daily limit on this card.'
                or 'This card was declined.' }
        end
    end

    local label = note and note ~= '' and ('Transfer · %s'):format(Bank.cut(tostring(note), 48)) or nil
    local ok, msg = Bank.doTransfer(acc.id, toNumber, amount, xPlayer.identifier, Bank.fullName(xPlayer), label)
    if not ok and viaCard and viaCard.cardId then Bank.unspendOnCard(viaCard.cardId, amount) end
    if ok then Bank.touchPayee(xPlayer.identifier, tostring(toNumber or ''):upper()) end
    return { ok = ok, msg = msg }
end)

-- ═══════════════════════════════════════════════════════════
--  SHARED ACCOUNTS
-- ═══════════════════════════════════════════════════════════
Bank.callback('nz_bank:createShared', function(src, label)
    local xPlayer = Bank.getPlayer(src)
    if not xPlayer then return { ok = false, msg = 'Player not found.' } end

    label = (label or ''):gsub('[^%w%s%-&\'.]', ''):sub(1, 32)
    if #label < 3 then return { ok = false, msg = 'Pick a name of at least 3 characters.' } end

    local owned = MySQL.scalar.await(
        'SELECT COUNT(*) FROM nz_bank_accounts WHERE owner = ? AND type = "shared"', { xPlayer.identifier })
    if owned >= Config.Accounts.maxShared then
        return { ok = false, msg = ('You already own %s shared accounts.'):format(Config.Accounts.maxShared) }
    end

    local personal = Bank.getPersonal(xPlayer.identifier)
    local cost = Config.Accounts.sharedCreationCost
    if cost > 0 then
        local ok = Bank.debit(personal.id, cost, {
            category = 'fee', label = 'Shared account opened',
            actor = xPlayer.identifier, actorName = Bank.fullName(xPlayer)
        })
        if not ok then
            return { ok = false, msg = ('Opening one costs %s%s.'):format(Config.Currency, cost) }
        end
    end

    local number = Bank.newAccountNumber('SHR')
    local id = MySQL.insert.await(
        'INSERT INTO nz_bank_accounts (account_number, type, owner, label, balance) VALUES (?, "shared", ?, ?, 0)',
        { number, xPlayer.identifier, label })

    MySQL.insert.await(
        'INSERT INTO nz_bank_members (account_id, identifier, name, role, can_deposit, can_withdraw, can_transfer) VALUES (?, ?, ?, "owner", 1, 1, 1)',
        { id, xPlayer.identifier, Bank.fullName(xPlayer) })

    return { ok = true, msg = ('%s is open.'):format(label), id = id }
end)

Bank.callback('nz_bank:getMembers', function(src, accountId)
    local acc = Bank.access(src, accountId)
    if not acc then return {} end
    return MySQL.query.await(
        'SELECT identifier, name, role, can_deposit, can_withdraw, can_transfer FROM nz_bank_members WHERE account_id = ? ORDER BY FIELD(role, "owner","manager","member"), name',
        { accountId }) or {}
end)

Bank.callback('nz_bank:addMember', function(src, accountId, targetSrc)
    local xPlayer = Bank.getPlayer(src)
    local acc, perms = Bank.access(src, accountId)
    if not acc or acc.type ~= 'shared' then return { ok = false, msg = 'Not a shared account.' } end
    if perms.role ~= 'owner' and perms.role ~= 'manager' then
        return { ok = false, msg = 'Only the owner can add members.' }
    end

    local target = ESX.GetPlayerFromId(tonumber(targetSrc))
    if not target then return { ok = false, msg = 'No player online with that ID.' } end
    if target.identifier == xPlayer.identifier then return { ok = false, msg = 'You are already on it.' } end

    local count = MySQL.scalar.await('SELECT COUNT(*) FROM nz_bank_members WHERE account_id = ?', { accountId })
    if count >= Config.Accounts.maxSharedMembers then
        return { ok = false, msg = 'This account is full.' }
    end

    local exists = MySQL.scalar.await(
        'SELECT id FROM nz_bank_members WHERE account_id = ? AND identifier = ?', { accountId, target.identifier })
    if exists then return { ok = false, msg = 'They are already a member.' } end

    MySQL.insert.await(
        'INSERT INTO nz_bank_members (account_id, identifier, name, role) VALUES (?, ?, ?, "member")',
        { accountId, target.identifier, Bank.fullName(target) })

    Bank.notify(target.source, 'Added to an account',
        ('%s added you to %s.'):format(Bank.fullName(xPlayer), acc.label), 'success')
    TriggerClientEvent('nz_bank:refresh', target.source)

    return { ok = true, msg = ('%s can now use this account.'):format(Bank.fullName(target)) }
end)

Bank.callback('nz_bank:removeMember', function(src, accountId, identifier)
    local acc, perms = Bank.access(src, accountId)
    if not acc or acc.type ~= 'shared' then return { ok = false, msg = 'Not a shared account.' } end
    if perms.role ~= 'owner' then return { ok = false, msg = 'Only the owner can remove members.' } end
    if type(identifier) ~= 'string' then return { ok = false, msg = 'Member not found.' } end
    if identifier == acc.owner then return { ok = false, msg = 'The owner cannot be removed.' } end

    MySQL.update.await('DELETE FROM nz_bank_members WHERE account_id = ? AND identifier = ?', { acc.id, identifier })

    -- their joint card stops working with them, and so do any standing
    -- orders they set up from this account
    MySQL.update.await(
        'UPDATE nz_bank_cards SET status = "blocked" WHERE account_id = ? AND holder_identifier = ? AND status = "active"',
        { acc.id, identifier })
    MySQL.update.await('DELETE FROM nz_bank_scheduled WHERE from_id = ? AND identifier = ?', { acc.id, identifier })

    local target = ESX.GetPlayerFromIdentifier(identifier)
    if target then TriggerClientEvent('nz_bank:refresh', target.source) end

    return { ok = true, msg = 'Member removed.' }
end)

Bank.callback('nz_bank:setMemberPerms', function(src, accountId, identifier, perms)
    local acc, mine = Bank.access(src, accountId)
    if not acc or acc.type ~= 'shared' then return { ok = false, msg = 'Not a shared account.' } end
    if mine.role ~= 'owner' then return { ok = false, msg = 'Only the owner can change permissions.' } end

    MySQL.update.await([[
        UPDATE nz_bank_members SET can_deposit = ?, can_withdraw = ?, can_transfer = ?
        WHERE account_id = ? AND identifier = ?
    ]], {
        perms.deposit and 1 or 0,
        perms.withdraw and 1 or 0,
        perms.transfer and 1 or 0,
        accountId, identifier
    })
    return { ok = true, msg = 'Permissions saved.' }
end)

Bank.callback('nz_bank:renameAccount', function(src, accountId, label)
    local acc, perms = Bank.access(src, accountId)
    if not acc then return { ok = false, msg = 'You cannot use this account.' } end
    if acc.type == 'personal' or acc.type == 'society' then
        return { ok = false, msg = 'This account cannot be renamed.' }
    end
    if perms.role ~= 'owner' then return { ok = false, msg = 'Only the owner can rename it.' } end

    label = (label or ''):gsub('[^%w%s%-&\'.]', ''):sub(1, 32)
    if #label < 3 then return { ok = false, msg = 'Pick a name of at least 3 characters.' } end

    MySQL.update.await('UPDATE nz_bank_accounts SET label = ? WHERE id = ?', { label, accountId })
    return { ok = true, msg = 'Renamed.' }
end)

local function closeShared(src, accountId)
    local xPlayer = Bank.getPlayer(src)
    local acc, perms = Bank.access(src, accountId)
    if not acc or acc.type ~= 'shared' then return { ok = false, msg = 'Not a shared account.' } end
    if perms.role ~= 'owner' then return { ok = false, msg = 'Only the owner can close it.' } end
    if Bank.flag(acc.frozen) then return { ok = false, msg = 'This account is frozen.' } end
    if acc.balance < 0 then return { ok = false, msg = 'Clear the negative balance first.' } end

    if acc.balance > 0 then
        local personal = Bank.getPersonal(xPlayer.identifier)
        local moved = Bank.debit(acc.id, acc.balance, { category = 'transfer', label = 'Account closed' })
        if not moved then return { ok = false, msg = 'The balance changed. Try again.' } end
        Bank.creditOwed(personal.id, acc.balance, { category = 'transfer', label = ('Closed %s'):format(acc.label) })
    end

    -- money that landed while closing keeps the account open; the lock means no
    -- deposit is half way through when the row goes
    if not Bank.lock(acc.id) then return { ok = false, msg = 'The account is busy. Try again.' } end
    local deleted, gone = pcall(MySQL.update.await, 'DELETE FROM nz_bank_accounts WHERE id = ? AND balance = 0', { acc.id })
    Bank.unlock(acc.id)
    if not deleted then return { ok = false, msg = 'The bank hit an error. Try again.' } end
    if gone == 0 then return { ok = false, msg = 'Money arrived while closing. Try again.' } end
    return { ok = true, msg = 'Account closed and the balance moved to your personal account.' }
end

Bank.callback('nz_bank:closeShared', function(src, accountId)
    local res, busy = Bank.serial('close:' .. tostring(Bank.id(accountId)), closeShared, src, accountId)
    if res == false then return { ok = false, msg = busy } end
    return res
end)

-- ═══════════════════════════════════════════════════════════
--  HISTORY
-- ═══════════════════════════════════════════════════════════
Bank.callback('nz_bank:getTransactions', function(src, accountId, page, search, category)
    local acc = Bank.access(src, accountId)
    if not acc then return { rows = {}, pages = 0, total = 0 } end

    page = math.max(1, tonumber(page) or 1)
    local perPage = 8
    local offset = (page - 1) * perPage

    local where, args = 'account_id = ?', { accountId }
    if search and search ~= '' then
        where = where .. ' AND label LIKE ?'
        args[#args + 1] = '%' .. Bank.cut(search, 32) .. '%'
    end
    if category == 'savings' then
        where = where .. " AND category IN ('savings', 'interest')"
    elseif category and category ~= 'all' then
        where = where .. ' AND category = ?'
        args[#args + 1] = Bank.cut(category, 24)
    end

    local total = MySQL.scalar.await(('SELECT COUNT(*) FROM nz_bank_transactions WHERE %s'):format(where), args) or 0

    local qArgs = { table.unpack(args) }
    qArgs[#qArgs + 1] = perPage
    qArgs[#qArgs + 1] = offset

    local rows = MySQL.query.await(([[
        SELECT id, category, direction, amount, label, actor_name,
               DATE_FORMAT(created_at, '%%d %%b - %%H:%%i') AS stamp
        FROM nz_bank_transactions WHERE %s ORDER BY id DESC LIMIT ? OFFSET ?
    ]]):format(where), qArgs) or {}

    local totals = MySQL.single.await(([[
        SELECT
          COALESCE(SUM(CASE WHEN direction = 'in'  THEN amount END), 0) AS income,
          COALESCE(SUM(CASE WHEN direction = 'out' THEN amount END), 0) AS spending
        FROM nz_bank_transactions WHERE %s
    ]]):format(where), args) or {}

    return {
        rows     = rows,
        page     = page,
        pages    = math.max(1, math.ceil(total / perPage)),
        total    = total,
        income   = tonumber(totals.income) or 0,
        spending = tonumber(totals.spending) or 0
    }
end)

--- Reissue your own account number. Useful after handing it out too widely.
Bank.callback('nz_bank:changeNumber', function(src, accountId)
    local xPlayer = Bank.getPlayer(src)
    local acc, perms = Bank.access(src, accountId)
    if not acc then return { ok = false, msg = 'You cannot use this account.' } end
    if acc.type == 'society' then return { ok = false, msg = 'Society numbers are fixed.' } end
    if perms.role ~= 'owner' then return { ok = false, msg = 'Only the owner can do this.' } end

    local cost = Config.Accounts.numberChangeCost or 0
    if cost > 0 then
        local paid = Bank.debit(accountId, cost, {
            category = 'fee', label = 'Account number reissued',
            actor = xPlayer.identifier, actorName = Bank.fullName(xPlayer)
        })
        if not paid then
            return { ok = false, msg = ('A new number costs %s%s.'):format(Config.Currency, cost) }
        end
    end

    local kind = acc.type == 'savings' and 'SAV' or acc.type == 'shared' and 'SHR' or 'PSL'
    local number = Bank.newAccountNumber(kind)
    MySQL.update.await('UPDATE nz_bank_accounts SET account_number = ? WHERE id = ?', { number, accountId })

    -- scheduled transfers pointing at the old number would silently fail
    MySQL.update.await('UPDATE nz_bank_scheduled SET to_number = ? WHERE to_number = ?',
        { number, acc.account_number })
    -- and so would everyone's saved payees for it
    MySQL.update.await('UPDATE nz_bank_payees SET account_number = ? WHERE account_number = ?',
        { number, acc.account_number })

    return { ok = true, msg = ('Your new number is %s.'):format(number), number = number }
end)

-- ═══════════════════════════════════════════════════════════
--  SETTINGS
-- ═══════════════════════════════════════════════════════════
Bank.callback('nz_bank:saveSettings', function(src, settings)
    local identifier = Bank.identifier(src)
    if not identifier then return { ok = false } end

    MySQL.update.await([[
        UPDATE nz_bank_settings
        SET direct_deposit = ?, auto_pay_bills = ?, auto_pay_loans = ?, notifications = ?
        WHERE identifier = ?
    ]], {
        settings.directDeposit and 1 or 0,
        settings.autoPayBills and 1 or 0,
        settings.autoPayLoans and 1 or 0,
        settings.notifications and 1 or 0,
        identifier
    })
    return { ok = true, msg = 'Settings saved.' }
end)

-- ═══════════════════════════════════════════════════════════
--  PAYCHECK ROUTING
-- ═══════════════════════════════════════════════════════════
-- Hand a paycheck to this resource: TriggerEvent('nz_bank:paycheck', src, amount, jobLabel)
-- Server-side only. It is deliberately not a net event, or any client could pay itself.
-- With direct deposit off, wages always land in the bank.
AddEventHandler('nz_bank:paycheck', function(src, amount, jobLabel)
    local xPlayer = Bank.getPlayer(src)
    amount = Bank.round(amount)
    if not xPlayer or amount <= 0 then return end

    local toBank = true
    if Config.DirectDeposit.enabled then
        local s = MySQL.single.await('SELECT direct_deposit FROM nz_bank_settings WHERE identifier = ?',
            { xPlayer.identifier })
        if s then toBank = Bank.flag(s.direct_deposit) else toBank = Config.DirectDeposit.defaultToBank end
    end

    if toBank then
        local bonus = Config.DirectDeposit.enabled and Bank.round(amount * Config.DirectDeposit.bonus) or 0
        Bank.ensurePlayer(xPlayer)
        local acc = Bank.getPersonal(xPlayer.identifier)
        local paid = acc and Bank.credit(acc.id, amount + bonus, {
            category = 'payroll',
            label    = ('Paycheck · %s'):format(jobLabel or xPlayer.job.label or 'Work')
        })
        if paid then
            Bank.notify(src, 'Paycheck', ('%s%s went into your account.'):format(Config.Currency, amount + bonus), 'success')
            return
        end
        -- no account, or a frozen one: the wage is paid in cash rather than lost
        toBank = false
    end

    if not toBank then
        if Bank.addCash(xPlayer, amount) == false then
            -- no room for it in cash: the wage goes to the account rather than vanishing
            local fallback = Bank.getPersonal(xPlayer.identifier)
            if fallback then Bank.creditOwed(fallback.id, amount, { category = 'payroll', label = 'Paycheck (no room for cash)' }) end
            return Bank.notify(src, 'Paycheck', ('%s%s went into your account (no room for cash).'):format(Config.Currency, amount), 'inform')
        end
        Bank.notify(src, 'Paycheck', ('%s%s in cash.'):format(Config.Currency, amount), 'success')
    end
end)
