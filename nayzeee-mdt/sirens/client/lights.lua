local _ENV = Sirens if not ON then return end      -- own space, see sirens/shared/env.lua
-- Floodlights, searchlight and the drawn arrow board. The drawing loop only exists while one of them is on nearby.
Lights = { list = {} }
local list, running = Lights.list, false
local F, A = Config.Floodlights, Config.Advisor

local function rotate(v, deg)
    local r = math.rad(deg)
    local c, s = math.cos(r), math.sin(r)
    return vector3(v.x * c - v.y * s, v.x * s + v.y * c, v.z)
end

local function beam(ent, x, y, z, dir, o)
    local p = GetOffsetFromEntityInWorldCoords(ent, x, y, z)
    DrawSpotLight(p.x, p.y, p.z, dir.x, dir.y, dir.z, 225, 235, 255, o.distance, o.brightness, 0.0, o.radius, 12.0)
end

-- which bulbs are lit in this step, 1 = left end
function Lights.Bulbs(kind, step, n)
    local out = {}
    if kind == 3 then                                        -- from the middle outwards
        local half = math.ceil(n / 2)
        local k = step % (half + 2)
        for i = 1, half do if i <= k then out[half + 1 - i] = true out[n - half + i] = true end end
    else
        local k = step % (n + 3)
        for i = 1, n do if i <= k then out[kind == 1 and n + 1 - i or i] = true end end
    end
    return out
end

local function board(ent, L, now)
    local setup, n = L.setup, A.bulbs
    local width = (setup.hi.x - setup.lo.x) * 0.62
    local y, z = setup.lo.y - 0.03, setup.lo.z + (setup.hi.z - setup.lo.z) * 0.60
    local lit = Lights.Bulbs(L.st.t, math.floor(now / A.speed), n)
    for i = 1, n do
        if lit[i] then
            local p = GetOffsetFromEntityInWorldCoords(ent, -width / 2 + width * (i - 1) / (n - 1), y, z)
            DrawMarker(28, p.x, p.y, p.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.042, 0.042, 0.042, 255, 170, 30, 235, false, false, 2, false, nil, nil, false)
        end
    end
    if next(lit) then
        local p = GetOffsetFromEntityInWorldCoords(ent, 0.0, y - 0.4, z)
        DrawLightWithRange(p.x, p.y, p.z, 255, 150, 20, 4.0, 1.6)
    end
end

local function run()
    if running then return end
    running = true
    CreateThread(function()
        local check = 0
        while next(list) do
            local now, any = GetGameTimer(), false
            if now > check then
                check = now + 500
                local pos = GetEntityCoords(PlayerPedId())
                for ent, L in pairs(list) do
                    if DoesEntityExist(ent) then L.near = #(GetEntityCoords(ent) - pos) <= F.range else list[ent] = nil end
                end
            end
            for ent, L in pairs(list) do
                if L.near then
                    any = true
                    local st, lo, hi = L.st, L.setup.lo, L.setup.hi
                    local fwd = GetEntityForwardVector(ent)
                    if st.d then beam(ent, 0.0, hi.y * 0.55, hi.z * 0.95, vector3(fwd.x, fwd.y, fwd.z - 0.13), F.takedown) end
                    if st.al then beam(ent, lo.x, 0.0, hi.z * 0.9, rotate(vector3(fwd.x, fwd.y, -0.16), 90), F.alley) end
                    if st.ar then beam(ent, hi.x, 0.0, hi.z * 0.9, rotate(vector3(fwd.x, fwd.y, -0.16), -90), F.alley) end
                    if st.p then
                        local head, pitch = st.p[1], st.p[2]
                        if ent == Ctl.veh and Ctl.aim then head, pitch = Ctl.aim[1], Ctl.aim[2] end
                        L.head = L.head and L.head + (((head - L.head + 540) % 360) - 180) * 0.2 or head     -- glides between updates
                        L.pitch = L.pitch and L.pitch + (pitch - L.pitch) * 0.2 or pitch
                        local r = math.rad(L.pitch)
                        local flat = rotate(vector3(fwd.x, fwd.y, 0.0), L.head)
                        beam(ent, lo.x * 0.9, hi.y * 0.35, hi.z * 0.75, vector3(flat.x * math.cos(r), flat.y * math.cos(r), math.sin(r)), F.spotlight)
                    end
                    if L.board then board(ent, L, now) end
                end
            end
            Wait(any and 0 or 500)
        end
        running = false
    end)
end

function Lights.Update(ent, st, setup)
    local drawn = st.t > 0 and setup.advisor == nil and A.drawn
    if st.d or st.al or st.ar or st.p or drawn then
        local L = list[ent] or { near = true }
        L.st, L.setup, L.board = st, setup, drawn
        if not st.p then L.head, L.pitch = nil, nil end
        list[ent] = L
        run()
    else
        list[ent] = nil
    end
end
