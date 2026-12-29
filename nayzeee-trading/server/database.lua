-- All SQL lives here. Account writes go through one ordered queue and are
-- committed as transactions, so a fill is stored completely or not at all.

Database = {}

local MIGRATIONS = { '001_init', '002_accounts_and_power', '003_treasury' }
local writeQueue, writing = {}, false

-- ── migrations ──────────────────────────────────────────────────

function Database.migrate()
    MySQL.query.await('CREATE TABLE IF NOT EXISTS `trading_migrations` (`name` VARCHAR(64) NOT NULL PRIMARY KEY, `applied_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP)')
    for _, name in ipairs(MIGRATIONS) do
        if not MySQL.scalar.await('SELECT name FROM trading_migrations WHERE name = ?', { name }) then
            local file = LoadResourceFile(GetCurrentResourceName(), ('sql/migrations/%s.sql'):format(name))
            assert(file, 'missing migration ' .. name)
            for statement in file:gmatch('([^;]+);') do
                if statement:find('%S') then MySQL.query.await(statement) end
            end
            MySQL.insert.await('INSERT INTO trading_migrations (name) VALUES (?)', { name })
        end
    end
end

-- ── ordered atomic writes ───────────────────────────────────────

local function drain()
    while #writeQueue > 0 do
        local batch, statements = writeQueue, {}
        writeQueue = {}
        for _, unit in ipairs(batch) do
            for _, statement in ipairs(unit) do statements[#statements + 1] = statement end
        end
        if not MySQL.transaction.await(statements) then
            -- isolate the failing unit so one bad write cannot take others with it
            for _, unit in ipairs(batch) do
                if not MySQL.transaction.await(unit) then
                    print(('[trading] write failed: %s'):format(unit[1] and unit[1].query or '?'))
                end
            end
        end
    end
    writing = false
end

-- Queues a list of { query, values } to be committed together.
function Database.commit(unit)
    if #unit == 0 then return end
    writeQueue[#writeQueue + 1] = unit
    if writing then return end
    writing = true
    CreateThread(drain)
end

-- Waits until everything queued so far is stored.
function Database.settle()
    while writing or #writeQueue > 0 do Wait(10) end
end

-- Resource stop: hand the rest to the driver without waiting.
function Database.flushNow()
    local statements = {}
    for _, unit in ipairs(writeQueue) do
        for _, statement in ipairs(unit) do statements[#statements + 1] = statement end
    end
    writeQueue = {}
    if #statements > 0 then MySQL.transaction(statements) end
end

-- ── statements ──────────────────────────────────────────────────

function Database.accountStatement(a)
    return {
        query = 'UPDATE trading_accounts SET status = ?, balance = ?, start_balance = ?, realized = ?, fees = ?, trades = ?, day_start = ?, day_key = ?, peak = ?, meta = ? WHERE id = ?',
        values = { a.status, a.balance, a.startBalance, a.realized, a.fees, a.trades, a.dayStart, a.dayKey, a.peak, json.encode(a.meta), a.id },
    }
end

function Database.positionStatement(accountId, symbol, pos)
    if not pos then
        return { query = 'DELETE FROM trading_positions WHERE account_id = ? AND symbol = ?', values = { accountId, symbol } }
    end
    return {
        query = 'INSERT INTO trading_positions (account_id, symbol, qty, avg_price, trade) VALUES (?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE qty = VALUES(qty), avg_price = VALUES(avg_price), trade = VALUES(trade)',
        values = { accountId, symbol, pos.qty, pos.avg, json.encode(pos.trade) },
    }
end

local ORDER_DATA = { 'limit', 'stop', 'trail', 'trailPct', 'tif', 'role', 'group', 'sl', 'tps', 'triggered', 'pct' }

function Database.orderStatement(o)
    local data = {}
    for _, key in ipairs(ORDER_DATA) do data[key] = o[key] end
    return {
        query = 'INSERT INTO trading_orders (id, account_id, symbol, side, type, qty, filled, avg_fill, status, reason, data, created, updated) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE type = VALUES(type), qty = VALUES(qty), filled = VALUES(filled), avg_fill = VALUES(avg_fill), status = VALUES(status), reason = VALUES(reason), data = VALUES(data), updated = VALUES(updated)',
        -- 0 / '' instead of nil: gaps in a Lua array would shift the parameters
        values = { o.id, o.accountId, o.sym, o.side, o.type, o.qty, o.filled, o.avgFill or 0, o.status, o.reason or '', json.encode(data), o.created, o.updated },
    }
end

function Database.fillStatement(f)
    return {
        query = 'INSERT INTO trading_fills (account_id, order_id, symbol, side, qty, price, fee, realized, maker, time) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        values = { f.accountId, f.orderId, f.sym, f.side, f.qty, f.price, f.fee, f.realized, f.maker and 1 or 0, f.time },
    }
end

function Database.ledgerStatement(accountId, kind, amount, note)
    return {
        query = 'INSERT INTO trading_ledger (account_id, type, amount, note, time) VALUES (?, ?, ?, ?, ?)',
        values = { accountId, kind, amount, note or '', os.time() },
    }
end

function Database.journalStatement(accountId, sym, t)
    return {
        query = 'INSERT INTO trading_journal (account_id, symbol, side, qty, entry, `exit`, opened, closed, realized, fees, mfe, mae, wash, snapshot) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        values = { accountId, sym, t.side, t.maxQty, t.entryCost / t.entryQty, t.exitCost / t.exitQty, t.opened, t.closed, t.realized, t.fees, t.mfe, t.mae, t.wash and 1 or 0, json.encode(t.snapshot or {}) },
    }
end

-- ── profiles ────────────────────────────────────────────────────

local function decode(text, fallback)
    if not text or text == '' then return fallback end
    local ok, value = pcall(json.decode, text)
    return ok and type(value) == 'table' and value or fallback
end

function Database.getProfile(owner)
    local row = MySQL.single.await('SELECT * FROM trading_profiles WHERE owner = ?', { owner })
    if not row then return nil end
    return {
        owner = owner, name = row.name, pinHash = row.pin_hash, activeAccount = row.active_account,
        settings = decode(row.settings, {}), watchlists = decode(row.watchlists, {}), workspace = decode(row.workspace, {}),
    }
end

function Database.createProfile(owner, name, pinHash, watchlists)
    MySQL.insert.await('INSERT INTO trading_profiles (owner, name, pin_hash, watchlists) VALUES (?, ?, ?, ?)', { owner, name, pinHash, json.encode(watchlists) })
end

function Database.nameTaken(name) return MySQL.scalar.await('SELECT owner FROM trading_profiles WHERE LOWER(name) = LOWER(?) LIMIT 1', { name }) ~= nil end

function Database.savePin(owner, pinHash) MySQL.update.await('UPDATE trading_profiles SET pin_hash = ? WHERE owner = ?', { pinHash, owner }) end

function Database.clearPin(owner) MySQL.update.await('UPDATE trading_profiles SET pin_hash = NULL WHERE owner = ?', { owner }) end

local PROFILE_COLUMNS = { settings = 'settings', watchlists = 'watchlists', workspace = 'workspace', activeAccount = 'active_account' }

function Database.saveProfile(owner, field, value)
    local column = PROFILE_COLUMNS[field]
    if not column then return end
    if type(value) == 'table' then value = json.encode(value) end
    MySQL.update(('UPDATE trading_profiles SET `%s` = ? WHERE owner = ?'):format(column), { value, owner })
end

-- ── accounts ────────────────────────────────────────────────────

local function toAccount(row)
    return {
        id = row.id, owner = row.owner, kind = row.kind, status = row.status,
        balance = tonumber(row.balance), startBalance = tonumber(row.start_balance),
        realized = tonumber(row.realized), fees = tonumber(row.fees), trades = row.trades,
        dayStart = tonumber(row.day_start), dayKey = row.day_key, peak = tonumber(row.peak),
        meta = decode(row.meta, {}), created = row.created, positions = {}, orders = {},
    }
end

function Database.createAccount(owner, kind, balance, meta)
    local now = os.time()
    local id = MySQL.insert.await('INSERT INTO trading_accounts (owner, kind, balance, start_balance, day_start, peak, meta, created) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        { owner, kind, balance, balance, balance, balance, json.encode(meta or {}), now })
    return id and toAccount({ id = id, owner = owner, kind = kind, status = 'active', balance = balance, start_balance = balance,
        realized = 0, fees = 0, trades = 0, day_start = balance, peak = balance, meta = json.encode(meta or {}), created = now })
end

function Database.accountsOf(owner)
    local out = {}
    for _, row in ipairs(MySQL.query.await("SELECT * FROM trading_accounts WHERE owner = ? AND status <> 'closed' ORDER BY id", { owner }) or {}) do
        out[#out + 1] = toAccount(row)
    end
    return out
end

-- Accounts that must stay loaded while their owner is offline.
function Database.exposedAccounts()
    local out = {}
    for _, row in ipairs(MySQL.query.await([[SELECT * FROM trading_accounts WHERE id IN (
        SELECT account_id FROM trading_positions UNION SELECT account_id FROM trading_orders WHERE status = 'working')]]) or {}) do
        out[#out + 1] = toAccount(row)
    end
    return out
end

function Database.positionsOf(accountId)
    local out = {}
    for _, row in ipairs(MySQL.query.await('SELECT * FROM trading_positions WHERE account_id = ?', { accountId }) or {}) do
        out[row.symbol] = { qty = row.qty, avg = row.avg_price, trade = decode(row.trade, nil) }
    end
    return out
end

local function toOrder(row)
    local o = decode(row.data, {})
    o.id, o.accountId, o.sym, o.side, o.type = row.id, row.account_id, row.symbol, row.side, row.type
    o.qty, o.filled, o.avgFill, o.status, o.reason = row.qty, row.filled, row.avg_fill, row.status, row.reason
    o.created, o.updated = row.created, row.updated
    return o
end

function Database.workingOrders(accountId)
    local out = {}
    for _, row in ipairs(MySQL.query.await("SELECT * FROM trading_orders WHERE account_id = ? AND status = 'working' ORDER BY id", { accountId }) or {}) do
        out[#out + 1] = toOrder(row)
    end
    return out
end

function Database.maxOrderId() return tonumber(MySQL.scalar.await('SELECT MAX(id) FROM trading_orders')) or 0 end

function Database.history(accountId)
    local orders = {}
    for i, row in ipairs(MySQL.query.await("SELECT * FROM trading_orders WHERE account_id = ? AND status <> 'working' ORDER BY id DESC LIMIT 150", { accountId }) or {}) do
        orders[i] = toOrder(row)
    end
    local fills = {}
    for i, row in ipairs(MySQL.query.await('SELECT * FROM trading_fills WHERE account_id = ? ORDER BY id DESC LIMIT 200', { accountId }) or {}) do
        fills[i] = { sym = row.symbol, side = row.side, qty = row.qty, price = row.price, fee = tonumber(row.fee), realized = tonumber(row.realized), maker = tonumber(row.maker) == 1 or row.maker == true, time = row.time }
    end
    local ledger = {}
    for i, row in ipairs(MySQL.query.await('SELECT * FROM trading_ledger WHERE account_id = ? ORDER BY id DESC LIMIT 60', { accountId }) or {}) do
        ledger[i] = { type = row.type, amount = tonumber(row.amount), note = row.note, time = row.time }
    end
    return { orders = orders, fills = fills, ledger = ledger }
end

function Database.leaderboard(kind)
    local out = {}
    for i, row in ipairs(MySQL.query.await([[SELECT p.name, a.trades, a.realized - a.fees AS net FROM trading_accounts a
        JOIN trading_profiles p ON p.owner = a.owner WHERE a.kind = ? AND a.trades > 0 ORDER BY net DESC LIMIT 25]], { kind }) or {}) do
        out[i] = { name = row.name, trades = row.trades, net = tonumber(row.net) }
    end
    return out
end

-- ── journal ─────────────────────────────────────────────────────

function Database.journal(accountId)
    local out = {}
    for i, row in ipairs(MySQL.query.await('SELECT id, symbol, side, qty, entry, `exit`, opened, closed, realized, fees, mfe, mae, wash, setup, emotion, notes FROM trading_journal WHERE account_id = ? ORDER BY id DESC LIMIT 1000', { accountId }) or {}) do
        out[i] = {
            id = row.id, sym = row.symbol, side = row.side, qty = row.qty, entry = row.entry, exit = row.exit, opened = row.opened, closed = row.closed,
            realized = tonumber(row.realized), fees = tonumber(row.fees), mfe = tonumber(row.mfe), mae = tonumber(row.mae),
            wash = tonumber(row.wash) == 1 or row.wash == true, setup = row.setup, emotion = row.emotion, notes = row.notes,
        }
    end
    return out
end

function Database.journalSnapshot(accountId, id)
    return decode(MySQL.scalar.await('SELECT snapshot FROM trading_journal WHERE id = ? AND account_id = ?', { id, accountId }), {})
end

function Database.tagJournal(accountId, id, setup, emotion, notes)
    return MySQL.update.await('UPDATE trading_journal SET setup = ?, emotion = ?, notes = ? WHERE id = ? AND account_id = ?', { setup, emotion, notes, id, accountId })
end

-- ── alerts & drawings ───────────────────────────────────────────

function Database.alertsOf(owner) return MySQL.query.await('SELECT id, symbol, kind, cond, value, tf FROM trading_alerts WHERE owner = ? ORDER BY id', { owner }) or {} end

function Database.addAlert(owner, a)
    return MySQL.insert.await('INSERT INTO trading_alerts (owner, symbol, kind, cond, value, tf) VALUES (?, ?, ?, ?, ?, ?)', { owner, a.sym, a.kind, a.cond, a.value, a.tf or '' })
end

function Database.deleteAlert(id) MySQL.query('DELETE FROM trading_alerts WHERE id = ?', { id }) end

function Database.drawings(owner, symbol)
    return decode(MySQL.scalar.await('SELECT data FROM trading_drawings WHERE owner = ? AND symbol = ?', { owner, symbol }), {})
end

function Database.saveDrawings(owner, symbol, list)
    if #list == 0 then return MySQL.query('DELETE FROM trading_drawings WHERE owner = ? AND symbol = ?', { owner, symbol }) end
    MySQL.query('INSERT INTO trading_drawings (owner, symbol, data) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE data = VALUES(data)', { owner, symbol, json.encode(list) })
end

-- ── market ──────────────────────────────────────────────────────

function Database.loadMarket()
    local out = {}
    for _, row in ipairs(MySQL.query.await('SELECT * FROM trading_market') or {}) do out[row.symbol] = row end
    return out
end

local MARKET_COLUMNS = { 'price', 'anchor', 'last', 'prev_close', 'prev_high', 'prev_low', 'day_open', 'day_high', 'day_low', 'volume', 'delta', 'vwap_pv', 'vwap_volume', 'day_key' }

local function bulkInsert(head, tail, rows, columns)
    local marks, values = {}, {}
    local one = '(' .. ('?,'):rep(columns - 1) .. '?)'
    for i, row in ipairs(rows) do
        marks[i] = one
        for k = 1, columns do values[#values + 1] = row[k] end
    end
    MySQL.query.await(head .. table.concat(marks, ',') .. tail, values)
end

function Database.saveMarket(rows)
    local updates = {}
    for i, column in ipairs(MARKET_COLUMNS) do updates[i] = ('%s = VALUES(%s)'):format(column, column) end
    CreateThread(function()
        bulkInsert('INSERT INTO trading_market (symbol, ' .. table.concat(MARKET_COLUMNS, ', ') .. ') VALUES ', ' ON DUPLICATE KEY UPDATE ' .. table.concat(updates, ', '), rows, #MARKET_COLUMNS + 1)
    end)
end

function Database.saveCandles(queue)
    CreateThread(function()
        for from = 1, #queue, 500 do
            local rows = {}
            for i = from, math.min(from + 499, #queue) do
                local c = queue[i][3]
                rows[#rows + 1] = { queue[i][1], queue[i][2], c[1], c[2], c[3], c[4], c[5], c[6], c[7] }
            end
            bulkInsert('INSERT INTO trading_candles (symbol, tf, t, o, h, l, c, v, d) VALUES ',
                ' ON DUPLICATE KEY UPDATE h = VALUES(h), l = VALUES(l), c = VALUES(c), v = VALUES(v), d = VALUES(d)', rows, 9)
        end
    end)
end

local function toCandles(rows)
    local out, n = {}, #rows
    for i, r in ipairs(rows) do out[n - i + 1] = { r.t, r.o, r.h, r.l, r.c, r.v, r.d } end
    return out
end

function Database.loadCandles(symbol, tf, limit)
    return toCandles(MySQL.query.await('SELECT t, o, h, l, c, v, d FROM trading_candles WHERE symbol = ? AND tf = ? ORDER BY t DESC LIMIT ?', { symbol, tf, limit }) or {})
end

-- Replay: `limit` candles ending before `before`.
function Database.candlesBefore(symbol, tf, before, limit)
    return toCandles(MySQL.query.await('SELECT t, o, h, l, c, v, d FROM trading_candles WHERE symbol = ? AND tf = ? AND t < ? ORDER BY t DESC LIMIT ?', { symbol, tf, before, limit }) or {})
end

function Database.pruneCandles()
    for tf, days in pairs(Config.Market.retentionDays) do
        MySQL.query('DELETE FROM trading_candles WHERE tf = ? AND t < ?', { tf, os.time() - days * 86400 })
    end
end

-- ── treasury ────────────────────────────────────────────────────

function Database.treasury(owner)
    local row = MySQL.single.await('SELECT * FROM trading_treasury WHERE owner = ?', { owner }) or {}
    local function number(v) return tonumber(v) or 0 end
    return {
        moneyIn = number(row.money_in), moneyOut = number(row.money_out), taxedProfit = number(row.taxed_profit), taxPaid = number(row.tax_paid),
        dayKey = row.day_key, dayIn = number(row.day_in), dayOut = number(row.day_out),
    }
end

function Database.treasuryStatement(owner, b)
    return {
        query = 'REPLACE INTO trading_treasury (owner, money_in, money_out, taxed_profit, tax_paid, day_key, day_in, day_out) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        values = { owner, b.moneyIn, b.moneyOut, b.taxedProfit, b.taxPaid, b.dayKey, b.dayIn, b.dayOut },
    }
end

-- ── props ───────────────────────────────────────────────────────

function Database.props() return MySQL.query.await('SELECT * FROM trading_props') or {} end

function Database.addProp(owner, p)
    return MySQL.insert.await('INSERT INTO trading_props (owner, x, y, z, rx, ry, rz) VALUES (?, ?, ?, ?, ?, ?, ?)', { owner, p.x, p.y, p.z, p.rx, p.ry, p.rz })
end

function Database.savePropState(p) MySQL.update('UPDATE trading_props SET is_open = ?, is_on = ? WHERE id = ?', { p.open and 1 or 0, p.on and 1 or 0, p.id }) end

function Database.deleteProp(id) MySQL.query('DELETE FROM trading_props WHERE id = ?', { id }) end
