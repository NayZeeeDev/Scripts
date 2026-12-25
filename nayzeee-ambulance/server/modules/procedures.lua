--[[
    What each hands-on procedure needs to run, and the server's own judgement of the result.
    Secrets the medic has to find (where the fragment sits, where the bone is broken, which vessel bleeds) are made here
    and compared here; the score the client sends only covers how clean the handwork was.
]]

local T, U = EMS.Treat, EMS.Util
local cfg = Config.Procedures

local function seed(inj) return inj.id * 7919 + inj.severity * 131 + #inj.region end
local function range(r) return r[1] + math.random() * (r[2] - r[1]) end
local function base(p, inj)
    local ped = EMS.Patients.Ped(p)
    return { seed = seed(inj), region = inj.region, severity = inj.severity, model = ped and ped ~= 0 and GetEntityModel(ped) or 0 }
end
local function quality(result) return U.num(result.score, 0, 100) or 0 end

T.Register('suture', {
    data = function(_, p, inj)
        local d = base(p, inj)
        d.kind = inj.type
        d.contamination = math.floor(range(cfg.suture.contamination))
        d.cleanAt, d.injections, d.stitches = cfg.suture.cleanAt, cfg.suture.injections, cfg.suture.stitches[inj.severity] or 6
        return d
    end,
    finish = function(_, _, _, r, s)
        if (U.num(r.stitches, 0, 40) or 0) < s.data.stitches then return nil, 'err.failed' end
        if (U.num(r.contamination, 0, 100) or 100) > s.data.cleanAt + 1 then return nil, 'err.failed' end
        return quality(r)
    end,
})

T.Register('burn', {
    data = function(_, p, inj)
        local d = base(p, inj)
        d.temp = U.round(range(cfg.burn.startTemp), 1)
        d.coolTo, d.staples, d.meshes = cfg.burn.coolTo, cfg.burn.staples, cfg.burn.meshes
        d.graft = inj.severity >= 2                 -- a minor burn is cooled, cleaned and dressed
        d.mesh = inj.severity >= 3 and cfg.burn.meshes[2] or cfg.burn.meshes[1]      -- the wide mesh covers a big burn
        return d
    end,
    finish = function(_, _, _, r, s)
        if (U.num(r.temp, 0, 60) or 60) > s.data.coolTo + 0.6 then return nil, 'err.failed' end
        local q = quality(r)
        if s.data.graft then
            if (U.num(r.staples, 0, 60) or 0) < math.floor(s.data.staples * 0.7) then return nil, 'err.failed' end
            if r.mesh ~= s.data.mesh then q = q - 15 end
        end
        return q
    end,
})

T.Register('extract', {
    data = function(_, p, inj)
        local d = base(p, inj)
        d.kind, d.bpm = inj.type, cfg.extract.bpm + inj.severity * 6
        d.fragments = {}
        local n = inj.type == 'shrapnel' and math.min(4, (cfg.extract.fragments[inj.severity] or 1) + 1) or cfg.extract.fragments[inj.severity] or 1
        for i = 1, n do
            d.fragments[i] = { u = U.round(0.2 + math.random() * 0.6, 3), v = U.round(0.2 + math.random() * 0.6, 3), depth = U.round(18 + math.random() * 34, 1),
                angle = math.random(-60, 60) }
        end
        return d
    end,
    finish = function(_, _, _, r, s)
        if (U.num(r.removed, 0, 20) or 0) < #s.data.fragments then return nil, 'extract.left_inside' end
        return quality(r)
    end,
})

T.Register('xray', {
    data = function(_, p, inj, s)
        local d = base(p, inj)
        d.views, d.tolerance = cfg.xray.views, cfg.xray.tolerance
        -- t = where along the bone, kind = how it is broken; the picture has to show it, so the client gets it too
        s.fracture = { t = U.round(0.28 + math.random() * 0.44, 3), kind = ({ 'transverse', 'oblique', 'spiral', 'comminuted' })[math.random(4)],
            bone = math.random() < 0.5 and 1 or 2 }
        d.fracture = s.fracture
        return d
    end,
    finish = function(_, _, _, r, s)
        local marked = U.num(r.t, 0, 1)
        if not marked then return nil, 'err.failed' end
        local off = math.abs(marked - s.data.fracture.t)
        if off > s.data.tolerance * 2 then return nil, 'xray.wrong_place' end
        local q = quality(r)
        if off > s.data.tolerance then q = q - 20 end
        if r.kind ~= s.data.fracture.kind then q = q - 15 end
        return q
    end,
})

T.Register('carm', {
    data = function(_, p, inj)
        local d = base(p, inj)
        d.heightTol, d.angleTol = cfg.carm.heightTol, cfg.carm.angleTol
        d.target = { branch = math.random(1, 4), height = math.random(-8, 8), angle = math.random(-20, 20) }
        return d
    end,
    finish = function(_, _, _, r, s)
        if r.branch ~= s.data.target.branch or r.sealed ~= true or r.wireOut ~= true then return nil, 'err.failed' end
        return quality(r)
    end,
})

-- ── live screens everybody nearby sees (lightbox, angio monitor, ultrasound cart, ECG monitor) ──────────────

local KEYS = { lightbox = true, angio_monitor = true, us_cart = true, defib = true }
RegisterNetEvent('ems:screen', function(key, data)
    local src = source
    if not KEYS[key] or (data ~= nil and (type(data) ~= 'table' or #json.encode(data) > 4000)) then return end
    if data and not T.Of(src) and not (key == 'defib' and EMS.IsMedic(src)) then return end
    if not Bridge.Throttle(src, 'screen:' .. key, 200) then return end
    local at = GetEntityCoords(GetPlayerPed(src))
    for _, id in ipairs(GetPlayers()) do
        local other = tonumber(id)
        if other ~= src and #(GetEntityCoords(GetPlayerPed(other)) - at) < 40.0 then TriggerClientEvent('ems:screen', other, key, data) end
    end
end)
