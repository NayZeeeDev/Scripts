--[[
    NAYZEEE RADIO LIST · ped headshots

    Real portraits for channel members whose ped exists on your client (in
    scope). Everyone else gets a NAYZEEE monogram until they come into range.
    GTA has a small pool of headshot slots, so the count is capped
    (Config.UI.maxHeadshots), talkers and you go first, and slots are freed
    the moment someone leaves the channel.
]]

NZ.Shots = {}
local Shots = NZ.Shots

local slots = {}    -- [id] = { handle, txd }
local pending = {}  -- [id] = true while a headshot is being made
local tries = {}    -- [id] = attempts (stop after a few)
local used = 0

local function enabled()
    return Config.UI.headshots and (not NZ.Settings or NZ.Settings.headshots ~= false)
end

local function pedOf(id)
    if id == NZ.Me() then return PlayerPedId() end
    local pl = GetPlayerFromServerId(id)
    if pl == -1 then return 0 end
    local ped = GetPlayerPed(pl)
    if ped == 0 or not DoesEntityExist(ped) then return 0 end
    return ped
end

local function inShown(id)
    local key = NZ.Shown()
    local map = key and NZ.members[key]
    return map and map[id] ~= nil
end

function Shots.Want(id)
    id = tonumber(id)
    if not id or slots[id] or pending[id] or not enabled() then return end
    if used >= (Config.UI.maxHeadshots or 16) then return end
    if (tries[id] or 0) >= 6 then return end
    local ped = pedOf(id)
    if ped == 0 then return end

    tries[id] = (tries[id] or 0) + 1
    pending[id] = true
    local handle = RegisterPedheadshotTransparent(ped)
    if not handle or handle == 0 then
        handle = RegisterPedheadshot(ped)
    end
    if not handle or handle == 0 then pending[id] = nil return end
    used = used + 1

    CreateThread(function()
        local deadline = GetGameTimer() + 4000
        while not (IsPedheadshotReady(handle) and IsPedheadshotValid(handle)) do
            if GetGameTimer() > deadline then break end
            Wait(100)
        end
        pending[id] = nil
        if not IsPedheadshotValid(handle) or not inShown(id) then
            UnregisterPedheadshot(handle)
            used = used - 1
            return
        end
        local txd = GetPedheadshotTxdString(handle)
        slots[id] = { handle = handle, txd = txd }
        NZ.Send('avatar', { id = id, img = ('https://nui-img/%s/%s'):format(txd, txd) })
    end)
end

function Shots.Drop(id)
    id = tonumber(id)
    local s = id and slots[id]
    tries[id or 0] = nil
    if not s then return end
    UnregisterPedheadshot(s.handle)
    slots[id] = nil
    used = used - 1
end

function Shots.DropAll()
    for id in pairs(slots) do Shots.Drop(id) end
    tries = {}
end

-- Shown channel changed: free slots of people no longer on it, then fill.
function Shots.Refresh()
    for id in pairs(slots) do
        if not inShown(id) then Shots.Drop(id) end
    end
    if not NZ.Shown() then tries = {} return end
    Shots.Want(NZ.Me())
    Shots.Retry()
end

-- Players who were out of range earlier (talkers first). Cheap: a few
-- native lookups per member, every 2 s, only while the list is on screen.
function Shots.Retry()
    if not enabled() then return end
    local key = NZ.Shown()
    local map = key and NZ.members[key]
    if not map then return end
    for id in pairs(NZ.talking) do Shots.Want(id) end
    for id in pairs(map) do
        if used >= (Config.UI.maxHeadshots or 16) then return end
        Shots.Want(id)
    end
end
