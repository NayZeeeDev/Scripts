--[[
    NAYZEEE RADIO LIST · persistent radio (server)

    Puts players back on their last channel after a disconnect, a server
    restart (scheduled txAdmin restarts too) or a pma-voice restart.

    - Saved per character (KVP) every time someone joins a channel.
    - Cleared only when they turn the radio off themselves (not when they drop,
      the server restarts or pma-voice restarts).
    - On the way back the usual rules apply: max age, radio item in the
      inventory, job restrictions, locked channels.
    - nayzeee-radio keeps its own frequencies, so this only runs for the
      pma-voice source.

      nzrl:s:restore ()   client asks once its character is loaded
      → nzrl:c:restore (channel)   client joins through its radio script
]]

local P = Config.Persist or {}
if not P.enabled then return end

local voice = Config.VoiceResource or 'pma-voice'
local quietUntil = 0     -- pma-voice restarting: channels drop to 0, keep what is saved
local asked = {}

local function kvpKey(src) return 'last:' .. RL.Ident(src) end

RL.On('joined', function(src, key)
    if RL.Source ~= 'pma' then return end
    local c = RL.Channels[key]
    if not c then return end
    SetResourceKvp(kvpKey(src), json.encode({ ch = c.ch, t = os.time() }))
end)

RL.On('radiooff', function(src)
    if RL.Source ~= 'pma' or GetGameTimer() < quietUntil then return end
    local key = kvpKey(src)
    -- a disconnect can look like "radio off" for a moment; only clear for players still here
    SetTimeout(3000, function()
        if not GetPlayerName(src) or RL.PlayerKey[src] or GetGameTimer() < quietUntil then return end
        DeleteResourceKvp(key)
    end)
end)

local function notify(src, msg, kind) TriggerClientEvent('nzrl:c:notify', src, msg, kind or 'inform') end

RegisterNetEvent('nzrl:s:restore', function()
    local src = source
    if RL.Source ~= 'pma' then return end
    local now = GetGameTimer()
    if (asked[src] or 0) > now then return end
    asked[src] = now + 8000
    if RL.PlayerKey[src] or (tonumber(Player(src).state.radioChannel) or 0) > 0 then return end

    local raw = GetResourceKvpString(kvpKey(src))
    if not raw or raw == '' then return end
    local ok, saved = pcall(json.decode, raw)
    if not ok or type(saved) ~= 'table' or not tonumber(saved.ch) then return end
    local ch = tonumber(saved.ch)

    if (os.time() - (tonumber(saved.t) or 0)) > (tonumber(P.maxAgeHours) or 12) * 3600 then
        DeleteResourceKvp(kvpKey(src))
        return
    end
    if P.requireItem and not Bridge.HasItem(src, P.items or {}) then
        return notify(src, L('persist_noitem'), 'error')
    end
    if not RL.CanJoin(src, NZRL.Def(ch)) then return end
    if RL.LockMode and RL.LockMode(NZRL.Key(ch)) then return end -- locked since: knock instead

    TriggerClientEvent('nzrl:c:restore', src, ch)
end)

-- pma-voice restarting drops everyone's channel: keep the saves, then bring people back
AddEventHandler('onResourceStop', function(res)
    if res == voice then quietUntil = GetGameTimer() + 60000 end
end)
AddEventHandler('onResourceStart', function(res)
    if res ~= voice then return end
    quietUntil = GetGameTimer() + 15000
    SetTimeout(5000, function()
        asked = {}
        TriggerClientEvent('nzrl:c:restore:ask', -1)
    end)
end)

AddEventHandler('playerDropped', function() asked[source] = nil end)

exports('ClearSavedChannel', function(src) DeleteResourceKvp(kvpKey(tonumber(src))) end)
