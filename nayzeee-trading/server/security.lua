-- Gatekeeping: request rate limits, device sessions and distance / ownership checks.

Security = { sessions = {} }

-- tokens per second / burst, per kind of request
local LIMITS = {
    order = { 12, 20 },
    write = { 4, 12 },
    read  = { 10, 40 },
}
local LAPTOP_RANGE, TERMINAL_RANGE = 4.0, 3.0

local buckets = {}

function Security.allow(src, kind)
    local limit = LIMITS[kind] or LIMITS.read
    local now = GetGameTimer()
    local byKind = buckets[src]
    if not byKind then byKind = {} buckets[src] = byKind end
    local bucket = byKind[kind]
    if not bucket then bucket = { limit[2], now } byKind[kind] = bucket end
    bucket[1] = math.min(limit[2], bucket[1] + (now - bucket[2]) / 1000 * limit[1])
    bucket[2] = now
    if bucket[1] < 1 then return false end
    bucket[1] = bucket[1] - 1
    return true
end

function Security.near(src, coords, range)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    return #(GetEntityCoords(ped) - coords) <= range
end

-- Returns true when the player may start using this device right now.
function Security.openSession(src, device, propId)
    if device == 'laptop' then
        local ok, why = Props.canUse(src, propId)
        if not ok then return false, why end
        Props.inUse[propId] = src
        Security.sessions[src] = { device = device, propId = propId }
        return true
    end
    if device == 'terminal' then
        for _, t in ipairs(Config.Terminals) do
            if Security.near(src, t.coords, TERMINAL_RANGE) then
                Security.sessions[src] = { device = device, coords = t.coords }
                return true
            end
        end
        return false, 'You are too far away'
    end
    if device == 'tablet' then
        if (Config.CommandRequiresItem or not Config.Command) and not Bridge.hasItem(src, Config.Tablet.item) then return false, 'You need a trading tablet' end
        Security.sessions[src] = { device = device }
        return true
    end
    return false, 'Unknown device'
end

-- Every request that trades or moves money goes through this again.
function Security.hasSession(src)
    local session = Security.sessions[src]
    if not session then return false, 'Open your trading device first' end
    if session.device == 'laptop' then
        local prop = Props.list[session.propId]
        if not prop or not Security.near(src, vec3(prop.x, prop.y, prop.z), LAPTOP_RANGE) then return false, 'You moved away from the laptop' end
    elseif session.device == 'terminal' and not Security.near(src, session.coords, LAPTOP_RANGE) then
        return false, 'You moved away from the terminal'
    end
    return true
end

function Security.closeSession(src)
    local session = Security.sessions[src]
    Security.sessions[src] = nil
    if session and session.propId and Props.inUse[session.propId] == src then Props.inUse[session.propId] = nil end
end

function Security.forget(src)
    Security.closeSession(src)
    buckets[src] = nil
end

-- Text that players can store. Control characters are dropped and length is capped.
function Security.cleanText(value, limit)
    if type(value) ~= 'string' then return nil end
    value = value:gsub('[%c]', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    if value == '' then return nil end
    if #value <= limit then return value end
    local cut = utf8.offset(value, 0, limit + 1) or limit + 1
    return value:sub(1, cut - 1)
end

-- Saved UI state (drawings, layouts) is free-form, so it is only accepted below a size limit.
function Security.fitsIn(value, bytes)
    if type(value) ~= 'table' then return false end
    local ok, text = pcall(json.encode, value)
    return ok and #text <= bytes
end
