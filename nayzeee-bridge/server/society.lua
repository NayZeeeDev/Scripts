-- Job accounts (server). name = the job name, 'society_police' works too.
local A = Adapters.society

A['nayzeee-banking'] = {
    get = function(n) return exports['nayzeee-banking']:getSocietyBalance(n) end,
    add = function(n, amount, why) return exports['nayzeee-banking']:addSocietyMoney(n, amount, why) end,
    remove = function(n, amount, why) return exports['nayzeee-banking']:removeSocietyMoney(n, amount, why) end
}
A['Renewed-Banking'] = {
    get = function(n) return exports['Renewed-Banking']:getAccountMoney(n) end,
    add = function(n, amount) return exports['Renewed-Banking']:addAccountMoney(n, amount) end,
    remove = function(n, amount) return exports['Renewed-Banking']:removeAccountMoney(n, amount) end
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
    remove = function(n, amount, why) return exports['qb-banking']:RemoveMoney(n, amount, why) end
}
A['qb-management'] = {      -- only old versions still hold money
    get = function(n) return exports['qb-management']:GetAccount(n) end,
    add = function(n, amount) exports['qb-management']:AddMoney(n, amount) return true end,
    remove = function(n, amount) return exports['qb-management']:RemoveMoney(n, amount) end
}

local function esxAccount(n)
    local p = promise.new()
    TriggerEvent('esx_addonaccount:getSharedAccount', 'society_' .. n, function(acc) p:resolve(acc or false) end)
    SetTimeout(3000, function() if p.state == 0 then p:resolve(false) end end)
    return Citizen.Await(p)
end
A['esx_addonaccount'] = {
    get = function(n) local acc = esxAccount(n) return acc and acc.money end,
    add = function(n, amount) local acc = esxAccount(n) if not acc then return false end acc.addMoney(amount) return true end,
    remove = function(n, amount) local acc = esxAccount(n) if not acc then return false end acc.removeMoney(amount) return true end
}

-- ═══════════════════════════════════════════════════════════
local function get(name)
    local res, a = Core.Pick('society')
    if not a or type(name) ~= 'string' then return nil end
    local ok, money = Core.Try(res .. ' balance', a.get, (name:gsub('^society_', '')))
    if type(money) == 'table' then money = money.account_balance or money.balance or money.money end
    return ok and tonumber(money) or nil
end

Core.Expose('GetSocietyMoney', function(name) return get(name) or 0 end)

local function change(action, name, amount, why)
    local res, a = Core.Pick('society')
    amount = Core.Amount(amount)
    if not a or type(name) ~= 'string' or not amount then return false end
    if action == 'remove' and (get(name) or 0) < amount then return false end
    local ok, done = Core.Try(res .. ' ' .. action, a[action], (name:gsub('^society_', '')), amount, why or GetInvokingResource() or Core.Name)
    return ok and done ~= false and done ~= nil
end
Core.Expose('AddSocietyMoney', function(name, amount, why) return change('add', name, amount, why) end)
Core.Expose('RemoveSocietyMoney', function(name, amount, why) return change('remove', name, amount, why) end)
