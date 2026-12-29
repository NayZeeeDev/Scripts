--[[
    nayzeee-bridge import. In the fxmanifest.lua of a script:

        shared_script '@nayzeee-bridge/import.lua'
        dependency 'nayzeee-bridge'

    Then use NZBridge anywhere: NZBridge.GetJob(source), NZBridge.Notify('Saved', 'success')
    Every function is in the README. This file only passes calls on to the bridge.
]]

local BRIDGE = 'nayzeee-bridge'
local SERVER = IsDuplicityVersion()
local OWN = { Require = true, OnPlayerLoaded = true, OnPlayerUnloaded = true, OnJobChange = true, RegisterUsableItem = SERVER, OnMoneyChange = SERVER, OnTargetChange = not SERVER } -- made in this file

NZBridge = {}

setmetatable(NZBridge, {
    __index = function(self, name)
        local function call(...)
            if GetResourceState(BRIDGE) ~= 'started' then
                error(('NZBridge.%s: nayzeee-bridge is not running. Start it before %s.'):format(name, GetCurrentResourceName()), 2)
            end
            return exports[BRIDGE][name](nil, ...)
        end
        rawset(self, name, call)
        return call
    end
})

-- Stops the script with a clear message when the bridge is too old.
-- Name the functions the script cannot do without: NZBridge.Require('1.0.0', 'GetHouses', 'SendPhoneMessage')
function NZBridge.Require(version, ...)
    local me = GetCurrentResourceName()
    if not NZBridge.HasVersion(version) then
        error(('^1%s needs nayzeee-bridge %s or newer. You have %s.^7'):format(me, version, NZBridge.GetVersion()), 2)
    end
    for _, name in ipairs({ ... }) do
        if not OWN[name] and not NZBridge.Supports(name) then
            error(('^1%s needs a newer nayzeee-bridge: yours (%s build %d) has no %s.^7'):format(me, NZBridge.GetVersion(), NZBridge.GetBuild(), name), 2)
        end
    end
end

-- Runs for players who are already in too, so a script restart needs nothing extra.
-- Server: fn(source). Client: fn().
function NZBridge.OnPlayerLoaded(fn)
    local seen = {}
    local function run(src)
        local key = src or 0
        if seen[key] then return end
        seen[key] = true
        fn(src)
    end
    AddEventHandler('nayzeee-bridge:playerLoaded', run)
    AddEventHandler('nayzeee-bridge:playerUnloaded', function(src) seen[src or 0] = nil end)
    CreateThread(function()
        if SERVER then
            for _, p in ipairs(NZBridge.GetPlayers()) do run(p.source) end
        elseif NZBridge.IsLoaded() then
            run()
        end
    end)
end

-- Server: fn(source). Client: fn().
function NZBridge.OnPlayerUnloaded(fn) AddEventHandler('nayzeee-bridge:playerUnloaded', fn) end

-- Job, grade or duty changed. Server: fn(source, job). Client: fn(job).
function NZBridge.OnJobChange(fn) AddEventHandler('nayzeee-bridge:jobChanged', fn) end

if SERVER then
    -- fn(source, account, balance, reason)   Every change of cash, bank and so on, also by the framework and other scripts
    function NZBridge.OnMoneyChange(fn) AddEventHandler('nayzeee-bridge:moneyChanged', fn) end

    -- fn(source, item)   item = { name, label, count, slot, metadata }
    function NZBridge.RegisterUsableItem(name, fn)
        AddEventHandler('nayzeee-bridge:useItem:' .. name, fn)
        exports[BRIDGE]:WatchUsableItem(name)
    end

    CreateThread(function() exports[BRIDGE]:Connect() end)
else
    -- fn(name)   A target script started (its name) or stopped (nil). To switch between key prompts and the target.
    function NZBridge.OnTargetChange(fn) AddEventHandler('nayzeee-bridge:targetChanged', fn) end
end
