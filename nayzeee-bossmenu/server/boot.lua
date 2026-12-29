-- Loaded last: everything above is defined, so the resource can come up in order.

local function start()
    MySQL.ready.await()
    while Config.framework == 'auto' and Config.detect('framework') == 'none' do Wait(500) end
    if not Bridge.init() then
        print('^1[bossmenu] no supported framework found, check Config.framework^0')
        return
    end
    Banking.init()
    Inventory.init()
    Multijob.init()
    DB.install()

    local removed = Jobs.importFramework()
    for name in pairs(removed) do Bridge.unpublishJob(name) end
    for _, row in ipairs(DB.query('SELECT name FROM bossmenu_jobs')) do
        local job = Registry.reload(row.name)
        Banking.create(job.society, job.label)
        DB.transaction(Bridge.jobQueries(job))
        Bridge.publishJob(job)
        for _, point in pairs(job.points) do
            if point.kind == 'stash' then Inventory.register(point) end
        end
    end
    Duty.start()
    Store.start()
    Paycheck.start()
    Main.ready = true
    print(('[bossmenu] ready: %s, banking %s, inventory %s'):format(Bridge.name, Banking.name, Inventory.name))
end

CreateThread(function()
    local ok, message = pcall(start)
    if not ok then print(('^1[bossmenu] could not start: %s^0'):format(message)) end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and Main.ready then Duty.flush() end
end)

--- Console only. Run before removing the resource to hand paychecks back to the framework.
RegisterCommand('bossmenu_restorepay', function(src)
    if src ~= 0 or not Main.ready then return end
    Config.paycheck.enabled = false
    for _, job in pairs(Registry.jobs) do
        DB.transaction(Bridge.jobQueries(job))
        Bridge.publishJob(job)
    end
    print('[bossmenu] salaries written back to the framework')
end, true)
