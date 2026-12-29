--[[ Facilities, client core: requests, doors, entering and leaving, recovering after a crash ]]

Site = { inside = nil, doors = {}, open = nil, moving = false }

local O = Config.Ops

--- Asks the server. Returns { ok, data, err }. Only from a thread.
function Site.Call(name, args)
    return lib.callback.await('nzmw:ops', false, name, args or {}) or { ok = false, err = 'The server did not answer.' }
end
--- Same, but tells the player when it did not work. Returns the data, or true.
function Site.Try(name, args)
    local r = Site.Call(name, args)
    if not r.ok then UI.toast(nil, r.err, 'error') return nil end
    return r.data == nil and true or r.data
end

function Site.Busy()
    return U.busy or UI.isOpen() or Site.open ~= nil or Site.moving or Ghost.active or Repair.active ~= nil or Work.active ~= nil or IsPauseMenuActive() or IsEntityDead(PlayerPedId())
end

function Site.World(x, y, z) return vec3(O.origin.x + x, O.origin.y + y, O.origin.z + (z or 0.0)) end

function Site.Model(model)
    local hash = U.hash(model)
    if not IsModelInCdimage(hash) then NZ.dbg('model not streamed', model) return nil end
    RequestModel(hash)
    local stop = GetGameTimer() + 8000
    while not HasModelLoaded(hash) do if GetGameTimer() > stop then return nil end Wait(10) end
    return hash
end
function Site.Put(model, at, heading, solid)
    local hash = Site.Model(model)
    if not hash then return nil end
    local e = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)
    SetEntityHeading(e, (heading or 0) + 0.0)
    FreezeEntityPosition(e, true)
    if solid == false then SetEntityCollision(e, false, false) end
    SetModelAsNoLongerNeeded(hash)
    return e
end
function Site.Del(e) if e and DoesEntityExist(e) then DeleteEntity(e) end end
function Site.Anim(dict, name, flag)
    RequestAnimDict(dict)
    local stop = GetGameTimer() + 3000
    while not HasAnimDictLoaded(dict) do if GetGameTimer() > stop then return end Wait(10) end
    TaskPlayAnim(PlayerPedId(), dict, name, 4.0, -4.0, -1, flag or 49, 0.0, false, false, false)
end

--- Sound of the page. at = place in the world, quieter with distance
function Site.Sound(name, volume, at, loop)
    local v = volume or 0.5
    if at then v = v * math.max(0.0, 1.0 - #(GetEntityCoords(PlayerPedId()) - at) / 18.0) end
    if v > 0.02 then SendNUIMessage({ action = 'sound', name = name, volume = v, loop = loop }) end
end

---------------------------------------------------------------------------------------------------
-- camera, shared by laptop, table and repair
---------------------------------------------------------------------------------------------------
local cam
function Site.Camera(pos, at, fov, ms)
    local n = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', pos.x, pos.y, pos.z, 0.0, 0.0, 0.0, (fov or 45.0) + 0.0, false, 2)
    SetCamNearClip(n, 0.03)
    PointCamAtCoord(n, at.x, at.y, at.z)
    if cam then
        local old = cam
        if ms > 0 then SetCamActiveWithInterp(n, old, ms, 1, 1) else SetCamActive(n, true) end
        SetTimeout(ms + 50, function() DestroyCam(old, false) end)
    else
        SetCamActive(n, true)
        RenderScriptCams(true, ms > 0, ms, true, false)
    end
    cam = n
end
function Site.CameraOff(ms)
    if not cam then return end
    RenderScriptCams(false, (ms or 0) > 0, ms or 0, true, false)
    DestroyCam(cam, false)
    cam = nil
end

---------------------------------------------------------------------------------------------------
-- doors
---------------------------------------------------------------------------------------------------
local blips, zones = {}, {}

RegisterNetEvent('nzmw:ops:doors', function(list)
    for _, b in ipairs(blips) do RemoveBlip(b) end
    for _, z in ipairs(zones) do Target.removeZone(z) end
    blips, zones, Site.doors = {}, {}, {}
    for _, d in ipairs(list) do
        Site.doors[d.id] = d
        local e = d.entrance
        if O.blip.enabled then
            local s = d.sale and O.blip.sale or O.blip.owned
            local b = AddBlipForCoord(e.x + 0.0, e.y + 0.0, e.z + 0.0)
            SetBlipSprite(b, s.sprite) SetBlipColour(b, s.colour) SetBlipScale(b, s.scale) SetBlipAsShortRange(b, true)
            BeginTextCommandSetBlipName('STRING') AddTextComponentSubstringPlayerName(d.sale and 'Facility for sale' or 'Facility') EndTextCommandSetBlipName(b)
            blips[#blips + 1] = b
        end
        zones[#zones + 1] = Target.addZone('nzmw_ops_door' .. d.id, vec3(e.x, e.y, e.z), 1.3, {
            { name = 'door', label = d.sale and 'View facility' or 'Facility door', icon = 'fas fa-warehouse', canInteract = function() return not Site.inside and not Site.Busy() end, onSelect = function() Street.Door(d.id) end },
        })
    end
end)

---------------------------------------------------------------------------------------------------
-- in and out
---------------------------------------------------------------------------------------------------
local BACK = 'nzmw_ops_back'

local function fade(out)
    if out then DoScreenFadeOut(350) while not IsScreenFadedOut() do Wait(10) end else DoScreenFadeIn(500) end
end
local function stand(p, h)
    local ped, at = PlayerPedId(), Site.World(p.x, p.y, (p.z or 0.0) + 1.0)
    SetEntityCoordsNoOffset(ped, at.x, at.y, at.z, false, false, false)
    SetEntityHeading(ped, h or 0.0)
    SetGameplayCamRelativeHeading(0.0)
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

--- d = answer of 'enter' or 'breach:finish'
function Site.Enter(d)
    if Site.inside or Site.moving then return end
    Site.moving = true
    fade(true)
    -- if the game closes in here, the next login starts at the door and not under the map
    SetResourceKvp(BACK, json.encode(d.back))
    local ped, shell = PlayerPedId(), Config.Shells[d.shell]
    FreezeEntityPosition(ped, true)
    Site.inside = { id = d.id, shell = d.shell, label = d.label, role = d.role, how = d.how, back = d.back }
    if not World.Build(d.shell) then
        World.Clear()
        Site.inside, Site.moving = nil, false
        Site.Call('leave')
        goTo(d.back)
        DeleteResourceKvp(BACK)
        fade(false)
        UI.toast('Interior missing', ('The model %s is not streamed. Check the stream folder of this resource.'):format(shell.model), 'error', 9000)
        return
    end
    stand(shell.door, shell.door.h)
    World.Apply(d.world)
    Guide.Show(d.guide)
    O.onInterior(true)
    Wait(400)
    FreezeEntityPosition(PlayerPedId(), false)
    Site.moving = false
    fade(false)
    CreateThread(function() -- back to the door if somebody falls out of the shell
        while Site.inside do
            Wait(2000)
            if Site.inside and not Site.moving and GetEntityCoords(PlayerPedId()).z < O.origin.z - 4.0 then stand(shell.door) end
        end
    end)
end

local function drop()
    Laptop.Close(true)
    Ghost.Cancel()
    Repair.Stop()
    Work.Stop()
    Site.CameraOff(0)
end

--- back = where to go, nil = we are already somewhere else
function Site.Out(back)
    if not Site.inside then return end
    drop()
    Site.moving = true
    if back then fade(true) end
    Site.inside = nil
    World.Clear()
    Guide.Show(nil)
    if back then goTo(back) end
    DeleteResourceKvp(BACK)
    O.onInterior(false)
    Site.moving = false
    fade(false)
end

function Site.Leave()
    if not Site.inside or Site.moving then return end
    local d = Site.Try('leave')
    if d then Site.Out(d.back) end
end

RegisterNetEvent('nzmw:ops:out', function(back) Site.Out(back) end)
RegisterNetEvent('nzmw:ops:world', function(world, guide)
    if not Site.inside then return end
    World.Apply(world)
    Guide.Show(guide)
end)
RegisterNetEvent('nzmw:ops:view', function(v) if Site.open == 'laptop' or Site.open == 'ledger' then SendNUIMessage({ action = 'opsPush', data = v }) end end)

function Site.Init()
    if not O.enabled then return end
    local d = Site.Call('doors')
    local tries = 0
    while not d.ok and tries < 20 do Wait(3000) tries = tries + 1 d = Site.Call('doors') end
    if d.ok then
        TriggerEvent('nzmw:ops:doors', d.data.doors)
        Site.admin = d.data.admin
    end
    Street.Init()
    -- quit or crashed inside: the framework saved a position under the map
    local stop = GetGameTimer() + 60000
    while GetGameTimer() < stop and not Site.inside do
        local back = GetResourceKvpString(BACK)
        if not back then break end
        if #(GetEntityCoords(PlayerPedId()) - O.origin) < 80.0 then goTo(json.decode(back)) DeleteResourceKvp(BACK) break end
        Wait(500)
    end
end

AddEventHandler('onResourceStop', function(res)
    if res ~= NZ.Resource then return end
    for _, b in ipairs(blips) do RemoveBlip(b) end
    Street.Clear()
    if Site.inside then
        local back = Site.inside.back
        drop()
        World.Clear()
        SetEntityCoordsNoOffset(PlayerPedId(), back.x + 0.0, back.y + 0.0, back.z + 0.0, false, false, false)
        FreezeEntityPosition(PlayerPedId(), false)
        DeleteResourceKvp(BACK)
        DoScreenFadeIn(0)
    end
    SetNuiFocus(false, false)
end)
