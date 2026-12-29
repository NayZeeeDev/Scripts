--[[ Facilities outside the room: the door, the dock, the step by step card, admin tools and commands ]]

Street = {}
Guide = Guide or {}

local O = Config.Ops

---------------------------------------------------------------------------------------------------
-- the door
---------------------------------------------------------------------------------------------------
function Street.Door(id)
    if Site.Busy() then return end
    local d = Site.Try('door', { id = id })
    if d then Laptop.Show('door', d) end
end
function Street.Enter(id)
    if Site.inside or Site.moving then return end
    local d = Site.Try('enter', { id = id })
    if d then Site.Enter(d) end
end
function Street.Breach(id)
    local s = Site.Try('breach:start', { id = id })
    if not s then return end
    U.playPed(Config.Anims.pry, 1)
    local ok = UI.progress('Forcing the door', s.ms)
    U.stopPed()
    local d = ok and Site.Try('breach:finish')
    if d then Site.Enter(d) end
end

---------------------------------------------------------------------------------------------------
-- the dock
---------------------------------------------------------------------------------------------------
local route, worker, zone
function Street.Route(p)
    if route then RemoveBlip(route) end
    route = AddBlipForCoord(p.x + 0.0, p.y + 0.0, p.z + 0.0)
    SetBlipSprite(route, 478) SetBlipColour(route, 25) SetBlipScale(route, 0.9) SetBlipRoute(route, true)
    BeginTextCommandSetBlipName('STRING') AddTextComponentSubstringPlayerName('Dock pickup') EndTextCommandSetBlipName(route)
end
RegisterNetEvent('nzmw:ops:dock', function(p) Street.Route(p) end)

local function collect()
    if Site.Busy() then return end
    local s = Site.Try('dock:start')
    if not s then return end
    Site.Anim('anim@heists@box_carry@', 'idle')
    local box = Site.Put('nzmw_crate', GetEntityCoords(PlayerPedId()), 0.0, false)
    if box then AttachEntityToEntity(box, PlayerPedId(), GetPedBoneIndex(PlayerPedId(), 60309), 0.025, 0.08, 0.255, -145.0, 290.0, 0.0, true, true, false, false, 2, true) end
    local ok = UI.progress(('Loading shipment %d'):format(s.id), s.ms)
    Site.Del(box)
    U.stopPed()
    if not ok then return Site.Call('dock:cancel') end
    local r = Site.Try('dock:finish')
    if not r then return end
    if r.rest then UI.toast('Partly loaded', 'Your hands are full. Come back for the rest.', 'warning', 8000)
    else
        if route then RemoveBlip(route) route = nil end
        UI.toast('Shipment collected', ('%d items for %s. Use each crate inside the facility.'):format(r.got, r.label), 'success', 9000)
    end
end

local function dockWorker()
    local d = O.delivery.dock
    CreateThread(function()
        while true do
            local near = #(GetEntityCoords(PlayerPedId()) - vec3(d.x, d.y, d.z)) < 60.0
            if near and not worker then
                local hash = Site.Model(O.delivery.worker)
                if hash then
                    worker = CreatePed(4, hash, d.x, d.y, d.z - 1.0, d.w, false, false)
                    SetEntityInvincible(worker, true) FreezeEntityPosition(worker, true) SetBlockingOfNonTemporaryEvents(worker, true)
                    TaskStartScenarioInPlace(worker, 'WORLD_HUMAN_CLIPBOARD', 0, true)
                    SetModelAsNoLongerNeeded(hash)
                end
            elseif not near and worker then DeleteEntity(worker) worker = nil end
            Wait(near and 1500 or 4000)
        end
    end)
    zone = Target.addZone('nzmw_dock', vec3(d.x, d.y, d.z), 1.4, {
        { name = 'collect', label = 'Collect shipment', icon = 'fas fa-box', canInteract = function() return not Site.inside and not Site.Busy() end, onSelect = collect },
    })
end

---------------------------------------------------------------------------------------------------
-- step by step card
---------------------------------------------------------------------------------------------------
local step
local hidden = GetResourceKvpString('nzmw_guide') == 'off'

--- n = number of the step from the server, nil = finished or nothing to show
function Guide.Show(n)
    step = n
    if not n or hidden then SendNUIMessage({ action = 'guide' }) return end
    SendNUIMessage({ action = 'guide', n = n, steps = Catalog.Guide, label = Site.inside and Site.inside.label })
end
function Guide.Toggle()
    hidden = not hidden
    SetResourceKvp('nzmw_guide', hidden and 'off' or 'on')
    Guide.Show(step)
    return not hidden
end

---------------------------------------------------------------------------------------------------
-- picking an entrance in the world
---------------------------------------------------------------------------------------------------
function Street.Pick()
    local ped = PlayerPedId()
    SendNUIMessage({ action = 'keys', title = 'Entrance', keys = { { 'LMB', 'Set here', true }, { 'RMB', 'Cancel' } } })
    local out
    while not Site.inside and not IsEntityDead(ped) do
        Wait(0)
        for _, c in ipairs({ 24, 25, 140, 141, 142, 257, 263, 264, 200, 177 }) do DisableControlAction(0, c, true) end
        local p, h = GetEntityCoords(ped), GetEntityHeading(ped)
        DrawMarker(1, p.x, p.y, p.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.4, 1.4, 0.35, 8, 175, 162, 130, false, false, 2, false, nil, nil, false)
        if IsDisabledControlJustPressed(0, 24) then out = { x = NZ.round(p.x, 2), y = NZ.round(p.y, 2), z = NZ.round(p.z, 2), h = NZ.round(h, 1) } break end
        if IsDisabledControlJustPressed(0, 25) or IsDisabledControlJustPressed(0, 177) then break end
    end
    SendNUIMessage({ action = 'keys' })
    return out
end

---------------------------------------------------------------------------------------------------
-- items and commands
---------------------------------------------------------------------------------------------------
local usedAt = 0
RegisterNetEvent('nzmw:ops:use', function(kind, key)
    if Site.Busy() or GetGameTimer() - usedAt < 700 then return end -- some setups report one use twice
    usedAt = GetGameTimer()
    if kind == 'ledger' then return Laptop.Ledger() end
    if kind == 'brick' then
        Site.Anim('mini@repair', 'fixing_a_ped')
        local ok = UI.progress('Cutting the brick open', 3000)
        U.stopPed()
        local r = ok and Site.Try('brick:open')
        if r then UI.toast('Brick opened', NZ.money(r.amount) .. ' in cash.', 'success') end
        return
    end
    if not Site.inside then return UI.toast(nil, 'You can only set this up inside your facility.', 'info') end
    CreateThread(function() if kind == 'laptop' then Ghost.Laptop() else Ghost.Place(key) end end)
end)

local function admin(create)
    if Site.Busy() then return end
    local d = Site.Try('admin:list')
    if d then d.create = create Laptop.Show('admin', d) end
end

function Street.Init()
    dockWorker()
    local K = O.commands
    local function command(name, help, fn) RegisterCommand(name, function() CreateThread(fn) end, false) TriggerEvent('chat:addSuggestion', '/' .. name, help) end
    command(K.tutorial, 'Facility: show or hide the step by step card', function() UI.toast(nil, Guide.Toggle() and 'The step by step card is on.' or 'The step by step card is hidden.', 'info') end)
    command(K.computer, 'Facility: open the computer from anywhere inside', function() if Site.inside then Laptop.Open(true) else UI.toast(nil, 'You have to be inside your facility.', 'info') end end)
    command(K.admin, 'Facility registry (admins)', function() admin(false) end)
    command(K.creator, 'Create a facility (admins)', function() admin(true) end)
    -- Backspace hides the card, the same key brings it back
    RegisterCommand('+nzmw_guide', function() if step and Site.inside and not Site.Busy() then Guide.Toggle() end end, false)
    RegisterCommand('-nzmw_guide', function() end, false)
    RegisterKeyMapping('+nzmw_guide', 'Facility: hide or show the step by step card', 'keyboard', 'BACK')
end
function Street.Clear()
    if route then RemoveBlip(route) end
    if worker then DeleteEntity(worker) end
    if zone then Target.removeZone(zone) end
end
