--[[
    ██╗███╗   ██╗████████╗███████╗ ██████╗ ██████╗  █████╗ ████████╗██╗ ██████╗ ███╗   ██╗███████╗
    ██║████╗  ██║╚══██╔══╝██╔════╝██╔════╝ ██╔══██╗██╔══██╗╚══██╔══╝██║██╔═══██╗████╗  ██║██╔════╝
    ██║██╔██╗ ██║   ██║   █████╗  ██║  ███╗██████╔╝███████║   ██║   ██║██║   ██║██╔██╗ ██║███████╗
    ██║██║╚██╗██║   ██║   ██╔══╝  ██║   ██║██╔══██╗██╔══██║   ██║   ██║██║   ██║██║╚██╗██║╚════██║
    ██║██║ ╚████║   ██║   ███████╗╚██████╔╝██║  ██║██║  ██║   ██║   ██║╚██████╔╝██║ ╚████║███████║
    ╚═╝╚═╝  ╚═══╝   ╚═╝   ╚══════╝ ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═╝   ╚═╝   ╚═╝ ╚═════╝ ╚═╝  ╚═══╝╚══════╝

    Job, medical and police systems plug in here.

    Built in (switch on automatically when the resource is running):
      wasabi_ambulance, wasabi_police, qb-ambulancejob, qb-policejob,
      qbx_medical, qbx_police, esx_ambulancejob, esx_policejob

    Police alerts go through nayzeee-bridge.

    ------------------------------------------------------------------
    FOR OTHER CREATORS
    ------------------------------------------------------------------
    Either add a block to this file, or register from your own resource
    (works from client OR server, register on each side you need):

        exports['nayzeee-backpack']:RegisterIntegration('my_script', {
            resource = 'my_script',          -- only active while this is started

            client = {
                isDead   = function() return MyScript.dead end,      -- local player dead/downed?
                isCuffed = function() return MyScript.cuffed end,    -- local player restrained?
                isOnDuty = function(job) return MyScript.duty end,   -- nil = no opinion
            },

            server = {
                isOnDuty = function(src, job) return true end,
                canWear  = function(src, bagKey) return true end,    -- false blocks wearing
                onIssue  = function(src, bagKey, stashId) end,       -- a job bag was handed out
                onRobbed = function(robber, victim, bagKey) end,
                dispatch = function(robber, data) return true end,   -- your own police alert instead of the bridge's
                                                                     -- data = { coords, street, title, message, code, jobs }
            },
        })

    Every hook is optional and every call is wrapped in pcall, so a
    broken integration can never take the backpack script down with it.

    Events you can listen to:
      client  'nayzeee-backpack:client:equipped'  (bagKey, variant)
      client  'nayzeee-backpack:client:removed'   ()
      server  'nayzeee-backpack:server:robbed'    (robberId, victimId, bagKey)
      server  'nayzeee-backpack:server:placed'    (src, bagKey, coords, placedId)

    Exports (server):
      GetWornBag(src)          -> bagKey, state
      GiveBag(src, key, var)   -> boolean
      OpenBag(src)             -> opens the worn bag for that player
      GetBagStash(src)         -> stash id of the worn bag
]]

Integrations = { list = {}, order = {} }

local IS_SERVER = IsDuplicityVersion()
local SIDE = IS_SERVER and 'server' or 'client'

function Integrations.register(name, def)
    if type(name) ~= 'string' or type(def) ~= 'table' then return false end
    if not Integrations.list[name] then
        Integrations.order[#Integrations.order + 1] = name
    end
    def.name = name
    Integrations.list[name] = def
    Bags.debug(('integration registered: %s (%s)'):format(name, SIDE))
    return true
end

exports('RegisterIntegration', Integrations.register)

local function isActive(def)
    if def.always then return true end
    local res = def.resource
    if not res then return true end
    if type(res) == 'string' then return GetResourceState(res) == 'started' end
    for _, r in ipairs(res) do
        if GetResourceState(r) == 'started' then return true end
    end
    return false
end

local function hooksOf(def)
    return def[SIDE] or {}
end

--- First integration that gives a non-nil answer wins.
function Integrations.first(hook, ...)
    for _, name in ipairs(Integrations.order) do
        local def = Integrations.list[name]
        local fn = isActive(def) and hooksOf(def)[hook]
        if fn then
            local ok, result = pcall(fn, ...)
            if ok and result ~= nil then return result, name end
            if not ok then Bags.debug(('integration %s.%s errored: %s'):format(name, hook, result)) end
        end
    end
    return nil
end

--- True if ANY integration says true.
function Integrations.any(hook, ...)
    for _, name in ipairs(Integrations.order) do
        local def = Integrations.list[name]
        local fn = isActive(def) and hooksOf(def)[hook]
        if fn then
            local ok, result = pcall(fn, ...)
            if ok and result == true then return true, name end
        end
    end
    return false
end

--- False if ANY integration says false (used for "can I?" checks).
function Integrations.allow(hook, ...)
    for _, name in ipairs(Integrations.order) do
        local def = Integrations.list[name]
        local fn = isActive(def) and hooksOf(def)[hook]
        if fn then
            local ok, result = pcall(fn, ...)
            if ok and result == false then return false, name end
        end
    end
    return true
end

--- Call a hook on every active integration.
function Integrations.each(hook, ...)
    for _, name in ipairs(Integrations.order) do
        local def = Integrations.list[name]
        local fn = isActive(def) and hooksOf(def)[hook]
        if fn then pcall(fn, ...) end
    end
end

-----------------------------------------------------------------
-- helpers for the built-ins below
-----------------------------------------------------------------

local function try(fn)
    local ok, r = pcall(fn)
    if ok then return r end
    return nil
end

local function stateFlag(...)
    if IS_SERVER then return nil end
    local st = LocalPlayer.state
    for _, key in ipairs({ ... }) do
        if st[key] == true then return true end
    end
    return nil
end

-----------------------------------------------------------------
-- MEDICAL
-----------------------------------------------------------------

Integrations.register('wasabi_ambulance', {
    resource = 'wasabi_ambulance',
    client = {
        isDead = function()
            local r = try(function() return exports.wasabi_ambulance:isPlayerDead() end)
            if r ~= nil then return r and true or false end
            return stateFlag('dead', 'isDead')
        end,
    },
})

Integrations.register('qbx_medical', {
    resource = 'qbx_medical',
    client = {
        isDead = function()
            return stateFlag('isDead', 'dead', 'inLastStand')
        end,
    },
})

Integrations.register('qb-ambulancejob', {
    resource = 'qb-ambulancejob',
    client = {
        isDead = function()
            if Framework.getMeta('isdead') or Framework.getMeta('inlaststand') then return true end
            return nil
        end,
    },
})

if not IS_SERVER then
    -- esx_ambulancejob doesn't expose a getter, so track its events
    local esxDead = false
    AddEventHandler('esx:onPlayerDeath', function() esxDead = true end)
    AddEventHandler('esx:onPlayerSpawn', function() esxDead = false end)
    AddEventHandler('esx_ambulancejob:revive', function() esxDead = false end)

    Integrations.register('esx_ambulancejob', {
        resource = 'esx_ambulancejob',
        client = {
            isDead = function() return esxDead or nil end,
        },
    })
end

-----------------------------------------------------------------
-- POLICE
-----------------------------------------------------------------

Integrations.register('wasabi_police', {
    resource = 'wasabi_police',
    client = {
        isCuffed = function()
            local r = try(function() return exports.wasabi_police:IsHandcuffed() end)
            if r ~= nil then return r and true or false end
            return stateFlag('handcuffed', 'isCuffed', 'cuffed')
        end,
    },
})

Integrations.register('qbx_police', {
    resource = 'qbx_police',
    client = {
        isCuffed = function() return stateFlag('handcuffed', 'isCuffed', 'cuffed') end,
    },
})

Integrations.register('qb-policejob', {
    resource = 'qb-policejob',
    client = {
        isCuffed = function()
            if Framework.getMeta('ishandcuffed') then return true end
            return nil
        end,
    },
})

Integrations.register('esx_policejob', {
    resource = 'esx_policejob',
    client = {
        isCuffed = function()
            return IsEntityPlayingAnim(PlayerPedId(), 'mp_arresting', 'idle', 3) or nil
        end,
    },
})
