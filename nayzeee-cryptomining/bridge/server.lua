--[[
    nayzeee-cryptomining - server bridge. Everything that talks to a framework or an inventory is here.

    FW.Identifier(src) FW.Name(src) FW.Job(src) FW.Gang(src) FW.IsAdmin(src)
    FW.Balance(src, account) FW.Take(src, account, amount, why) FW.Give(src, account, amount, why)
    FW.Source(identifier) FW.TakeOffline(identifier, amount) FW.NameOf(identifier)
    Inv.Add(src, item, serial, cond) Inv.Remove(src, item, serial) Inv.List(src)
    Inv.Usable(item, cb(src, serial))
    FW.WhenReady(cb) runs cb now or as soon as a framework is there, and again if it restarts
]]

FW, Inv = { ready = false, name = 'none' }, {}

local QBCore, ESX
local waiting, known = {}, {}

function FW.WhenReady(cb)
    waiting[#waiting + 1] = cb
    if FW.ready then CreateThread(cb) end
end

local function setup(fw, inv)
    FW.name, Inv.name = fw, inv

    if fw == 'qbx' or fw == 'qb' then
        local QBX = fw == 'qbx'
        if not QBX then QBCore = exports['qb-core']:GetCoreObject() end

        local function player(src)
            src = tonumber(src)
            if not src then return nil end
            if QBX then return exports.qbx_core:GetPlayer(src) end
            return QBCore.Functions.GetPlayer(src)
        end
        FW.Player = player

        function FW.Raw(src) local p = player(src) return p and p.PlayerData and p.PlayerData.citizenid or nil end

        function FW.Name(src)
            local p = player(src)
            local c = p and p.PlayerData.charinfo
            if c and c.firstname then return (c.firstname .. ' ' .. (c.lastname or '')) end
            return GetPlayerName(src) or 'Unknown'
        end

        function FW.Job(src) local p = player(src) return p and p.PlayerData.job and p.PlayerData.job.name or nil end
        function FW.Gang(src) local p = player(src) return p and p.PlayerData.gang and p.PlayerData.gang.name or nil end

        function FW.Balance(src, account)
            local p = player(src)
            return p and tonumber(p.PlayerData.money[account]) or 0
        end

        function FW.Take(src, account, amount, why)
            local p = player(src)
            if not p or (tonumber(p.PlayerData.money[account]) or 0) < amount then return false end
            return p.Functions.RemoveMoney(account, amount, why or 'nayzeee-cryptomining') ~= false
        end

        function FW.Give(src, account, amount, why)
            local p = player(src)
            if not p then return false end
            return p.Functions.AddMoney(account, amount, why or 'nayzeee-cryptomining') ~= false
        end

        function FW.Source(identifier)
            local p
            if QBX then p = exports.qbx_core:GetPlayerByCitizenId(identifier) else p = QBCore.Functions.GetPlayerByCitizenId(identifier) end
            return p and p.PlayerData.source or nil
        end

        function FW.TakeOffline(identifier, amount)
            return (MySQL.update.await("UPDATE players SET money = JSON_SET(money, '$.bank', ROUND(JSON_EXTRACT(money, '$.bank') - ?, 2)) WHERE citizenid = ? AND JSON_EXTRACT(money, '$.bank') >= ?",
                { amount, identifier, amount }) or 0) == 1
        end

        function FW.GiveOffline(identifier, amount)
            return (MySQL.update.await("UPDATE players SET money = JSON_SET(money, '$.bank', ROUND(JSON_EXTRACT(money, '$.bank') + ?, 2)) WHERE citizenid = ?", { amount, identifier }) or 0) == 1
        end

        function FW.NameOf(identifier)
            local raw = MySQL.scalar.await('SELECT charinfo FROM players WHERE citizenid = ?', { identifier })
            local ok, c = pcall(json.decode, raw or '')
            if not raw or not ok or not c then return nil end
            return ((c.firstname or '') .. ' ' .. (c.lastname or ''))
        end

        function FW.HasGroup(src, group)
            if QBX then return IsPlayerAceAllowed(src, 'group.' .. group) end
            return QBCore.Functions.HasPermission(src, group) and true or false
        end

    elseif fw == 'esx' then
        ESX = exports['es_extended']:getSharedObject()
        local function player(src) src = tonumber(src) return src and ESX.GetPlayerFromId(src) or nil end
        local function acc(name) return name == 'cash' and 'money' or name end
        FW.Player = player

        function FW.Raw(src) local p = player(src) return p and p.identifier or nil end
        function FW.Name(src) local p = player(src) return p and p.getName and p.getName() or GetPlayerName(src) or 'Unknown' end
        function FW.Job(src) local p = player(src) return p and p.job and p.job.name or nil end
        function FW.Gang() return nil end

        function FW.Balance(src, account)
            local p = player(src)
            local a = p and p.getAccount(acc(account))
            return a and tonumber(a.money) or 0
        end

        function FW.Take(src, account, amount, why)
            local p = player(src)
            if not p or FW.Balance(src, account) < amount then return false end
            p.removeAccountMoney(acc(account), amount, why or 'nayzeee-cryptomining')
            return true
        end

        function FW.Give(src, account, amount, why)
            local p = player(src)
            if not p then return false end
            p.addAccountMoney(acc(account), amount, why or 'nayzeee-cryptomining')
            return true
        end

        function FW.Source(identifier)
            local p = ESX.GetPlayerFromIdentifier(identifier)
            return p and p.source or nil
        end

        function FW.TakeOffline(identifier, amount)
            return (MySQL.update.await("UPDATE users SET accounts = JSON_SET(accounts, '$.bank', ROUND(JSON_EXTRACT(accounts, '$.bank') - ?, 2)) WHERE identifier = ? AND JSON_EXTRACT(accounts, '$.bank') >= ?",
                { amount, identifier, amount }) or 0) == 1
        end

        function FW.GiveOffline(identifier, amount)
            return (MySQL.update.await("UPDATE users SET accounts = JSON_SET(accounts, '$.bank', ROUND(JSON_EXTRACT(accounts, '$.bank') + ?, 2)) WHERE identifier = ?", { amount, identifier }) or 0) == 1
        end

        function FW.NameOf(identifier)
            local r = MySQL.single.await('SELECT firstname, lastname FROM users WHERE identifier = ?', { identifier })
            return r and ((r.firstname or '') .. ' ' .. (r.lastname or '')) or nil
        end

        function FW.HasGroup(src, group)
            local p = player(src)
            return p ~= nil and p.getGroup ~= nil and p.getGroup() == group
        end
    else
        function FW.Raw() return nil end
        function FW.Player() return nil end
        function FW.Source() return nil end
        function FW.Name(src) return GetPlayerName(src) or 'Unknown' end
        function FW.Job() end
        function FW.Gang() end
        function FW.Balance() return 0 end
        function FW.Take() return false end
        function FW.Give() return false end
        function FW.TakeOffline() return false end
        function FW.GiveOffline() return false end
        function FW.NameOf() end
        function FW.HasGroup() return false end
    end

    --[[ ── inventory ──────────────────────────────────────────────────────────
        A carried part is one item with metadata { serial, condition }. Inventories without
        metadata (plain ESX) still work: the database remembers which serial the player took.
    ]]

    local function meta(serial, cond)
        return { serial = serial, condition = Sim.Round(cond, 1), description = ('Serial %s  |  Condition %.1f%%'):format(serial, cond) }
    end

    if inv == 'ox' then
        Inv.metadata = true
        function Inv.Add(src, item, serial, cond)
            local ox = exports.ox_inventory
            local m = meta(serial, cond)
            if not ox:CanCarryItem(src, item, 1, m) then return false end
            return ox:AddItem(src, item, 1, m) == true
        end

        function Inv.List(src)
            local out = {}
            for item in pairs(Catalog.Items) do
                for _, s in pairs(exports.ox_inventory:Search(src, 'slots', item) or {}) do
                    if s.metadata and s.metadata.serial then out[#out + 1] = { item = item, serial = s.metadata.serial, slot = s.slot } end
                end
            end
            return out
        end

        function Inv.Remove(src, item, serial)
            for _, s in pairs(exports.ox_inventory:Search(src, 'slots', item) or {}) do
                if s.metadata and s.metadata.serial == serial then
                    return exports.ox_inventory:RemoveItem(src, item, 1, nil, s.slot) == true
                end
            end
            return false
        end

        function Inv.Usable() end -- ox_inventory calls the client export named in its items.lua

    elseif fw == 'qbx' or fw == 'qb' then
        Inv.metadata = true
        function Inv.Add(src, item, serial, cond)
            local p = FW.Player(src)
            return p ~= nil and p.Functions.AddItem(item, 1, false, meta(serial, cond)) == true
        end

        local function each(src, item)
            local p = FW.Player(src)
            return p and p.Functions.GetItemsByName and p.Functions.GetItemsByName(item) or {}
        end

        function Inv.List(src)
            local out = {}
            for item in pairs(Catalog.Items) do
                for _, s in pairs(each(src, item)) do
                    if type(s.info) == 'table' and s.info.serial then out[#out + 1] = { item = item, serial = s.info.serial, slot = s.slot } end
                end
            end
            return out
        end

        function Inv.Remove(src, item, serial)
            for _, s in pairs(each(src, item)) do
                if type(s.info) == 'table' and s.info.serial == serial then
                    return FW.Player(src).Functions.RemoveItem(item, 1, s.slot) == true
                end
            end
            return false
        end

        function Inv.Usable(item, cb)
            local handler = function(src, it) cb(src, it and (it.info or it.metadata or {}).serial) end
            if QBCore then QBCore.Functions.CreateUseableItem(item, handler) else exports.qbx_core:CreateUseableItem(item, handler) end
        end

    elseif fw == 'esx' then
        Inv.metadata = false
        function Inv.Add(src, item)
            local p = FW.Player(src)
            if not p or (p.canCarryItem and not p.canCarryItem(item, 1)) then return false end
            p.addInventoryItem(item, 1)
            return true
        end

        -- serials come from the database, capped by how many items are really in the pockets
        function Inv.List(src)
            local p, out = FW.Player(src), {}
            if not p then return out end
            local left = {}
            for _, c in ipairs(Components.HeldBy(p.identifier)) do
                if left[c.item] == nil then left[c.item] = (p.getInventoryItem(c.item) or {}).count or 0 end
                if left[c.item] > 0 then
                    left[c.item] = left[c.item] - 1
                    out[#out + 1] = { item = c.item, serial = c.serial }
                end
            end
            return out
        end

        function Inv.Remove(src, item)
            local p = FW.Player(src)
            if not p or ((p.getInventoryItem(item) or {}).count or 0) < 1 then return false end
            p.removeInventoryItem(item, 1)
            return true
        end

        function Inv.Usable(item, cb) ESX.RegisterUsableItem(item, function(src) cb(src, nil) end) end
    else
        function Inv.Add() return false end
        function Inv.Remove() return false end
        function Inv.List() return {} end
        function Inv.Usable() end
    end
end

-- The framework may start after this script, or be restarted while it runs. Looking it up only once
-- would leave everybody "still loading" until the next restart, so the lookup is repeated.
local function connect()
    local fw, inv = Bridge.Detect()
    local ok, err = pcall(setup, fw, inv)
    if not ok then
        print(('^3[nayzeee-cryptomining]^0 %s is not answering yet: %s'):format(fw, err))
        setup('none', inv)
        fw = 'none'
    end
    local was = FW.ready
    FW.ready = fw ~= 'none'
    if FW.ready then for _, cb in ipairs(waiting) do CreateThread(cb) end end
    return FW.ready, was
end

if not connect() then
    CreateThread(function()
        local told
        while not FW.ready do
            Wait(500)
            if not connect() and not told and GetGameTimer() > 60000 then
                told = true
                print('^3[nayzeee-cryptomining]^0 waiting for a framework (qbx_core, qb-core or es_extended)')
            end
        end
    end)
end

AddEventHandler('onResourceStart', function(res)
    if res ~= 'qbx_core' and res ~= 'qb-core' and res ~= 'es_extended' and res ~= 'ox_inventory' then return end
    CreateThread(function() Wait(1000) known = {} connect() end)
end)

--- Permanent id of the active character, or nil. A character seen before stays known until it
--- logs out, so a short hiccup of the framework does not lock anybody out.
function FW.Identifier(src)
    src = tonumber(src)
    if not src then return nil end
    local ok, id = pcall(FW.Raw, src)
    if ok and id then known[src] = id return id end
    return known[src]
end

--- Same, but waits a moment for a character that is just loading. Only from a thread.
function FW.Await(src, ms)
    local stop, asked = GetGameTimer() + (ms or 5000), false
    while true do
        local id = FW.Identifier(src)
        if id or not GetPlayerName(src) then return id end
        if GetGameTimer() >= stop then return nil end
        if not asked and stop - GetGameTimer() < (ms or 5000) - 1500 then
            asked = true
            connect() -- our copy of the framework may be the stale one
        end
        Wait(250)
    end
end

function FW.Forget(src) known[tonumber(src) or 0] = nil end

function FW.IsAdmin(src)
    if IsPlayerAceAllowed(src, Config.Admin.ace) or IsPlayerAceAllowed(src, 'nayzeee-cryptominig.admin') or IsPlayerAceAllowed(src, 'nz_grid.admin') then return true end -- the earlier rights still count
    for _, g in ipairs(Config.Admin.groups) do if FW.HasGroup(src, g) then return true end end
    return false
end

-- Takes money from the configured account, falling back to the second one. Whole dollars only.
function FW.Charge(src, amount, why)
    amount = math.floor(amount)
    if amount < 0 then return false end
    if amount == 0 then return true end
    if FW.Take(src, Config.Money.account, amount, why) then return true end
    return Config.Money.fallback ~= false and FW.Take(src, Config.Money.fallback, amount, why)
end

function FW.Pay(src, amount, why)
    amount = math.floor(amount)
    return amount > 0 and FW.Give(src, Config.Money.account, amount, why)
end

function Inv.Has(src, item, serial)
    for _, s in ipairs(Inv.List(src)) do if s.serial == serial and s.item == item then return true end end
    return false
end
