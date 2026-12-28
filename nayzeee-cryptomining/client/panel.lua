--[[
    nayzeee-cryptomining - at the breaker panel: the door swings open, the camera moves in, the lever and the
    small breakers are worked by hand
]]

Panel = { open = nil }

local busy

local function refresh()
    local d = Grid.Try('panel:open')
    if not d then return false end
    local mine = {}
    for _, k in ipairs(Room.panels[Panel.open].circuits) do mine[k] = true end
    local list = {}
    for _, c in ipairs(d.list) do if mine[c.id] then list[#list + 1] = c end end
    d.list, d.panel, d.panels = list, Panel.open, #Room.panels
    SendNUIMessage({ action = 'panel', data = d })
    return true
end

function Panel.Open(i)
    local x = Room.panels[i]
    if not x or Panel.open or Grid.Busy() then return end
    Panel.open = i
    if not refresh() then Panel.open = nil return end
    TaskTurnPedToFaceCoord(PlayerPedId(), x.at.x, x.at.y, x.at.z, 600)
    Room.Camera(vector3(x.at.x + 0.26, x.at.y - 1.22, x.at.z + 0.56), vector3(x.at.x + 0.18, x.at.y, x.at.z + 0.49), 46.0, 650)
    SetNuiFocus(true, true)
    Room.Door(i, true)
end

function Panel.Close()
    local i = Panel.open
    if not i then return end
    Panel.open = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'panel' })
    Room.CameraOff(500)
    CreateThread(function() Room.Door(i, false) end)
end

--- After an update from the server
function Panel.Refresh() if Panel.open and not busy then CreateThread(refresh) end end

RegisterNUICallback('panel:set', function(a, cb)
    if not Panel.open or busy then return cb({ ok = false }) end
    busy = true
    local x, ped = Room.panels[Panel.open], PlayerPedId()
    local dict = 'anim@gangops@hanger@fuse_box@'
    if a.circuit == 'main' and Grid.LoadAnim(dict) then
        TaskPlayAnim(ped, dict, 'switch_on', 6.0, -6.0, 1200, 48, 0.0, false, false, false)
        Wait(380)
    end
    local r = Grid.Call('panel:set', { circuit = a.circuit, on = a.on == true })
    if a.circuit == 'main' then Room.Sound(r.ok and a.on and 'lever_on' or 'lever_off', x.at, 0.9) else Room.Sound('switch', x.at, 0.8) end
    if r.ok and r.data then Room.Apply(r.data.room) Guide.Show(r.data.room.guide) else Grid.Toast('error', nil, r.err) end
    Wait(250)
    busy = false
    if Panel.open and not refresh() then Panel.Close() end
    cb({ ok = r.ok })
end)
