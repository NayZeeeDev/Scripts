--[[
    nayzeee-cryptominig - client core: requests to the server, entrances, entering and leaving
]]

Grid = { inside = nil, facilities = {} }

local pending, seq = {}, 0

--- Asks the server. Returns { ok, data, err }. Only call this from a thread.
function Grid.Call(name, args)
    seq = seq + 1
    local id, p = seq, promise.new()
    pending[id] = p
    TriggerServerEvent('nayzeee-cryptominig:call', id, name, args or {})
    SetTimeout(12000, function()
        if pending[id] then pending[id] = nil p:resolve({ ok = false, err = 'The server did not answer' }) end
    end)
    return Citizen.Await(p)
end

RegisterNetEvent('nayzeee-cryptominig:reply', function(id, reply)
    local p = pending[id]
    if p then pending[id] = nil p:resolve(reply) end
end)

function Grid.Toast(kind, title, msg, ms)
    SendNUIMessage({ action = 'toast', kind = kind, title = title, msg = msg, life = ms or 5000 })
end

RegisterNetEvent('nayzeee-cryptominig:toast', function(t) Grid.Toast(t.kind, t.title, t.msg, t.life) end)

--- Same as Call, but tells the player when it did not work. Returns data (or true) on success.
function Grid.Try(name, args)
    local r = Grid.Call(name, args)
    if not r.ok then Grid.Toast('error', nil, r.err) return nil end
    return r.data or true
end

--- Something else already has the player's attention
function Grid.Busy()
    return Nui.open ~= nil or Ghost.active or Bench.active or Grid.moving or IsPauseMenuActive() or IsEntityDead(PlayerPedId())
end

local function origin() local o = Config.Interior.origin return vector3(o.x, o.y, o.z) end
Grid.Origin = origin

function Grid.LoadModel(model)
    local hash = type(model) == 'number' and model or joaat(model)
    if not IsModelInCdimage(hash) then return nil end
    RequestModel(hash)
    local stop = GetGameTimer() + 8000
    while not HasModelLoaded(hash) do
        if GetGameTimer() > stop then return nil end
        Wait(10)
    end
    return hash
end

function Grid.LoadAnim(dict)
    RequestAnimDict(dict)
    local stop = GetGameTimer() + 3000
    while not HasAnimDictLoaded(dict) do
        if GetGameTimer() > stop then return false end
        Wait(10)
    end
    return true
end

local function fade(out)
    if out then DoScreenFadeOut(350) while not IsScreenFadedOut() do Wait(10) end
    else DoScreenFadeIn(500) end
end

-- ── entrances ───────────────────────────────────────────────────────────────
local blips, zones = {}, {}

RegisterNetEvent('nayzeee-cryptominig:facilities', function(list)
    for _, b in ipairs(blips) do RemoveBlip(b) end
    for _, z in ipairs(zones) do Target.Remove(z) end
    blips, zones = {}, {}
    Grid.facilities = {}
    for _, f in ipairs(list) do
        Grid.facilities[f.id] = f
        local e = f.entrance
        if Config.Blips.enabled and (not f.sale or Config.Blips.showForSale) then
            local s = f.sale and Config.Blips.forSale or Config.Blips.owned
            local b = AddBlipForCoord(e.x + 0.0, e.y + 0.0, e.z + 0.0)
            SetBlipSprite(b, s.sprite) SetBlipColour(b, s.colour) SetBlipScale(b, s.scale) SetBlipAsShortRange(b, true)
            BeginTextCommandSetBlipName('STRING') AddTextComponentSubstringPlayerName(s.label) EndTextCommandSetBlipName(b)
            blips[#blips + 1] = b
        end
        local id = 'entrance' .. f.id
        zones[#zones + 1] = id
        Target.Box(id, vector3(e.x, e.y, e.z), vector3(1.6, 1.6, 2.4), e.h or 0.0, {
            { label = 'Mining facility', icon = 'warehouse', onSelect = function() Nui.Entrance(f.id) end },
        })
    end
end)

-- ── the interior ────────────────────────────────────────────────────────────
local shellObj, laptopObj

local function stand(p, h)
    local ped, o = PlayerPedId(), origin()
    SetEntityCoordsNoOffset(ped, o.x + p.x, o.y + p.y, o.z + (p.z or 0.0) + 1.0, false, false, false)
    SetEntityHeading(ped, h or 0.0)
    SetGameplayCamRelativeHeading(0.0)
end

local function clearRoom()
    World.Clear()
    Target.Remove('laptop') Target.Remove('exit')
    for _, e in pairs({ shellObj, laptopObj }) do if e and DoesEntityExist(e) then DeleteEntity(e) end end
    shellObj, laptopObj = nil, nil
end

local function buildRoom(id)
    local s, o = Config.Shells[id], origin()
    local model = Grid.LoadModel(s.model)
    if not model then return false end
    shellObj = CreateObjectNoOffset(model, o.x, o.y, o.z, false, false, false)
    FreezeEntityPosition(shellObj, true)
    SetEntityHeading(shellObj, 0.0)
    SetModelAsNoLongerNeeded(model)
    local lm = Grid.LoadModel('nz_control_laptop')
    local l = s.laptop
    if lm then
        laptopObj = CreateObjectNoOffset(lm, o.x + l.x, o.y + l.y, o.z + l.z, false, false, false)
        SetEntityHeading(laptopObj, l.h)
        FreezeEntityPosition(laptopObj, true)
        SetModelAsNoLongerNeeded(lm)
    end
    Target.Box('laptop', vector3(o.x + l.x, o.y + l.y, o.z + l.z + 0.15), vector3(0.7, 0.7, 0.6), 0.0, {
        { label = 'Use laptop', icon = 'laptop', onSelect = function() Nui.Laptop() end },
    })
    Target.Box('exit', vector3(o.x + s.door.x, o.y + s.door.y - 0.5, o.z + 1.1), vector3(1.4, 0.9, 2.2), 0.0, {
        { label = 'Leave', icon = 'door-open', onSelect = function() Grid.Leave() end },
    })
    return true
end

local function goTo(e)
    local ped = PlayerPedId()
    RequestCollisionAtCoord(e.x + 0.0, e.y + 0.0, e.z + 0.0)
    SetEntityCoordsNoOffset(ped, e.x + 0.0, e.y + 0.0, e.z + 0.0, false, false, false)
    SetEntityHeading(ped, (e.h or 0.0) + 0.0)
    FreezeEntityPosition(ped, true)
    local stop = GetGameTimer() + 5000
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < stop do Wait(20) end
    FreezeEntityPosition(ped, false)
end

function Grid.Enter(id)
    if Grid.inside or Grid.moving then return end
    Grid.moving = true
    -- whatever goes wrong on the way in must not block the next try
    SetTimeout(30000, function() if Grid.moving and not Grid.inside then Grid.moving = false FreezeEntityPosition(PlayerPedId(), false) if IsScreenFadedOut() then DoScreenFadeIn(500) end end end)
    local d = Grid.Try('enter', { id = id })
    if not d then Grid.moving = false return end
    fade(true)
    -- if the game closes in here, the next login starts at the entrance instead of under the map
    SetResourceKvp('nayzeee-cryptominig:back', json.encode(d.back))
    FreezeEntityPosition(PlayerPedId(), true)
    Grid.inside = { id = id, shell = d.shell, label = d.label }
    if not buildRoom(d.shell) then
        clearRoom()
        Grid.inside, Grid.moving = nil, false
        FreezeEntityPosition(PlayerPedId(), false)
        Grid.Call('leave')
        goTo(d.back)
        DeleteResourceKvp('nayzeee-cryptominig:back')
        fade(false)
        Grid.Toast('error', 'Interior missing', ('The model %s is not streamed. Start the companion map resource.'):format(Config.Shells[d.shell].model), 9000)
        return
    end
    stand(Config.Shells[d.shell].door, Config.Shells[d.shell].door.h)
    World.Apply(d.world)
    Config.OnInterior(true)
    Wait(400)
    FreezeEntityPosition(PlayerPedId(), false)
    Grid.moving = false
    fade(false)
    -- one check every two seconds while inside: back to the door if somebody falls out of the shell
    CreateThread(function()
        while Grid.inside do
            Wait(2000)
            if Grid.inside and not Grid.moving and GetEntityCoords(PlayerPedId()).z < origin().z - 4.0 then stand(Config.Shells[Grid.inside.shell].door) end
        end
    end)
end

local function outside(back)
    if not Grid.inside then return end
    Nui.Close()
    Ghost.Cancel()
    Bench.Abort()
    Grid.moving = true
    if back then fade(true) end
    Grid.inside = nil
    clearRoom()
    if back then goTo(back) end
    DeleteResourceKvp('nayzeee-cryptominig:back')
    Config.OnInterior(false)
    Grid.moving = false
    fade(false)
end

function Grid.Leave()
    if not Grid.inside or Grid.moving then return end
    local d = Grid.Try('leave')
    if d then outside(d.back) end
end

-- the server put us out: removed from the crew, facility deleted, or (without a position) we are already somewhere else
RegisterNetEvent('nayzeee-cryptominig:leave', function(back) outside(back) end)

RegisterNetEvent('nayzeee-cryptominig:world', function(list)
    if not Grid.inside then return end
    World.Apply(list)
    Bench.Refresh()
end)

RegisterNetEvent('nayzeee-cryptominig:useItem', function(item, serial)
    if not Grid.inside then return Grid.Toast('info', nil, 'You can only set this up inside a facility') end
    if Grid.Busy() then return end
    if not serial then
        local d = Grid.Try('carried', { item = item })
        if not d then return end
        serial = d.serial
    end
    Ghost.Place(item, serial)
end)

-- ox_inventory: client = { export = 'nayzeee-cryptominig.useItem' }
local function useItem(data, slot)
    local meta = slot and slot.metadata or data and data.metadata or {}
    TriggerEvent('nayzeee-cryptominig:useItem', data.name, meta.serial)
end
exports('useItem', useItem)

local function isInside() return Grid.inside and Grid.inside.id or nil end
exports('IsInside', isInside)

-- item definitions and scripts made for the earlier resource name keep working
if GetResourceState('nz_grid') ~= 'started' then
    AddEventHandler('__cfx_export_nz_grid_useItem', function(set) set(useItem) end)
    AddEventHandler('__cfx_export_nz_grid_IsInside', function(set) set(isInside) end)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────
local greeted, recoverUntil

-- Quit or crashed inside: the framework saved a position under the map. It may still be moving the
-- character when it reports "loaded" (or the player sits in character selection), so keep looking for a while.
local function recover()
    local running = recoverUntil ~= nil
    recoverUntil = GetGameTimer() + 60000
    if running then return end
    CreateThread(function()
        while GetGameTimer() < recoverUntil and not Grid.inside do
            local back = GetResourceKvpString('nayzeee-cryptominig:back')
            if not back then break end
            if #(GetEntityCoords(PlayerPedId()) - origin()) < 80.0 then
                goTo(json.decode(back))
                DeleteResourceKvp('nayzeee-cryptominig:back')
                break
            end
            Wait(500)
        end
        recoverUntil = nil
    end)
end

Bridge.OnLoaded(function()
    if not greeted then
        greeted = true
        TriggerServerEvent('nayzeee-cryptominig:hello')
    end
    recover()
end)

Bridge.OnUnload(function()
    greeted = false
    if Grid.inside then
        Nui.Close()
        Ghost.Cancel()
        Bench.Abort()
        Grid.inside = nil
        clearRoom()
        Config.OnInterior(false)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    Target.Clear()
    for _, b in ipairs(blips) do RemoveBlip(b) end
    if Grid.inside then
        local back = GetResourceKvpString('nayzeee-cryptominig:back')
        clearRoom()
        Ghost.Cancel()
        Bench.Abort()
        if back then
            local e = json.decode(back)
            SetEntityCoordsNoOffset(PlayerPedId(), e.x + 0.0, e.y + 0.0, e.z + 0.0, false, false, false)
            DeleteResourceKvp('nayzeee-cryptominig:back')
        end
        FreezeEntityPosition(PlayerPedId(), false)
        DoScreenFadeIn(0)
    end
    SetNuiFocus(false, false)
end)
