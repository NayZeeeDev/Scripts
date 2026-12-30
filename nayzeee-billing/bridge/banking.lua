--[[
    NAYZEEE BILLING - Banking (server)
    Society money goes through nayzeee-bridge (nayzeee-banking, qb-banking, okokBanking, Renewed-Banking,
    qb-management, esx_addonaccount, wasabi_banking, fd_banking, jobs_creator and more).
    Kept here because the bridge has no such thing: bank statements (qb-banking, Renewed-Banking),
    nayzeee-banking personal accounts, and Config.BankingIntegration = 'custom'.
]]

NZBridge.Require('1.0.0', 'GetSystem', 'HasSociety', 'CreateSociety', 'GetSocietyMoney', 'AddSocietyMoney', 'RemoveSocietyMoney')

Banking = { name = 'none' }

Console.wait('banking')

local function safe(fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then
        Console.log('error', 'Banking (%s): %s', Banking.name, tostring(result))
        return nil
    end
    return result
end

-- Config.BankingIntegration names that differ from the bridge's
local BRIDGE_NAME = { framework = 'esx_addonaccount' }

local system      -- the banking script to ask the bridge for, nil = the one the bridge picked

local function society()
    return {
        add = function(s, a, r) return NZBridge.AddSocietyMoney(s, a, r, true, system) == true end,
        remove = function(s, a, r) return NZBridge.RemoveSocietyMoney(s, a, r, true, system) == true end,
        balance = function(s)
            if not NZBridge.HasSociety(s, system) then return nil end
            return tonumber(NZBridge.GetSocietyMoney(s, system))
        end,
    }
end

local Extras = {}

-- nayzeee-banking - its ledger records every movement with our label
local function nz() return exports['nayzeee-banking'] end
Extras['nayzeee-banking'] = {
    personal = {
        enabled = function() return Config.Banking.NayzeeePersonalAccounts ~= false end,
        balance = function(id) return tonumber(nz():getBalance(id)) or 0 end,
        add = function(id, a, r) return nz():addMoney(id, a, r, 'deposit') == true end,
        remove = function(id, a, r) return nz():removeMoney(id, a, r, 'bill') == true end,
    },
}

Extras['qb-banking'] = {
    log = function(d)
        -- qb-banking statements are created for an online player (server id)
        local src = d.identifier and Framework.GetSource(d.identifier)
        if not src then return end
        exports['qb-banking']:CreateBankStatement(src, 'checking', d.amount, d.title, d.type == 'deposit' and 'deposit' or 'withdraw', 'checking')
    end,
}

Extras['Renewed-Banking'] = {
    log = function(d)
        exports['Renewed-Banking']:handleTransaction(d.account or d.identifier, d.title, d.amount, d.description,
            d.issuer or 'Billing', d.receiver or 'Billing', d.type == 'deposit' and 'deposit' or 'withdraw')
    end,
}

local Adapters = {}

Adapters['custom'] = {
    add = function(s, a, r) return Config.Banking.Custom.AddMoney(s, a, r) == true end,
    remove = function(s, a, r) return Config.Banking.Custom.RemoveMoney(s, a, r) == true end,
    balance = function(s) return tonumber(Config.Banking.Custom.GetBalance(s)) end,
}

local function detect()
    local wanted = Config.BankingIntegration or 'auto'
    if wanted == 'none' then return 'none' end
    if wanted == 'custom' then return 'custom' end
    system = nil
    if wanted ~= 'auto' then
        system = BRIDGE_NAME[wanted] or wanted
        if GetResourceState(system) ~= 'started' then
            Console.log('warn', 'Config.BankingIntegration "%s" is not running, using what nayzeee-bridge found instead', tostring(wanted))
            system = nil
        end
    end
    local found = system or NZBridge.GetSystem('society')
    if not found then return 'none' end
    local a = society()
    local extra = Extras[found] or {}
    a.log, a.personal = extra.log, extra.personal
    Adapters[found] = a
    return found
end

local function adapter() return Adapters[Banking.name] end

-- ███████╗ ██████╗  ██████╗██╗███████╗████████╗██╗   ██╗
-- ██╔════╝██╔═══██╗██╔════╝██║██╔════╝╚══██╔══╝╚██╗ ██╔╝
-- ███████╗██║   ██║██║     ██║█████╗     ██║    ╚████╔╝
-- ╚════██║██║   ██║██║     ██║██╔══╝     ██║     ╚██╔╝
-- ███████║╚██████╔╝╚██████╗██║███████╗   ██║      ██║
-- ╚══════╝ ╚═════╝  ╚═════╝╚═╝╚══════╝   ╚═╝      ╚═╝

function Banking.IsAvailable() return adapter() ~= nil end

function Banking.Account(societyId)
    local s = Shared.Society(societyId)
    return (s and s.account) or societyId
end

function Banking.AddSociety(societyId, amount, reason)
    local a = adapter()
    if not a or not societyId or amount <= 0 then return false end
    return safe(a.add, Banking.Account(societyId), Shared.Round(amount), reason or 'Invoice') == true
end

function Banking.RemoveSociety(societyId, amount, reason)
    local a = adapter()
    if not a or not societyId or amount <= 0 then return false end
    return safe(a.remove, Banking.Account(societyId), Shared.Round(amount), reason or 'Invoice') == true
end

function Banking.SocietyBalance(societyId)
    local a = adapter()
    if not a or not societyId then return nil end
    return safe(a.balance, Banking.Account(societyId))
end

-- Opens the bank account of every society that has none yet (nayzeee-banking, Renewed-Banking, qb-banking,
-- esx_addonaccount: the ones nayzeee-bridge can create in). Returns how many were made.
function Banking.EnsureSocieties()
    if Config.Banking.CreateSocietyAccounts == false or not Adapters[Banking.name] or Banking.name == 'custom' then return 0 end
    local made = 0
    for id, s in pairs(Config.Societies or {}) do
        if s.enabled ~= false then
            local account = Banking.Account(id)
            if not safe(NZBridge.HasSociety, account, system) and safe(NZBridge.CreateSociety, account, s.label or id, system) then
                made = made + 1
            end
        end
    end
    return made
end

function Banking.Log(data)
    if not Config.Banking.LogTransactions then return end
    local a = adapter()
    if a and a.log then safe(a.log, data) end
end

-- ██████╗ ███████╗██████╗ ███████╗ ██████╗ ███╗   ██╗ █████╗ ██╗
-- ██╔══██╗██╔════╝██╔══██╗██╔════╝██╔═══██╗████╗  ██║██╔══██╗██║
-- ██████╔╝█████╗  ██████╔╝███████╗██║   ██║██╔██╗ ██║███████║██║
-- ██╔═══╝ ██╔══╝  ██╔══██╗╚════██║██║   ██║██║╚██╗██║██╔══██║██║
-- ██║     ███████╗██║  ██║███████║╚██████╔╝██║ ╚████║██║  ██║███████╗
-- ╚═╝     ╚══════╝╚═╝  ╚═╝╚══════╝ ╚═════╝ ╚═╝  ╚═══╝╚═╝  ╚═╝╚══════╝

local function personal()
    local a = adapter()
    if a and a.personal and a.personal.enabled() then return a.personal end
    return nil
end

function Banking.HasPersonal() return personal() ~= nil end

-- ███╗   ███╗ ██████╗ ███╗   ██╗███████╗██╗   ██╗
-- ████╗ ████║██╔═══██╗████╗  ██║██╔════╝╚██╗ ██╔╝
-- ██╔████╔██║██║   ██║██╔██╗ ██║█████╗   ╚████╔╝
-- ██║╚██╔╝██║██║   ██║██║╚██╗██║██╔══╝    ╚██╔╝
-- ██║ ╚═╝ ██║╚██████╔╝██║ ╚████║███████╗   ██║
-- ╚═╝     ╚═╝ ╚═════╝ ╚═╝  ╚═══╝╚══════╝   ╚═╝

-- Every player money movement in billing goes through Money.*
Money = {}

function Money.Get(source, account)
    if account == 'bank' and personal() then
        return safe(personal().balance, Framework.GetIdentifier(source)) or 0
    end
    return Framework.GetMoney(source, account)
end

function Money.Remove(source, account, amount, reason)
    amount = Shared.Round(amount)
    if amount <= 0 then return true end
    if account == 'bank' and personal() then
        return safe(personal().remove, Framework.GetIdentifier(source), amount, reason) == true
    end
    return Framework.RemoveMoney(source, account, amount, reason) == true
end

function Money.Add(source, account, amount, reason)
    amount = Shared.Round(amount)
    if amount <= 0 then return true end
    if account == 'bank' and personal() then
        return safe(personal().add, Framework.GetIdentifier(source), amount, reason) == true
    end
    return Framework.AddMoney(source, account, amount, reason) ~= false
end

-- Bank deposit to a character, online or offline. Returns true when the money landed
function Money.DepositTo(identifier, amount, reason)
    amount = Shared.Round(amount)
    if not identifier or amount <= 0 then return amount <= 0 end
    if personal() then return safe(personal().add, identifier, amount, reason) == true end
    local src = Framework.GetSource(identifier)
    if src then return Money.Add(src, 'bank', amount, reason) end
    return Framework.AddOfflineBank(identifier, amount, reason) == true
end

-- Bank charge on a character, online or offline (overdue collection)
function Money.ChargeBank(identifier, amount, reason, allowNegative, includeOffline)
    amount = Shared.Round(amount)
    if not identifier or amount <= 0 then return false end
    local src = Framework.GetSource(identifier)
    if personal() then
        if not src and not includeOffline then return false end
        return safe(personal().remove, identifier, amount, reason) == true
    end
    if src then return Money.Remove(src, 'bank', amount, reason) end
    if not includeOffline then return false end
    return Framework.RemoveOfflineBank(identifier, amount, allowNegative, reason) == true
end

CreateThread(function()
    Wait(500)
    Banking.name = detect()
    if Banking.name == 'none' then
        Console.check('banking', 'warn', 'Banking', 'no society banking found: society invoices pay the issuing employee (set Config.BankingIntegration)')
    else
        Console.check('banking', 'ok', 'Banking', Banking.name .. (Banking.name ~= 'custom' and ' via nayzeee-bridge' or '')
            .. (Banking.HasPersonal() and ', personal accounts' or ', society accounts'))
    end
    Console.done('banking')
end)
