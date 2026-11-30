-- Economy: wallet.get, sparks.buy, cashout, sparkcard.use.
-- Money moves on this server first, then the gateway; any failure after money or items moved is refunded.

local TABLE = 'nayzeee_streamer_cashouts'
local AMOUNT_MAX = 10000000
local KEEP_DAYS = 40

local busy = {}
local daily = {}   -- [ref] = { day = 'YYYY-MM-DD', amount = n }

---------------------------------------------------------------------------------------------------
-- Helpers

local function economy()
    return Config.Economy or {}
end

local function cashoutCfg()
    return economy().Cashout or {}
end

local function err(code, message, extra)
    return Handlers.Err(code, message, extra)
end

local function actorOf(src, actor)
    if type(actor) == 'table' and type(actor.ref) == 'string' then return actor end
    if Api and Api.actor then
        local fresh = Api.actor(src)
        if type(fresh) == 'table' and type(fresh.ref) == 'string' then return fresh end
    end
    return nil
end

local function locked(src, fn, ...)
    if busy[src] then return err('busy') end
    busy[src] = true
    local ok, result = pcall(fn, ...)
    busy[src] = nil
    if not ok then
        Utils.Print('error', ('Economy handler error: %s'):format(tostring(result)))
        return err('unknown')
    end
    return result
end

local function networkReady()
    if not (Api and Api.ready) then return true end
    local ok, code = Api.ready()
    if ok then return true end
    return false, code or 'not_configured'
end

local function formatNumber(n)
    local text = tostring(math.floor(tonumber(n) or 0))
    local sign, digits = text:match('^(%-?)(%d+)$')
    if not digits then return text end
    local grouped = digits:reverse():gsub('(%d%d%d)', '%1,'):reverse()
    if grouped:sub(1, 1) == ',' then grouped = grouped:sub(2) end
    return sign .. grouped
end

local function formatMoney(n)
    return (economy().CurrencySymbol or '$') .. formatNumber(n)
end

local function cashoutRate()
    local rate = tonumber(cashoutCfg().Rate)
    if not Utils.IsFinite(rate) or rate < 0 then return 1 end
    return rate
end

local function cashoutMin()
    return math.max(1, math.floor(tonumber(cashoutCfg().Min) or 1))
end

local function cashoutDailyMax()
    local max = tonumber(cashoutCfg().DailyMax)
    if not Utils.IsFinite(max) or max <= 0 then return 0 end   -- 0 = no limit
    return math.floor(max)
end

local function cashoutMode()
    local mode = cashoutCfg().From
    if mode == 'all' or mode == 'trusted' or mode == 'own' then return mode end
    return 'trusted'
end

--- Packages as the app shows them. id is the value sparks.buy expects (1-based, Config order).
local function packageList()
    local out = {}
    for i, pkg in ipairs(economy().Packages or {}) do
        if type(pkg) == 'table' then
            out[#out + 1] = {
                id = i,
                sparks = math.floor(tonumber(pkg.sparks) or 0),
                price = math.max(0, math.floor(tonumber(pkg.price) or 0)),
            }
        end
    end
    return out
end

---------------------------------------------------------------------------------------------------
-- Daily cash out totals (memory + nayzeee_streamer_cashouts)

local function hasDb()
    return type(MySQL) == 'table' and MySQL.query ~= nil
end

local function today()
    return os.date('%Y-%m-%d')
end

--- Earnings cashed out today by this channel on this server, or nil when the database can't be read.
local function dailyTotal(ref)
    local day = today()
    local entry = daily[ref]
    if entry and entry.day == day then return entry.amount end
    local amount = 0
    if hasDb() then
        local ok, value = pcall(MySQL.scalar.await,
            ('SELECT `amount` FROM `%s` WHERE `owner` = ? AND `day` = ?'):format(TABLE), { ref, day })
        if not ok then
            Utils.Print('error', ('Could not read cash out totals: %s'):format(tostring(value)))
            return nil
        end
        amount = math.floor(tonumber(value) or 0)
    end
    daily[ref] = { day = day, amount = amount }
    return amount
end

local function recordCashout(ref, amount)
    local day = today()
    local entry = daily[ref]
    if entry and entry.day == day then
        entry.amount = entry.amount + amount
    else
        daily[ref] = { day = day, amount = amount }
    end
    if not hasDb() then return end
    local ok, result = pcall(MySQL.insert.await,
        ('INSERT INTO `%s` (`owner`, `day`, `amount`) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE `amount` = `amount` + ?'):format(TABLE),
        { ref, day, amount, amount })
    if not ok then
        Utils.Print('error', ('Could not save the cash out total for %s: %s'):format(ref, tostring(result)))
    end
end

---------------------------------------------------------------------------------------------------
-- Handlers

local function walletGet(src, _, actor)
    local ok, data, message, extra = Api.call('wallet.get', {}, actor)
    if not ok then return err(data, message, extra) end
    data = type(data) == 'table' and data or {}

    local cashout = cashoutCfg()
    data.packages = packageList()
    data.cashoutRate = cashoutRate()
    data.currency = Config.Brand and Config.Brand.Currency or 'Sparks'
    data.currencySymbol = economy().CurrencySymbol or '$'
    data.cashoutMin = cashoutMin()
    data.cashoutDailyMax = cashoutDailyMax()
    data.cashoutEnabled = cashout.Enabled == true
    data.cashoutToday = dailyTotal(actor.ref) or 0
    return Handlers.Ok(data)
end

local function sparksBuy(src, params, actor)
    local packages = economy().Packages or {}
    local index = Utils.PositiveInt(params.package, #packages)
    local pkg = index and packages[index]
    if type(pkg) ~= 'table' then return err('invalid_amount') end
    local sparks = Utils.PositiveInt(pkg.sparks, AMOUNT_MAX)
    if not sparks then return err('invalid_amount') end
    local price = math.max(0, math.floor(tonumber(pkg.price) or 0))

    local ready, code = networkReady()
    if not ready then return err(code) end

    local account = economy().MoneyAccount or 'bank'
    if price > 0 and not Bridge.RemoveMoney(src, account, price, 'pulse-sparks') then
        return err('no_money')
    end

    local ok, data, message, extra = Api.call('sparks.credit', {
        amount = sparks,
        reason = 'purchase',
        money = price,
    }, actor)
    if not ok then
        if price > 0 and not Bridge.AddMoney(src, account, price, 'pulse-sparks-refund') then
            Utils.Print('error', ('Could not refund %s to player %s (%s) after a failed Sparks purchase.'):format(price, src, actor.ref))
        end
        return err(data, message, extra)
    end

    Bridge.Notify(src, L('sparks_bought', formatNumber(sparks), formatMoney(price)), 'success')
    return Handlers.Ok({ sparks = type(data) == 'table' and data.sparks or nil, added = sparks })
end

local function cashout(src, params, actor)
    local cfg = cashoutCfg()
    if not cfg.Enabled then return err('cashout_disabled') end

    local amount = Utils.PositiveInt(params.amount, AMOUNT_MAX)
    if not amount then return err('invalid_amount') end
    if amount < cashoutMin() then return err('min_cashout') end

    local paid = math.floor(amount * cashoutRate())
    if paid < 1 then return err('invalid_amount') end

    local ready, code = networkReady()
    if not ready then return err(code) end

    local max = cashoutDailyMax()
    if max > 0 then
        local used = dailyTotal(actor.ref)
        if not used then return err('busy') end
        if used + amount > max then return err('daily_limit') end
    end

    local ok, data, message, extra = Api.call('cashout.request', { amount = amount, mode = cashoutMode() }, actor)
    if not ok then return err(data, message, extra) end
    data = type(data) == 'table' and data or {}

    -- The gateway answers with the amount it took; pay exactly that.
    local taken = Utils.PositiveInt(data.amount, amount) or amount
    paid = math.floor(taken * cashoutRate())

    local account = cfg.Account or 'bank'
    if paid < 1 or not Bridge.AddMoney(src, account, paid, 'pulse-cashout') then
        local refunded, refund = false, nil
        if data.txId ~= nil then
            refunded, refund = Api.call('cashout.refund', { txId = data.txId }, actor)
        end
        if not refunded then
            Utils.Print('error', ('Cash out %s for %s could not be paid or refunded. Refund it from the network admin.'):format(tostring(data.txId), actor.ref))
        end
        return err('unknown', nil, { earnings = refunded and type(refund) == 'table' and refund.earnings or nil })
    end

    recordCashout(actor.ref, taken)
    Bridge.Notify(src, L('cashout_done', formatMoney(paid)), 'success')
    return Handlers.Ok({ paid = paid, earnings = data.earnings, cashoutable = data.cashoutable })
end

local function sparkCardUse(src, params, actor)
    local item = params.item
    local cards = economy().SparkCards or {}
    local sparks = type(item) == 'string' and Utils.PositiveInt(cards[item], AMOUNT_MAX) or nil
    if not sparks then return err('invalid_item') end

    local ready, code = networkReady()
    if not ready then return err(code) end

    if not Bridge.RemoveItem(src, item, 1) then return err('no_item') end

    local ok, data, message, extra = Api.call('sparks.credit', {
        amount = sparks,
        reason = 'card',
        note = Utils.ItemLabel(item),
    }, actor)
    if not ok then
        if not Bridge.AddItem(src, item, 1) then
            Utils.Print('error', ('Could not give %s back to player %s (%s) after a failed redeem.'):format(item, src, actor.ref))
        end
        return err(data, message, extra)
    end

    Bridge.Notify(src, L('card_redeemed', formatNumber(sparks)), 'success')
    return Handlers.Ok({ sparks = type(data) == 'table' and data.sparks or nil, added = sparks })
end

---------------------------------------------------------------------------------------------------
-- Registration and boot

local function register(action, fn, useLock)
    Handlers.Register(action, function(src, params, actor)
        params = type(params) == 'table' and params or {}
        actor = actorOf(src, actor)
        if not actor then return err('busy') end
        if useLock then return locked(src, fn, src, params, actor) end
        return fn(src, params, actor)
    end)
end

CreateThread(function()
    while not (Handlers and Handlers.Register) do Wait(0) end
    register('wallet.get', walletGet, false)
    register('sparks.buy', sparksBuy, true)
    register('cashout', cashout, true)
    register('sparkcard.use', sparkCardUse, true)
end)

CreateThread(function()
    if not hasDb() then
        Utils.Print('warn', 'oxmysql is not loaded. Daily cash out totals reset on restart.')
        return
    end
    local ok, result = pcall(MySQL.query.await, ([[
CREATE TABLE IF NOT EXISTS `%s` (
    `owner` VARCHAR(128) NOT NULL,
    `day` DATE NOT NULL,
    `amount` BIGINT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (`owner`, `day`),
    KEY `idx_nayzeee_streamer_cashouts_day` (`day`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]]):format(TABLE))
    if not ok then
        Utils.Print('error', ('Could not create the %s table: %s'):format(TABLE, tostring(result)))
        return
    end
    local cutoff = os.date('%Y-%m-%d', os.time() - KEEP_DAYS * 86400)
    pcall(MySQL.update.await, ('DELETE FROM `%s` WHERE `day` < ?'):format(TABLE), { cutoff })
end)
