--[[
    NAYZEEE RADIO LIST · persistent radio (client)

    Once your character is loaded, asks the server for your last channel and
    joins it through your radio script so its own screen stays in sync:
      mm_radio              exports.mm_radio:JoinRadio(ch)
      ac_radio, nn_radio,   pma-voice directly (radioEnabled + setRadioChannel);
      plt_radio, others     these radios read pma-voice's channel
    Set Config.RadioScript to force one, or add your own in JOIN below.
]]

local P = Config.Persist or {}
if not P.enabled then return end

local VOICE = Config.VoiceResource or 'pma-voice'

local JOIN = {
    mm_radio = function(ch) exports.mm_radio:JoinRadio(ch) end,
    pma = function(ch)
        local v = exports[VOICE]
        v:setVoiceProperty('radioEnabled', true)
        v:setRadioChannel(ch)
    end,
}

local function script()
    local want = Config.RadioScript or 'auto'
    if want ~= 'auto' then return want end
    for _, r in ipairs({ 'mm_radio', 'nn_radio', 'plt_radio', 'ac_radio' }) do
        if GetResourceState(r) == 'started' then return r end
    end
    return 'pma'
end

RegisterNetEvent('nzrl:c:restore', function(ch)
    ch = tonumber(ch)
    if not ch or (tonumber(LocalPlayer.state.radioChannel) or 0) > 0 then return end
    local fn = JOIN[script()] or JOIN.pma
    if not pcall(fn, ch) then pcall(JOIN.pma, ch) end
    if P.notify ~= false then Bridge.Notify(L('persist_back', NZRL.Freq(ch)), 'success') end
end)

local pending = false
local function ask()
    if pending then return end
    pending = true
    SetTimeout(tonumber(P.delay) or 4000, function()
        pending = false
        TriggerServerEvent('nzrl:s:restore')
    end)
end

RegisterNetEvent('nzrl:c:restore:ask', ask)
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', ask)
RegisterNetEvent('qbx_core:client:playerLoaded', ask)
RegisterNetEvent('esx:playerLoaded', ask)

-- standalone: first spawn
local spawned = false
AddEventHandler('playerSpawned', function()
    if spawned then return end
    spawned = true
    if Bridge.Framework == 'standalone' then ask() end
end)

-- this resource restarted while you were already in game
CreateThread(function()
    Wait(6000)
    if NetworkIsPlayerActive(PlayerId()) then ask() end
end)
