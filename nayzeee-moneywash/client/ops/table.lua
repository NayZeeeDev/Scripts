--[[ Facilities: standing at a machine. Washer controls, storage, and the packing table with the cash counter. ]]

Work = { active = nil }

local C = Catalog
function Work.Washer(id)
    if Site.Busy() then return end
    local d = Site.Try('washer:open', { id = id })
    if d then Laptop.Show('washer', d) end
end
function Work.Storage(tab)
    if Site.Busy() then return end
    local d = Site.Try('store:open')
    if d then d.tab = tab World.Doors(true) Laptop.Show('storage', d) end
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
    Money.Hand(true)
    local ok = UI.progress('Emptying the drum', 3500)
    Money.Hand(false)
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

--- done = the server already closed the job
function Work.Stop(done)
    if not Work.active then return end
    Work.active = nil
    Count.Stop()
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'counter' })
    Site.CameraOff(500)
    ResetEntityAlpha(PlayerPedId())
    if not done then CreateThread(function() Site.Call('job:cancel') end) end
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
Laptop.Local.count = function(d)
    Laptop.Close()
    CreateThread(function()
        Wait(80)
        if Site.Busy() then return end
        local t = Site.Try('table:open')
        if t then Count.Start(tonumber(d.id), t) end
    end)
end
Laptop.Local.screen = function() return timed('screen', 'Screening bills', nil, { 'anim@amb@business@cfm@cfm_counting_notes@', 'note_counting_v2_counter' }) end
Laptop.Local.wrap = function(d) return timed('wrap', 'Wrapping the stack', { size = d.size }, { 'mini@repair', 'fixing_a_ped' }) end
