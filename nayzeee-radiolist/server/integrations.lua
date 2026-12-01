--[[
    NAYZEEE RADIO LIST · radio script integrations (server)

    RL.Source = 'pma'      pma-voice tells us who is on which channel (state bag), and the
                           clients get talking from pma-voice. Works with mm_radio, ac_radio,
                           nn_radio, plt_radio (Pluto Radio 3D), qb-radio and any pma-voice radio.
    RL.Source = 'nayzeee'  nayzeee-radio routes voice itself. Drop
                           integrations/nayzeee-radio/radiolist_bridge.lua into
                           nayzeee-radio/bridge/server/ and it reports the TX channel and
                           talking here; this file relays talking to the channel.
]]

-- current channel from the active source (used by resync / startup / persistence)
function RL.CurrentChannel(src)
    if RL.Source == 'nayzeee' then
        local ok, p = pcall(function() return exports['nayzeee-radio']:getPlayerRadio(src) end)
        if ok and type(p) == 'table' and p.power and type(p.slots) == 'table' then
            return tonumber(p.slots[p.txSlot]) or 0
        end
        return 0
    end
    return tonumber(Player(src).state.radioChannel) or 0
end

-- ── nayzeee-radio ───────────────────────────────────────────────────
AddEventHandler('nzr:public:tx', function(src, freq)
    if RL.Source ~= 'nayzeee' then return end
    RL.SetChannel(tonumber(src), tonumber(freq) or 0)
end)

AddEventHandler('nzr:public:talking', function(src, on)
    if RL.Source ~= 'nayzeee' then return end
    src = tonumber(src)
    local key = src and RL.PlayerKey[src]
    if not key then return end
    on = on == true
    RL.Fire('talk', src, key, on)
    -- members get it like pma-voice would send it; watchers through the usual relay
    local c = RL.Channels[key]
    if c then
        for m in pairs(c.members) do
            if RL.Seeing[m] then TriggerClientEvent('nzrl:c:talk', m, key, src, on) end
        end
    end
    local w = RL.Watch[key]
    if w then
        for admin in pairs(w) do TriggerClientEvent('nzrl:c:talk', admin, key, src, on) end
    end
end)

-- a radio script started after us: pick the source again and re-read everyone
AddEventHandler('onResourceStart', function(res)
    if res ~= 'nayzeee-radio' and res ~= (Config.VoiceResource or 'pma-voice') then return end
    SetTimeout(2500, function()
        RL.DetectSource()
        for _, s in ipairs(GetPlayers()) do
            local src = tonumber(s)
            RL.SetChannel(src, RL.CurrentChannel(src))
        end
    end)
end)
