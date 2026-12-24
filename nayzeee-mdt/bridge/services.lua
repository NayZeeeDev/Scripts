-- Fines, society money, jail and radio (server). Open file: add your own script here.
Services = {}

local function try(label, fn)
    local ok, a, b = pcall(fn)
    if not ok then print(('^3[nayzeee-mdt] %s failed: %s^7'):format(label, a)) return false end
    return a, b
end

local function pick(setting, order, has)
    if setting ~= 'auto' then return setting end
    for _, name in ipairs(order) do if has(name) then return name end end
    return 'none'
end

-- ═══════════════════════════════════════════════════════════
--  SOCIETY MONEY
-- ═══════════════════════════════════════════════════════════
local SOCIETY = {
    ['nayzeee-banking'] = function(job, amount, why) return exports['nayzeee-banking']:addSocietyMoney(job, amount, why) end,
    ['qb-banking']      = function(job, amount, why) return exports['qb-banking']:AddMoney(job, amount, why) end,
    ['Renewed-Banking'] = function(job, amount) return exports['Renewed-Banking']:addAccountMoney(job, amount) end,
    ['okokBanking']     = function(job, amount) return exports['okokBanking']:AddMoney(job, amount) end,
    ['qb-management']   = function(job, amount) return exports['qb-management']:AddMoney(job, amount) end,
    ['esx_addonaccount'] = function(job, amount)
        TriggerEvent('esx_addonaccount:getSharedAccount', 'society_' .. job, function(acc) if acc then acc.addMoney(amount) end end)
    end
}

function Services.Society(job, amount, why)
    -- nayzeee-police keeps the department account its boss menu shows
    if Config.Server.society == 'auto' and Started('nayzeee-police') and try('department account', function() return exports['nayzeee-police']:AddBudget(job, amount, why) end) == true then return end
    local name = pick(Config.Server.society, { 'nayzeee-banking', 'Renewed-Banking', 'okokBanking', 'qb-banking', 'qb-management', 'esx_addonaccount' }, Started)
    if SOCIETY[name] then try('society ' .. name, function() return SOCIETY[name](job, amount, why) end) end
end

-- ═══════════════════════════════════════════════════════════
--  CHARGE MONEY   returns 'billed' | 'paid' | 'unpaid' | 'recorded', reference
-- ═══════════════════════════════════════════════════════════
function Services.Charge(o)   -- { target = identifier, officer = src, job, amount, reason }
    if o.amount <= 0 then return 'recorded' end
    local mode = Config.Server.fines
    if mode == 'auto' then mode = Started('nayzeee-billing') and 'billing' or 'bank' end
    if mode == 'billing' then
        local ref, err = try('nayzeee-billing', function()
            return exports['nayzeee-billing']:CreateInvoice({
                target = o.target, society = o.job, sender = o.officer, reason = o.reason,
                items = { { label = o.reason:sub(1, 60), amount = o.amount, quantity = 1 } }
            })
        end)
        if ref then return 'billed', tostring(ref) end
        Debug('invoice refused', err)
        mode = 'bank'
    end
    if mode == 'bank' then
        local src = Bridge.SourceOf(o.target)
        if src and Bridge.TakeBank(src, o.amount, o.reason) then
            Services.Society(o.job, o.amount, o.reason)
            return 'paid'
        end
        -- with nayzeee-police the unpaid fine waits at the front desk
        if Started('nayzeee-police') then try('front desk fine', function() return exports['nayzeee-police']:AddFine(o.target, o.job, o.amount, o.reason, o.officer) end) end
        return 'unpaid'
    end
    return 'recorded'
end

-- ═══════════════════════════════════════════════════════════
--  JAIL   true when the player was really sent
-- ═══════════════════════════════════════════════════════════
local JAIL = {
    ['nayzeee-police'] = function(src, months, officer, why) return exports['nayzeee-police']:Jail(src, months, why, officer) end,
    ['xt-prison'] = function(src, months) return exports['xt-prison']:JailPlayer(src, months) end,
    ['rcore_prison'] = function(src, months, officer, why) return exports['rcore_prison']:Jail(src, months, why, officer) end,
    ['pickle_prisons'] = function(src, months) return exports['pickle_prisons']:JailPlayer(src, months) end,
    ['qb-prison'] = function(src, months, _, _, p)
        p = exports['qb-core']:GetCoreObject().Functions.GetPlayer(src)
        p.Functions.SetMetaData('injail', months)
        TriggerClientEvent('police:client:SendToJail', src, months)
    end,
    ['esx_jail'] = function(src, months) TriggerEvent('esx_jail:sendToJail', src, months * 60) end,
    ['custom'] = function(src, months, officer, why) return Config.Server.customJail(src, months, officer, why) == true end
}

function Services.JailName()
    return pick(Config.Server.jail, { 'nayzeee-police', 'xt-prison', 'rcore_prison', 'pickle_prisons', 'qb-prison', 'esx_jail' }, Started)
end

function Services.Jail(src, months, officer, reason)
    local name = Services.JailName()
    if not JAIL[name] then return false end
    local ok, res = pcall(JAIL[name], src, months, officer, reason)
    if not ok then print(('^3[nayzeee-mdt] jail %s failed: %s^7'):format(name, res)) return false end
    return res ~= false
end

-- ═══════════════════════════════════════════════════════════
--  RADIO
-- ═══════════════════════════════════════════════════════════
local function radioName()
    return pick(Config.Radio.provider, { 'nayzeee-radio', 'pma-voice' }, Started)
end
Services.RadioName = radioName

-- frequency the player is on, 0 = none
function Services.GetFreq(src)
    local name = radioName()
    if name == 'nayzeee-radio' then
        local rec = try('nayzeee-radio', function() return exports['nayzeee-radio']:getPlayerRadio(src) end)
        if not rec or not rec.power then return 0 end
        return tonumber(rec.slots and rec.slots[rec.txSlot or 1]) or 0
    elseif name == 'pma-voice' then
        return tonumber(Player(src).state.radioChannel) or 0
    end
    return 0
end

local REASONS = { noradio = 'They do not carry a radio.', offline = 'That unit is not online.' }
function Services.SetFreq(src, freq)
    local name = radioName()
    if name == 'nayzeee-radio' then
        local ok, why = try('nayzeee-radio', function()
            return exports['nayzeee-radio']:setPlayerFrequency(src, nil, freq > 0 and freq or false, true)
        end)
        return ok == true, REASONS[why] or 'The radio refused this channel.'
    elseif name == 'pma-voice' then
        local ok = pcall(function() exports['pma-voice']:setPlayerRadio(src, math.floor(freq)) end)
        return ok, 'pma-voice refused this channel.'
    end
    return false, 'No radio script is running.'
end
