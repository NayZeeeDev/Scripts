--[[ Facilities: the laptop pages, the read-only ledger, the door camera, and the bridge between pages and server ]]

Laptop = {}

local O, C = Config.Ops, Catalog
local viewing = false

local function open(kind, data)
    Site.open = kind
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'ops', kind = kind, data = data })
end
Laptop.Show = open

--- Straight in front of the screen, as close as the desktop of the page is large: the page then sits exactly on the
--- glass, and the idle picture (web/screen.html) shows the same desktop until it appears
local function sit(ms)
    local ent = World.LaptopEntity()
    if not ent then return false end
    local L, fov = C.Laptop, 40.0
    local d = L.h / 2 / math.tan(math.rad(fov / 2)) / (0.90 * math.min(1.0, GetAspectRatio(false) / (16 / 9)))
    local from = GetOffsetFromEntityInWorldCoords(ent, L.at[1] + L.normal[1] * d, L.at[2] + L.normal[2] * d, L.at[3] + L.normal[3] * d)
    Site.Camera(from, GetOffsetFromEntityInWorldCoords(ent, L.at[1], L.at[2], L.at[3]), fov, ms)
    return true
end

--- computer = opened with /mwcomputer: no walk to the desk, no camera
function Laptop.Open(computer)
    if not Site.inside or Site.Busy() then return end
    local d = Site.Try('open', { computer = computer })
    if not d then return end
    Site.open = 'laptop' -- nothing else may start during the glide
    if not computer and sit(900) then
        Site.Anim('anim@heists@prison_heiststation@cop_reactions', 'cop_b_idle')
        Wait(620)
        if Site.open ~= 'laptop' then return end
        SetEntityAlpha(PlayerPedId(), 0, false) -- the camera is where the head is
        d.seated = true
    end
    open('laptop', d)
end

function Laptop.Ledger()
    if Site.Busy() then return end
    local d = Site.Try('ledger:open')
    if d then open('ledger', d) end
end

local function camera(on)
    if on then
        local r = Site.Try('camera', { on = true })
        if not r then return false end
        local e = r.entrance
        local a = math.rad((e.h or 0.0) + 30.0)
        viewing = true
        ResetEntityAlpha(PlayerPedId())
        SetFocusPosAndVel(e.x + 0.0, e.y + 0.0, e.z + 0.0, 0.0, 0.0, 0.0)
        Site.Camera(vec3(e.x - math.sin(a) * 4.5, e.y + math.cos(a) * 4.5, e.z + 2.6), vec3(e.x, e.y, e.z), 62.0, 0)
        SetTimecycleModifier('scanline_cam_cheap')
        SetTimecycleModifierStrength(1.0)
        return true
    elseif viewing then
        viewing = false
        ClearFocus()
        SetTimecycleModifier(O.lit)
        SetTimecycleModifierStrength(1.0)
        Site.Call('camera', { on = false })
        if Site.open == 'laptop' and sit(0) then SetEntityAlpha(PlayerPedId(), 0, false) else Site.CameraOff(0) end
    end
    return true
end

--- Closes whatever facility page is open. quiet = the server already knows
function Laptop.Close(quiet)
    local was = Site.open
    if not was then return end
    if viewing then viewing = false ClearFocus() SetTimecycleModifier(O.lit) end
    Site.open = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'opsClose' })
    if was == 'storage' then World.Doors(false) end
    if was == 'laptop' or was == 'ledger' then
        ResetEntityAlpha(PlayerPedId())
        StopAnimTask(PlayerPedId(), 'anim@heists@prison_heiststation@cop_reactions', 'cop_b_idle', 2.0)
        Site.CameraOff(quiet and 0 or 700)
        if not quiet then CreateThread(function() Site.Call('close') end) end
    end
end
RegisterNetEvent('nzmw:ops:closed', function() Laptop.Close(true) end)

---------------------------------------------------------------------------------------------------
-- requests of the pages. The server checks every one of them again.
---------------------------------------------------------------------------------------------------
local PASS = {}
for _, n in ipairs({ 'page', 'wallet:add', 'wallet:take', 'order:create', 'order:cancel', 'order:assign', 'toggle', 'scrap', 'washer:abort', 'washer:plumb', 'washer:open', 'washer:start', 'recipe:save', 'recipe:delete', 'queue:add', 'queue:clear',
    'team:add', 'team:set', 'team:remove', 'skill:unlock', 'contract:accept', 'contract:deliver', 'contract:drop', 'purge', 'ledger:issue', 'facility:sell', 'store:open', 'store:deposit', 'store:withdraw', 'store:collect', 'buyFacility', 'table:open',
    'admin:list', 'admin:create', 'admin:update', 'admin:entrance', 'admin:owner', 'admin:money', 'admin:reset', 'admin:delete', 'admin:finish' }) do PASS[n] = true end

RegisterNUICallback('ops:call', function(d, cb)
    if type(d) ~= 'table' or not PASS[d.name] then return cb({ ok = false, err = 'Not allowed.' }) end
    cb(Site.Call(d.name, d.args))
end)
RegisterNUICallback('ops:close', function(_, cb)
    cb(1)
    if Repair.active then Repair.Stop() elseif Work.active then Work.Stop() else Laptop.Close() end
end)

--- Things that happen on this client only
local LOCAL = {}
RegisterNUICallback('ops:local', function(d, cb)
    local fn = type(d) == 'table' and LOCAL[d.what]
    if not fn then return cb({ ok = false }) end
    cb({ ok = true, data = fn(d) })
end)
function LOCAL.camera(d) return camera(d.on == true) end
function LOCAL.move(d) Laptop.Close() CreateThread(function() Wait(700) Ghost.Move(tonumber(d.id)) end) end
function LOCAL.stow(d) Laptop.Close() CreateThread(function() Wait(700) Work.Stow(tonumber(d.id)) end) end
function LOCAL.dock() Street.Route(O.delivery.dock) UI.toast('Route set', 'The dock is marked on your map.', 'info') return true end
function LOCAL.enter(d) Laptop.Close() CreateThread(function() Street.Enter(d.id) end) end
function LOCAL.breach(d) Laptop.Close() CreateThread(function() Street.Breach(d.id) end) end
function LOCAL.guide() return Guide.Toggle() end
function LOCAL.coords()
    local p = GetEntityCoords(PlayerPedId())
    return { x = NZ.round(p.x, 2), y = NZ.round(p.y, 2), z = NZ.round(p.z, 2), h = NZ.round(GetEntityHeading(PlayerPedId()), 1) }
end
function LOCAL.teleport(d)
    local r = Site.Try('admin:teleport', { id = d.id })
    if not r then return false end
    if Site.inside then Site.Leave() end
    Laptop.Close()
    DoScreenFadeOut(250) while not IsScreenFadedOut() do Wait(10) end
    SetEntityCoords(PlayerPedId(), r.to.x + 0.0, r.to.y + 0.0, r.to.z + 0.0, false, false, false, false)
    Wait(600) DoScreenFadeIn(400)
    return true
end
--- The registry steps aside while an entrance is picked in the world
function LOCAL.pick()
    if Site.inside then UI.toast(nil, 'Go outside first.', 'warning') return nil end
    SetNuiFocus(false, false)
    Wait(150)
    local r = Street.Pick()
    if Site.open == 'admin' then SetNuiFocus(true, true) end
    return r
end
Laptop.Local = LOCAL
