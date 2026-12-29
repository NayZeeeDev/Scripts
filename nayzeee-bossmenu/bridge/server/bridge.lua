--[[ Every framework file registers a factory. Bridge.init() picks one and copies its functions here.

     getPlayer(src)            -> { source, id, name, job = { name, grade, onDuty|nil } } | nil
     getMoney / addMoney / removeMoney (src, account, amount)
     isFrameworkAdmin(src)     -> boolean
     getRoster(job)            -> { { id, name, grade }, ... } from the database
     findCharacter(id)         -> { id, name, job, grade } | nil, online or offline
     setJob(id, src, job, grade), dismiss(id, src, job)   src is nil for offline players
     setDuty(src, state)
     getJobs()                 -> { [name] = { label, type, grades = { [n] = { key, label, salary, isBoss } } } }
     jobQueries(job), removeJobQueries(name)   extra SQL for the same transaction
     migrateQueries(job, moves, grades)        moves staff between grade numbers
     publishJob(job), unpublishJob(name)       refresh the framework's own cache
     getItems()                -> { [name] = label }                                                 ]]
Bridge = { name = 'none', hooks = {} }

local factories = {}

function Bridge.define(name, factory)
    factories[name] = factory
end

function Bridge.build(name)
    return factories[name]()
end

function Bridge.init()
    local name = Config.detect('framework')
    if not factories[name] then return false end
    for key, value in pairs(factories[name]()) do Bridge[key] = value end
    Bridge.name = name
    return true
end

function Bridge.fire(hook, ...)
    local handler = Bridge.hooks[hook]
    if handler then handler(...) end
end

--- Every loaded character that is online right now.
function Bridge.getPlayers()
    local players = {}
    for _, playerId in ipairs(GetPlayers()) do
        local player = Bridge.getPlayer(tonumber(playerId))
        if player then players[#players + 1] = player end
    end
    return players
end

function Bridge.getPlayerById(id)
    for _, player in ipairs(Bridge.getPlayers()) do
        if player.id == id then return player end
    end
    return nil
end

function Bridge.isAdmin(src)
    if src == 0 then return true end
    if IsPlayerAceAllowed(src, Config.admin.ace) then return true end
    return Bridge.isFrameworkAdmin(src) == true
end

--- Pay pushed into the framework. Zero while our own paycheck runs, so nobody is paid twice.
function Bridge.frameworkSalary(grade)
    if Config.paycheck.enabled then return 0 end
    return grade.salary
end

--- Moves grade numbers without ever colliding: shift to a parking range first, then bring them down.
Bridge.PARK = 100000
