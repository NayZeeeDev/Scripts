-----------------------------------------------------------------
-- Automatic fit: a chain sits exactly like the clothing it came from
--
-- Clothing is skinned: the game moves it with a bone, relative to
-- where that bone sits in the skeleton's REST pose (shared/skeleton.lua,
-- from the freemode .yft). chainkit notes the bone each chain is
-- skinned to (nearly always SKEL_Spine3) and where the chain sat.
-- So the prop gets exactly the clothing's own relation to the bone:
--
--   position = inverse(rest pose of the bone) * where the chain sat
--   rotation = inverse(rest rotation of the bone)
--
-- That doesn't depend on how the character stands, so there's
-- nothing to wait for. The only thing measured in game is how GTA
-- turns that rotation into attach angles: once per bone, with two
-- invisible markers on the same bone read in the same frame (so it
-- works while the player moves). Kept in KVP. A fit saved in the
-- studio always wins.
-----------------------------------------------------------------

AutoFit = {}

local VER = 3
local rots = {}        -- [bone tag] = { rot = attach angles, measured = true|nil }
local queue, busy = {}, false
local fails = {}       -- [bone tag] = failed measurements this session

local XYZ = { order = { 'x', 'y', 'z' }, sign = { x = 1, y = 1, z = 1 } }   -- first guess of GTA's attach order

local function kvpName(tag) return ('nzc_bind:%d:v%d'):format(tag, VER) end

-- GTA's attach-angle convention, once it's been found (see convention() below)
local CONV_KVP = 'nzc_conv:v1'
local conv, convTried = nil, false
do
    local ok, c = pcall(json.decode, GetResourceKvpString(CONV_KVP) or '')
    if ok and type(c) == 'table' and type(c.order) == 'table' and #c.order == 3 and type(c.sign) == 'table' then conv = c end
end


--- The skeleton bone a chain is skinned to: index, rest pose. Unknown or face bones: the upper spine.
local function boneOf(d)
    local idx = tonumber(d and d.bone)
    local s = idx and Skeleton[idx]
    if s then return idx, s end
    return 38, Skeleton[38]
end

-- inverse(rest rotation) as a 3x3 (row-major, like M3): R^T
local function restInv(s)
    local R = s.rot
    return { R[1], R[4], R[7], R[2], R[5], R[8], R[3], R[6], R[9] }
end

local function restPos(s, c)
    local T = restInv(s)
    local dx, dy, dz = c.x - s.pos[1], c.y - s.pos[2], c.z - s.pos[3]
    return {
        x = Util.round(T[1] * dx + T[2] * dy + T[3] * dz, 4),
        y = Util.round(T[4] * dx + T[5] * dy + T[6] * dz, 4),
        z = Util.round(T[7] * dx + T[8] * dy + T[9] * dz, 4),
    }
end

local function guess(s)
    local r = FitMath.solveEuler(restInv(s), nil, XYZ)
    return r and { x = Util.round(r.x, 3), y = Util.round(r.y, 3), z = Util.round(r.z, 3) } or { x = 0.0, y = 90.0, z = 180.0 }
end

local function rotFor(s)
    local r = rots[s.tag]
    if r == nil then
        local raw = GetResourceKvpString(kvpName(s.tag))
        local ok, saved = pcall(json.decode, raw or '')
        if ok and type(saved) == 'table' and tonumber(saved.x) then
            r = { rot = { x = saved.x, y = saved.y, z = saved.z }, measured = true }
        elseif conv then
            -- the convention is known: the angles follow exactly from the rest pose
            local a = FitMath.solveEuler(restInv(s), nil, conv)
            r = a and { rot = { x = Util.round(a.x, 3), y = Util.round(a.y, 3), z = Util.round(a.z, 3) }, measured = true } or { rot = guess(s) }
        else
            r = { rot = guess(s) }
        end
        rots[s.tag] = r
    end
    return r
end

--- The bone tag a chain's clothing was skinned to (the studio's bone list uses tags)
function AutoFit.boneFor(_, key)
    local _, s = boneOf(Chains.def(key))
    return s.tag
end

--- The automatic fit of a converted chain (nil for chains without a clothing position)
function AutoFit.get(key)
    local d = Chains.def(key)
    if not d or not d.centre then return nil end
    local _, s = boneOf(d)
    local r = rotFor(s)
    return {
        bone = s.tag, pos = restPos(s, d.centre),
        rot = { x = r.rot.x, y = r.rot.y, z = r.rot.z }, auto = true,
    }
end

-----------------------------------------------------------------
-- measuring GTA's attach angles for one bone
-----------------------------------------------------------------

local function finite(v) return v == v and v ~= math.huge and v ~= -math.huge end

-- an entity's axes as a matrix (columns x, y, z), straight from "where is my local x / y / z": no layout guessing
local function axesOf(e)
    local p = GetEntityCoords(e)
    local x = GetOffsetFromEntityInWorldCoords(e, 1.0, 0.0, 0.0) - p
    local y = GetOffsetFromEntityInWorldCoords(e, 0.0, 1.0, 0.0) - p
    local z = GetOffsetFromEntityInWorldCoords(e, 0.0, 0.0, 1.0) - p
    for _, v in ipairs({ x, y, z }) do
        if not finite(v.x) or not finite(v.y) or not finite(v.z) or #v < 0.9 or #v > 1.1 then return nil end
    end
    return M3.fromAxes(x, y, z)
end

local ZERO = { x = 0.0, y = 0.0, z = 0.0 }

local function ball(at)
    local hash = Util.loadModel(`prop_golf_ball`, true)
    if not hash then return nil end
    local o = CreateObject(hash, at.x, at.y, at.z - 5.0, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityCollision(o, false, false)
    SetEntityVisible(o, false, false)
    SetEntityAlpha(o, 0, false)
    return o
end

local function sq(r) local e = 0.0 for i = 1, 9 do e = e + r[i] * r[i] end return e end

local function solve3(A, b)
    local det = A[1] * (A[5] * A[9] - A[6] * A[8]) - A[2] * (A[4] * A[9] - A[6] * A[7]) + A[3] * (A[4] * A[8] - A[5] * A[7])
    if math.abs(det) < 1e-18 then return nil end
    local function d(c1, c2, c3)
        return c1[1] * (c2[2] * c3[3] - c3[2] * c2[3]) - c2[1] * (c1[2] * c3[3] - c3[2] * c1[3]) + c3[1] * (c1[2] * c2[3] - c2[2] * c1[3])
    end
    local col1, col2, col3 = { A[1], A[4], A[7] }, { A[2], A[5], A[8] }, { A[3], A[6], A[9] }
    return d(b, col2, col3) / det, d(col1, b, col3) / det, d(col1, col2, b) / det
end

-- attach angles -> the rotation they really give relative to the bone, read off the game: marker h0 sits on the bone
-- with no rotation (= the bone's own axes), h1 with `rot`; both read in the same frame
local function relative(ped, tag, h0, h1, rot)
    Util.attach(h1, ped, tag, ZERO, rot)
    for _ = 1, 10 do
        Wait(0)
        if IsEntityAttachedToEntity(h1, ped) and IsEntityAttachedToEntity(h0, ped) then break end
    end
    Wait(0)
    local B, P = axesOf(h0), axesOf(h1)
    if not B or not P then return nil end
    return M3.mul(M3.t(B), P)
end

-- Search the attach angles that give rotation T relative to the bone (Levenberg-Marquardt on what the game reports).
-- Only used when GTA's euler convention couldn't be identified; normally the angles are worked out exactly.
local function measureT(ped, tag, T, seeds, what)
    if not DoesEntityExist(ped) then return nil end
    local at = GetEntityCoords(ped)
    local h0, h1 = ball(at), ball(at)
    if not h0 or not h1 then Util.delete(h0); Util.delete(h1); return nil end
    local best, bestErr
    local ok, err = pcall(function()
        Util.attach(h0, ped, tag, ZERO, ZERO)
        local function res(rot)
            local A = relative(ped, tag, h0, h1, rot)
            if not A then return nil end
            local r = {}
            for i = 1, 9 do r[i] = A[i] - T[i] end
            return r
        end
        for _, extra in ipairs({ { x = 0, y = 90, z = 180 }, { x = 0, y = 0, z = 0 }, { x = 90, y = 0, z = 0 },
            { x = 0, y = -90, z = 0 }, { x = 180, y = 0, z = 0 }, { x = 0, y = 0, z = 90 } }) do seeds[#seeds + 1] = extra end
        bestErr = math.huge
        for _, s0 in ipairs(seeds) do
            local th = { x = s0.x, y = s0.y, z = s0.z }
            local r = res(th)
            if not r then return end
            local cost, lambda = sq(r), 1e-2
            for _ = 1, 14 do
                if cost < 1e-6 then break end
                local J = {}
                for k, key in ipairs({ 'x', 'y', 'z' }) do
                    local t2 = { x = th.x, y = th.y, z = th.z }
                    t2[key] = t2[key] + 1.0
                    local rk = res(t2)
                    if not rk then return end
                    J[k] = {}
                    for i = 1, 9 do J[k][i] = rk[i] - r[i] end
                end
                local improved = false
                for _ = 1, 4 do
                    local JTJ, JTr = {}, {}
                    for a = 1, 3 do
                        local acc = 0.0
                        for i = 1, 9 do acc = acc + J[a][i] * r[i] end
                        JTr[a] = -acc
                        for b = 1, 3 do
                            local v = 0.0
                            for i = 1, 9 do v = v + J[a][i] * J[b][i] end
                            JTJ[(a - 1) * 3 + b] = v
                        end
                    end
                    for a = 1, 3 do JTJ[(a - 1) * 3 + a] = JTJ[(a - 1) * 3 + a] * (1 + lambda) + 1e-9 end
                    local dx, dy, dz = solve3(JTJ, JTr)
                    if not dx then break end
                    local cand = { x = th.x + dx, y = th.y + dy, z = th.z + dz }
                    local rc = res(cand)
                    if not rc then return end
                    local c2 = sq(rc)
                    if c2 < cost then th, r, cost, lambda, improved = cand, rc, c2, lambda * 0.3, true break end
                    lambda = lambda * 10
                end
                if not improved then break end
            end
            if cost < bestErr then best, bestErr = th, cost end
            if bestErr < 1e-5 then break end
        end
    end)
    Util.delete(h0)
    Util.delete(h1)
    if not ok then Chains.debug('autofit measure failed: ' .. tostring(err)) return nil end
    if not best or bestErr > 5e-4 then
        Chains.debug(('autofit: %s did not converge (%s)'):format(what, tostring(bestErr)))
        return nil
    end
    Chains.debug(('autofit: %s attach rotation %.2f %.2f %.2f, error %.1e'):format(what, best.x, best.y, best.z, bestErr))
    return { x = Util.round(Util.wrap180(best.x), 3), y = Util.round(Util.wrap180(best.y), 3), z = Util.round(Util.wrap180(best.z), 3) }
end


-----------------------------------------------------------------
-- GTA's attach-angle convention, found once: two markers on a bone,
-- three known test rotations, and which euler order explains them.
-- With it every rotation is worked out exactly and instantly.
-----------------------------------------------------------------


local PROBE_ROTS = { { x = 17, y = 41, z = 73 }, { x = -63, y = 22, z = 128 }, { x = 5, y = -71, z = 33 } }

local function convention(ped)
    if conv or convTried then return conv end
    convTried = true
    ped = ped or PlayerPedId()
    if not DoesEntityExist(ped) then return nil end
    local at = GetEntityCoords(ped)
    local h0, h1 = ball(at), ball(at)
    if not h0 or not h1 then Util.delete(h0); Util.delete(h1); return nil end
    local ok, err = pcall(function()
        Util.attach(h0, ped, 24818, ZERO, ZERO)
        local samples = {}
        for i, rot in ipairs(PROBE_ROTS) do
            local A = relative(ped, 24818, h0, h1, rot)
            if not A then return end
            samples[i] = { rot = rot, A = A }
        end
        local c, e = FitMath.identify(samples)
        if c then
            conv = { order = c.order, sign = c.sign }
            SetResourceKvp(CONV_KVP, json.encode(conv))
            Chains.debug(('autofit: attach order %s%s%s (error %.1e)'):format(c.order[1], c.order[2], c.order[3], e))
        else
            Chains.debug(('autofit: attach order not identified (%s), measuring each rotation instead'):format(tostring(e)))
        end
    end)
    Util.delete(h0)
    Util.delete(h1)
    if not ok then Chains.debug('autofit convention failed: ' .. tostring(err)) end
    return conv
end

--- attach angles for rotation T relative to a bone on `ped`: exact when the convention is known, else measured
local function anglesFor(ped, tag, T, seed, what)
    local c = convention(ped)
    if c then
        local r, e = FitMath.solveEuler(T, seed, c)
        if r and e and e < 1e-6 then return { x = Util.round(r.x, 3), y = Util.round(r.y, 3), z = Util.round(r.z, 3) } end
    end
    return measureT(ped, tag, T, { seed or { x = 0, y = 0, z = 0 } }, what)
end

local function measure(tag, s)
    return anglesFor(PlayerPedId(), tag, restInv(s), rotFor(s).rot, ('bone %d (%s)'):format(tag, s.name))
end

local function worker()
    busy = true
    while next(queue) do
        local tag, s = next(queue)
        queue[tag] = nil
        local r = rotFor(s)
        if not r.measured then
            local rot = measure(tag, s)
            if rot then
                local changed = math.abs(rot.x - r.rot.x) + math.abs(rot.y - r.rot.y) + math.abs(rot.z - r.rot.z) > 0.05
                rots[tag] = { rot = rot, measured = true }
                SetResourceKvp(kvpName(tag), json.encode(rot))
                if changed then TriggerEvent('nzc:autofit', tag) end
            else
                fails[tag] = (fails[tag] or 0) + 1
            end
        end
        Wait(0)
    end
    busy = false
end

--- Make sure the attach angles for this chain's bone have been checked in game (once per bone, ever).
function AutoFit.request(key)
    local d = Chains.def(key)
    if not d or not d.centre then return end
    local _, s = boneOf(d)
    if rotFor(s).measured or queue[s.tag] or (fails[s.tag] or 0) >= 3 then return end
    queue[s.tag] = s
    if not busy then CreateThread(worker) end
end

--- The studio's "From clothing": the automatic fit, checked in game first. Must run in a thread.
function AutoFit.solve(_, key)
    local d = Chains.def(key)
    if not d or not d.centre then return nil end
    local _, s = boneOf(d)
    if not rotFor(s).measured then
        local rot = measure(s.tag, s)
        if rot then
            rots[s.tag] = { rot = rot, measured = true }
            SetResourceKvp(kvpName(s.tag), json.encode(rot))
        end
    end
    return AutoFit.get(key)
end

function AutoFit.forget()
    for tag in pairs(rots) do DeleteResourceKvp(kvpName(tag)) end
    rots = {}
end

-----------------------------------------------------------------
-- Holding it up: the chain hangs from the hand the pose raises
--
-- Worked out on a ped that is in the hold pose: which hand is up,
-- where its grip is, and the chain hung from it with its top in the
-- fingers. A flat ring / choker hangs as a vertical loop facing
-- forward; a long chain stays upright. Per chain, pose and body,
-- kept in KVP. A hand fit saved in the studio always wins.
-----------------------------------------------------------------

local HOLD_VER = 1
local holdCache, holdQueue, holdBusy, holdFails = {}, {}, false, {}
local UPV = vector3(0.0, 0.0, 1.0)

local function holdAnimName() return Config.Hold.Anim or 'show' end
local function holdId(key, female) return ('%s|%s|%s'):format(key, holdAnimName(), female and 'f' or 'm') end
local function holdKvp(id) return ('nzc_hold:%s:v%d'):format(id, HOLD_VER) end

-- the chain's box around its pivot, from chainkit's numbers (or the model itself)
local function boxOf(key)
    local d = Chains.def(key)
    if d and d.min and d.max then
        return vector3(d.min.x, d.min.y, d.min.z), vector3(d.max.x, d.max.y, d.max.z)
    end
    local model = Chains.model(key)
    if not model then return nil end
    local h = joaat(model)
    if not IsModelInCdimage(h) then return nil end
    return GetModelDimensions(h)
end

function AutoFit.getHold(key, female)
    local id = holdId(key, female)
    local c = holdCache[id]
    if c == nil then
        c = false
        local ok, saved = pcall(json.decode, GetResourceKvpString(holdKvp(id)) or '')
        if ok and type(saved) == 'table' and saved.pos and saved.rot and saved.bone then c = saved end
        holdCache[id] = c
    end
    return c or nil
end

local function inHoldPose(ped)
    local a = Hold and Hold.anim and Hold.anim()
    return a and IsEntityPlayingAnim(ped, a.dict, a.clip, 3) or false
end

local function solveHold(ped, key)
    local mn, mx = boxOf(key)
    if not mn then return nil end
    -- the hand that's up in this pose; its prop point is the grip
    local zR = GetPedBoneCoords(ped, 57005, 0.0, 0.0, 0.0).z
    local zL = GetPedBoneCoords(ped, 18905, 0.0, 0.0, 0.0).z
    local tag = zL >= zR and 60309 or 28422

    local at = GetEntityCoords(ped)
    local h0 = ball(at)
    if not h0 then return nil end
    local fit
    local ok, err = pcall(function()
        Util.attach(h0, ped, tag, ZERO, ZERO)
        for _ = 1, 10 do Wait(0) if IsEntityAttachedToEntity(h0, ped) then break end end
        Wait(0)
        -- one frame: the grip's axes and spot, the ped's axes
        local B, P = axesOf(h0), axesOf(ped)
        local grip = GetEntityCoords(h0)
        if not B or not P then return end
        -- a ring turns up into a vertical loop facing forward; a long chain already hangs
        local ex, ey, ez = mx.x - mn.x, mx.y - mn.y, mx.z - mn.z
        local right = vector3(P[1], P[4], P[7])
        local fwd = vector3(P[2], P[5], P[8])
        local T = P
        if not (ez > math.max(ex, ey) * 0.75) then T = M3.mul(M3.axis(right, -90.0), P) end
        -- the top of the chain in the fingers, a little in front of the fist
        local top = -math.huge
        for _, cx in ipairs({ mn.x, mx.x }) do for _, cy in ipairs({ mn.y, mx.y }) do for _, cz in ipairs({ mn.z, mx.z }) do
            local w = M3.apply(T, vector3(cx, cy, cz))
            if w.z > top then top = w.z end
        end end end
        local centre = grip - UPV * (top - 0.01) + fwd * 0.03
        local d = M3.apply(M3.t(B), centre - grip)
        local rot = anglesFor(ped, tag, M3.mul(M3.t(B), T), nil, ('hand %d'):format(tag))
        if not rot then return end
        fit = { bone = tag, pos = { x = Util.round(d.x, 4), y = Util.round(d.y, 4), z = Util.round(d.z, 4) }, rot = rot, auto = true }
    end)
    Util.delete(h0)
    if not ok then Chains.debug('autofit hold failed: ' .. tostring(err)) end
    return fit
end

local function holdWorker()
    holdBusy = true
    while next(holdQueue) do
        local id, job = next(holdQueue)
        holdQueue[id] = nil
        -- wait (up to 10 s) for the ped to settle into the hold pose
        local settled = 0
        for _ = 1, 50 do
            if not DoesEntityExist(job.ped) then break end
            settled = inHoldPose(job.ped) and settled + 1 or 0
            if settled >= 4 then break end
            Wait(200)
        end
        if settled < 4 then
            holdFails[id] = (holdFails[id] or 0) + 1 -- never settled into the pose: don't keep waiting on it
        elseif not AutoFit.getHold(job.key, job.female) then
            local fit = solveHold(job.ped, job.key)
            if fit then
                holdCache[id] = fit
                SetResourceKvp(holdKvp(id), json.encode(fit))
                TriggerEvent('nzc:autofit', job.key)
            else
                holdFails[id] = (holdFails[id] or 0) + 1
            end
        end
        Wait(0)
    end
    holdBusy = false
end

--- Work out how `key` hangs from the hand of `ped` (in the hold pose), once.
function AutoFit.requestHold(key, ped)
    if not Chains.exists(key) or not ped or not DoesEntityExist(ped) then return end
    local female = IsPedModel(ped, `mp_f_freemode_01`)
    if not female and not IsPedModel(ped, `mp_m_freemode_01`) then return end
    local id = holdId(key, female)
    if holdQueue[id] or (holdFails[id] or 0) >= 3 or AutoFit.getHold(key, female) then return end
    holdQueue[id] = { key = key, ped = ped, female = female }
    if not holdBusy then CreateThread(holdWorker) end
end

--- The studio's hand presets: the automatic hand fit, worked out now on this ped (in the hold pose). Thread only.
function AutoFit.solveHold(ped, key) return solveHold(ped, key) end
