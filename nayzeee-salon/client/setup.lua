-- Admin tools: place the salon in any interior, check props, tune attachments.
local LABELS = {
    { 'entrance', 'Entrance: middle of the doorway, facing the street' },
    { 'door', 'Door sign: where it hangs, facing the street', eye = true },
    { 'hall', 'The way in for clients: open floor, from the door inwards', many = true },
    { 'reception', 'Reception: where people stand to use the desk, back to the counter' },
    { 'chairs', 'Styling chairs: facing the way the client faces', many = true },
    { 'basins', 'Wash basins: head end, facing the way the client faces', many = true },
    { 'desks', 'Nail tables: middle of the table, facing the client side', many = true },
    { 'colourShelf', 'Colour shelf: back against the shelf, facing the room' },
    { 'polishWall', 'Polish wall: back against the wall, facing the room' },
    { 'rack', 'Stock room rack: back against it' },
    { 'bin', 'Stock room bin' },
    { 'dock', 'Vacuum dock: back against the wall' },
    { 'waiting', 'Waiting seats: facing the way the client faces', many = true },
    { 'kiosk', 'Nail art machine: back against the wall' },
    { 'dropBox', 'Kerb outside the door where boxes are left' },
    { 'clientSpawn', 'Street: where walk-ins appear' },
    { 'clientExit', 'Street: where they walk off to' },
    { 'truckSpawn', 'Road: where the truck appears' },
    { 'truckStop', 'Road: where it parks, facing the way it drives' },
    { 'truckExit', 'Road: where it leaves to' },
}

local function here(eye)
    local p, me = GetEntityCoords(PlayerPedId()), PlayerPedId()
    local r = function(v) return math.floor(v * 1000 + 0.5) / 1000 end
    return { x = r(p.x), y = r(p.y), z = r(p.z + (eye and 0.55 or -1.0)), w = r(GetEntityHeading(me)) }
end

--- Walk through the stations. E saves this spot, G adds another of the same
--- kind, F keeps what is there and moves on, Backspace stops.
local setting = false
local function setup(salon)
    if setting then return end
    setting, C.busy = true, true
    Interact.refresh()
    local i, missing = 1, nil
    while setting and i <= #LABELS do
        local L, list, nextOne = LABELS[i], {}, false
        while setting and not nextOne do
            Wait(0)
            DisableControlAction(0, 38, true); DisableControlAction(0, 47, true); DisableControlAction(0, 23, true)
            Guide({ title = ('Station %d of %d'):format(i, #LABELS), hint = L[2], rows = L.many and { { 'E', 'Save' }, { 'G', ('Add another (%d placed)'):format(#list) }, { 'F', 'Skip' }, { 'Backspace', 'Stop' } } or { { 'E', 'Save here' }, { 'F', 'Skip' }, { 'Backspace', 'Stop' } } })
            local p = here(L.eye)
            local f = V.heading(p.w) * 0.6
            DrawLine(p.x, p.y, p.z + 0.02, p.x + f.x, p.y + f.y, p.z + 0.02, 216, 169, 103, 255)
            local add, save = IsDisabledControlJustPressed(0, 47), IsDisabledControlJustPressed(0, 38)
            if L.many and add then list[#list + 1] = p; Toast(('%d placed. G adds another, E saves.'):format(#list)) end
            if save then
                if L.many and #list == 0 then list[1] = p end
                missing = Call('setup:save', { salon = salon, key = L[1], value = L.many and list or p })
                nextOne = missing ~= nil
            end
            if IsDisabledControlJustPressed(0, 23) then nextOne = true end
            if IsControlJustPressed(0, 194) then setting = false end
        end
        i = i + 1
    end
    setting, C.busy = false, false
    Guide(nil)
    Toast(missing and not missing.live and 'Saved. The salon opens once every station is placed.' or 'Setup closed. Everything you saved is live.')
end

local function export(salon)
    local layout = C.layouts[salon]
    if not layout then return Toast('That salon is not fully placed yet.') end
    local function row(p) return ('{ x = %.3f, y = %.3f, z = %.3f, w = %.2f }'):format(p.x, p.y, p.z, p.w) end
    local out = { ('Config.Salons.%s.layout = {'):format(salon) }
    for _, L in ipairs(LABELS) do
        local v = layout[L[1]]
        if v and v.x then out[#out + 1] = ('    %s = %s,'):format(L[1], row(v)) else
            local rows = {}
            for _, p in ipairs(v) do rows[#rows + 1] = row(p) end
            out[#out + 1] = ('    %s = { %s },'):format(L[1], table.concat(rows, ', '))
        end
    end
    out[#out + 1] = '}'
    print(table.concat(out, '\n'))
    Toast('Layout printed to the F8 console.')
end

--- Arrows move, Page Up/Down lift, hold Shift to rotate instead. Enter prints.
local function attach(name)
    if not name or not Config.Attach[name] then
        local names = {}
        for k in pairs(Config.Attach) do names[#names + 1] = k end
        table.sort(names)
        return Toast('Use /salonattach with one of: ' .. table.concat(names, ', '))
    end
    local ped = PlayerPedId()
    local o = Props.hold(ped, name)
    if not o then return Toast('That prop has no model on this client.') end
    local custom = Props.isCustom(name)
    local t = { table.unpack(custom and Config.Attach[name].custom or Config.Attach[name].native) }
    Guide({ title = name, hint = 'Arrows and Page Up/Down move. Hold Shift to rotate. Enter prints, Backspace cancels' })
    local keys = { { 174, 1, -1 }, { 175, 1, 1 }, { 172, 2, 1 }, { 173, 2, -1 }, { 10, 3, 1 }, { 11, 3, -1 } }
    while true do
        Wait(0)
        local rot = IsControlPressed(0, 21)
        for _, k in ipairs(keys) do
            if IsControlPressed(0, k[1]) then
                local i = k[2] + (rot and 3 or 0)
                t[i] = t[i] + k[3] * GetFrameTime() * (rot and 60.0 or 0.12)
                Props.attach(o, ped, name, t)
            end
        end
        if IsControlJustPressed(0, 191) then
            print(('%s = { bone = %d, %s = { %.3f, %.3f, %.3f, %.1f, %.1f, %.1f } }'):format(name, Config.Attach[name].bone, custom and 'custom' or 'native', table.unpack(t)))
            Toast('Offsets printed to the F8 console.')
            break
        end
        if IsControlJustPressed(0, 194) then break end
    end
    Guide(nil)
    DeleteEntity(o)
end

RegisterNetEvent('nz_salon:admin', function(cmd, arg)
    if cmd == 'salonsetup' then setup(arg)
    elseif cmd == 'salonexport' then export(arg)
    elseif cmd == 'salonprops' then Props.report()
    elseif cmd == 'salonattach' then attach(arg)
    elseif cmd == 'nailfit' then Nails.tune() end
end)
