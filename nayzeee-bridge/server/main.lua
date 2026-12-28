-- Status: which systems were found and which scripts use the bridge
local connected = {}
Core.Expose('Connect', function()
    local name = GetInvokingResource()
    if name then connected[name] = true end
end)

local SERVER_KINDS = { 'inventory', 'society', 'dispatch', 'housing', 'phone', 'keys' }

local function status()
    local out = { version = Core.Version, build = Core.Build, framework = Core.Framework, systems = {}, scripts = {} }
    for _, kind in ipairs(SERVER_KINDS) do out.systems[kind] = Core.Pick(kind) or false end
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

RegisterCommand(Config.Command, function(src)
    if src ~= 0 then
        if API.IsAdmin(src) then TriggerClientEvent('nayzeee-bridge:panel', src, status())
        else API.Notify(src, 'Only admins can open this.', 'error', 'NAYZEEE Bridge') end
        return
    end
    local s = status()
    print(('^6nayzeee-bridge %s build %d^7   framework: ^2%s^7'):format(s.version, s.build, s.framework))
    for _, kind in ipairs(SERVER_KINDS) do
        print(('  %-10s %s^7'):format(kind, s.systems[kind] and '^2' .. s.systems[kind] or '^3not found'))
    end
    print(('  %d script%s connected'):format(#s.scripts, #s.scripts == 1 and '' or 's'))
    for _, r in ipairs(s.scripts) do print(('    %s %s'):format(r.name, r.version)) end
end, false)
