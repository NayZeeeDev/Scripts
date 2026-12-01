--[[
    NAYZEEE RADIO LIST · admin monitor (server)

    /radiolistadmin opens a panel with every live channel. Admins can monitor a
    channel in the bar without joining it (talk lights relayed), remove or move
    a player, and rename a channel. Every request is checked here.

      nzrl:s:admin:overview ()            → nzrl:c:admin:overview (list)
      nzrl:s:admin:watch (key | false)
      nzrl:s:admin:kick (target)
      nzrl:s:admin:move (target, channel)
      nzrl:s:admin:rename (key, name | '')
]]

if not Config.Admin.enabled then return end

local function guard(src)
    if Bridge.IsAdmin(src) then return true end
    TriggerClientEvent('nzrl:c:notify', src, L('no_perm'), 'error')
    return false
end

local function overview()
    local list = {}
    for key, c in pairs(RL.Channels) do
        local meta = RL.Meta(key)
        local members = {}
        for src in pairs(c.members) do
            local m = RL.Info[src]
            if m then members[#members + 1] = { id = src, name = m.name, cs = m.cs, tag = m.tag, color = m.color } end
        end
        table.sort(members, function(a, b) return a.id < b.id end)
        list[#list + 1] = {
            key = key, ch = c.ch, freq = meta.freq, label = meta.label, short = meta.short, color = meta.color,
            hidden = meta.hidden, custom = meta.custom, count = c.n, members = members,
            watched = RL.Watch[key] ~= nil,
        }
    end
    table.sort(list, function(a, b) return a.ch < b.ch end)
    return list
end

RegisterCommand(Config.Commands.admin, function(src)
    if src <= 0 then
        for _, c in ipairs(overview()) do
            print(('%s  %-22s %d  %s'):format(c.key, c.label, c.count, table.concat((function()
                local t = {} for _, m in ipairs(c.members) do t[#t + 1] = m.name .. ' (' .. m.id .. ')' end return t
            end)(), ', ')))
        end
        return
    end
    if not guard(src) then return end
    TriggerClientEvent('nzrl:c:admin:open', src, overview(), RL.Watching[src] or false)
    if RL.Stats then TriggerClientEvent('nzrl:c:admin:stats', src, RL.Stats() or false) end
end, false)

RegisterNetEvent('nzrl:s:admin:overview', function()
    local src = source
    if not guard(src) then return end
    TriggerClientEvent('nzrl:c:admin:overview', src, overview(), RL.Watching[src] or false)
    if RL.Stats then TriggerClientEvent('nzrl:c:admin:stats', src, RL.Stats() or false) end
end)

RegisterNetEvent('nzrl:s:admin:watch', function(key)
    local src = source
    if not guard(src) then return end
    if type(key) == 'string' and RL.Channels[key] then
        RL.WatchChannel(src, key)
        ServerConfig.LogAdmin(src, 'watch', { channel = key })
    else
        RL.Unwatch(src)
    end
    TriggerClientEvent('nzrl:c:admin:overview', src, overview(), RL.Watching[src] or false)
end)

RegisterNetEvent('nzrl:s:admin:kick', function(target)
    local src = source
    target = tonumber(target)
    if not guard(src) or not target or not RL.PlayerKey[target] then return end
    ServerConfig.LogAdmin(src, 'kick', { target = target, channel = RL.PlayerKey[target] })
    pcall(function() RL.Voice():setPlayerRadio(target, 0) end)
    TriggerClientEvent('nzrl:c:notify', target, L('kicked'), 'error')
    SetTimeout(300, function() TriggerClientEvent('nzrl:c:admin:overview', src, overview(), RL.Watching[src] or false) end)
end)

RegisterNetEvent('nzrl:s:admin:move', function(target, ch)
    local src = source
    target, ch = tonumber(target), tonumber(ch)
    if not guard(src) or not target or not GetPlayerName(target) or not ch or ch <= 0 or ch > 10000 then return end
    ServerConfig.LogAdmin(src, 'move', { target = target, channel = ch })
    if RL.AllowInto then RL.AllowInto(NZRL.Key(ch), target) end
    pcall(function() RL.Voice():setPlayerRadio(target, ch) end)
    TriggerClientEvent('nzrl:c:notify', target, L('moved', RL.Meta(NZRL.Key(ch)).label), 'inform')
    SetTimeout(300, function() TriggerClientEvent('nzrl:c:admin:overview', src, overview(), RL.Watching[src] or false) end)
end)

RegisterNetEvent('nzrl:s:admin:rename', function(key, name)
    local src = source
    if not guard(src) or type(key) ~= 'string' or not RL.Channels[key] then return end
    name = NZRL.Clean(name, Config.ChannelNames.maxLength)
    if NZRL.Len(name) > Config.ChannelNames.maxLength then name = name:sub(1, Config.ChannelNames.maxLength) end
    ServerConfig.LogAdmin(src, 'rename', { channel = key, name = name })
    RL.SetChannelName(key, name ~= '' and name or nil)
    TriggerClientEvent('nzrl:c:admin:overview', src, overview(), RL.Watching[src] or false)
end)
