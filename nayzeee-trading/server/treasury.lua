-- Money between the bank and trading: daily limits and the tax on profit.
-- Profit is what a player has taken out beyond everything they ever put in, across all
-- of their accounts, so nobody is taxed on their own deposit or twice on the same profit.

Treasury = { books = {} }

local BANK = Config.Bank
local floor, max, min = math.floor, math.max, math.min

local function limit(value) return value and value > 0 and value or math.huge end

function Treasury.dayKey() return os.date('%Y-%m-%d', os.time() - BANK.resetHour * 3600) end

local function nextReset()
    local now = os.time()
    local t = os.date('*t', now)
    local at = os.time({ year = t.year, month = t.month, day = t.day, hour = BANK.resetHour })
    if at <= now then at = os.time({ year = t.year, month = t.month, day = t.day + 1, hour = BANK.resetHour }) end
    return at
end

function Treasury.load(owner)
    if Treasury.books[owner] then return end
    Database.settle()
    local row = Database.treasury(owner)
    Treasury.books[owner] = Treasury.books[owner] or row   -- another request may have loaded it meanwhile
end

function Treasury.unload(owner) Treasury.books[owner] = nil end

local function book(owner)
    local b = Treasury.books[owner]
    local key = Treasury.dayKey()
    if b.dayKey ~= key then b.dayKey, b.dayIn, b.dayOut = key, 0, 0 end
    return b
end

local function untaxed(b) return max(0, b.moneyIn + b.taxedProfit - b.moneyOut) end

function Treasury.taxOn(owner, amount)
    local taxable = max(0, amount - untaxed(book(owner)))
    return floor(taxable * (BANK.profitTax or 0)), taxable
end

function Treasury.roomIn(owner) return max(0, limit(BANK.dailyDeposit) - book(owner).dayIn) end
function Treasury.roomOut(owner) return max(0, limit(BANK.dailyWithdraw) - book(owner).dayOut) end

-- What the account page shows. A missing limit means there is none.
function Treasury.view(owner)
    local b = book(owner)
    local function room(left) return left < math.huge and left or nil end
    return { depositLeft = room(Treasury.roomIn(owner)), withdrawLeft = room(Treasury.roomOut(owner)), resetsIn = nextReset() - os.time(), untaxed = untaxed(b), taxPaid = b.taxPaid }
end

-- Refusals are worth a look when someone keeps hitting the ceiling, so log the first one each day.
function Treasury.refused(a, src, what, amount)
    local b = book(a.owner)
    if b.flagged ~= b.dayKey then
        b.flagged = b.dayKey
        Logs.send('alerts', { title = 'Daily limit reached', color = 'warn', owner = a.owner, src = src, fields = { { 'Tried to', what }, { 'Amount', Logs.money(amount) }, { 'Out today', Logs.money(b.dayOut) }, { 'In today', Logs.money(b.dayIn) } } })
    end
end

function Treasury.putIn(owner, amount, daily)
    local b = book(owner)
    b.moneyIn = b.moneyIn + amount
    if daily then b.dayIn = b.dayIn + amount end
end

-- Returns the tax to hold back from `amount`.
function Treasury.takeOut(owner, amount)
    local b, tax, taxable = book(owner), Treasury.taxOn(owner, amount)
    b.moneyOut, b.dayOut = b.moneyOut + amount, b.dayOut + amount
    b.taxedProfit, b.taxPaid = b.taxedProfit + taxable, b.taxPaid + tax
    return tax
end

function Treasury.snapshot(owner)
    local copy = {}
    for k, v in pairs(book(owner)) do copy[k] = v end
    return copy
end
function Treasury.restore(owner, copy) Treasury.books[owner] = copy end

function Treasury.statement(owner) return Database.treasuryStatement(owner, book(owner)) end

function Treasury.collect(src, tax)
    if tax <= 0 then return end
    local fine, err = pcall(ServerConfig.onTax, src, tax)
    if not fine then print('[trading] onTax in server/settings.lua failed: ' .. tostring(err)) end
end
