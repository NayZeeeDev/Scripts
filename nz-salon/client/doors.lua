-- The shop doors of our interior. Locked for the public while the salon is closed;
-- staff on shift can always open them, and they stay open until everyone has left.
local MODEL = joaat('nz_salon_door')

for _, id in ipairs(Logic.salonIds) do
    local M = Config.Salons[id].mlo
    if M then
        CreateThread(function()
            local a, ids, locked = math.rad(M.w), {}, nil
            for i, x in ipairs({ -1.13, 1.13 }) do
                ids[i] = joaat(('nz_salon_door_%s_%d'):format(id, i))
                local y = 0.06
                AddDoorToSystem(ids[i], MODEL, M.x + x * math.cos(a) - y * math.sin(a), M.y + x * math.sin(a) + y * math.cos(a), M.z + 1.27, false, false, false)
            end
            while true do
                local here = C.ready and C.id == id
                if here then
                    local want = not C.shift.open and not C.working() and next(C.clients) == nil and not (GetInteriorFromEntity(PlayerPedId()) ~= 0 and C.near)
                    if want ~= locked then
                        locked = want
                        for _, door in ipairs(ids) do DoorSystemSetDoorState(door, want and 1 or 0, false, false) end
                    end
                end
                Wait(here and C.near and 500 or 2000)
            end
        end)
    end
end
