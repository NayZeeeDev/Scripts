-- A small FiveM simulator: scheduler, events, state bags, entities and a camera
-- that really projects, so the resource's own client and server code can run.
Sim = { t = 0, threads = {}, ents = {}, nextEnt = 100, toasts = {}, ui = {}, errors = {}, clients = {}, chat = {} }
local pack, unpack = table.pack, table.unpack

-- vectors
local VM = {}
local function vec(x, y, z) return setmetatable({ x = x + 0.0, y = y + 0.0, z = z and z + 0.0 or nil }, VM) end
VM.__index = function(v, k) if k == 'xy' then return vec(v.x, v.y) end end
VM.__add = function(a, b) return vec(a.x + b.x, a.y + b.y, a.z and a.z + b.z) end
VM.__sub = function(a, b) return vec(a.x - b.x, a.y - b.y, a.z and a.z - b.z) end
VM.__mul = function(a, b) if type(a) == 'number' then a, b = b, a end return vec(a.x * b, a.y * b, a.z and a.z * b) end
VM.__div = function(a, b) return vec(a.x / b, a.y / b, a.z and a.z / b) end
VM.__len = function(a) return math.sqrt(a.x ^ 2 + a.y ^ 2 + (a.z or 0) ^ 2) end
Sim.vec = vec

local function copy(v)
    if type(v) ~= 'table' or getmetatable(v) then return v end
    local o = {}
    for k, x in pairs(v) do o[k] = copy(x) end
    return o
end

-- scheduler
local function spawn(fn, ...)
    local args = pack(...)
    Sim.threads[#Sim.threads + 1] = { co = coroutine.create(function() fn(unpack(args, 1, args.n)) end), at = Sim.t }
end
Sim.spawn = spawn
function Sim.wait(ms) coroutine.yield(Sim.t + (ms or 0)) end
function Sim.step(dt)
    Sim.t = Sim.t + dt
    local list = Sim.threads
    Sim.threads = {}
    for _, th in ipairs(list) do
        if th.at <= Sim.t and (not th.promise or th.promise.done) then
            local ok, at = coroutine.resume(th.co)
            if not ok then Sim.errors[#Sim.errors + 1] = debug.traceback(th.co, tostring(at)) end
            if coroutine.status(th.co) ~= 'dead' then
                if type(at) == 'table' then th.promise, th.at = at, 0 else th.promise, th.at = nil, at or Sim.t end
                Sim.threads[#Sim.threads + 1] = th
            end
        else Sim.threads[#Sim.threads + 1] = th end
    end
end
--- Run until fn() is true; false when it takes longer than limit ms.
function Sim.untilTrue(fn, limit, dt)
    local stop = Sim.t + (limit or 60000)
    while Sim.t < stop do Sim.step(dt or 16); if fn() then return true end end
    return false
end

-- entities
function Sim.entity(kind, model, x, y, z, h)
    Sim.nextEnt = Sim.nextEnt + 1
    Sim.ents[Sim.nextEnt] = { kind = kind, model = model, p = vec(x, y, z), h = h or 0.0, comp = {}, state = {} }
    return Sim.nextEnt
end

-- state bags
local handlers = {}
local function fire(key, bag, value)
    for _, h in ipairs(handlers) do if h.key == key and (h.filter == nil or h.filter == '' or h.filter == bag) then spawn(h.fn, bag, key, copy(value), 0, false) end end
end
local function bag(name, store)
    return setmetatable({ set = function(_, k, v) store[k] = copy(v); fire(k, name, v) end }, { __index = function(_, k) return copy(store[k]) end })
end
local global = {}
local GlobalState = setmetatable({}, { __index = function(_, k) return copy(global[k]) end, __newindex = function(_, k, v) global[k] = copy(v); fire(k, 'global', v) end })
Sim.players = {}

local function base(env)
    for k, v in pairs(_G) do if k ~= 'Sim' and k ~= 'print' then env[k] = v end end
    env._G = env
    env.vector3, env.vector2 = vec, vec
    env.joaat = function(s) return s end
    env.CreateThread, env.Wait, env.GetGameTimer = spawn, Sim.wait, function() return Sim.t end
    env.SetTimeout = function(ms, fn) spawn(function() Sim.wait(ms); fn() end) end
    env.promise = { new = function() return { resolve = function(self, v) self.done, self.value = true, v end } end }
    env.Citizen = { Await = function(p) while not p.done do coroutine.yield(p) end return p.value end }
    env.json = Sim.json
    env.GetCurrentResourceName = function() return 'nayzeee-salon' end
    Sim.resources = Sim.resources or {}
    env.GetNumResources = function() return #Sim.resources end
    env.GetResourceByFindIndex = function(i) return Sim.resources[i + 1] end
    env.GetResourceState = function(n) for _, r in ipairs(Sim.resources) do if r == n then return 'started' end end return 'missing' end
    env.LoadResourceFile = function(_, f) return Sim.read(f) end
    env.GlobalState = GlobalState
    env.AddStateBagChangeHandler = function(key, filter, fn) handlers[#handlers + 1] = { key = key, filter = filter, fn = fn } end
    env.exports = setmetatable({}, { __call = function() end })
    env.events = {}
    env.RegisterNetEvent = function(n, fn) if fn then env.events[n] = env.events[n] or {}; table.insert(env.events[n], fn) end end
    env.AddEventHandler = env.RegisterNetEvent
    env.TriggerEvent = function(n, ...) for _, f in ipairs(env.events[n] or {}) do spawn(f, ...) end end
    env.commands = {}
    env.RegisterCommand = function(n, fn) env.commands[n] = fn end
    env.RegisterKeyMapping = function() end
    env.Player = function(src) local p = Sim.players[src] or { state = {} }; return { state = bag('player:' .. src, p.state) } end
    env.Entity = function(e) return { state = bag('entity:' .. e, Sim.ents[e].state) } end
    env.DoesEntityExist = function(e) return Sim.ents[e] ~= nil end
    env.DeleteEntity = function(e) Sim.ents[e] = nil end
    env.GetEntityCoords = function(e) return Sim.ents[e] and Sim.ents[e].p or vec(0, 0, 0) end
    env.GetEntityHeading = function(e) return Sim.ents[e].h end
    env.NetworkGetEntityFromNetworkId = function(n) return Sim.ents[n] and n or 0 end
    env.GetEntityType = function(e) return Sim.ents[e] and Sim.ents[e].kind or 0 end
    env.print = function(...) Sim.log = (Sim.log or '') .. table.concat({ ... }, ' ') .. '\n' end
end

function Sim.load(env, files)
    for _, f in ipairs(files) do
        assert(load(Sim.read(f), '@' .. f, 't', env))()
        if f == 'config/salons.lua' and Sim.tweak then Sim.tweak(env) end
    end
end

function Sim.server()
    local env = {}
    base(env)
    Sim.sv = env
    env.source = 0
    env.IsPlayerAceAllowed = function(src) return Sim.players[src].admin == true end
    env.GetPlayerPed = function(src) return Sim.players[src] and Sim.players[src].ped or 0 end
    env.GetPlayerName = function(src) return Sim.players[src].name end
    env.GetPlayerIdentifierByType = function(src) return Sim.players[src].license end
    env.SetResourceKvp = function(k, v) Sim.kvp = Sim.kvp or {}; Sim.kvp[k] = v end
    env.GetResourceKvpString = function(k) return Sim.kvp and Sim.kvp[k] end
    env.DeleteResourceKvp = function(k) if Sim.kvp then Sim.kvp[k] = nil end end
    env.IsPedAPlayer = function(e) return Sim.ents[e].player == true end
    env.TriggerClientEvent = function(n, src, ...)
        local c = Sim.clients[src]
        if n == 'nz_salon:toast' then Sim.toasts[#Sim.toasts + 1] = { src, (...) } end
        if c then local a = copy(pack(...)); for _, f in ipairs(c.events[n] or {}) do spawn(f, unpack(a, 1, a.n)) end end
    end
    env.TriggerLatentClientEvent = function(n, src, _, ...) env.TriggerClientEvent(n, src, ...) end
    env.MySQL = {}
    for _, k in ipairs({ 'query', 'insert', 'update', 'single', 'scalar' }) do
        local run = function(sql, args) return Sim.sql(k, sql, args) end
        env.MySQL[k] = setmetatable({ await = function(sql, args) Sim.wait(0); return run(sql, args) end }, { __call = function(_, sql, args) run(sql, args) end })
    end
    return env
end

--- Deliver an event to the server the way FiveM does, with `source` set.
function Sim.toServer(src, n, ...)
    local a = copy(pack(...))
    for _, f in ipairs(Sim.sv.events[n] or {}) do
        spawn(function() Sim.sv.source = src; f(unpack(a, 1, a.n)) end)
    end
end

function Sim.join(src, name, x, y, z, admin)
    local ped = Sim.entity(1, 'mp_f_freemode_01', x, y, z)
    Sim.ents[ped].player = true
    Sim.players[src] = { name = name, license = 'license:' .. src, ped = ped, state = {}, admin = admin }
    Sim.bank(src, 100000)
end

-- client -------------------------------------------------------------------------
local BONES = {}   -- offsets in ped space: right, forward, up
do
    BONES[31086], BONES[39317], BONES[60309] = { 0, 0.02, 0.62 }, { 0, 0.0, 0.52 }, { -0.1, 0.35, 0.10 }
    local function hand(sx, wrist, idx, little, joints)
        local x0 = 0.13 * sx
        BONES[wrist] = { x0, 0.30, 0.10 }
        local xs = { -0.03 * sx, -0.01 * sx, 0.012 * sx, 0.033 * sx }      -- index is on the inner side with palms down
        BONES[idx] = { x0 + xs[1], 0.38, 0.105 }; BONES[little] = { x0 + xs[4], 0.37, 0.10 }
        BONES[joints[1][1]] = { x0 - 0.055 * sx, 0.355, 0.095 }; BONES[joints[1][2]] = { x0 - 0.065 * sx, 0.380, 0.093 }
        for i = 2, 5 do
            BONES[joints[i][1]] = { x0 + xs[i - 1], 0.425, 0.102 }; BONES[joints[i][2]] = { x0 + xs[i - 1], 0.450, 0.098 }
        end
    end
    hand(-1, 18905, 26611, 26614, { { 4089, 4090 }, { 4169, 4170 }, { 4185, 4186 }, { 4137, 4138 }, { 4153, 4154 } })
    hand(1, 57005, 58867, 58870, { { 64016, 64017 }, { 64096, 64097 }, { 64112, 64113 }, { 64064, 64065 }, { 64080, 64081 } })
end

function Sim.client(src)
    local env = {}
    base(env)
    Sim.clients[src] = env
    local me = Sim.players[src]
    env.bot = { x = 0.5, y = 0.5, held = false, click = false, wheel = 0, press = {} }
    env.ui, env.nui, env.drawn = {}, {}, 0
    env.PlayerPedId = function() return me.ped end
    env.PlayerId = function() return src end
    env.GetPlayerServerId = function(p) return p end
    env.GetPlayerFromServerId = function(p) return Sim.players[p] and p or -1 end
    env.GetPlayerPed = function(p) return Sim.players[p] and Sim.players[p].ped or 0 end
    env.GetActivePlayers = function() local o = {}; for k in pairs(Sim.players) do o[#o + 1] = k end; return o end
    env.LocalPlayer = env.Player(src)
    -- Textures swapped at run time: which name now shows what.
    env.sheets, env.swaps = {}, {}
    env.HasStreamedTextureDictLoaded = function() return true end
    env.CreateRuntimeTexture = function(_, name) env.sheets[name] = false; return name end
    env.SetRuntimeTextureImage = function(t, image) env.sheets[t] = image; return true end
    env.AddReplaceTexture = function(_, from, _, to) env.swaps[from] = to end
    env.TriggerServerEvent = function(n, ...) Sim.toServer(src, n, ...) end
    env.TriggerLatentServerEvent = function(n, _, ...) Sim.toServer(src, n, ...) end
    env.NetworkIsSessionStarted = function() return true end
    -- What the page would be showing: screen, everything sent to it since it opened, guide, prompt.
    env.page = { screen = nil, data = {}, messages = {} }
    env.SendNUIMessage = function(m)
        m = copy(m); local pg = env.page
        if m.action == 'open' then pg.screen, pg.data = m.screen, {} elseif m.action == 'close' then pg.screen, pg.data = nil, {}
        elseif m.action == 'toast' then pg.toast = m.message elseif m.action == 'guide' then pg.guide = m.data elseif m.action == 'prompt' then pg.prompt = m.data
        elseif m.action == 'portrait' then spawn(function() Sim.wait(100); env.nui.portraitReady({ image = 'data:image/jpeg;base64,QUJD' }, function() end) end) end
        if (m.action == 'open' or m.action == 'update') and m.data then for k, v in pairs(m.data) do pg.data[k] = v end end
        if m.action == 'open' then pg.opened = pg.opened or {}; pg.opened[m.screen] = copy(m.data) or {} end
    end
    env.RegisterNUICallback = function(n, fn) env.nui[n] = fn end
    env.SetNuiFocus = function(on) env.focus = on end
    env.IsNuiFocused = function() return env.focus end
    env.GetInteriorAtCoords = function() return 7 end
    env.GetInteriorFromEntity = function() return Sim.outside and Sim.outside[src] and 0 or 7 end
    env.IsInteriorReady = function() return true end
    env.ForceRoomForEntity = function(e, _, key) Sim.ents[e].room = key end
    env.PlaySoundFrontend = function() end
    env.IsPauseMenuActive = function() return false end
    for _, n in ipairs({ 'IsModelInCdimage', 'HasModelLoaded', 'DoesAnimDictExist', 'HasAnimDictLoaded', 'NetworkHasControlOfEntity', 'NetworkGetEntityIsNetworked', 'IsPedheadshotReady', 'IsPedheadshotValid' }) do env[n] = function() return true end end
    -- Sim.custom = true: the compiled props in stream/ are installed. Otherwise only native models exist.
    env.IsModelInCdimage = function(m) if tostring(m):find('^nz_salon') then return Sim.custom == true and Sim.compiled[m] == true end return true end
    env.NetworkDoesNetworkIdExist = function(n) return Sim.ents[n] ~= nil end
    env.NetworkGetNetworkIdFromEntity = function(e) return e end
    env.GetEntityModel = function(e) return Sim.ents[e].model end
    env.CreatePed = function(_, m, x, y, z, h) return Sim.entity(1, m, x, y, z, h) end
    env.CreatePedInsideVehicle = function(v, _, m) local p = Sim.ents[v].p; return Sim.entity(1, m, p.x, p.y, p.z, 0) end
    env.CreateVehicle = function(m, x, y, z, h) return Sim.entity(2, m, x, y, z, h) end
    env.CreateObjectNoOffset = function(m, x, y, z) return Sim.entity(3, m, x, y, z, 0) end
    env.IsPedInVehicle = function() return true end
    env.IsPedInAnyVehicle = function() return false end
    env.IsEntityDead = function() return false end
    env.GetVehicleLiveryCount = function() return 0 end
    env.StartExpensiveSynchronousShapeTestLosProbe = function() return 1 end
    env.GetShapeTestResult = function() return 2, 0, vec(0, 0, 0), vec(0, 0, 1), 0 end
    env.GetModelDimensions = function() return vec(-1, -4, 0), vec(1, 4, 3) end
    env.GetOffsetFromEntityInWorldCoords = function(e, x, y, z) return Sim.ents[e].p + vec(x, y, z) end
    local function move(e, x, y, z) if Sim.ents[e] then Sim.ents[e].p = vec(x, y, z) end end
    env.SetEntityCoords = function(e, x, y, z) if Sim.ents[e] then move(e, x, y, Sim.ents[e].kind == 1 and z + 1.0 or z) end end
    env.SetEntityCoordsNoOffset = move
    env.SetEntityHeading = function(e, h) if Sim.ents[e] then Sim.ents[e].h = h end end
    env.TaskGoStraightToCoord = function(e, x, y, z, _, _, h) spawn(function() Sim.wait(400); move(e, x, y, z + 1.0); env.SetEntityHeading(e, h) end) end
    env.TaskVehicleDriveToCoord = function(_, v, x, y, z) spawn(function() Sim.wait(3000); move(v, x, y, z) end) end
    env.TaskStartScenarioAtPosition = function(e, _, x, y, z, h) move(e, x, y, z + 0.5); env.SetEntityHeading(e, h) end
    env.GetEntityForwardVector = function(e) local r = math.rad(Sim.ents[e].h); return vec(-math.sin(r), math.cos(r), 0) end
    -- On the real skeleton X runs along the finger and Y goes through it: out of the back on the left, the palm on the right.
    local LEFT, RIGHT = { [4090] = 1, [4170] = 1, [4186] = 1, [4138] = 1, [4154] = 1 }, { [64017] = 1, [64097] = 1, [64113] = 1, [64065] = 1, [64081] = 1 }
    env.GetPedBoneCoords = function(e, b, ox, oy, oz)
        local q, en = BONES[b], Sim.ents[e]
        assert(q, 'no such bone in the simulator: ' .. tostring(b))
        local r = math.rad(en.h); local s, c = math.sin(r), math.cos(r)
        local x, y, z = q[1], q[2], q[3]
        if LEFT[b] then x, y, z = x + (oz or 0), y + (ox or 0), z + (oy or 0) elseif RIGHT[b] then x, y, z = x + (oz or 0), y + (ox or 0), z - (oy or 0) end
        return en.p + vec(x * c - y * s, x * s + y * c, z)
    end
    env.GetPedBoneIndex = function(_, b) return b end
    env.AttachEntityToEntity = function(o, ped, b, x, y, z, rx, ry, rz) if Sim.ents[o] then Sim.ents[o].on = { ped = ped, bone = b, x = x, y = y, z = z, rx = rx, ry = ry, rz = rz } end end
    env.IsEntityVisible = function() return true end
    env.SetPedComponentVariation = function(e, c, d) if Sim.ents[e] then Sim.ents[e].comp[c] = d end end
    env.GetPedDrawableVariation = function(e, c) return Sim.ents[e].comp[c] or 0 end
    env.GetPedTextureVariation = function() return 0 end
    env.SetPedHairColor = function(e, a) Sim.ents[e].tint = a end
    env.GetPedHairColor = function(e) return Sim.ents[e].tint or 0 end
    env.GetNumHairColors = function() return 4 end
    env.GetPedHairRgbColor = function(i) return ({ [0] = 28, 90, 190, 230 })[i], ({ [0] = 22, 60, 92, 210 })[i], ({ [0] = 20, 44, 40, 170 })[i] end
    env.GetEntityHealth, env.GetEntityMaxHealth = function() return 150 end, function() return 200 end
    env.DoorSystemSetDoorState = function(id, st) env.doors = env.doors or {}; env.doors[id] = st end
    env.GetPedheadshotTxdString = function() return 'pedmugshot_01' end
    env.CreateRuntimeTxd = function() return 1 end
    env.AddBlipForCoord = function() return 1 end
    -- camera
    env.CreateCamWithParams = function(_, x, y, z, rx, ry, rz, fov) env.cam = { p = vec(x, y, z), r = vec(rx, ry, rz), fov = fov }; return 1 end
    env.RenderScriptCams = function(on) if not on then env.cam = nil end end
    env.GetFinalRenderedCamCoord = function() return env.cam and env.cam.p or Sim.ents[me.ped].p + vec(0, 0, 0.7) end
    env.GetFinalRenderedCamRot = function() return env.cam and env.cam.r or vec(0, 0, 0) end
    env.GetFinalRenderedCamFov = function() return env.cam and env.cam.fov or 50 end
    env.GetAspectRatio = function() return 16 / 9 end
    env.GetScreenCoordFromWorldCoord = function(x, y, z)
        if not env.cam then return false, 0, 0 end
        local d, r = vec(x, y, z) - env.cam.p, env.cam.r
        local p, h = math.rad(r.x), math.rad(r.z)
        local f = vec(-math.sin(h) * math.cos(p), math.cos(h) * math.cos(p), math.sin(p))
        local rt = vec(math.cos(h), math.sin(h), 0)
        local up = vec(rt.y * f.z - rt.z * f.y, rt.z * f.x - rt.x * f.z, rt.x * f.y - rt.y * f.x)
        local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
        local depth = dot(d, f)
        if depth <= 0 then return false, 0, 0 end
        local t = math.tan(math.rad(env.cam.fov) / 2)
        local sx, sy = dot(d, rt) / (depth * t * 16 / 9), dot(d, up) / (depth * t)
        return math.abs(sx) <= 1 and math.abs(sy) <= 1, (sx + 1) / 2, (1 - sy) / 2
    end
    env.GetFrameTime = function() return 0.016 end
    env.GetDisabledControlNormal = function(_, c) return c == 239 and env.bot.x or env.bot.y end
    env.IsDisabledControlPressed = function(_, c) return c == 24 and env.bot.held or env.bot.hold == c end
    env.IsDisabledControlJustPressed = function(_, c)
        local b = env.bot
        if c == 24 and b.click then b.click = false; return true end
        if c == 241 and b.wheel > 0 then b.wheel = b.wheel - 1; return true end
        if c == 242 and b.wheel < 0 then b.wheel = b.wheel + 1; return true end
        if b.press[c] then b.press[c] = nil; return true end
        return false
    end
    env.IsControlJustPressed = env.IsDisabledControlJustPressed
    env.IsControlPressed = function() return false end
    env.DrawPoly = function() env.drawn = env.drawn + 1 end
    env.DrawTexturedPoly = env.DrawPoly
    local noop = function() end
    setmetatable(env, { __index = function(_, k) if type(k) == 'string' and k:match('^[A-Z][a-z]+[A-Z]') then return noop end end })
    return env
end

--- Press a page button: runs the NUI callback and returns its answer.
function Sim.page(src, name, data)
    local out, done
    Sim.clients[src].nui[name](copy(data or {}), function(r) out, done = r, true end)
    assert(Sim.untilTrue(function() return done end, 20000), 'no answer from ' .. name)
    return out
end
