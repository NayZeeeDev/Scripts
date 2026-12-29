-- One callback for the terminal. Every handler re-resolves the player, their
-- account and live prices; nothing the client sends is trusted as a value.

local profiles = {}      -- owner -> profile
local owners = {}        -- src -> owner
local boards = {}        -- leaderboard cache
local DEFAULT_LISTS = {
    { name = 'Main', symbols = { 'GLB', 'FRUT', 'MAZE', 'SHRK', 'CRUDE', 'GOLD', 'EURLSD', 'BKC', 'ETRM' } },
    { name = 'Movers', symbols = { 'LIFE', 'MNDO', 'TNK', 'DGEN' } },
}
local BOARD_KINDS = { paper = true, cash = true, margin = true, evaluation = true }

local function ok(data) return { ok = true, data = data == nil and true or data } end
local function fail(message) return { ok = false, err = message or 'Something went wrong' } end
local function result(value, err) if value then return ok(value) end return fail(err) end

local function publicConfig()
    return {
        ui = Config.Ui, keys = Config.Keys, sessions = Config.Sessions, accounts = Config.Accounts, margin = Config.Margin,
        classes = Config.Classes, bank = Config.Bank, evaluations = Config.Evaluations, minPayout = Config.EvaluationMinPayout,
        gameDay = Config.GameDayMinutes, maxTargets = Config.Trading.maxTargets, maxAlerts = Config.MaxAlerts,
        funded = Bridge.framework ~= 'standalone', fundingHours = Config.Market.fundingHours, sway = Config.Camera.sway, account = Config.Account,
    }
end

local function accountViews(owner)
    local out = {}
    for _, a in pairs(Broker.byOwner[owner] or {}) do
        if a.status ~= 'closed' then out[#out + 1] = Broker.snapshot(a) end
    end
    table.sort(out, function(x, y) return x.id < y.id end)
    return out
end

local function forget(src)
    Accounts.signOut(src)
    local owner = owners[src]
    owners[src] = nil
    if not owner or Broker.online[owner] ~= src then return end
    Broker.online[owner], profiles[owner] = nil, nil
    Broker.unload(owner)
    Treasury.unload(owner)
    Alerts.unload(owner)
end

-- Loads a character's profile so fills and alerts reach them, even before they sign in.
local function loadProfile(src, owner)
    if owners[src] and owners[src] ~= owner then forget(src) end
    local profile = profiles[owner] or Database.getProfile(owner)
    if not profile then return nil end
    profiles[owner], owners[src], Broker.online[owner] = profile, owner, src
    Accounts.names[owner] = profile.name
    Broker.loadOwner(owner)
    Treasury.load(owner)
    Alerts.load(owner)
    return profile
end

local function openAccountOf(owner, kind)
    for _, a in pairs(Broker.byOwner[owner]) do if a.kind == kind and a.status == 'active' then return a end end
end

-- ── handlers ────────────────────────────────────────────────────

local handlers = {}

function handlers.boot(src, owner)
    local profile = loadProfile(src, owner)
    local signedIn = profile ~= nil and Accounts.isSignedIn(src)
    local data = {
        player = Bridge.getName(src), cfg = publicConfig(), market = MarketEngine.meta(), session = MarketEngine.sessionInfo(),
        news = MarketEngine.news, calendar = MarketEngine.calendar, t = os.time(),
    }
    if signedIn then
        data.profile = { name = profile.name, activeAccount = profile.activeAccount, settings = profile.settings, watchlists = profile.watchlists, workspace = profile.workspace }
        data.accounts, data.alerts = accountViews(owner), Alerts.view(owner)
    else
        data.gate = profile and { name = profile.name, newPin = profile.pinHash == nil } or {}
    end
    return ok(data)
end

function handlers.signUp(src, owner, d)
    if profiles[owner] or Database.getProfile(owner) then return fail('You already have an account. Sign in instead') end
    local kind = d.kind == 'cash' and 'cash' or d.kind == 'margin' and 'margin' or 'paper'
    if kind ~= 'paper' and Bridge.framework == 'standalone' then kind = 'paper' end
    local problem = Accounts.register(src, owner, d, DEFAULT_LISTS)
    if problem then return fail(problem) end
    loadProfile(src, owner)
    local paper = openAccountOf(owner, 'paper') or Broker.openAccount(owner, 'paper', Config.Accounts.paper.startingBalance)
    local chosen = kind ~= 'paper' and Broker.openAccount(owner, kind, 0) or paper
    if chosen then
        profiles[owner].activeAccount = chosen.id
        Database.saveProfile(owner, 'activeAccount', chosen.id)
    end
    Logs.send('accounts', { title = 'New trading account', color = 'good', owner = owner, src = src, fields = { { 'Starts with', kind } } })
    return handlers.boot(src, owner)
end

function handlers.signIn(src, owner, d)
    local profile = loadProfile(src, owner)
    if not profile then return fail('Create an account first') end
    local problem = Accounts.signIn(src, owner, profile, d.pin)
    if problem then return fail(problem) end
    return handlers.boot(src, owner)
end

function handlers.signOut(src, owner)
    Accounts.signOut(src)
    return handlers.boot(src, owner)
end

function handlers.changePin(_, owner, d)
    local problem = Accounts.changePin(owner, profiles[owner], d.old, d.new)
    return problem and fail(problem) or ok()
end

function handlers.candles(_, _, d)
    local ring = MarketEngine.candles(d.symbol, d.tf)
    return ring and ok(ring) or fail('No data')
end

function handlers.replay(_, _, d)
    if not MarketEngine.bySymbol[d.symbol] or not TradeMath.TIMEFRAMES[d.tf] then return fail('No data') end
    local before = tonumber(d.before) or os.time()
    return ok(Database.candlesBefore(d.symbol, d.tf, math.floor(before), math.min(math.floor(tonumber(d.limit) or 500), 1000)))
end

function handlers.watch(src, _, d)
    local watched, count = {}, 0
    for _, symbol in ipairs(type(d.symbols) == 'table' and d.symbols or {}) do
        if MarketEngine.bySymbol[symbol] and count < 4 then watched[symbol], count = true, count + 1 end
    end
    if MarketEngine.viewers[src] then MarketEngine.viewers[src] = watched end
    return ok()
end

function handlers.order(_, _, d, a)
    local o, err = Broker.place(a, d)
    if not o then return fail(err) end
    if o.status == 'rejected' or (o.status == 'cancelled' and o.filled == 0) then return fail(o.reason) end
    return ok({ id = o.id, status = o.status, filled = o.filled, price = o.avgFill })
end

function handlers.modify(_, _, d, a)
    local o, err = Broker.modify(a, d)
    return o and ok({ id = o.id, status = o.status }) or fail(err)
end

function handlers.cancel(_, _, d, a)
    local o = a.orders[tonumber(d.id)]
    if not o then return fail('Order is no longer working') end
    Broker.finish(a, o, 'cancelled', 'Cancelled')
    return ok()
end

function handlers.cancelAll(_, _, d, a) return ok(Broker.cancelAll(a, d.symbol, d.keepExits == true)) end

function handlers.flatten(_, _, d, a)
    local closed, problem = Broker.flatten(a, d.symbol)
    if closed == 0 and problem then return fail(problem) end
    return ok(closed)
end

function handlers.reduce(_, _, d, a)
    local fraction = tonumber(d.fraction)
    if not fraction or fraction <= 0 or fraction > 1 then return fail('Invalid size') end
    local o, err = Broker.reduce(a, d.symbol, fraction)
    return o and ok() or fail(err)
end

function handlers.reverse(_, _, d, a)
    local o, err = Broker.reverse(a, d.symbol)
    if not o then return fail(err) end
    if o.status == 'rejected' then return fail(o.reason) end
    return ok()
end

function handlers.protect(_, _, d, a) return result(Broker.protect(a, d)) end

function handlers.risk(_, _, d, a) return result(Broker.setRisk(a, type(d.risk) == 'table' and d.risk or {})) end

function handlers.history(_, _, _, a)
    Database.settle()
    return ok(Database.history(a.id))
end

function handlers.journal(_, _, _, a)
    Database.settle()
    return ok(Database.journal(a.id))
end

function handlers.snapshot(_, _, d, a) return ok(Database.journalSnapshot(a.id, tonumber(d.id) or 0)) end

function handlers.tagTrade(_, _, d, a)
    Database.tagJournal(a.id, tonumber(d.id) or 0, Security.cleanText(d.setup, 24) or '', Security.cleanText(d.emotion, 24) or '', Security.cleanText(d.notes, 1000) or '')
    return ok()
end

function handlers.bank(src, owner)
    local view = Treasury.view(owner)
    view.balance = Bridge.getMoney(src, Config.Bank.account)
    return ok(view)
end
function handlers.deposit(src, _, d, a) return result(Broker.deposit(a, src, d.amount)) end
function handlers.withdraw(src, _, d, a) return result(Broker.withdraw(a, src, d.amount)) end
function handlers.resetPaper(_, _, _, a) return result(Broker.resetPaper(a)) end
function handlers.payout(src, _, _, a) return result(Broker.payout(a, src)) end

function handlers.openAccount(_, owner, d)
    if d.kind ~= 'cash' and d.kind ~= 'margin' then return fail('Unknown account type') end
    if Bridge.framework == 'standalone' then return fail('This server only offers paper trading') end
    if openAccountOf(owner, d.kind) then return fail('You already have this account') end
    local a = Broker.openAccount(owner, d.kind, 0)
    return a and ok(a.id) or fail('Could not open the account')
end

function handlers.startEvaluation(src, owner, d)
    local a, err = Broker.startEvaluation(owner, src, d.plan)
    return a and ok(a.id) or fail(err)
end

function handlers.closeAccount(_, _, _, a)
    if a.kind == 'paper' then return fail('The paper account cannot be closed') end
    if next(a.positions) or next(a.orders) then return fail('Close your positions and orders first') end
    if a.kind ~= 'evaluation' and a.balance >= 1 then return fail('Withdraw your balance first') end
    a.status = 'closed'
    Database.commit({ Database.accountStatement(a) })
    Broker.accounts[a.id], Broker.byOwner[a.owner][a.id] = nil, nil
    if a.kind ~= 'evaluation' then Logs.send('accounts', { title = 'Account closed', owner = a.owner, fields = { { 'Account', a.kind } } }) end
    return ok(accountViews(a.owner))
end

function handlers.selectAccount(_, owner, _, a)
    profiles[owner].activeAccount = a.id
    Database.saveProfile(owner, 'activeAccount', a.id)
    return ok()
end

function handlers.alertAdd(_, owner, d)
    local created, err = Alerts.create(owner, d)
    return created and ok(Alerts.view(owner)) or fail(err)
end

function handlers.alertRemove(_, owner, d)
    Alerts.remove(owner, d.id)
    return ok(Alerts.view(owner))
end

function handlers.drawings(_, owner, d)
    if not MarketEngine.bySymbol[d.symbol] then return fail('Unknown symbol') end
    return ok(Database.drawings(owner, d.symbol))
end

function handlers.saveDrawings(_, owner, d)
    if not MarketEngine.bySymbol[d.symbol] or type(d.list) ~= 'table' or #d.list > Config.MaxDrawings then return fail('Too many drawings on this chart') end
    if not Security.fitsIn(d.list, 120000) then return fail('Those drawings are too large to save') end
    Database.saveDrawings(owner, d.symbol, d.list)
    return ok()
end

local function saveField(field, limit)
    return function(_, owner, d)
        if not Security.fitsIn(d.value, limit) then return fail('Too much to save') end
        profiles[owner][field] = d.value
        Database.saveProfile(owner, field, d.value)
        return ok()
    end
end
handlers.saveSettings = saveField('settings', 4000)
handlers.saveWorkspace = saveField('workspace', 24000)

function handlers.saveWatchlists(_, owner, d)
    if type(d.value) ~= 'table' then return fail('Invalid list') end
    local lists = {}
    for i, list in ipairs(d.value) do
        if i > Config.MaxWatchlists then break end
        local symbols, seen = {}, {}
        for _, symbol in ipairs(type(list.symbols) == 'table' and list.symbols or {}) do
            if MarketEngine.bySymbol[symbol] and not seen[symbol] then symbols[#symbols + 1], seen[symbol] = symbol, true end
        end
        lists[i] = { name = Security.cleanText(list.name, 20) or ('List ' .. i), symbols = symbols }
    end
    if #lists == 0 then return fail('Keep at least one list') end
    profiles[owner].watchlists = lists
    Database.saveProfile(owner, 'watchlists', lists)
    return ok(lists)
end

function handlers.leaderboard(_, _, d)
    local kind = BOARD_KINDS[d.kind] and d.kind or 'paper'
    local board = boards[kind]
    if not board or os.time() - board.at > 60 then
        board = { at = os.time(), rows = Database.leaderboard(kind) }
        boards[kind] = board
    end
    return ok(board.rows)
end

-- ── routing ─────────────────────────────────────────────────────

-- limit: rate-limit group. open: works without signing in. account: needs one of the caller's accounts. trade: also needs a live device session.
local RULES = {
    boot = { 'read', open = true }, signUp = { 'write', open = true }, signIn = { 'write', open = true },
    signOut = { 'write' }, changePin = { 'write' },
    candles = { 'read' }, replay = { 'read' }, watch = { 'read' }, history = { 'read', account = true },
    journal = { 'read', account = true }, snapshot = { 'read', account = true }, bank = { 'read' },
    drawings = { 'read' }, leaderboard = { 'read' },
    order = { 'order', account = true, trade = true }, modify = { 'order', account = true, trade = true },
    cancel = { 'order', account = true, trade = true }, cancelAll = { 'order', account = true, trade = true },
    flatten = { 'order', account = true, trade = true }, reduce = { 'order', account = true, trade = true },
    reverse = { 'order', account = true, trade = true }, protect = { 'order', account = true, trade = true },
    risk = { 'write', account = true }, tagTrade = { 'write', account = true }, selectAccount = { 'write', account = true },
    deposit = { 'write', account = true, trade = true }, withdraw = { 'write', account = true, trade = true },
    resetPaper = { 'write', account = true, trade = true }, payout = { 'write', account = true, trade = true },
    closeAccount = { 'write', account = true, trade = true }, openAccount = { 'write', trade = true }, startEvaluation = { 'write', trade = true },
    alertAdd = { 'write' }, alertRemove = { 'write' }, saveDrawings = { 'write' }, saveSettings = { 'write' },
    saveWorkspace = { 'write' }, saveWatchlists = { 'write' },
}

local busy = {}   -- src -> true while a money or account change is running

lib.callback.register('trading:api', function(src, action, d)
    local rule, handler = RULES[action], handlers[action]
    if not rule or not handler then return fail('Unknown request') end
    if not MarketEngine.ready then return fail('The market is starting up') end
    if not Security.allow(src, rule[1]) then return fail('Slow down') end
    d = type(d) == 'table' and d or {}

    local owner = Bridge.getIdentifier(src)
    if not owner then return fail('Character not loaded') end
    if not rule.open and (owners[src] ~= owner or not Accounts.isSignedIn(src)) then return fail('Sign in to your trading account first') end

    local account
    if rule.account then
        account = Broker.byOwner[owner] and Broker.byOwner[owner][tonumber(d.account)]
        if not account then return fail('Account not available') end
    end
    if rule.trade then
        local allowed, why = Security.hasSession(src)
        if not allowed then return fail(why) end
    end

    local exclusive = rule[1] == 'write'
    if exclusive then
        if busy[src] then return fail('Still working on your last request') end
        busy[src] = true
    end
    local success, response = pcall(handler, src, owner, d, account)
    if exclusive then busy[src] = nil end
    Broker.flush()
    if not success then
        print(('[trading] %s failed: %s'):format(action, response))
        return fail('Server error')
    end
    return response
end)

lib.callback.register('trading:open', function(src, device, propId)
    if not MarketEngine.ready then return false, 'The market is starting up' end
    local allowed, why = Security.openSession(src, device, propId)
    if not allowed then return false, why end
    MarketEngine.viewers[src] = {}
    return true
end)

RegisterNetEvent('trading:closed', function()
    MarketEngine.viewers[source] = nil
    Security.closeSession(source)
end)

AddEventHandler('playerDropped', function()
    local src = source
    MarketEngine.viewers[src], Props.watchers[src], busy[src] = nil, nil, nil
    Security.forget(src)
    forget(src)
end)

-- Loads the profile when a character joins, so alerts and fills reach players who never opened a device.
local function characterReady(src)
    if not MarketEngine.ready then return end
    local owner = Bridge.getIdentifier(src)
    if owner then loadProfile(src, owner) end
end
AddEventHandler('esx:playerLoaded', function(src) characterReady(src) end)
AddEventHandler('QBCore:Server:PlayerLoaded', function(p) characterReady(p.PlayerData.source) end)
RegisterNetEvent('trading:hello', function() characterReady(source) end)

-- ── admin console ───────────────────────────────────────────────

local function reply(src, message)
    if src == 0 then return print('[trading] ' .. message) end
    TriggerClientEvent('trading:notice', src, { kind = 'info', title = 'Market admin', text = message })
end

local ADMIN = {
    news = function(src, args)
        local impact = tonumber(args[3])
        if not impact then return reply(src, 'news <symbol|sector|class|all> <percent> [headline]') end
        local text = #args > 3 and table.concat(args, ' ', 4) or ('Breaking: heavy %s flow in %s'):format(impact >= 0 and 'buying' or 'selling', args[2])
        reply(src, MarketEngine.marketEvent(args[2], impact / 100, text) and 'News sent' or 'Unknown target')
    end,
    halt = function(src, args)
        local s = MarketEngine.bySymbol[args[2]]
        if not s then return reply(src, 'halt <symbol> [seconds]') end
        MarketEngine.halt(s, tonumber(args[3]))
        reply(src, s.sym .. ' halted')
    end,
    regime = function(src, args)
        local s = MarketEngine.bySymbol[args[2]]
        if not s or not MarketEngine.setRegime(s, args[3]) then return reply(src, 'regime <symbol> <TREND_UP|TREND_DOWN|RANGE_CHOP|VOLATILITY_EXPANSION|LIQUIDITY_SWEEP>') end
        reply(src, ('%s is now %s'):format(s.sym, s.regime))
    end,
    margincall = function(src, args)
        local owner = owners[tonumber(args[2]) or -1]
        if not owner then return reply(src, 'margincall <player id> (they need a profile and open positions)') end
        local hit = 0
        for _, a in pairs(Broker.byOwner[owner]) do
            local maintenance = Broker.maintenance(a)
            if maintenance > 0 and a.kind == 'paper' then
                -- paper only: drops the balance just under maintenance so the real call flow runs
                a.balance = a.balance - (Broker.equity(a) - maintenance * 0.95)
                hit = hit + 1
            end
        end
        reply(src, hit > 0 and 'Margin call triggered on the paper account' or 'No open paper positions')
    end,
    resetpin = function(src, args)
        local player = tonumber(args[2]) or -1
        local owner = owners[player]
        if not owner then return reply(src, 'resetpin <player id> (they need a trading account)') end
        Accounts.resetPin(player, owner, profiles[owner])
        reply(src, 'PIN cleared. They choose a new one at the next sign-in')
    end,
    testlog = function(src)
        local sent = Logs.test()
        reply(src, #sent > 0 and ('Test sent for: %s. Check Discord in a few seconds'):format(table.concat(sent, ', ')) or 'No webhook is set. Add one in server/settings.lua')
    end,
}

RegisterCommand('tradingadmin', function(src, args)
    local action = ADMIN[args[1]]
    if not action then return reply(src, 'Usage: tradingadmin news | halt | regime | margincall | resetpin | testlog') end
    if args[1] ~= 'testlog' then
        Logs.send('admin', { title = 'Admin command', color = 'warn', text = 'tradingadmin ' .. table.concat(args, ' '), fields = { { 'Used by', src == 0 and 'Server console' or ('%s (ID %d)'):format(GetPlayerName(src), src) } } })
    end
    action(src, args)
end, true)

-- ── lifecycle ───────────────────────────────────────────────────

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() or not MarketEngine.ready then return end
    Database.flushNow()
    MarketEngine.saveState(true)
end)

local function run()
    Database.migrate()
    MarketEngine.init()
    Broker.init()
    Props.init()
    for _, src in ipairs(GetPlayers()) do characterReady(tonumber(src)) end

    local tick, push = Config.Market.tickMs, Config.Market.pushMs
    local nextPush, nextSecond, nextSave, nextPrune = 0, 0, os.time() + 60, os.time() + 300
    while true do
        local started, now = GetGameTimer(), os.time()
        local fine, err = pcall(function()
            MarketEngine.step(now)
            Broker.tick(now)
            Broker.flush()
            if started >= nextPush then nextPush = started + push MarketEngine.push(now) end
            if now >= nextSecond then nextSecond = now + 1 Alerts.check() Props.pushStrip() end
            if now >= nextSave then nextSave = now + 60 MarketEngine.saveState(false) end
            if now >= nextPrune then nextPrune = now + 6 * 3600 Database.pruneCandles() end
        end)
        if not fine then print('[trading] tick failed: ' .. tostring(err)) end
        Wait(math.max(0, tick - (GetGameTimer() - started)))
    end
end

MySQL.ready(function() CreateThread(run) end)
