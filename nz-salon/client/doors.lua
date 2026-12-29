-- The shop doors. Locked for the public while the salon is closed; staff on
-- shift can always open them, and they stay open until everyone has left.
if not Config.MLO.enabled then return end

local MODEL = joaat('nz_salon_door')
local ids, locked = {}, nil

CreateThread(function()
    local M = Config.MLO
    local a = math.rad(M.w)
    for i, x in ipairs({ -1.13, 1.13 }) do
        ids[i] = joaat('nz_salon_door_' .. i)
        local y = 0.06
        AddDoorToSystem(ids[i], MODEL, M.x + x * math.cos(a) - y * math.sin(a), M.y + x * math.sin(a) + y * math.cos(a), M.z + 1.27, false, false, false)
    end
    while true do
        if C.ready then
            local want = not C.shift.open and not C.duty and next(C.clients) == nil and not (GetInteriorFromEntity(PlayerPedId()) ~= 0 and C.near)
            if want ~= locked then
                locked = want
                for _, id in ipairs(ids) do DoorSystemSetDoorState(id, want and 1 or 0, false, false) end
            end
        end
        Wait(C.near and 500 or 2000)
    end
end)
