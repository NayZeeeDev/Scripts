-----------------------------------------------------------------
-- A held chain swings
--
-- While someone holds a chain up (and no hand fit is saved in the
-- studio), the chain isn't stuck to the hand: it hangs from the grip
-- like a pendulum. Walk, turn, stop, and it swings and settles.
-- Every client simulates the chains it can see (a few points per
-- chain, position based), so everyone sees it swing.
-----------------------------------------------------------------

Swing = {}

local active = {}        -- [entity] = state
local running = false
local UPV = vector3(0.0, 0.0, 1.0)
local GRAVITY = vector3(0.0, 0.0, -9.81)

local function norm(v)
    local l = #v
    if l < 1e-6 then return nil end
    return v / l
end

local function boxOf(key)
    local d = Chains.def(key)
    if d and d.min and d.max then return vector3(d.min.x, d.min.y, d.min.z), vector3(d.max.x, d.max.y, d.max.z) end
    local model = Chains.model(key)
    if not model then return nil end
    local h = joaat(model)
    if not IsModelInCdimage(h) then return nil end
    return GetModelDimensions(h)
end

--- the raised hand's grip (prop point), re-checked twice a second
local function gripTag(s)
    local now = GetGameTimer()
    if not s.tag or now > s.nextHand then
        local zR = GetPedBoneCoords(s.ped, 57005, 0.0, 0.0, 0.0).z
        local zL = GetPedBoneCoords(s.ped, 18905, 0.0, 0.0, 0.0).z
        s.tag = zL >= zR and 60309 or 28422
        s.nextHand = now + 500
    end
    return s.tag
end

local function pedAxes(ped)
    local f = GetEntityForwardVector(ped)
    local fwd = norm(vector3(f.x, f.y, 0.0)) or vector3(0.0, 1.0, 0.0)
    local right = vector3(fwd.y, -fwd.x, 0.0)
    return M3.fromAxes(right, fwd, UPV), right, fwd
end

local function step(entity, s, dt)
    local ped = s.ped
    local P, right, fwd = pedAxes(ped)
    local tag = gripTag(s)
    local grip = GetWorldPositionOfEntityBone(ped, GetPedBoneIndex(ped, tag))
    local pivot = grip + fwd * 0.03

    -- how it hangs at rest: a ring as a vertical loop facing forward, a long chain straight down
    local Trest = s.ring and M3.mul(M3.axis(right, -90.0), P) or P

    if not s.C or #(s.C - pivot) > 2.0 then
        s.C = pivot - UPV * s.L
        s.Cp = s.C
    end
    -- position based pendulum: keep moving, fall, stay on the string
    local damp = (s.damping or 0.985) ^ (dt * 60.0)
    local vel = (s.C - s.Cp) * damp
    s.Cp = s.C
    local C = s.C + vel + GRAVITY * (dt * dt)
    local d = C - pivot
    local len = #d
    if len < 1e-4 then d = -UPV; len = 1.0 end
    C = pivot + d * (s.L / len)
    s.C = C

    -- turn the resting pose so "straight down" points along the string
    local dir = d / len
    local down = -UPV
    local axis = vector3(down.y * dir.z - down.z * dir.y, down.z * dir.x - down.x * dir.z, down.x * dir.y - down.y * dir.x)
    local sinA = #axis
    local M = Trest
    if sinA > 1e-5 then
        local cosA = down.x * dir.x + down.y * dir.y + down.z * dir.z
        M = M3.mul(M3.axis(axis / sinA, math.deg(math.atan(sinA, cosA))), Trest)
    end
    -- the chain's own centre sits where the string ends (its pivot is its centre)
    Util.setMatrix(entity, vector3(M[1], M[4], M[7]), vector3(M[2], M[5], M[8]), vector3(M[3], M[6], M[9]), C)
end

local function loop()
    running = true
    local last = GetGameTimer()
    while next(active) do
        local now = GetGameTimer()
        local dt = math.min(0.05, math.max(0.001, (now - last) / 1000.0))
        last = now
        for entity, s in pairs(active) do
            if not DoesEntityExist(entity) or not DoesEntityExist(s.ped) then
                active[entity] = nil
            else
                step(entity, s, dt)
            end
        end
        Wait(0)
    end
    running = false
end

--- Let `entity` (a chain held up by `ped`) swing from the hand.
function Swing.start(entity, ped, key)
    local mn, mx = boxOf(key)
    if not mn then return false end
    local ex, ey, ez = mx.x - mn.x, mx.y - mn.y, mx.z - mn.z
    local ring = not (ez > math.max(ex, ey) * 0.75)
    -- string length: from the fingers to the chain's centre (its top 1 cm above the grip)
    local P = M3.fromAxes(vector3(1.0, 0.0, 0.0), vector3(0.0, 1.0, 0.0), UPV)
    local T = ring and M3.mul(M3.axis(vector3(1.0, 0.0, 0.0), -90.0), P) or P
    local top = -math.huge
    for _, cx in ipairs({ mn.x, mx.x }) do for _, cy in ipairs({ mn.y, mx.y }) do for _, cz in ipairs({ mn.z, mx.z }) do
        local w = M3.apply(T, vector3(cx, cy, cz))
        if w.z > top then top = w.z end
    end end end
    if IsEntityAttached(entity) then DetachEntity(entity, false, false) end
    FreezeEntityPosition(entity, true)
    active[entity] = { ped = ped, ring = ring, L = math.max(0.03, top - 0.01), damping = Config.Hold.Damping }
    if not running then CreateThread(loop) end
    return true
end

function Swing.stop(entity)
    if active[entity] then
        active[entity] = nil
        if DoesEntityExist(entity) then FreezeEntityPosition(entity, false) end
    end
end

function Swing.has(entity) return active[entity] ~= nil end
