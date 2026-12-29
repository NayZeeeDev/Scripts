-- Job accounts (server). name = the job name, 'society_police' works too.
local A = Adapters.society

A['nayzeee-banking'] = {
    get = function(n) return exports['nayzeee-banking']:getSocietyBalance(n) end,
    add = function(n, amount, why) return exports['nayzeee-banking']:addSocietyMoney(n, amount, why) end,
    remove = function(n, amount, why) return exports['nayzeee-banking']:removeSocietyMoney(n, amount, why) end,
    create = function(n, label) return exports['nayzeee-banking']:createSociety(n, label) end,
    -- it answers 0 for an account that does not exist
    exists = function(n) return MySQL.scalar.await("SELECT id FROM nz_bank_accounts WHERE owner = ? AND type = 'society' LIMIT 1", { n }) ~= nil end
}
A['jobs_creator'] = {
    get = function(n) return exports.jobs_creator:getJobAccountMoney(n) end,
    add = function(n, amount) return exports.jobs_creator:addSocietyMoney(n, amount) end,
    remove = function(n, amount) return exports.jobs_creator:removeSocietyMoney(n, amount) end
}
A['wasabi_banking'] = {
    get = function(n) return exports.wasabi_banking:GetAccountBalance(n, 'society') end,
    add = function(n, amount) return exports.wasabi_banking:AddMoney('society', n, amount) end,
    remove = function(n, amount) return exports.wasabi_banking:RemoveMoney('society', n, amount) end
}
A['bcs_companymanager'] = {
    get = function(n) return exports.bcs_companymanager:GetCompanyMoney(n, 'money') end,
    add = function(n, amount, why) exports.bcs_companymanager:AddCompanyMoney(n, 'money', amount, nil, why) return true end,
    remove = function(n, amount, why) exports.bcs_companymanager:RemoveCompanyMoney(n, 'money', amount, nil, why) return true end
}
-- these two could not be confirmed
A['crm-banking'] = {
    get = function(n) return exports['crm-banking']:getSocietyMoney(n) end,
    add = function(n, amount, why) return exports['crm-banking']:addSocietyMoney(n, amount, why) end,
    remove = function(n, amount, why) return exports['crm-banking']:removeSocietyMoney(n, amount, why) end
}
A['qs-banking'] = {
    get = function(n) return exports['qs-banking']:GetAccountBalance(n) end,
    add = function(n, amount, why) return exports['qs-banking']:AddMoney(n, amount, why) end,
    remove = function(n, amount, why) return exports['qs-banking']:RemoveMoney(n, amount, why) end
}
A['Renewed-Banking'] = {
    get = function(n) return exports['Renewed-Banking']:getAccountMoney(n) end,
    add = function(n, amount) return exports['Renewed-Banking']:addAccountMoney(n, amount) end,
    remove = function(n, amount) return exports['Renewed-Banking']:removeAccountMoney(n, amount) end,
    create = function(n, label) exports['Renewed-Banking']:CreateJobAccount({ name = n, label = label }, 0) end
}
A['fd_banking'] = {
    get = function(n) return exports.fd_banking:GetAccount(n) end,
    add = function(n, amount, why) return exports.fd_banking:AddMoney(n, amount, why) end,
    remove = function(n, amount, why) return exports.fd_banking:RemoveMoney(n, amount, why) end
}

local function okok(n) return Core.ESX and 'society_' .. n or n end
A['okokBanking'] = {
    get = function(n) return exports.okokBanking:GetAccount(okok(n)) end,
    add = function(n, amount) exports.okokBanking:AddMoney(okok(n), amount) return true end,
    remove = function(n, amount) exports.okokBanking:RemoveMoney(okok(n), amount) return true end
}

local function ensure(n)
    if exports['qb-banking']:GetAccount(n) then return true end
    exports['qb-banking']:CreateJobAccount(n, 0)
    return exports['qb-banking']:GetAccount(n) ~= nil
end
A['qb-banking'] = {
    get = function(n) return exports['qb-banking']:GetAccountBalance(n) end,
    add = function(n, amount, why) return ensure(n) and exports['qb-banking']:AddMoney(n, amount, why) end,
    remove = function(n, amount, why) return exports['qb-banking']:RemoveMoney(n, amount, why) end,
    create = ensure,
    -- makes the account of a job with the first deposit, so a real job counts
    exists = function(n) return exports['qb-banking']:GetAccount(n) ~= nil or API.GetJobs()[n] ~= nil end
}
A['qb-management'] = {      -- only old versions still hold money
    get = function(n) return exports['qb-management']:GetAccount(n) end,
    add = function(n, amount) exports['qb-management']:AddMoney(n, amount) return true end,
    remove = function(n, amount) return exports['qb-management']:RemoveMoney(n, amount) end
}

local function esxAccount(n)
    local p = promise.new()
    TriggerEvent('esx_addonaccount:getSharedAccount', 'society_' .. n, function(acc)
        if acc then return p:resolve(acc) end
        TriggerEvent('esx_addonaccount:getSharedAccount', n, function(own) p:resolve(own or false) end)      -- one with a name of its own
    end)
    SetTimeout(3000, function() if p.state == 0 then p:resolve(false) end end)
    return Citizen.Await(p)
end
A['esx_addonaccount'] = {
    get = function(n) local acc = esxAccount(n) return acc and acc.money end,
    add = function(n, amount) local acc = esxAccount(n) if not acc then return false end acc.addMoney(amount) return true end,
    remove = function(n, amount) local acc = esxAccount(n) if not acc then return false end acc.removeMoney(amount) return true end,
    create = function(n, label) exports.esx_addonaccount:AddSharedAccount({ name = 'society_' .. n, label = label }, 0) end
}

-- ═══════════════════════════════════════════════════════════
-- system = the name of a banking script when it has to be that one. Without it the one in use.
local function get(name, system)
    local res, a = Core.Use('society', system)
    if not a or type(name) ~= 'string' then return nil end
    local ok, money = Core.Try(res .. ' balance', a.get, (name:gsub('^society_', '')))
    if type(money) == 'table' then money = money.account_balance or money.balance or money.money end
    return ok and tonumber(money) or nil
end

-- is there an account money can go to
local function exists(name, money, system)
    if (money or 0) ~= 0 then return true end
    local res, a = Core.Use('society', system)
    if not a or type(name) ~= 'string' then return false end
    if not a.exists then return money ~= nil end
    local ok, yes = Core.Try(res .. ' account', a.exists, (name:gsub('^society_', '')))
    return ok and yes == true
end
Core.Expose('HasSociety', function(name, system) return exists(name, get(name, system), system) end)

-- For a job that was just made. true when the account is there afterwards. Not every banking script can do this.
Core.Expose('CreateSociety', function(name, label, system)
    local res, a = Core.Use('society', system)
    if not a or type(name) ~= 'string' or name == '' then return false end
    if exists(name, get(name, system), system) and not (a.exists and a.create) then return true end
    if not a.create then return false end
    name = name:gsub('^society_', '')
    Core.Try(res .. ' create account', a.create, name, tostring(label or name))
    return exists(name, get(name, system), system)
end)

-- The money, or 0 without an account. HasSociety tells an empty account from a missing one.
Core.Expose('GetSocietyMoney', function(name, system) return get(name, system) or 0 end)

local function change(action, name, amount, why, cents, system)
    why = why or GetInvokingResource() or Core.Name      -- asked first: after waiting for the bank it is somebody else
    local res, a = Core.Use('society', system)
    amount = Core.Money(amount, cents)
    if not a or type(name) ~= 'string' or not amount then return false end
    if action == 'remove' and (get(name, system) or 0) < amount then return false end
    local ok, done = Core.Try(res .. ' ' .. action, a[action], (name:gsub('^society_', '')), amount, why)
    return ok and done ~= false and done ~= nil
end
-- Not part of GetCaller: these can wait for the bank, and everything in between would get this name.
Core.Expose('AddSocietyMoney', function(name, amount, why, cents, system) return change('add', name, amount, why, cents, system) end)
Core.Expose('RemoveSocietyMoney', function(name, amount, why, cents, system) return change('remove', name, amount, why, cents, system) end)
