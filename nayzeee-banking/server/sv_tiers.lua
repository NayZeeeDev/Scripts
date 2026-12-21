if BankLocked then return end

-- ═══════════════════════════════════════════════════════════
--  ACCOUNT TIERS · THE VAULT · PENDING MONEY · POCKET CASH
--
--  Config.Tiers, Config.Vault, Config.Pocket and Config.Digital.
--
--  Tier:     every player starts on the first level. Locking money in the
--            Vault (the savings account) lifts them to the highest level whose
--            unlockAt the Vault has reached. A tier is kept once reached.
--  Cap:      Bank.credit asks Bank.capRoom before it writes to a personal
--            account; what would go past the tier's checkingCap is parked in
--            nz_bank_pending through Bank.hold and claimed here.
--  Vault:    Bank.debit refuses savings unless the debit is the Vault's own
--            release (opts.vault) or staff (opts.force).
-- ═══════════════════════════════════════════════════════════

local cache = {}     -- [identifier] = tier index
local gaps = {}      -- [src .. key] = GetGameTimer() of the last call

local function cfg() return Config.Tiers or {} end
local function levels() return cfg().levels or {} end

--- Are tiers running? Off until the schema check has seen both tables.
function Bank.tiersOn()
    return cfg().enabled ~= false and #levels() > 0 and Bank.schema.tiers == true
end

--- Is the Vault lock in force? It comes with the tiers.
function Bank.vaultOn()
    return Bank.tiersOn()
end

local function clamp(i)
    return math.max(1, math.min(#levels(), math.floor(tonumber(i) or 1)))
end

--- The highest level a Vault holding `balance` has reached.
local function earned(balance)
    local best = 1
    for i, l in ipairs(levels()) do
        if (balance or 0) >= (tonumber(l.unlockAt) or 0) then best = i end
    end
    return best
end

--- Too many calls too fast from one player: true means turn this one away.
local function spam(src, key, gapMs)
    local k = tostring(src) .. ':' .. key
    local now = GetGameTimer()
    if gaps[k] and now - gaps[k] < (gapMs or 750) then return true end
    gaps[k] = now
    return false
end

AddEventHandler('playerDropped', function()
    local src = tostring(source) .. ':'
    for k in pairs(gaps) do
        if k:sub(1, #src) == src then gaps[k] = nil end
    end
end)

-- ═══════════════════════════════════════════════════════════
--  TIER LOOKUP
-- ═══════════════════════════════════════════════════════════
--- This player's tier as an index into Config.Tiers.levels.
--- A player with no row yet is placed by what their Vault already holds.
function Bank.tierIndex(identifier)
    if not identifier or not Bank.tiersOn() then return 1 end
    if cache[identifier] then return clamp(cache[identifier]) end

    local idx
    local row = MySQL.single.await('SELECT tier FROM nz_bank_tiers WHERE identifier = ?', { identifier })
    if row then
        idx = clamp(row.tier)
    else
        local sav = Bank.getSavings(identifier)
        idx = earned(sav and sav.balance or 0)
        MySQL.insert.await('INSERT IGNORE INTO nz_bank_tiers (identifier, tier) VALUES (?, ?)', { identifier, idx })
    end
    cache[identifier] = idx
    return idx
end

--- The perks this level has. With stackPerks every lower level's perks carry up.
local function perksAt(idx)
    local out = {}
    local from = cfg().stackPerks == false and idx or 1
    for i = from, idx do
        local l = levels()[i]
        for k, v in pairs(l and l.perks or {}) do out[k] = v end
    end
    return out
end

local function level(idx) return levels()[clamp(idx)] or {} end

--- Lift a player to `idx` (never down unless `force`). Says so to them.
local function setTier(identifier, idx, force)
    idx = clamp(idx)
    local was = Bank.tierIndex(identifier)
    if idx == was or (idx < was and not force) then return false end

    MySQL.update.await([[
        INSERT INTO nz_bank_tiers (identifier, tier) VALUES (?, ?)
        ON DUPLICATE KEY UPDATE tier = VALUES(tier), reached_at = CURRENT_TIMESTAMP
    ]], { identifier, idx })
    cache[identifier] = idx

    local l = level(idx)
    local xPlayer = ESX.GetPlayerFromIdentifier(identifier)
    if xPlayer then
        if idx > was then
            Bank.notify(xPlayer.source, ('%s tier unlocked'):format(l.label or 'New'),
                ('Checking now holds up to %s%s.'):format(Config.Currency, l.checkingCap or 0), 'success')
            TriggerClientEvent('nz_bank:tierUp', xPlayer.source, { index = idx, label = l.label, tag = l.tag })
        end
        TriggerClientEvent('nz_bank:refresh', xPlayer.source)
    end
    Bank.log('admin', 'Account tier', ('`%s` is now %s (was %s)'):format(identifier, tostring(l.label), tostring(level(was).label)))
    return true
end

--- Called by Bank.credit after money lands in a savings account.
function Bank.tierCheck(identifier, balance)
    if not Bank.tiersOn() or not identifier then return end
    local reach = earned(balance)
    if reach > Bank.tierIndex(identifier) then setTier(identifier, reach) end
end

-- ═══════════════════════════════════════════════════════════
--  CAPS (read by Bank.credit and the savings code)
-- ═══════════════════════════════════════════════════════════
--- Room left under the checking cap, or nil when there is no cap.
function Bank.capRoom(acc)
    if not Bank.tiersOn() or not acc or not acc.owner then return nil end
    local cap = tonumber(level(Bank.tierIndex(acc.owner)).checkingCap) or 0
    if cap <= 0 then return nil end
    return cap - (acc.balance or 0)
end

local baseSavingsCap = Bank.savingsCap
function Bank.savingsCap(identifier)
    if not Bank.tiersOn() then return baseSavingsCap(identifier) end
    local cap = tonumber(level(Bank.tierIndex(identifier)).savingsCap) or 0
    return cap > 0 and cap or math.huge
end

local baseEarns = Bank.earnsInterest
function Bank.earnsInterest(identifier)
    if not Bank.tiersOn() then return baseEarns(identifier) end
    return perksAt(Bank.tierIndex(identifier)).interest == true
end

-- ═══════════════════════════════════════════════════════════
--  PENDING
-- ═══════════════════════════════════════════════════════════
--- Park money that did not fit. Returns the row id (Bank.credit deletes it
--- again if its own write fails).
function Bank.hold(identifier, amount, opts)
    opts = opts or {}
    return MySQL.insert.await(
        'INSERT INTO nz_bank_pending (identifier, amount, category, label, from_name) VALUES (?, ?, ?, ?, ?)', {
        identifier, amount, Bank.cut(opts.category or 'deposit', 24), Bank.cut(opts.label or 'Incoming payment', 96),
        Bank.cut(opts.counterpartyName or opts.actorName, 64)
    })
end

function Bank.heldNotice(identifier, held, opts)
    local xPlayer = ESX.GetPlayerFromIdentifier(identifier)
    if not xPlayer then return end
    Bank.notify(xPlayer.source, 'Checking is full',
        ('%s%s is waiting in Pending. Make room, then claim it in the bank.'):format(Config.Currency, held), 'inform')
    TriggerClientEvent('nz_bank:refresh', xPlayer.source)
end

local function pendingRows(identifier)
    return MySQL.query.await([[
        SELECT id, amount, category, label, from_name,
               DATE_FORMAT(created_at, '%d %b - %H:%i') AS stamp
        FROM nz_bank_pending WHERE identifier = ? ORDER BY id ASC LIMIT 50
    ]], { identifier }) or {}
end

--- Move pending money into checking, oldest first, as far as there is room.
--- `only` limits it to one row. Returns moved, left.
local function claim(identifier, only)
    local personal = Bank.getPersonal(identifier)
    if not personal then return 0, 0 end

    local moved, left = 0, 0
    for _, row in ipairs(pendingRows(identifier)) do
        if not only or row.id == only then
            local acc = Bank.getAccountById(personal.id)
            local room = Bank.capRoom(acc)
            room = room == nil and row.amount or math.max(0, room)
            local take = math.min(row.amount, room)

            if take > 0 then
                -- the row shrinks before the money moves, and grows back if it cannot
                if take >= row.amount then
                    MySQL.update.await('DELETE FROM nz_bank_pending WHERE id = ?', { row.id })
                else
                    MySQL.update.await('UPDATE nz_bank_pending SET amount = amount - ? WHERE id = ?', { take, row.id })
                end
                local ok = Bank.credit(personal.id, take, {
                    category = 'pending', label = ('Released from Pending · %s'):format(row.label),
                    counterpartyName = row.from_name, uncapped = true
                })
                if ok then
                    moved = moved + take
                else
                    MySQL.insert.await(
                        'INSERT INTO nz_bank_pending (id, identifier, amount, category, label, from_name) VALUES (?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE amount = amount + VALUES(amount)',
                        { row.id, identifier, take, row.category, row.label, row.from_name })
                    left = left + row.amount
                    break
                end
            end
            left = left + (row.amount - take)
        end
    end
    return moved, left
end

Bank.callback('nz_bank:claimPending', function(src, id)
    if not Bank.tiersOn() then return { ok = false, msg = 'Pending money is switched off.' } end
    if spam(src, 'claim', 1000) then return { ok = false, msg = 'Slow down a moment.' } end
    local xPlayer = Bank.getPlayer(src)
    if not xPlayer then return { ok = false, msg = 'Player not found.' } end

    local moved, left = Bank.serial('pending:' .. tostring(xPlayer.identifier), claim, xPlayer.identifier, tonumber(id))
    if moved == false then return { ok = false, msg = left } end
    if moved <= 0 then
        return { ok = false, msg = 'Checking is at its cap. Spend some or lock it in the Vault first.' }
    end
    return { ok = true, msg = left > 0
        and ('%s%s claimed. %s%s still waits for room.'):format(Config.Currency, moved, Config.Currency, left)
        or ('%s%s claimed into checking.'):format(Config.Currency, moved) }
end)

-- ═══════════════════════════════════════════════════════════
--  THE VAULT
-- ═══════════════════════════════════════════════════════════
local function vaultCfg() return Config.Vault or {} end

--- Seconds until this player may release from the Vault again.
local function releaseWait(identifier)
    local v = vaultCfg()
    if v.lock ~= false then return nil end
    local at = MySQL.scalar.await('SELECT released_at FROM nz_bank_tiers WHERE identifier = ?', { identifier })
    if not at then return 0 end
    local hours = (v.release and v.release.cooldownHours) or 24
    return math.max(0, (tonumber(at) + hours * 3600) - os.time())
end

local function vaultIn(xPlayer, amount)
    local identifier = xPlayer.identifier
    local personal = Bank.getPersonal(identifier)
    if not personal then return { ok = false, msg = 'You have no account yet.' } end

    local sav = Bank.getSavings(identifier)
    if not sav then
        local opened = Bank.openSavings(xPlayer)
        if not opened or not opened.ok then return { ok = false, msg = opened and opened.msg or 'Could not open the Vault.' } end
        sav = Bank.getSavings(identifier)
        if not sav then return { ok = false, msg = 'Could not open the Vault.' } end
    end
    if Bank.flag(sav.frozen) or Bank.flag(personal.frozen) then return { ok = false, msg = 'This account is frozen.' } end

    local room = Bank.savingsCap(identifier) - sav.balance
    if room <= 0 then
        return { ok = false, msg = 'Your Vault is full for this tier.' }
    end
    if amount > room then
        return { ok = false, msg = ('Your Vault takes %s%s more on this tier.'):format(Config.Currency, math.floor(room)) }
    end

    local name = Bank.fullName(xPlayer)
    local ok, why = Bank.debit(personal.id, amount, {
        category = 'savings', label = 'Locked in the Vault', actor = identifier, actorName = name, noOverdraft = true
    })
    if not ok then
        return { ok = false, msg = why == 'insufficient' and 'Not enough in checking.' or 'The move failed. Nothing was taken.' }
    end

    local landed = Bank.credit(sav.id, amount, {
        category = 'savings', label = 'Locked in the Vault', actor = identifier, actorName = name
    })
    if not landed then
        Bank.creditOwed(personal.id, amount, { category = 'savings', label = 'Vault move reversed', uncapped = true })
        return { ok = false, msg = 'The Vault could not take it. Your money is back in checking.' }
    end
    Bank.trackSavings(sav.id, amount, 0)

    Bank.log('deposit', 'Vault', ('**%s** locked **%s%s** in the Vault'):format(name, Config.Currency, amount))
    return { ok = true, msg = ('%s%s locked in the Vault.'):format(Config.Currency, amount) }
end

Bank.callback('nz_bank:vaultDeposit', function(src, amount)
    if not Bank.tiersOn() then return { ok = false, msg = 'The Vault is switched off.' } end
    if spam(src, 'vault', 1000) then return { ok = false, msg = 'Slow down a moment.' } end
    local xPlayer = Bank.getPlayer(src)
    amount = Bank.round(amount)
    if not xPlayer or amount <= 0 then return { ok = false, msg = 'Enter a valid amount.' } end
    if amount < (vaultCfg().minDeposit or 1) then
        return { ok = false, msg = ('The smallest move is %s%s.'):format(Config.Currency, vaultCfg().minDeposit) }
    end

    local res, busy = Bank.serial('vault:' .. tostring(xPlayer.identifier), vaultIn, xPlayer, amount)
    if res == false then return { ok = false, msg = busy } end
    return res
end)

local function vaultOut(xPlayer, amount)
    local identifier = xPlayer.identifier
    local v = vaultCfg()
    local r = v.release or {}
    local sav, personal = Bank.getSavings(identifier), Bank.getPersonal(identifier)
    if not sav or not personal then return { ok = false, msg = 'You have no Vault yet.' } end

    local wait = releaseWait(identifier)
    if wait and wait > 0 then
        return { ok = false, msg = ('The Vault opens again in %d h %d min.'):format(math.floor(wait / 3600), math.floor(wait % 3600 / 60)) }
    end
    if amount < (r.min or 1) then
        return { ok = false, msg = ('The smallest release is %s%s.'):format(Config.Currency, r.min or 1) }
    end
    if amount > sav.balance then return { ok = false, msg = 'The Vault does not hold that much.' } end

    local fee = Bank.round(amount * (r.penalty or 0))
    local name = Bank.fullName(xPlayer)
    local label = fee > 0 and ('Released from the Vault (incl. %s%s penalty)'):format(Config.Currency, fee) or 'Released from the Vault'
    local ok = Bank.debit(sav.id, amount, {
        category = 'savings', label = label, actor = identifier, actorName = name, vault = true, noOverdraft = true
    })
    if not ok then return { ok = false, msg = 'The release failed. Nothing was taken.' } end

    local back = amount - fee
    if back > 0 then
        local landed = Bank.credit(personal.id, back, {
            category = 'savings', label = 'Released from the Vault', actor = identifier, actorName = name
        })
        if not landed then
            Bank.creditOwed(sav.id, amount, { category = 'savings', label = 'Vault release reversed' })
            return { ok = false, msg = 'Checking could not take it. The Vault is as it was.' }
        end
    end
    MySQL.update.await([[
        INSERT INTO nz_bank_tiers (identifier, tier, released_at) VALUES (?, ?, ?)
        ON DUPLICATE KEY UPDATE released_at = VALUES(released_at)
    ]], { identifier, Bank.tierIndex(identifier), os.time() })

    Bank.log('withdraw', 'Vault', ('**%s** released **%s%s** from the Vault (%s%s penalty)')
        :format(name, Config.Currency, amount, Config.Currency, fee))
    return { ok = true, msg = ('%s%s moved to checking.'):format(Config.Currency, back) }
end

Bank.callback('nz_bank:vaultRelease', function(src, amount)
    if not Bank.tiersOn() then return { ok = false, msg = 'The Vault is switched off.' } end
    if vaultCfg().lock ~= false then return { ok = false, msg = 'Money in the Vault stays locked.' } end
    if spam(src, 'vault', 1000) then return { ok = false, msg = 'Slow down a moment.' } end
    local xPlayer = Bank.getPlayer(src)
    amount = Bank.round(amount)
    if not xPlayer or amount <= 0 then return { ok = false, msg = 'Enter a valid amount.' } end

    local res, busy = Bank.serial('vault:' .. tostring(xPlayer.identifier), vaultOut, xPlayer, amount)
    if res == false then return { ok = false, msg = busy } end
    return res
end)

-- ═══════════════════════════════════════════════════════════
--  WHAT THE UI READS
-- ═══════════════════════════════════════════════════════════
function Bank.tierState(identifier, personal)
    if not Bank.tiersOn() then return nil end
    local idx = Bank.tierIndex(identifier)
    local l = level(idx)

    local list = {}
    for i, lv in ipairs(levels()) do
        list[i] = {
            id = lv.id, label = lv.label, tag = lv.tag, unlockAt = lv.unlockAt or 0,
            checkingCap = lv.checkingCap or 0, savingsCap = lv.savingsCap or 0, perks = perksAt(i)
        }
    end

    local rows = pendingRows(identifier)
    local total = 0
    for _, r in ipairs(rows) do total = total + r.amount end

    local sav = Bank.getSavings(identifier)
    local v = vaultCfg()
    local nxt = levels()[idx + 1]
    return {
        index       = idx,
        id          = l.id,
        label       = l.label,
        tag         = l.tag,
        levels      = list,
        perks       = perksAt(idx),
        checkingCap = l.checkingCap or 0,
        savingsCap  = l.savingsCap or 0,
        balance     = personal and personal.balance or 0,
        vault       = sav and sav.balance or 0,
        next        = nxt and { label = nxt.label, unlockAt = nxt.unlockAt or 0 } or nil,
        pending     = rows,
        pendingTotal= total,
        lock        = v.lock ~= false,
        release     = v.lock == false and {
            cooldownHours = (v.release and v.release.cooldownHours) or 24,
            penalty = (v.release and v.release.penalty) or 0,
            min = (v.release and v.release.min) or 1,
            wait = releaseWait(identifier) or 0
        } or nil,
    }
end

-- ═══════════════════════════════════════════════════════════
--  POCKET CASH ON DEATH
-- ═══════════════════════════════════════════════════════════
--- Take every dollar this player carries. Returns how much went.
local function wipe(src, reason)
    local xPlayer = Bank.getPlayer(src)
    if not xPlayer then return 0 end
    local cash = Bank.getCash(xPlayer) or 0
    if cash <= 0 then return 0 end
    if not Bank.removeCash(xPlayer, cash) then return 0 end
    Bank.notify(src, 'Cash lost', ('The %s%s you carried is gone.'):format(Config.Currency, cash), 'error')
    Bank.log('withdraw', 'Pocket cash lost', ('**%s** lost **%s%s** (%s)')
        :format(Bank.fullName(xPlayer), Config.Currency, cash, tostring(reason or 'death')))
    return cash
end

local lastDeath = {}
RegisterNetEvent('nz_bank:died', function()
    local src = source
    if not (Config.Pocket and Config.Pocket.autoWipe) then return end
    if lastDeath[src] and os.time() - lastDeath[src] < 30 then return end
    -- the server sees the ped: a player who is not really down keeps their cash
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or GetEntityHealth(ped) > 100 then return end
    lastDeath[src] = os.time()
    wipe(src, 'death')
end)
AddEventHandler('playerDropped', function() lastDeath[source] = nil end)

-- ═══════════════════════════════════════════════════════════
--  EXPORTS (README: "Tiers, Vault and digital money")
-- ═══════════════════════════════════════════════════════════
local function ident(src)
    local x = Bank.getPlayer(src)
    return x and x.identifier, x
end

exports('WipePocketCash', function(src, reason) return wipe(src, reason) end)

--- Must a purchase of `amount` be paid from the bank?
exports('MustPayDigital', function(amount)
    local at = Config.Digital and Config.Digital.threshold or 0
    return at > 0 and (tonumber(amount) or 0) >= at
end)

--- Can this purchase be paid in cash? Under the threshold and carried.
exports('CanPayCash', function(src, amount)
    amount = tonumber(amount) or 0
    local at = Config.Digital and Config.Digital.threshold or 0
    if at > 0 and amount >= at then return false, 'digital_only' end
    local _, x = ident(src)
    if not x then return false, 'no_player' end
    return (Bank.getCash(x) or 0) >= amount, 'not_enough'
end)

exports('CanAffordDigital', function(src, amount)
    local id = ident(src)
    local acc = id and Bank.getPersonal(id)
    if not acc or Bank.flag(acc.frozen) then return false end
    return acc.balance >= (tonumber(amount) or 0)
end)

--- Take a digital payment from the checking account. ok, why
exports('RemoveDigitalMoney', function(src, amount, reason)
    local id, x = ident(src)
    local acc = id and Bank.getPersonal(id)
    if not acc then return false, 'no_account' end
    amount = Bank.round(amount)
    if amount <= 0 then return false, 'bad_amount' end
    local ok, why = Bank.debit(acc.id, amount, {
        category = 'card', label = Bank.cut(reason or 'Purchase', 96), actor = id, actorName = Bank.fullName(x)
    })
    return ok and true or false, ok and nil or why
end)

exports('GetTier', function(src)
    local id = ident(src)
    if not id or not Bank.tiersOn() then return nil end
    local idx = Bank.tierIndex(id)
    local l = level(idx)
    return { index = idx, id = l.id, label = l.label, perks = perksAt(idx),
             checkingCap = l.checkingCap, savingsCap = l.savingsCap }
end)

--- The discount this player's tier gives on `kind` (taxi, property, customs…), 0 to 1.
local function discount(src, kind)
    local id = ident(src)
    if not id or not Bank.tiersOn() then return 0 end
    local v = perksAt(Bank.tierIndex(id))[kind]
    return type(v) == 'number' and math.max(0, math.min(1, v)) or 0
end
exports('GetDiscount', discount)

--- price after this player's discount, and the discount taken off
exports('ApplyDiscount', function(src, kind, price)
    price = tonumber(price) or 0
    local off = math.floor(price * discount(src, kind) + 0.5)
    return price - off, off
end)

exports('GetCheckingCap', function(src)
    local id = ident(src)
    if not id or not Bank.tiersOn() then return nil end
    return level(Bank.tierIndex(id)).checkingCap
end)

exports('GetPendingTotal', function(src)
    local id = ident(src)
    if not id or not Bank.tiersOn() then return 0 end
    return MySQL.scalar.await('SELECT COALESCE(SUM(amount), 0) FROM nz_bank_pending WHERE identifier = ?', { id }) or 0
end)

--- Staff / other scripts: put a player (server id or identifier) on a tier index.
exports('SetTier', function(who, idx)
    local id = type(who) == 'number' and ident(who) or who
    if not id or not Bank.tiersOn() then return false end
    return setTier(id, idx, true)
end)

-- ═══════════════════════════════════════════════════════════
--  START-UP CHECK AND OLD PENDING MONEY
-- ═══════════════════════════════════════════════════════════
CreateThread(function()
    Bank.awaitSchema()
    if cfg().enabled == false then return end
    if not Bank.schema.tiers then
        Console.log('warn', 'account tiers are off until install/install.sql adds nz_bank_tiers and nz_bank_pending')
        return
    end
    for i = 2, #levels() do
        local prev, l = levels()[i - 1], levels()[i]
        if (l.unlockAt or 0) > (prev.savingsCap or 0) then
            Console.log('warn', 'Config.Tiers: %s unlocks at %s%s but %s\'s Vault only holds %s%s, so nobody can reach it',
                tostring(l.label), Config.Currency, tostring(l.unlockAt), tostring(prev.label), Config.Currency, tostring(prev.savingsCap))
        end
    end

    while true do
        Wait(600000)
        local days = cfg().pendingDays or 0
        if Bank.tiersOn() and days > 0 then
            local old = MySQL.query.await(
                'SELECT * FROM nz_bank_pending WHERE created_at < (NOW() - INTERVAL ? DAY) LIMIT 100', { days }) or {}
            for _, row in ipairs(old) do
                local personal = Bank.getPersonal(row.identifier)
                local gone = personal and MySQL.update.await('DELETE FROM nz_bank_pending WHERE id = ?', { row.id })
                if gone and gone > 0 then
                    Bank.creditOwed(personal.id, row.amount, {
                        category = 'pending', label = ('Released from Pending · %s'):format(row.label), uncapped = true
                    })
                end
            end
        end
    end
end)
