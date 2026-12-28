--[[
    nayzeee-cryptomining - the hands-on steps behind every part. The server adds up their time, the client
    plays them in this order, the panel shows their names.

    kind: place  the part hovers over its seat and is lowered      latch / clips  open or close
          paste  a pea of compound on the processor                cooler         the processor cooler is put on
          riser, plug  cables of a graphics card                   screw          one turn of the screwdriver
]]

Assembly = {}

local function screws(out, set, label, units)
    local list, n = Props.Screws[set] or {}, 0
    for u = 1, units or 1 do
        for i = 1, #list do
            n = n + 1
            out[#out + 1] = { kind = 'screw', set = set, unit = u, index = i, seconds = Config.Bench.screwSeconds, label = ('%s %d'):format(label, n) }
        end
    end
end

local BUILD = {
    mobo = function(o, s)
        o[1] = { kind = 'place', seconds = s, label = 'Place the motherboard' }
        screws(o, 'mobo', 'Tighten mounting screw')
    end,
    cpu = function(o, s)
        local a = Config.Bench.actionSeconds
        o[1] = { kind = 'latch', open = true, seconds = a, label = 'Open the CPU socket latch' }
        o[2] = { kind = 'place', seconds = s, label = 'Align and seat the processor' }
        o[3] = { kind = 'latch', open = false, seconds = a, label = 'Close the socket latch' }
        o[4] = { kind = 'paste', seconds = Config.Bench.pasteSeconds, label = 'Apply thermal paste' }
        o[5] = { kind = 'cooler', seconds = Config.Bench.coolerSeconds, label = 'Mount the CPU cooler' }
        screws(o, 'cooler', 'Tighten cooler screw')
    end,
    ram = function(o, s)
        local a = Config.Bench.actionSeconds
        o[1] = { kind = 'clips', open = true, seconds = a, label = 'Open both memory clips' }
        o[2] = { kind = 'place', seconds = s, label = 'Align and seat the memory' }
        o[3] = { kind = 'clips', open = false, seconds = a, label = 'Close both memory clips' }
    end,
    m2 = function(o, s)
        o[1] = { kind = 'place', seconds = s, label = 'Align and seat the M.2 drive' }
        screws(o, 'm2', 'Tighten drive screw')
    end,
    psu = function(o, s)
        o[1] = { kind = 'place', seconds = s, label = 'Align and seat the power supply' }
        screws(o, 'psu', 'Tighten mounting screw', 2)
    end,
    cooling = function(o, s)
        o[1] = { kind = 'place', seconds = s, label = 'Hang the cooling bank' }
        screws(o, 'cooling', 'Tighten mounting screw')
    end,
    gpu = function(o, s)
        o[1] = { kind = 'riser', seconds = Config.Bench.riserSeconds, label = 'Plug the PCIe riser in', auto = true }
        o[2] = { kind = 'place', seconds = s, label = 'Seat the graphics card', auto = true }
        o[3] = { kind = 'plug', seconds = Config.Bench.plugSeconds, label = 'Connect the power cable', auto = true }
    end,
}

function Assembly.Steps(cat)
    local out = {}
    if BUILD[cat] then BUILD[cat](out, Config.Bench.seconds[cat]) end
    return out
end

--- Seconds of work for a part, before the workbench level
function Assembly.Seconds(cat)
    local n = 0
    for _, s in ipairs(Assembly.Steps(cat)) do n = n + s.seconds end
    return n
end

--- Names per category for the checklist
function Assembly.Labels()
    local out = {}
    for cat in pairs(BUILD) do
        out[cat] = {}
        for i, s in ipairs(Assembly.Steps(cat)) do out[cat][i] = s.label end
    end
    return out
end
