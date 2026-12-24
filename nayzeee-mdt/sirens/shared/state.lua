local _ENV = Sirens if not ON then return end      -- own space, see sirens/shared/env.lua
RES = GetCurrentResourceName()

function Has(list, v)
    for _, x in ipairs(list or {}) do if x == v then return true end end
    return false
end

-- One small table per vehicle, stored on the vehicle itself. Players only receive it for cars around them.
--   l light stage 0..3   s siren tone   a second siren   h horn or manual tone   x horn mutes the siren
--   t advisor 0 off, 1 left, 2 right, 3 center   d takedown   al / ar alley lights   i signals 0 off, 1 left, 2 right, 3 hazards
--   r rumbler   p spotlight { heading, pitch }   by who changed it last
Blank = { l = 0, s = false, a = false, h = false, x = false, t = 0, d = false, al = false, ar = false, i = 0, r = false, p = false }

local function int(v, max)
    v = tonumber(v)
    if not v or v ~= v or v < 0 or v > max then return 0 end
    return math.floor(v)
end
local function tone(v) return type(v) == 'string' and Config.Tones[v] and v or false end

-- the only shape the server accepts
function CleanState(o)
    if type(o) ~= 'table' then return nil end
    local s = {
        l = int(o.l, 3), s = tone(o.s), a = tone(o.a), h = tone(o.h), x = o.x == true, t = int(o.t, 3), d = o.d == true,
        al = o.al == true, ar = o.ar == true, i = int(o.i, 3), r = o.r == true and Config.Rumbler.enabled, p = false
    }
    if Config.Siren.needsLights and s.l == 0 then s.s, s.a = false, false end
    if not s.s then s.r = false end
    if type(o.p) == 'table' then
        local y, z = tonumber(o.p[1]), tonumber(o.p[2])
        if y and z and y == y and z == z then s.p = { math.floor(math.max(-180, math.min(180, y))), math.floor(math.max(-60, math.min(45, z))) } end
    end
    return s
end

local function tones(list, max)
    local out = {}
    for _, t in ipairs(type(list) == 'table' and list or {}) do if tone(t) and not Has(out, t) and #out < max then out[#out + 1] = t end end
    return out
end
local function extras(list)
    local out = {}
    for _, e in ipairs(type(list) == 'table' and list or {}) do
        e = tonumber(e)
        if e and e >= 0 and e <= 20 and not Has(out, math.floor(e)) then out[#out + 1] = math.floor(e) end
    end
    return out
end

-- setup of a model from the file or the in-game editor, always complete
function CleanVehicle(o)
    o = type(o) == 'table' and o or {}
    local d = Config.Vehicles.default
    local v = { horn = tone(o.horn) or d.horn, manual = tone(o.manual) or d.manual, aux = tone(o.aux) or d.aux, fast = tone(o.fast) or d.fast, tones = tones(o.tones, 9), stages = {} }
    if #v.tones == 0 then v.tones = tones(d.tones, 9) end
    for i = 1, 3 do
        local s = type(o.stages) == 'table' and (o.stages[i] or o.stages[tostring(i)])
        if type(s) == 'table' then v.stages[tostring(i)] = { on = extras(s.on), off = extras(s.off) } end
    end
    if o.advisor == false then v.advisor = false
    elseif type(o.advisor) == 'table' then v.advisor = { left = extras(o.advisor.left), right = extras(o.advisor.right), center = extras(o.advisor.center) } end
    for _, k in ipairs({ 'takedown', 'alleyL', 'alleyR' }) do if type(o[k]) == 'table' then v[k] = extras(o[k]) end end
    return v
end
