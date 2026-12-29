-- Client state and requests. C always describes the salon you are nearest to;
-- walking to another one swaps everything here over to it.
C = {
    id = nil, layout = nil, cfg = nil,    -- the salon you are at
    layouts = {},                         -- every salon that is ready: key -> layout
    shift = { open = false }, stock = {}, clients = {}, piles = {}, vac = {}, boxes = {},
    duty = nil,                           -- key of the salon you are clocked in at
    near = false, busy = false, ready = false,
}
function C.working() return C.duty ~= nil and C.duty == C.id end

-- Requests -------------------------------------------------------------------
local waiting, seq = {}, 0
RegisterNetEvent('nz_salon:rpc', function(id, res, err)
    local p = waiting[id]
    waiting[id] = nil
    if p then p:resolve({ res = res, err = err }) end
end)

--- Ask the server. Returns the result, or nil and a message. The message is
--- shown as a toast unless quiet is set.
function Call(name, data, quiet)
    seq = seq + 1
    local id, p = seq, promise.new()
    waiting[id] = p
    if name == 'staff:apply' or data and data.own then TriggerLatentServerEvent('nz_salon:rpc', 200000, id, name, data or {})   -- carries a picture
    else TriggerServerEvent('nz_salon:rpc', id, name, data or {}) end
    SetTimeout(8000, function()
        if waiting[id] then waiting[id] = nil; p:resolve({ err = 'The server did not answer. Try again.' }) end
    end)
    local r = Citizen.Await(p)
    if r.res == nil and r.err and not quiet then Toast(r.err) end
    return r.res, r.err
end

--- Keep asking while the server says it is too soon.
function CallUntil(name, data)
    for _ = 1, 25 do
        local res, err = Call(name, data, true)
        if res then return res end
        Svc.check()
        if not err then break end
        Wait(500)
    end
    error(name .. ' was refused', 0)
end

-- Replicated state -------------------------------------------------------------
local watchers = {}

--- Mirror one replicated value of the current salon into C[field].
function Watch(field, key, fn)
    watchers[#watchers + 1] = function() C[field] = C.id and GlobalState[key .. ':' .. C.id] or (field == 'shift' and { open = false } or {}); if fn then fn(C[field]) end end
    for _, id in ipairs(Logic.salonIds) do
        AddStateBagChangeHandler(key .. ':' .. id, 'global', function(_, _, v)
            if id ~= C.id then return end
            C[field] = v or {}
            if fn then fn(C[field]) end
        end)
    end
end

--- Switch to another salon, or to none.
function C.enter(id)
    World.leave()
    C.id, C.layout, C.cfg, C.near = id, C.layouts[id], Config.Salons[id], false
    for _, w in ipairs(watchers) do w() end
end

-- Blips and layouts --------------------------------------------------------------
local blips = {}
local function blip(id)
    local cfg, L = Config.Salons[id], C.layouts[id]
    if blips[id] then RemoveBlip(blips[id]); blips[id] = nil end
    if not L or not cfg.blip then return end
    local b = AddBlipForCoord(L.door.x + 0.0, L.door.y + 0.0, L.door.z + 0.0)
    SetBlipSprite(b, cfg.blip.sprite); SetBlipColour(b, cfg.blip.colour); SetBlipScale(b, cfg.blip.scale + 0.0); SetBlipAsShortRange(b, true)
    BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName(cfg.label); EndTextCommandSetBlipName(b)
    blips[id] = b
end

local function setLayout(id, v)
    C.layouts[id] = v and v.live and v.layout or nil
    blip(id)
    if id == C.id then C.enter(C.layouts[id] and id or nil) end
end
for _, id in ipairs(Logic.salonIds) do
    AddStateBagChangeHandler('nzLayout:' .. id, 'global', function(_, _, v) setLayout(id, v) end)
end

--- The nearest salon and how far its door is.
function C.nearest()
    local me, best, at = GetEntityCoords(PlayerPedId()), 1e9, nil
    for id, L in pairs(C.layouts) do
        local d = Logic.dist(me, L.door)
        if d < best then best, at = d, id end
    end
    return at, best
end

-- Start ----------------------------------------------------------------------------
AddStateBagChangeHandler('nzDuty', nil, function(bag, _, v)
    if bag == ('player:%d'):format(GetPlayerServerId(PlayerId())) then C.duty = v or nil; PushHud() end
end)

local syncing = false
ClientBridge.onReady(function()
    if syncing then return end
    syncing = true
    CreateThread(function()
        local r
        for _ = 1, 60 do   -- the character, the database and the page can each be late
            r = UI.loaded and Call('sync', nil, true) or nil
            if r then break end
            Wait(2000)
        end
        syncing = false
        if not r then return end
        for _, id in ipairs(Logic.salonIds) do setLayout(id, GlobalState['nzLayout:' .. id]) end
        C.duty, C.ready = r.duty, true
        Wait(4000)   -- after the clothing resource has dressed the character
        Looks.applySaved(r.look)
    end)
end)
