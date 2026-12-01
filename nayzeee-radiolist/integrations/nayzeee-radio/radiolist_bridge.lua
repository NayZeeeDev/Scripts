--[[
    NAYZEEE RADIO → NAYZEEE RADIO LIST bridge

    Copy this file to:   nayzeee-radio/bridge/server/radiolist_bridge.lua
    nayzeee-radio already loads every file in bridge/server/ and keeps bridge/ open
    (escrow_ignore), so nothing else needs to change. Restart nayzeee-radio.

    It re-broadcasts nayzeee-radio's own bus as two public server events:
      nzr:public:tx       (src, freq | false)   the frequency on the TX slot (false = off / none)
      nzr:public:talking  (src, on)             TX started / stopped
]]

if not NAYZEEE_LOCK_OK then return end

local RES = GetCurrentResourceName()
local last = {}

local function push(src)
    src = tonumber(src)
    if not src then return end
    local ok, p = pcall(function() return exports[RES]:getPlayerRadio(src) end)
    local f = false
    if ok and type(p) == 'table' and p.power and type(p.slots) == 'table' then
        f = tonumber(p.slots[p.txSlot]) or false
    end
    if last[src] == f then return end
    last[src] = f
    TriggerEvent('nzr:public:tx', src, f)
end

CreateThread(function()
    Wait(0)
    for _, ev in ipairs({ 'radio:joined', 'radio:left', 'radio:txslot', 'radio:power', 'radio:changed' }) do
        NZR.Bus.On(ev, function(src) push(src) end)
    end
    NZR.Bus.On('radio:talking', function(src, _, on)
        TriggerEvent('nzr:public:talking', tonumber(src), on == true)
    end)
end)

AddEventHandler('playerDropped', function() last[source] = nil end)
