--[[
    NAYZEEE TATTOO - Client: stations (NZT.Station)

      Station.Setup()     blips, spawned chairs / printers / dressing, target zones
      Station.Teardown()

    Targets
      seat     Sit down · Change pose · Stand up
      printer  Thermal stencil printer (on-duty artists)
]]

NZT.StationC = {}
local Station = NZT.StationC

local blips = {}
local activePrinter = nil

-- ═══════════════════════════════════════════════════════════════════════════
-- PRINTER
-- ═══════════════════════════════════════════════════════════════════════════

local ZONE_SHORT = {
    ZONE_LEFT_ARM = 'Left arm', ZONE_RIGHT_ARM = 'Right arm', ZONE_TORSO = 'Torso',
    ZONE_HEAD = 'Head & neck', ZONE_LEFT_LEG = 'Left leg', ZONE_RIGHT_LEG = 'Right leg',
}

local function openPrinter(station)
    activePrinter = station
    NZT.UI.Printer(true, {
        title = 'Thermal stencil printer',
        sub = station.label,
        zones = {
            { id = 'ZONE_LEFT_ARM', label = ZONE_SHORT.ZONE_LEFT_ARM, icon = 'hand' },
            { id = 'ZONE_RIGHT_ARM', label = ZONE_SHORT.ZONE_RIGHT_ARM, icon = 'hand' },
            { id = 'ZONE_TORSO', label = ZONE_SHORT.ZONE_TORSO, icon = 'shirt' },
            { id = 'ZONE_HEAD', label = ZONE_SHORT.ZONE_HEAD, icon = 'face' },
            { id = 'ZONE_LEFT_LEG', label = ZONE_SHORT.ZONE_LEFT_LEG, icon = 'walk' },
            { id = 'ZONE_RIGHT_LEG', label = ZONE_SHORT.ZONE_RIGHT_LEG, icon = 'walk' },
        },
        designs = NZT.Catalog.Compact(),
        paper = Config.Printer.requirePaper and (exports.ox_inventory:Search('count', Config.Items.paper) or 0) or nil,
        printTime = Config.Printer.printTime,
    })
end

NZT.UI.OnPrint = function(key)
    local station = activePrinter
    if not station then return { ok = false, error = 'Printer offline' } end
    local a = Config.Anims.print
    local ped = PlayerPedId()
    lib.requestAnimDict(a.dict)
    TaskPlayAnim(ped, a.dict, a.clip, 4.0, 4.0, -1, a.flag or 49, 0.0, false, false, false)
    local res = lib.callback.await(NZT.Event('printer:print'), false, station.id, key)
    StopAnimTask(ped, a.dict, a.clip, 2.0)
    if res and res.ok then
        NZT.UI.Notify('success', 'Stencil printed', ('%s - use it on your customer during a session'):format(res.label or 'Stencil'))
    end
    return res or { ok = false, error = 'No answer from the printer' }
end

-- ═══════════════════════════════════════════════════════════════════════════
-- SETUP
-- ═══════════════════════════════════════════════════════════════════════════

local function seatOptions(station, index, seat)
    local function mine()
        local s = NZT.Chair.Seated()
        return s and s.station == station.id and s.seat == index
    end
    return {
        { name = ('nzt_sit_%s_%d'):format(station.id, index), label = ('Sit down · %s'):format(seat.label or 'Seat'), icon = 'sit', distance = 2.0,
          canInteract = function() return not NZT.Chair.Seated() and not LocalPlayer.state.nztSession end,
          onSelect = function() CreateThread(function() NZT.Chair.Sit(station.id, index) end) end },
        { name = ('nzt_pose_%s_%d'):format(station.id, index), label = 'Change pose', icon = 'user', distance = 2.0,
          canInteract = mine,
          onSelect = function() CreateThread(NZT.Chair.ChangePose) end },
        { name = ('nzt_stand_%s_%d'):format(station.id, index), label = 'Stand up', icon = 'stand', distance = 2.0,
          canInteract = mine,
          onSelect = function() NZT.Chair.Stand() end },
    }
end

function Station.Setup()
    for _, station in ipairs(Config.Stations) do
        if station.blip then
            local b = station.blip
            local c = NZT.Vec(b.coords)
            local blip = AddBlipForCoord(c.x, c.y, c.z)
            SetBlipSprite(blip, b.sprite or 75)
            SetBlipColour(blip, b.color or 1)
            SetBlipScale(blip, b.scale or 0.7)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(station.label)
            EndTextCommandSetBlipName(blip)
            blips[#blips + 1] = blip
        end

        for i, seat in ipairs(station.seats) do
            if seat.spawn then
                local o = NZT.Vec(seat.spawn.offset)
                local c = seat.coords
                NZT.Props.Place(seat.spawn.model, vector3(c.x + o.x, c.y + o.y, c.z + o.z), (c.w + (seat.spawn.heading or 0.0)) % 360.0)
            end
            local c = seat.coords
            Bridge.Target.Sphere(('nzt_seat_%s_%d'):format(station.id, i), vector3(c.x, c.y, c.z + 0.6), 0.9, seatOptions(station, i, seat))
        end

        if station.printer then
            local p = station.printer
            if p.spawn then
                NZT.Props.Place(p.spawn, vector3(p.coords.x, p.coords.y, p.coords.z + (p.zOffset or 0.0)), p.coords.w)
            end
            Bridge.Target.Sphere(('nzt_printer_%s'):format(station.id), vector3(p.coords.x, p.coords.y, p.coords.z + 1.0), 0.7, {
                { name = 'nzt_printer_' .. station.id, label = 'Thermal stencil printer', icon = 'print', distance = Config.Printer.interactDistance,
                  canInteract = function()
                      return Bridge.IsArtist() and Bridge.Grade() >= (Config.Job.printerGrade or 0) and not NZT.Chair.Seated()
                  end,
                  onSelect = function() openPrinter(station) end },
            })
        end

        for _, d in ipairs(station.dressing or {}) do
            NZT.Props.Place(d.model, vector3(d.coords.x, d.coords.y, d.coords.z), d.coords.w)
        end
    end
end

function Station.Teardown()
    for _, b in ipairs(blips) do RemoveBlip(b) end
    blips = {}
    Bridge.Target.RemoveAll()
    NZT.Props.RemovePlaced()
end
