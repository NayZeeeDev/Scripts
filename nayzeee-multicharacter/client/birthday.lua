if not NAYZEEE_LOCK_OK then return end

--[[
    Character birthdays (CONTRACT §20). When a character whose birthday is today (server flag char.birthday)
    is presented in the lobby: a short cheer pose, a few confetti bursts and optional props (Config.Birthday).
    Once per character per lobby visit; everything is tied to Actors.seq so switching away cancels it.
]]

Birthday = { seen = {}, props = {} }

local function cfg() return Config.Birthday or {} end

function Birthday.Clear()
    for _, o in ipairs(Birthday.props) do U.Delete(o) end
    Birthday.props = {}
end

function Birthday.Reset()
    Birthday.Clear()
    Birthday.seen = {}
end

local function loadAsset(asset)
    if HasNamedPtfxAssetLoaded(asset) then return true end
    RequestNamedPtfxAsset(asset)
    local deadline = GetGameTimer() + 3000
    while not HasNamedPtfxAssetLoaded(asset) and GetGameTimer() < deadline do Wait(0) end
    return HasNamedPtfxAssetLoaded(asset)
end

local function spawnProps(a)
    local list = cfg().props or {}
    if #list == 0 or a.seat then return end
    local m = a.mark
    local fwd, right = NZ.Fwd(m.w), NZ.Right(m.w)
    local floor = m.z - (Config.Scene.footHeight or 1.0)
    for _, p in ipairs(list) do
        local hash = U.Hash(p.model)
        if hash and IsModelInCdimage(hash) and U.Model(hash) then
            local o = p.offset or vec3(0.0, 0.8, 0.0)
            local x = m.x + right.x * o.x + fwd.x * o.y
            local y = m.y + right.y * o.x + fwd.y * o.y
            local obj = CreateObjectNoOffset(hash, x, y, floor + o.z, false, false, false)
            if obj and obj ~= 0 then
                SetEntityHeading(obj, (m.w + (p.heading or 180.0)) % 360.0)
                FreezeEntityPosition(obj, true)
                SetEntityCollision(obj, false, false)
                U.Track(obj)
                Birthday.props[#Birthday.props + 1] = obj
            end
            SetModelAsNoLongerNeeded(hash)
        end
    end
end

local function bursts(a, my)
    for _, f in ipairs(cfg().fx or {}) do
        local asset = f.asset or 'core'
        if Actors.seq ~= my then return end
        if Settings and Settings.Get and Settings.Get('perf') then return end
        if loadAsset(asset) then
            for i = 1, (f.count or 3) do
                if Actors.seq ~= my or not DoesEntityExist(a.ped) then break end
                local p = GetEntityCoords(a.ped)
                local jx, jy = (math.random() - 0.5) * 1.2, (math.random() - 0.5) * 1.2
                UseParticleFxAsset(asset)
                StartParticleFxNonLoopedAtCoord(f.name, p.x + jx, p.y + jy, p.z + (f.height or 2.0) - 1.0,
                    0.0, 0.0, 0.0, (f.scale or 1.0) + 0.0, false, false, false)
                if i < (f.count or 3) then Wait(f.every or 1200) end
            end
            if asset ~= 'core' then RemoveNamedPtfxAsset(asset) end   -- core is resident
        end
    end
end

-- Called after the main actor is (re)built for a presented character
function Birthday.Play(char)
    Birthday.Clear()
    local c = cfg()
    if not (c.enabled and char and char.birthday) then return end
    local a = Actors.list[1]
    if not (a and a.kind == 'self' and a.char == char) then return end
    spawnProps(a)
    if Birthday.seen[char.id] then return end
    Birthday.seen[char.id] = true

    local my = Actors.seq
    CreateThread(function()
        local deadline = GetGameTimer() + 6000
        while Actors.walking and Actors.seq == my and GetGameTimer() < deadline do Wait(50) end
        if Actors.seq ~= my or not DoesEntityExist(a.ped) then return end
        -- cheer, unless seated (in-flight) or locked in a couple pose
        local pose = c.pose and NZ.PoseById(c.pose)
        local cheered = pose and not a.seat and not (Couple and Couple.active) and U.Pose(a.ped, pose)
        bursts(a, my)
        if cheered then
            local untilT = GetGameTimer() + (c.poseTime or 6000) - 2400
            while GetGameTimer() < untilT and Actors.seq == my do Wait(100) end
            if Actors.seq == my and Actors.list[1] == a and not Actors.walking then Actors.ApplyPose(a) end
        end
    end)
end
