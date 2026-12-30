-----------------------------------------------------------------
-- Players, jobs, money and staff
--
-- All of it goes through nayzeee-bridge, so nothing in this script
-- cares which framework the server runs. So do the items in a
-- player's own inventory (give, take, count, slots, metadata).
-- The bags themselves stay with ox_inventory: each bag is one of its
-- stashes, and the stash, drop and hook calls have no bridge version.
-----------------------------------------------------------------

Framework = {}

if IsDuplicityVersion() then
    NZBridge.Require('1.0.0', 'GetCaller', 'GetIdentifier', 'GetJob', 'GetMoney', 'AddMoney', 'RemoveMoney', 'IsAdmin', 'SendDispatch',
        'GetItems', 'GetItemCount', 'GetItemBySlot', 'AddItem', 'RemoveItem', 'CanCarry', 'SetItemMetadata', 'GetItemInfo')

    function Framework.getIdentifier(src)
        return NZBridge.GetIdentifier(src) or GetPlayerIdentifierByType(src, 'license') or ('src:%s'):format(src)
    end

    -- { name, label, grade, onDuty }
    function Framework.getJob(src) return NZBridge.GetJob(src) end

    -- account = 'cash' or 'bank'
    function Framework.getMoney(src, account) return NZBridge.GetMoney(src, account or 'cash') end

    function Framework.removeMoney(src, account, amount)
        return amount < 1 or NZBridge.RemoveMoney(src, account or 'cash', amount, 'bag-store')
    end

    function Framework.addMoney(src, account, amount)
        return amount < 1 or NZBridge.AddMoney(src, account or 'cash', amount, 'bag-store')
    end

    function Framework.isAdmin(src)
        if src == 0 then return true end
        local ace = (Config.Admin or {}).ace
        return ace and IsPlayerAceAllowed(src, ace) or IsPlayerAceAllowed(src, 'command') or NZBridge.IsAdmin(src)
    end

    --- cb(src, job) whenever a player's job or duty changes
    local listeners = {}
    function Framework.onJobChange(cb)
        listeners[#listeners + 1] = cb
        NZBridge.OnJobChange(cb)
    end

    -- some job scripts only toggle duty client-side; the client nudges us
    RegisterNetEvent('nayzeee-backpack:jobPing', function()
        local src = source
        local job = NZBridge.GetJob(src)
        for _, cb in ipairs(listeners) do cb(src, job) end
    end)
else
    local job
    function Framework.getJob() return job end

    --- QBCore and Qbox metadata, used for cuffed / dead checks
    function Framework.getMeta(key) return NZBridge.GetMetadata(key) end

    NZBridge.OnPlayerLoaded(function() job = NZBridge.GetJob() end)
    NZBridge.OnPlayerUnloaded(function() job = nil end)
    NZBridge.OnJobChange(function(new)
        job = new
        TriggerServerEvent('nayzeee-backpack:jobPing')
    end)
end

--- Once the player's character is loaded. Server: cb(src). Client: cb()
Framework.onPlayerLoaded = NZBridge.OnPlayerLoaded
