--[[
    Patient state on the client (read only; the server decides).

      EMS.Bag(ped) -> the `ems` state bag of any ped (see server/core/patients.lua), always a table with at least s = 'healthy'
      EMS.Me()     -> your own bag
      EMS.IsUp()   -> you are healthy and may act
      EMS.ClockLeft() -> seconds left on your own clock right now
      EMS.Can(perm) / EMS.IsMedic()   last known duty + rank permissions (server callback ems:access, refreshed on job / department change)
      EMS.PedOf(patientId) -> local ped handle | 0

    Bus (client): 'me:state' (new, old), 'me:bag' (bag), 'access:changed', and for every ped in scope 'bag:changed' (ped, bag).
]]

local EMPTY = { s = 'healthy', inj = {}, st = true, c = 0, x = 0 }
local me, meAt = EMPTY, 0
local access = { medic = false, perms = {} }

function EMS.Bag(ped)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return EMPTY end
    local index = NetworkGetPlayerIndexFromPed(ped)
    if IsPedAPlayer(ped) and index ~= -1 then return Player(GetPlayerServerId(index)).state.ems or EMPTY end
    return Entity(ped).state.ems or EMPTY
end

function EMS.Me() return me end
function EMS.IsUp() return me.s == EMS.Const.HEALTHY and not me.on end

function EMS.ClockLeft()
    return math.max(0, (me.c or 0) - (GetGameTimer() - meAt) / 1000 * (me.x or 0))
end

function EMS.PedOf(id)
    if type(id) ~= 'string' then return 0 end
    local n = tonumber(id:sub(2))
    if id:sub(1, 1) == 'p' then
        local pl = GetPlayerFromServerId(n or -1)
        return pl ~= -1 and GetPlayerPed(pl) or 0
    end
    return n and NetworkDoesNetworkIdExist(n) and NetworkGetEntityFromNetworkId(n) or 0
end

AddStateBagChangeHandler('ems', nil, function(name, _, value)
    local bag = type(value) == 'table' and value or EMPTY
    local src = tonumber(name:match('^player:(%d+)$'))
    if src == GetPlayerServerId(PlayerId()) then
        local old = me.s
        me, meAt = bag, GetGameTimer()
        EMS.Bus.Emit('me:bag', bag)
        if old ~= bag.s then EMS.Bus.Emit('me:state', bag.s, old) end
    end
    CreateThread(function()
        local ped = 0
        if src then
            local pl = GetPlayerFromServerId(src)
            ped = pl ~= -1 and GetPlayerPed(pl) or 0
        else
            for _ = 1, 20 do      -- the bag can arrive just before the entity
                ped = GetEntityFromStateBagName(name)
                if ped ~= 0 then break end
                Wait(100)
            end
        end
        if ped ~= 0 then EMS.Bus.Emit('bag:changed', ped, bag) end
    end)
end)

function EMS.IsMedic() return access.medic end
function EMS.Can(perm) return access.admin or access.perms[perm] == true end
function EMS.Access() return access end

local function refresh()
    CreateThread(function()
        local a = lib.callback.await('ems:access', false)
        if type(a) == 'table' then
            access = { medic = a.medic, admin = a.admin, dept = a.dept, rank = a.rank, perms = {} }
            for _, p in ipairs(a.perms or {}) do access.perms[p] = true end
            EMS.Bus.Emit('access:changed', access)
        end
    end)
end
EMS.Bus.On('bridge:jobChanged', refresh)
EMS.Bus.On('bridge:playerLoaded', refresh)
RegisterNetEvent('ems:access:refresh', refresh)
CreateThread(function()
    Wait(1500)
    refresh()
    -- a restart of the script: the bag can be there before this file listened for it
    local bag = Player(GetPlayerServerId(PlayerId())).state.ems
    if bag and me == EMPTY then
        me, meAt = bag, GetGameTimer()
        EMS.Bus.Emit('me:bag', bag)
        if bag.s ~= EMS.Const.HEALTHY then EMS.Bus.Emit('me:state', bag.s, EMS.Const.HEALTHY) end
        EMS.Bus.Emit('bag:changed', PlayerPedId(), bag)
    end
end)
