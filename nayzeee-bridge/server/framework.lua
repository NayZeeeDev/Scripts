-- ESX, QBCore and Qbox: players, money, jobs, admins (server)
local ESX, QBX, ANY, ALONE, core
Core.OnFramework(function()
    ESX, QBX, ALONE, core = Core.ESX, Core.QBX, Core.Alone, nil
    ANY = Core.Framework ~= 'none' and not ALONE
end)

CreateThread(function()
    Wait(15000)
    if not ANY and not ALONE then Core.Print(1, "No framework found. Start es_extended, qb-core or qbx_core before nayzeee-bridge, or set Config.Framework = 'standalone'.") end
end)

local function framework()
    if core or not ANY or QBX then return core end
    local ok, obj = Core.Try('framework object', function()
        if ESX then return exports.es_extended:getSharedObject() end
        return exports['qb-core']:GetCoreObject()
    end)
    core = ok and obj or nil
    return core
end
AddEventHandler('QBCore:Server:UpdateObject', function() core = nil end)

-- the framework's own player object
local function raw(src)
    src = Core.Src(src)
    if not src or not ANY then return nil end
    local ok, p = Core.Try('get player', function()
        if ESX then return framework().GetPlayerFromId(src) end
        if QBX then return exports.qbx_core:GetPlayer(src) end
        return framework().Functions.GetPlayer(src)
    end)
    return ok and p or nil
end
Core.RawPlayer = raw

local function sex(v)
    v = tostring(v or ''):lower()
    if v == 'm' or v == '0' or v == 'male' then return 'male' end
    if v == 'f' or v == '1' or v == 'female' then return 'female' end
    return nil
end

function Core.EsxName(p)
    if type(p.name) == 'string' and p.name ~= '' then return p.name end
    return p.getName and p.getName() or nil
end

local function shape(p)
    if ESX then
        if not p or not p.identifier then return nil end
        local get = function(k)
            if type(p.variables) == 'table' then return p.variables[k] end      -- already here, so ESX is not asked for each one
            if not p.get then return nil end
            local ok, v = pcall(p.get, k)
            return ok and v or nil
        end
        local name = Core.EsxName(p)
        return {
            source = Core.Src(p.source), identifier = p.identifier, name = name,
            firstname = get('firstName') or tostring(name or ''):match('^(%S+)'), lastname = get('lastName') or tostring(name or ''):match('^%S+%s+(.+)$'),
            dob = get('dateofbirth'), gender = sex(get('sex')), job = Core.Job(p.job)
        }
    end
    local d = p and p.PlayerData
    if not d or not d.citizenid then return nil end
    local c = d.charinfo or {}
    return {
        source = Core.Src(d.source), identifier = d.citizenid, name = Core.Trim((c.firstname or '') .. ' ' .. (c.lastname or '')),
        firstname = c.firstname, lastname = c.lastname, dob = c.birthdate, gender = sex(c.gender),
        phone = c.phone and tostring(c.phone) or nil, job = Core.Job(d.job), gang = Core.Job(d.gang)
    }
end

-- without a framework the game license is the character
local function alone(src)
    src = Core.Src(src)
    local id = src and GetPlayerName(tostring(src)) and GetPlayerIdentifierByType(tostring(src), 'license')
    return id and { source = src, identifier = id, name = GetPlayerName(tostring(src)) } or nil
end

local function player(src)
    if ALONE then return alone(src) end
    return shape(raw(src))
end
Core.Expose('GetPlayer', player)
Core.Expose('GetFrameworkPlayer', raw)      -- xPlayer on ESX, Player on QBCore and Qbox. For the few things the bridge has no function for

-- One field at a time, without making the whole player. Scripts ask these in loops over everybody.
local loaded, lastJob = {}, {}      -- loaded: the identifier, false after a logout, nil when we never heard of them
local function identifier(src)
    src = Core.Src(src)
    if src and loaded[src] then return loaded[src] end
    if ALONE then local p = alone(src) return p and p.identifier end
    local p = raw(src)
    if not p then return nil end
    if ESX then return p.identifier end
    return p.PlayerData and p.PlayerData.citizenid or nil
end
local function job(src, second)
    if ALONE then return nil end
    local p = raw(src)
    if not p then return nil end
    if ESX then return Core.Job(second and p.job2 or not second and p.job or nil) end
    return not second and p.PlayerData and Core.Job(p.PlayerData.job) or nil
end
Core.Expose('IsLoaded', function(src) return identifier(src) ~= nil end)
Core.Expose('GetIdentifier', identifier)
Core.Expose('GetName', function(src)
    local p, name = not ALONE and raw(src), nil
    if p and ESX then name = Core.EsxName(p)
    elseif p then
        local c = p.PlayerData and p.PlayerData.charinfo or {}
        name = Core.Trim((c.firstname or '') .. ' ' .. (c.lastname or ''))
    end
    if name and name ~= '' then return name end
    return Core.Src(src) and GetPlayerName(tostring(src)) or nil
end)
-- number = 2: the second job of ESX builds that have one (job2), else nil. All jobs somebody holds: GetAllJobs
Core.Expose('GetJob', function(src, number) return job(src, number == 2) end)
Core.Expose('GetGang', function(src)     -- nil on ESX
    local p = not ESX and not ALONE and raw(src)
    return p and p.PlayerData and Core.Job(p.PlayerData.gang) or nil
end)
Core.Expose('HasJob', function(src, jobs, onDuty)
    local j = job(src)
    return j ~= nil and Core.JobMatches(j, jobs) and (not onDuty or j.onDuty)
end)

Core.Expose('GetSource', function(identifier)
    if type(identifier) ~= 'string' then return nil end
    if ALONE then
        for _, id in ipairs(GetPlayers()) do if GetPlayerIdentifierByType(id, 'license') == identifier then return Core.Src(id) end end
    end
    if not ANY then return nil end
    local ok, p = Core.Try('get player by id', function()
        if ESX then return framework().GetPlayerFromIdentifier(identifier) end
        if QBX then return exports.qbx_core:GetPlayerByCitizenId(identifier) end
        return framework().Functions.GetPlayerByCitizenId(identifier)
    end)
    if not ok or not p then return nil end
    if ESX then return Core.Src(p.source) end
    return p.PlayerData and Core.Src(p.PlayerData.source) or nil
end)

-- who = a number: a player's source. A text: an identifier, online or not. Never guessed from
-- what the text looks like, because some servers have citizen IDs made of digits only.
-- Returns identifier, source (nil when offline)
function Core.Who(who)
    if type(who) == 'string' then
        if who == '' then return nil end
        return who, API.GetSource(who)
    end
    return API.GetIdentifier(who), Core.Src(who)
end

-- everyone who picked a character
Core.Expose('GetPlayers', function()
    local out = {}
    for _, id in ipairs(GetPlayers()) do
        local p = player(id)
        if p then out[#out + 1] = p end
    end
    return out
end)

-- sources of everyone with one of these jobs. Only those on duty unless anyDuty is true.
local function withJob(jobs, anyDuty)
    local out = {}
    for _, id in ipairs(GetPlayers()) do
        local j = job(id)
        if j and Core.JobMatches(j, jobs) and (anyDuty or j.onDuty) then out[#out + 1] = Core.Src(id) end
    end
    return out
end
Core.Expose('GetPlayersWithJob', withJob)
Core.Expose('GetJobCount', function(jobs, anyDuty) return #withJob(jobs, anyDuty) end)

function Core.SetJob(src, name, grade)      -- somebody online. SetJob in server/people.lua also takes an identifier
    local p = raw(src)
    if not p then return false end
    src, grade = Core.Src(src), tonumber(grade) or 0      -- a source as text would be a citizen ID for Qbox
    local ok, done = Core.Try('set job', function()
        if ESX then
            local f = framework()
            if f.DoesJobExist and not f.DoesJobExist(name, grade) then return false end
            p.setJob(name, grade)
            return true
        end
        if QBX then return exports.qbx_core:SetJob(src, name, grade) end
        return p.Functions.SetJob(name, grade)
    end)
    return ok and done ~= false
end

Core.Expose('SetDuty', function(src, on)     -- only newer versions of ESX have duty
    src = Core.Src(src)
    local p = raw(src)
    if not p or ESX and (not p.job or p.job.onDuty == nil) then return false end
    return (Core.Try('set duty', function()
        if ESX then return p.setJob(p.job.name, p.job.grade, on == true) end
        if QBX then exports.qbx_core:SetJobDuty(src, on == true) else p.Functions.SetJobDuty(on == true) end
    end))
end)

-- ESX can stop paying one player, for a script that pays the wages itself. QBCore and Qbox pay everybody in one go: false.
Core.Expose('SetPaycheck', function(src, on)
    local p = ESX and raw(src)
    if not p or not p.togglePaycheck then return false end
    return (Core.Try('set paycheck', p.togglePaycheck, on == true))
end)

-- { [job name] = { label, type, defaultDuty, offDutyPay, grades = { [grade] = { label, name, salary, isBoss } } } }
local function groups(list)
    local out = {}
    for name, j in pairs(list or {}) do
        local grades = {}
        for g, d in pairs(j.grades or {}) do
            grades[tonumber(d.grade) or tonumber(g) or 0] = { label = d.label or d.name or '', name = tostring(d.name or g), salary = tonumber(d.salary) or tonumber(d.payment) or 0,
                isBoss = d.isboss == true or d.name == 'boss' }
        end
        out[type(name) == 'string' and name or j.name] = { label = j.label or name, grades = grades, type = j.type, defaultDuty = j.defaultDuty, offDutyPay = j.offDutyPay }
    end
    return out
end
Core.Expose('GetJobs', function()
    local ok, list = Core.Try('get jobs', function()
        if not ANY then return {} end
        if ESX then return framework().GetJobs() end
        if QBX then return exports.qbx_core:GetJobs() end
        return framework().Shared.Jobs
    end)
    return groups(ok and list)
end)
Core.Expose('GetGangs', function()
    local ok, list = Core.Try('get gangs', function()
        if ESX or not ANY then return {} end
        if QBX then return exports.qbx_core:GetGangs() end
        return framework().Shared.Gangs
    end)
    return groups(ok and list)
end)

-- the framework's own definition of a job (QBCore, Qbox)
function Core.RawJob(name)
    if ESX or not ANY then return nil end
    local ok, list = Core.Try('get jobs', function()
        if QBX then return exports.qbx_core:GetJobs() end
        return exports['qb-core']:GetCoreObject().Shared.Jobs      -- fetched again: the object is a copy and jobs change
    end)
    return ok and list and list[name] or nil
end
function Core.PublishJob(name, job, there)
    if QBX then exports.qbx_core:CreateJob(name, job) return true end
    local made = there and exports['qb-core']:UpdateJob(name, job) or not there and exports['qb-core']:AddJob(name, job)
    core = nil      -- its job list is a copy
    return made
end
function Core.RefreshEsxJobs()
    local f = framework()
    if f and f.RefreshJobs then f.RefreshJobs() end
end
function Core.DropJob(name)
    if QBX then return exports.qbx_core:RemoveJob(name) end
    local done = exports['qb-core']:RemoveJob(name)
    core = nil
    return done
end

-- Makes a job, or updates it. o = { label, type, defaultDuty, offDutyPay, grades = { [0] = { name, label, payment, isBoss } } }
-- Grades that are not in the list stay on ESX, so nobody loses their rank. ESX keeps the job in its database;
-- QBCore and Qbox forget it when the server stops, so call this at every start. What you leave out of a job that
-- is there already (type, duty, wages) stays as it was.
-- With jaksam's jobs_creator a job that is already there is left alone.
Core.Expose('CreateJob', function(name, o)
    if not ANY or type(name) ~= 'string' or not name:match('^[%w_%-]+$') or type(o) ~= 'table' or type(o.grades) ~= 'table' or not next(o.grades) then return false end
    local before = API.GetJobs()[name]
    local there = before ~= nil
    if there and Core.Started('jobs_creator') then return true end
    local label = tostring(o.label or name)
    local ok, done = Core.Try('create job', function()
        if ESX then
            if there then if o.label then MySQL.update.await('UPDATE jobs SET label = ? WHERE name = ?', { label, name }) end
            else MySQL.insert.await('INSERT INTO jobs (name, label) VALUES (?, ?)', { name, label }) end
            for g, d in pairs(o.grades) do
                g = tonumber(g)
                local short = d.isBoss and 'boss' or tostring(d.name or 'grade' .. g):lower():gsub('[^%w]+', '_')
                local title, pay = tostring(d.label or d.name or 'Grade ' .. g), tonumber(d.payment) and math.floor(tonumber(d.payment))
                local id = MySQL.scalar.await('SELECT id FROM job_grades WHERE job_name = ? AND grade = ?', { name, g })
                if id then      -- only what was given: wages an admin set, and a grade named boss, stay
                    if d.label or d.name then MySQL.update.await('UPDATE job_grades SET label = ? WHERE id = ?', { title, id }) end
                    if d.isBoss then MySQL.update.await("UPDATE job_grades SET name = 'boss' WHERE id = ?", { id }) end
                    if pay then MySQL.update.await('UPDATE job_grades SET salary = ? WHERE id = ?', { pay, id }) end
                else MySQL.insert.await("INSERT INTO job_grades (job_name, grade, name, label, salary, skin_male, skin_female) VALUES (?, ?, ?, ?, ?, '{}', '{}')", { name, g, short, title, pay or 0 }) end
            end
            local _, any = next(API.GetJobs())
            if o.type and any and any.type then MySQL.update.await('UPDATE jobs SET type = ? WHERE name = ?', { o.type, name }) end      -- newer ESX
            local f = framework()
            if f.RefreshJobs then f.RefreshJobs() end
            return true
        end
        local job = there and Core.RawJob(name) or { defaultDuty = false, offDutyPay = false }      -- a copy: fields of the owner stay
        local old = job.grades or {}
        if o.label or not there then job.label = label end
        if o.type ~= nil then job.type = o.type end
        if o.defaultDuty ~= nil then job.defaultDuty = o.defaultDuty == true end
        if o.offDutyPay ~= nil then job.offDutyPay = o.offDutyPay == true end
        job.grades = {}
        for g, d in pairs(o.grades) do
            g = tonumber(g)
            local grade = old[g] or old[tostring(g)] or {}
            if d.label or d.name or not grade.name then grade.name = tostring(d.label or d.name or 'Grade ' .. g) end
            grade.payment = math.floor(tonumber(d.payment) or tonumber(grade.payment) or 0)
            if d.isBoss ~= nil then grade.isboss = d.isBoss == true or nil end
            job.grades[QBX and g or tostring(g)] = grade
        end
        return Core.PublishJob(name, job, there)
    end)
    return ok and done ~= false
end)

-- ═══════════════════════════════════════════════════════════
--  MONEY   account = 'cash' | 'bank' | 'black' (ESX) | 'crypto' (QBCore)
-- ═══════════════════════════════════════════════════════════
local ESX_ACCOUNT, QB_ACCOUNT = { cash = 'money', bank = 'bank', black = 'black_money' }, { cash = 'cash', bank = 'bank', crypto = 'crypto' }
local function accountOf(name) return (ESX and ESX_ACCOUNT or QB_ACCOUNT)[name] end

-- Money that is an item: dirty money on QBCore and Qbox (Config.BlackMoneyItem), cash without a framework
local function moneyItem(account)
    if account == 'black' and not ESX then return Config.BlackMoneyItem or nil end
    if account == 'cash' and ALONE then return 'money' end
end

local function balance(p, account)
    if ESX then
        local ok, a = Core.Try('get money', p.getAccount, account)
        return ok and a and tonumber(a.money) or nil
    end
    local m = p.PlayerData.money
    return m and tonumber(m[account]) or nil
end

Core.Expose('GetMoney', function(src, account)
    local item = moneyItem(account or 'cash')
    if item then return API.GetItemCount(src, item) end
    local p, a = raw(src), accountOf(account or 'cash')
    return p and a and balance(p, a) or 0
end)

-- cents = true keeps two decimals. Without it amounts are whole. Money that is an item is always whole.
Core.ExposeFor('AddMoney', function(src, account, amount, reason, cents)
    local item = moneyItem(account)
    amount = Core.Money(amount, cents and not item)
    if item then return amount ~= nil and API.AddItem(src, item, amount) end
    src = Core.Src(src)
    local p, a = raw(src), accountOf(account)
    if not p or not a or not amount or not balance(p, a) then return false end
    reason = reason or GetInvokingResource() or Core.Name
    local ok, done = Core.Try('add money', function()
        if ESX then p.addAccountMoney(a, amount, reason) return true end
        if QBX then return exports.qbx_core:AddMoney(src, a, amount, reason) end
        return p.Functions.AddMoney(a, amount, reason)
    end)
    return ok and done ~= false
end)

-- false when the player does not have enough. Never goes below zero.
Core.ExposeFor('RemoveMoney', function(src, account, amount, reason, cents)
    local item = moneyItem(account)
    amount = Core.Money(amount, cents and not item)
    if item then return amount ~= nil and API.RemoveItem(src, item, amount) end
    src = Core.Src(src)
    local p, a = raw(src), accountOf(account)
    if not p or not a or not amount or (balance(p, a) or 0) < amount then return false end
    reason = reason or GetInvokingResource() or Core.Name
    local ok, done = Core.Try('remove money', function()
        if ESX then p.removeAccountMoney(a, amount, reason) return true end
        if QBX then return exports.qbx_core:RemoveMoney(src, a, amount, reason) end
        return p.Functions.RemoveMoney(a, amount, reason)
    end)
    return ok and done ~= false
end)

-- Every account under the framework's own name: { money = 10, bank = 5, black_money = 0 } on ESX, { cash, bank, crypto } on the others
Core.Expose('GetAccounts', function(src)
    local p, out = raw(src), {}
    if not p then return out end
    if ESX then
        for _, a in ipairs(p.getAccounts and p.getAccounts() or {}) do out[a.name] = a.money end
    else
        for name, amount in pairs(p.PlayerData.money or {}) do out[name] = amount end
    end
    return out
end)

-- For restoring a balance. To pay or charge somebody use AddMoney and RemoveMoney.
Core.ExposeFor('SetMoney', function(src, account, amount, reason)
    src = Core.Src(src)
    local p, a = raw(src), accountOf(account) or account
    amount = tonumber(amount)
    if not p or type(a) ~= 'string' or not amount or amount ~= amount or amount < 0 or amount > 1e15 or not balance(p, a) then return false end
    reason = reason or GetInvokingResource() or Core.Name
    local ok, done = Core.Try('set money', function()
        if ESX then p.setAccountMoney(a, amount, reason) return true end
        if QBX then return exports.qbx_core:SetMoney(src, a, amount, reason) end
        return p.Functions.SetMoney(a, amount, reason)
    end)
    return ok and done ~= false
end)

-- ═══════════════════════════════════════════════════════════
--  METADATA   (hunger, licences, your own values)
-- ═══════════════════════════════════════════════════════════
Core.Expose('GetMetadata', function(src, key)
    local p = raw(src)
    if not p then return nil end
    if not ESX then return (p.PlayerData.metadata or {})[key] end
    local ok, v = Core.Try('get metadata', p.getMeta, key)
    return ok and v or nil
end)
Core.Expose('SetMetadata', function(src, key, value)
    src = Core.Src(src)
    local p = raw(src)
    if not p then return false end
    return (Core.Try('set metadata', function()
        if ESX then p.setMeta(key, value)
        elseif QBX then exports.qbx_core:SetMetadata(src, key, value)
        else p.Functions.SetMetaData(key, value) end
    end))
end)

-- ═══════════════════════════════════════════════════════════
--  ADMINS
-- ═══════════════════════════════════════════════════════════
-- some builds answer 1 instead of true
local function ace(src, object)
    local v = IsPlayerAceAllowed(tostring(src), object)
    return v == true or v == 1
end

-- The staff groups of a player as { admin = true }. For scripts where not every admin may do everything.
Core.Expose('GetGroups', function(src)
    local out, p = {}, raw(src)
    if not p then return out end
    if ESX then
        local ok, group = Core.Try('get group', p.getGroup)
        if ok and group then out[group] = true end
        return out
    end
    for _, g in ipairs({ 'god', 'owner', 'superadmin', 'admin', 'mod', 'support' }) do
        if ace(src, g) or ace(src, 'group.' .. g) then out[g] = true
        elseif Core.Framework == 'qbcore' then
            local ok, has = Core.Try('has permission', function() return framework().Functions.HasPermission(src, g) end)
            if ok and has == true then out[g] = true end
        end
    end
    if Core.Framework == 'qbcore' then
        local get = framework().Functions.GetPermission
        local ok, list = pcall(function() return get(src) end)
        if ok and type(list) == 'string' then out[list] = true end
        for g, on in pairs(ok and type(list) == 'table' and list or {}) do if on then out[g] = true end end
    end
    return out
end)

Core.Expose('IsAdmin', function(src)
    if tonumber(src) == 0 then return true end      -- server console
    src = Core.Src(src)
    if not src then return false end
    if ace(src, Config.AdminAce) then return true end
    if ALONE then return false end
    if ESX then
        local p = raw(src)
        local ok, group = Core.Try('get group', p and p.getGroup)
        for _, g in ipairs(Config.AdminGroups) do if ok and g == group then return true end end
        return false
    end
    for _, g in ipairs(Config.AdminGroups) do
        if ace(src, g) or ace(src, 'group.' .. g) then return true end
        if Core.Framework == 'qbcore' then
            local ok, has = Core.Try('has permission', function() return framework().Functions.HasPermission(src, g) end)
            if ok and has == true then return true end
        end
    end
    return false
end)

-- ═══════════════════════════════════════════════════════════
--  USABLE ITEMS (the framework's way, see server/inventory.lua)
-- ═══════════════════════════════════════════════════════════
function Core.FrameworkUsable(name, fn)
    return (Core.Try('usable item', function()
        if ESX then framework().RegisterUsableItem(name, fn)
        elseif QBX then exports.qbx_core:CreateUseableItem(name, fn)
        elseif ANY then framework().Functions.CreateUseableItem(name, fn) end
    end))
end

-- ═══════════════════════════════════════════════════════════
--  EVENTS   nayzeee-bridge:playerLoaded / playerUnloaded / jobChanged
--  Plain server events. A player's game cannot send them.
-- ═══════════════════════════════════════════════════════════
-- some scripts open these framework events to players: then one may only speak for themself
local function own(src)
    local from = tonumber(source)
    return not from or from < 1 or from == src
end

local function onLoaded(src)
    src = Core.Src(src)
    if not src or not own(src) then return end
    local p = player(src)
    if not p or loaded[src] == p.identifier then return end
    if loaded[src] then TriggerEvent('nayzeee-bridge:playerUnloaded', src) end      -- another character, and nobody said the first one left
    loaded[src], lastJob[src] = p.identifier, nil
    TriggerEvent('nayzeee-bridge:playerLoaded', src)
end
local function onUnloaded(src)
    src = Core.Src(src)
    if not src or loaded[src] == false or not own(src) then return end
    loaded[src], lastJob[src] = false, nil
    TriggerEvent('nayzeee-bridge:playerUnloaded', src)
end
local function onJob(src)
    src = Core.Src(src)
    if not src or not own(src) then return end
    local p = player(src)
    if not p or not p.job then return end
    local key = ('%s:%d:%s'):format(p.job.name, p.job.grade, tostring(p.job.onDuty))
    if lastJob[src] == key then return end
    lastJob[src] = key
    TriggerEvent('nayzeee-bridge:jobChanged', src, p.job)
end

-- nayzeee-bridge:moneyChanged (source, account, balance, reason). Every change, also by the framework and other scripts.
local ACCOUNT = { money = 'cash', black_money = 'black' }
local function onMoney(src, account, _, a, b)
    src = Core.Src(src)
    if not src or type(account) ~= 'string' or not own(src) then return end
    local p = raw(src)
    if not p then return end
    TriggerEvent('nayzeee-bridge:moneyChanged', src, ESX and ACCOUNT[account] or account, balance(p, account) or 0, ESX and a or b)
end
for _, what in ipairs({ 'set', 'add', 'remove' }) do AddEventHandler('esx:' .. what .. 'AccountMoney', onMoney) end
AddEventHandler('QBCore:Server:OnMoneyChange', onMoney)      -- (source, account, amount, action, reason)

AddEventHandler('esx:playerLoaded', onLoaded)
AddEventHandler('esx:playerLogout', onUnloaded)
AddEventHandler('esx:setJob', onJob)
AddEventHandler('QBCore:Server:PlayerLoaded', function(p) onLoaded(type(p) == 'table' and p.PlayerData and p.PlayerData.source) end)
AddEventHandler('QBCore:Server:OnPlayerUnload', onUnloaded)
AddEventHandler('QBCore:Server:OnJobUpdate', onJob)
AddEventHandler('QBCore:Server:SetDuty', onJob)
-- without a framework somebody is "loaded" when their game says it is ready (client/framework.lua)
RegisterNetEvent('nayzeee-bridge:ready', function() if ALONE then onLoaded(source) end end)
AddEventHandler('playerDropped', function()
    local src = source
    if loaded[Core.Src(src)] then onUnloaded(src) end
    loaded[Core.Src(src)] = nil
end)

CreateThread(function()      -- the bridge was restarted with players online
    for _, id in ipairs(GetPlayers()) do
        local p = player(id)
        if p then loaded[Core.Src(id)] = p.identifier end
    end
end)
