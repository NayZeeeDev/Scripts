-- Status: which systems were found and which scripts use the bridge
local connected = {}
Core.Expose('Connect', function()
    local name = GetInvokingResource()
    if name then connected[name] = true end
end)

local SERVER_KINDS = { 'inventory', 'society', 'dispatch', 'housing', 'phone', 'keys', 'multijob', 'voice' }

local function status()
    local out = { version = Core.Version, build = Core.Build, framework = Core.Framework, systems = {}, scripts = {} }
    for _, kind in ipairs(SERVER_KINDS) do out.systems[kind] = Core.Pick(kind) or false end
    for _, kind in ipairs({ 'target', 'fuel', 'clothing', 'notify', 'prompt', 'progress' }) do out.systems[kind] = Core.Pick(kind) or false end      -- they run in the player's game
    if out.systems.housing then out.systems.housing = table.concat(Core.All('housing'), ', ') end
    for name in pairs(connected) do
        if Core.Started(name) then
            out.scripts[#out.scripts + 1] = { name = name, version = GetResourceMetadata(name, 'version', 0) or '' }
        end
    end
    table.sort(out.scripts, function(a, b) return a.name < b.name end)
    return out
end
Core.Expose('GetStatus', status)

-- The player's game cannot see which bank or phone runs, so it is told (GetSystem on the client), with the folder of the item pictures.
local function publish()
    local out = {}
    for _, kind in ipairs({ 'society', 'dispatch', 'housing', 'phone', 'multijob', 'voice' }) do out[kind] = Core.Pick(kind) or nil end
    out.images = Core.ImageFolder()
    GlobalState:set('nayzeee_bridge', out, true)
end
CreateThread(function() Wait(500) publish() end)
local waiting = false
local function later()      -- many resources start at once
    if waiting then return end
    waiting = true
    SetTimeout(1500, function() waiting = false publish() end)
end
AddEventHandler('onResourceStart', later)
AddEventHandler('onResourceStop', function(res) if res ~= Core.Name then later() end end)

RegisterCommand(Config.Command, function(src)
    if src ~= 0 then
        if API.IsAdmin(src) then TriggerClientEvent('nayzeee-bridge:panel', src, status())
        else API.Notify(src, 'Only admins can open this.', 'error', 'NAYZEEE Bridge') end
        return
    end
    local s = status()
    print(('^6nayzeee-bridge %s build %d^7   framework: ^2%s^7'):format(s.version, s.build, s.framework))
    for _, kind in ipairs({ 'inventory', 'society', 'dispatch', 'housing', 'phone', 'keys', 'target', 'fuel', 'clothing', 'multijob', 'voice' }) do
        print(('  %-10s %s^7'):format(kind, s.systems[kind] and '^2' .. s.systems[kind] or '^3not found'))
    end
    print(('  %d script%s connected'):format(#s.scripts, #s.scripts == 1 and '' or 's'))
    for _, r in ipairs(s.scripts) do print(('    %s %s'):format(r.name, r.version)) end
end, false)
