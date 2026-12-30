--[[
    NAYZEEE BILLING - Client bridge
    Job tracking, notifications, key prompts and target zones, all through nayzeee-bridge.
]]

NZBridge.Require('1.0.0', 'IsLoaded', 'GetJob', 'OnPlayerLoaded', 'OnPlayerUnloaded', 'OnJobChange',
    'Notify', 'ShowPrompt', 'HidePrompt', 'AddTargetZone', 'RemoveTarget', 'HasTarget')

ClientBridge = { job = nil, loaded = false }

local function setJob(job)
    local name = type(job) == 'table' and job.name or nil
    local changed = ClientBridge.job ~= name
    ClientBridge.job = name
    if changed then TriggerEvent('nayzeee-billing:client:jobChanged', name) end
end

-- Runs for a player who is already in too, so restarting billing needs nothing extra
NZBridge.OnPlayerLoaded(function()
    setJob(NZBridge.GetJob())
    ClientBridge.loaded = true
    TriggerEvent('nayzeee-billing:client:playerReady')
end)
NZBridge.OnJobChange(function(job) setJob(job) end)
NZBridge.OnPlayerUnloaded(function() ClientBridge.loaded = false end)

-- ███╗   ██╗ ██████╗ ████████╗██╗███████╗██╗   ██╗
-- ████╗  ██║██╔═══██╗╚══██╔══╝██║██╔════╝╚██╗ ██╔╝
-- ██╔██╗ ██║██║   ██║   ██║   ██║█████╗   ╚████╔╝
-- ██║╚██╗██║██║   ██║   ██║   ██║██╔══╝    ╚██╔╝
-- ██║ ╚████║╚██████╔╝   ██║   ██║██║        ██║
-- ╚═╝  ╚═══╝ ╚═════╝    ╚═╝   ╚═╝╚═╝        ╚═╝

-- Every billing notification (server, UI and placement) goes through here.
-- The notification script is picked in nayzeee-bridge (Config.Systems.notify); 'custom' calls Config.Notify.Custom.
function ClientBridge.Notify(title, message, kind)
    kind = kind or 'info'
    title = title or Config.UI.Title
    message = tostring(message or '')
    if Config.Notify.System == 'custom' and Config.Notify.Custom then
        local ok, err = pcall(Config.Notify.Custom, title, message, kind)
        if ok then return end
        print(('^1[NAYZEEE-BILLING]^7 Config.Notify.Custom failed: %s'):format(err))
    end
    NZBridge.Notify(message, kind, title, Config.Notify.Duration or 5000)
end

-- ██████╗ ██████╗  ██████╗ ███╗   ███╗██████╗ ████████╗
-- ██╔══██╗██╔══██╗██╔═══██╗████╗ ████║██╔══██╗╚══██╔══╝
-- ██████╔╝██████╔╝██║   ██║██╔████╔██║██████╔╝   ██║
-- ██╔═══╝ ██╔══██╗██║   ██║██║╚██╔╝██║██╔═══╝    ██║
-- ██║     ██║  ██║╚██████╔╝██║ ╚═╝ ██║██║        ██║
-- ╚═╝     ╚═╝  ╚═╝ ╚═════╝ ╚═╝     ╚═╝╚═╝        ╚═╝

-- '[E] Use register' shows as keycap E + 'Use register'
function ClientBridge.ShowPrompt(text)
    text = tostring(text or '')
    local key, rest = text:match('^%s*%[([^%]]+)%]%s*(.*)$')
    NZBridge.ShowPrompt(rest or text, key or 'E')
end

function ClientBridge.HidePrompt() NZBridge.HidePrompt() end

-- ████████╗ █████╗ ██████╗  ██████╗ ███████╗████████╗
-- ╚══██╔══╝██╔══██╗██╔══██╗██╔════╝ ██╔════╝╚══██╔══╝
--    ██║   ███████║██████╔╝██║  ███╗█████╗     ██║
--    ██║   ██╔══██║██╔══██╗██║   ██║██╔══╝     ██║
--    ██║   ██║  ██║██║  ██║╚██████╔╝███████╗   ██║
--    ╚═╝   ╚═╝  ╚═╝╚═╝  ╚═╝ ╚═════╝ ╚══════╝   ╚═╝

-- ox_target, qb-target, sleepless_interact and anything that provides one of them
function ClientBridge.HasTarget() return NZBridge.HasTarget() == true end

-- options = { { label, icon, canInteract, onSelect } }. Returns the id for RemoveZone.
function ClientBridge.AddSphereZone(name, coords, radius, options)
    local list = {}
    for _, o in ipairs(options) do
        list[#list + 1] = { label = o.label, icon = o.icon, distance = radius + 1.0, canInteract = o.canInteract, onSelect = o.onSelect }
    end
    NZBridge.AddTargetZone(name, coords, radius, list)
    return name
end

function ClientBridge.RemoveZone(id)
    if id then NZBridge.RemoveTarget(id) end
end
