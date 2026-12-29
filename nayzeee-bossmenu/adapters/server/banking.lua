--[[ Society money. Each adapter offers get, add, remove and create.
     `atomic` adapters keep balances in our own table, so money and ledger rows commit in one transaction.
     The others keep balances in memory elsewhere; finance.lua undoes their moves when a later step fails. ]]
Banking = {}

--- Calls an export and turns "missing resource / missing export / error" into nil.
local function call(resource, method, ...)
    local ok, result = pcall(function(...) return exports[resource][method](nil, ...) end, ...)
    if ok then return result end
    print(('^3[bossmenu] %s:%s failed: %s^0'):format(resource, method, result))
    return nil
end
Banking.call = call

local function amountOf(value)
    if type(value) == 'table' then value = value.money or value.balance or value.account_balance or value.amount end
    return math.floor(tonumber(value) or 0)
end

local ADAPTERS = {}

ADAPTERS.internal = {
    atomic = true,
    get = function(society)
        return tonumber(DB.scalar('SELECT balance FROM bossmenu_accounts WHERE society = ?', { society })) or 0
    end,
    create = function(society)
        DB.query('INSERT IGNORE INTO bossmenu_accounts (society, balance) VALUES (?, 0)', { society })
    end,
    addQuery = function(society, amount)
        return { 'UPDATE bossmenu_accounts SET balance = balance + ? WHERE society = ?', { amount, society } }
    end,
    -- balance is UNSIGNED: going below zero raises an error and rolls the whole transaction back
    removeQuery = function(society, amount)
        return { 'UPDATE bossmenu_accounts SET balance = balance - ? WHERE society = ?', { amount, society } }
    end,
}

ADAPTERS.renewed = {
    get = function(society) return amountOf(call('Renewed-Banking', 'getAccountMoney', society)) end,
    add = function(society, amount) return call('Renewed-Banking', 'addAccountMoney', society, amount) == true end,
    remove = function(society, amount) return call('Renewed-Banking', 'removeAccountMoney', society, amount) == true end,
    create = function(society, label)
        if call('Renewed-Banking', 'getAccountMoney', society) then return end
        call('Renewed-Banking', 'CreateJobAccount', { name = society, label = label }, 0)
    end,
}

ADAPTERS['qb-banking'] = {
    get = function(society) return amountOf(call('qb-banking', 'GetAccountBalance', society)) end,
    add = function(society, amount, reason) return call('qb-banking', 'AddMoney', society, amount, reason) == true end,
    remove = function(society, amount, reason) return call('qb-banking', 'RemoveMoney', society, amount, reason) == true end,
    create = function(society)
        if call('qb-banking', 'GetAccount', society) then return end
        call('qb-banking', 'CreateJobAccount', society, 0)
    end,
}

--- These two return nothing on success, so the balance itself tells us whether the call worked.
local function verified(resource, getter, method, direction)
    return function(society, amount)
        local before = amountOf(call(resource, getter, society))
        call(resource, method, society, amount)
        return amountOf(call(resource, getter, society)) == before + direction * amount
    end
end

ADAPTERS.okok = {
    get = function(society) return amountOf(call('okokBanking', 'GetAccount', society)) end,
    add = verified('okokBanking', 'GetAccount', 'AddMoney', 1),
    remove = verified('okokBanking', 'GetAccount', 'RemoveMoney', -1),
    create = function() end,
}

ADAPTERS['qb-management'] = {
    get = function(society) return amountOf(call('qb-management', 'GetAccount', society)) end,
    add = verified('qb-management', 'GetAccount', 'AddMoney', 1),
    remove = verified('qb-management', 'GetAccount', 'RemoveMoney', -1),
    create = function() end,
}

local function sharedAccount(society)
    local account
    TriggerEvent('esx_addonaccount:getSharedAccount', society, function(result) account = result end)
    return account
end

ADAPTERS.esx_addonaccount = {
    get = function(society)
        local account = sharedAccount(society)
        return account and amountOf(account.money) or 0
    end,
    add = function(society, amount)
        local account = sharedAccount(society)
        if not account then return false end
        account.addMoney(amount)
        return true
    end,
    remove = function(society, amount)
        local account = sharedAccount(society)
        if not account or amountOf(account.money) < amount then return false end
        account.removeMoney(amount)
        return true
    end,
    create = function(society, label)
        if sharedAccount(society) then return end
        call('esx_addonaccount', 'AddSharedAccount', { name = society, label = label }, 0)
        if sharedAccount(society) then return end
        -- older versions only read their tables on start
        DB.query('INSERT IGNORE INTO addon_account (name, label, shared) VALUES (?, ?, 1)', { society, label })
        DB.query([[INSERT INTO addon_account_data (account_name, money, owner) SELECT ?, 0, NULL FROM DUAL
            WHERE NOT EXISTS (SELECT 1 FROM addon_account_data WHERE account_name = ?)]], { society, society })
        print(('^3[bossmenu] account %s was created in SQL and becomes usable after esx_addonaccount restarts^0'):format(society))
    end,
}

function Banking.init()
    local name = Config.detect('banking')
    Banking.adapter = ADAPTERS[name] or ADAPTERS.internal
    Banking.name = ADAPTERS[name] and name or 'internal'
end

function Banking.get(society) return Banking.adapter.get(society) end

function Banking.create(society, label)
    local ok, message = pcall(Banking.adapter.create, society, label)
    if not ok then print(('^3[bossmenu] could not create account %s: %s^0'):format(society, message)) end
end

function Banking.defaultSociety(job)
    if Config.societyPrefix ~= 'auto' then return Config.societyPrefix .. job end
    return Bridge.name == 'esx' and ('society_' .. job) or job
end
