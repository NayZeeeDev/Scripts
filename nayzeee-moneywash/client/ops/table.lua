--[[ Facilities: standing at a machine. Washer controls, storage, and the packing table with the cash counter. ]]

Work = { active = nil }

local C = Catalog
local scene -- props and state of the counting scene

local function at(ent, v) return GetOffsetFromEntityInWorldCoords(ent, v[1] + 0.0, v[2] + 0.0, v[3] + 0.0) end

function Work.Washer(id)
    if Site.Busy() then return end
    local d = Site.Try('washer:open', { id = id })
    if d then Laptop.Show('washer', d) end
end
function Work.Storage(tab)
    if Site.Busy() then return end
    local d = Site.Try('store:open')
    if d then d.tab = tab Laptop.Show('storage', d) end
end
function Work.Seize()
    Site.Anim('anim@heists@ornate_bank@grab_cash', 'grab')
    local ok = UI.progress('Bagging the cash', 9000)
    U.stopPed()
    local r = ok and Site.Try('seize')
    if r then UI.toast('Cash seized', NZ.money(r.amount) .. ' taken as evidence.', 'success') end
end
function Work.Empty(id)
    if Site.Busy() then return end
    local ent = World.Entity(id)
    if ent then TaskTurnPedToFaceEntity(PlayerPedId(), ent, 500) end
    Site.Anim('anim@heists@ornate_bank@grab_cash', 'grab')
    local ok = UI.progress('Emptying the drum', 3500)
    U.stopPed()
    local r = ok and Site.Try('washer:collect', { id = id })
    if r then UI.toast('Wash collected', NZ.money(r.clean) .. ' is on the packing table. Count it next.', 'success') end
end
function Work.Stow(id)
    if Site.Busy() then return end
    local e = World.list[id]
    if not e or not Site.Try('move:check', { id = id }) then return end
    Site.Anim('mini@repair', 'fixing_a_ped')
    local ok = UI.progress('Packing up ' .. C.Items[e.item].label, 4500)
    U.stopPed()
    if ok and Site.Try('stow', { id = id }) then UI.toast(nil, C.Items[e.item].label .. ' is back in its crate.', 'success') end
end

---------------------------------------------------------------------------------------------------
-- packing table
---------------------------------------------------------------------------------------------------
function Work.Table(id)
    if Site.Busy() then return end
    local d = Site.Try('table:open')
    if not d then return end
    d.id = id
    Laptop.Show('table', d)
end

--- Points of the scene on the screen, 0..1
local function project(points)
    local out = {}
    for k, p in pairs(points) do
        local on, x, y = GetScreenCoordFromWorldCoord(p.x, p.y, p.z)
        out[k] = { x = on and x or -1, y = on and y or -1 }
    end
    return out
end
Work.Project = project

local function clear()
    if not scene then return end
    for _, e in pairs(scene.objs) do Site.Del(e) end
    scene = nil
end

function Work.Stop()
    if not Work.active then return end
    Work.active = nil
    clear()
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'counter' })
    Site.CameraOff(500)
    ResetEntityAlpha(PlayerPedId())
    CreateThread(function() Site.Call('job:cancel') end)
end

--- The counting itself: load the bundles, press start, watch the notes run
local function count(id)
    local ent, T = World.Entity(id), C.Table
    if not ent then return end
    local r = Site.Try('count:start')
    if not r then return end
    Work.active = 'count'
    scene = { ent = ent, id = id, amount = r.amount, bundles = r.bundles, loaded = 0, objs = {} }
    TaskTurnPedToFaceEntity(PlayerPedId(), ent, 500)
    Site.Camera(at(ent, { 0.06, -0.92, 1.72 }), at(ent, { 0.02, 0.0, 0.94 }), 42.0, 700)
    for i = 1, r.bundles do scene.objs[i] = Site.Put('nzmw_bundle', at(ent, T.bundles[i]), GetEntityHeading(ent), false) end
    SetEntityAlpha(PlayerPedId(), 60, false)
    Wait(720)
    if Work.active ~= 'count' then return end
    SetNuiFocus(true, true)
    local pts = { feed = at(ent, T.feed), key = at(ent, T.key) }
    for i = 1, r.bundles do pts['b' .. i] = at(ent, T.bundles[i]) end
    SendNUIMessage({ action = 'counter', data = { amount = r.amount, bundles = r.bundles, points = project(pts), ms = r.ms } })
end

--- A bundle flies from the table into the feed
Laptop.Local['count:load'] = function(d)
    local s, T = scene, C.Table
    if not s or s.loaded >= s.bundles then return false end
    local n = tonumber(d.n) or s.loaded + 1
    local e = s.objs[n]
    if not e or not DoesEntityExist(e) then return false end
    s.loaded = s.loaded + 1
    local a, b, start = T.bundles[n], T.feed, GetGameTimer()
    while scene == s and DoesEntityExist(e) do
        local t = math.min(1.0, (GetGameTimer() - start) / 420)
        local k = t * t * (3 - 2 * t)
        local p = at(s.ent, { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k + math.sin(t * math.pi) * 0.10 })
        SetEntityCoordsNoOffset(e, p.x, p.y, p.z, false, false, false)
        if t >= 1 then break end
        Wait(0)
    end
    Site.Sound('drop', 0.5)
    return s.loaded
end

Laptop.Local['count:start'] = function()
    local s, T = scene, C.Table
    if not s or s.loaded < s.bundles or s.running then return false end
    s.running = true
    Site.Sound('count', 0.6)
    CreateThread(function()
        local start = GetGameTimer()
        while scene == s and GetGameTimer() - start < 3400 do
            local k = (GetGameTimer() - start) / 3400
            for i = 1, s.bundles do -- the stack in the feed sinks, the one in the tray grows
                local e = s.objs[i]
                if e and DoesEntityExist(e) then
                    local p = at(s.ent, k * s.bundles > i - 0.5 and { T.out[1], T.out[2], T.out[3] + (i - 1) * 0.022 } or { T.feed[1], T.feed[2], T.feed[3] - 0.03 * k })
                    SetEntityCoordsNoOffset(e, p.x, p.y, p.z, false, false, false)
                end
            end
            Wait(0)
        end
    end)
    return true
end

--- Straight on to the storage, with nothing of the counter left on the screen
Laptop.Local['count:finish'] = function()
    if not scene or not scene.running then return false end
    local r = Site.Try('count:finish')
    if not r then Work.Stop() return false end
    Work.active = nil
    clear()
    SendNUIMessage({ action = 'counter' })
    Site.CameraOff(500)
    ResetEntityAlpha(PlayerPedId())
    SetNuiFocus(false, false)
    Site.Sound('done', 0.5)
    UI.toast('Counted', ('%s moved into the storage.'):format(NZ.money(r.amount)), 'success')
    CreateThread(function() Wait(300) if World.Near('storage') then Work.Storage('collect') end end)
    return true
end

function World.Near(cat)
    local me = GetEntityCoords(PlayerPedId())
    for _, e in pairs(World.list) do
        if C.Items[e.item].cat == cat and Fit.Distance(e, me.x - Config.Ops.origin.x, me.y - Config.Ops.origin.y) <= Config.Ops.distance.machine then return e end
    end
end

local function timed(kind, label, args, anim)
    Laptop.Close()
    CreateThread(function()
        Wait(100)
        local r = Site.Try(kind .. ':start', args)
        if not r then return end
        Site.Anim(anim[1], anim[2])
        local ok = UI.progress(label, r.ms)
        U.stopPed()
        if not ok then return Site.Call('job:cancel') end
        local f = Site.Try(kind .. ':finish')
        if not f then return end
        if kind == 'screen' then UI.toast('Bills screened', ('%s sorted, %s rejected.'):format(NZ.money(f.good), NZ.money(f.lost)), 'success')
        else UI.toast('Brick wrapped', ('%s · %s'):format(NZ.money(f.amount), f.serial), 'success') end
    end)
    return true
end
Laptop.Local.count = function(d) Laptop.Close() CreateThread(function() Wait(80) count(tonumber(d.id)) end) end
Laptop.Local.screen = function() return timed('screen', 'Screening bills', nil, { 'anim@amb@business@cfm@cfm_counting_notes@', 'note_counting_v2_counter' }) end
Laptop.Local.wrap = function(d) return timed('wrap', 'Wrapping the stack', { size = d.size }, { 'mini@repair', 'fixing_a_ped' }) end
