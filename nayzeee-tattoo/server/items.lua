--[[
    NAYZEEE TATTOO - Server: items (NZT.Items)

      NZT.Items.Missing(src, step)      → nil | 'Item label'   (first missing requirement)
      NZT.Items.Consume(src, step)      → ok, missingLabel     (checks everything first, then removes)
      NZT.Items.ReadStencil(src, slot)  → design, slotData | nil, reason
      NZT.Items.TakeStencil(src, slot)  → bool
      NZT.Items.GiveStencil(src, design, printedBy)

    Thermal printer callback:  'printer:print' (stationId, designKey) → { ok, error? }
]]

NZT.Items = {}
local Items = NZT.Items

local function itemName(key) return Config.Items[key] end

local function itemLabel(name)
    local ok, def = pcall(function() return exports.ox_inventory:Items(name) end)
    return ok and def and def.label or name
end

function Items.Missing(src, step)
    for _, req in ipairs(Config.StepItems[step] or {}) do
        local name = itemName(req.item)
        local need = math.max(1, req.consume or 0)
        if name and Bridge.Inv.Count(src, name) < need then return itemLabel(name) end
    end
    return nil
end

function Items.Consume(src, step)
    local missing = Items.Missing(src, step)
    if missing then return false, missing end
    for _, req in ipairs(Config.StepItems[step] or {}) do
        local name = itemName(req.item)
        if name and (req.consume or 0) > 0 and not Bridge.Inv.Remove(src, name, req.consume) then
            return false, itemLabel(name)
        end
    end
    return true
end

-- ═══════════════════════════════════════════════════════════════════════════
-- STENCILS
-- ═══════════════════════════════════════════════════════════════════════════

function Items.ReadStencil(src, slot)
    slot = tonumber(slot)
    if not slot then return nil, 'No stencil selected' end
    local data = Bridge.Inv.Slot(src, slot)
    if not data or data.name ~= Config.Items.stencil then return nil, 'That is not a stencil' end
    local md = data.metadata or {}
    local design = NZT.Catalog.Get(md.key)
    if not design then return nil, 'This stencil is unreadable (design no longer in the catalog)' end
    return design, data
end

function Items.TakeStencil(src, slot)
    return Bridge.Inv.Remove(src, Config.Items.stencil, 1, nil, tonumber(slot))
end

function Items.GiveStencil(src, design, printedBy)
    return Bridge.Inv.Add(src, Config.Items.stencil, 1, NZT.Catalog.Metadata(design, printedBy))
end

-- ═══════════════════════════════════════════════════════════════════════════
-- THERMAL PRINTER
-- ═══════════════════════════════════════════════════════════════════════════

local printing = {}   -- src → ms the current print ends (also lets the printer emit sound)

function Items.IsPrinting(src)
    return printing[src] and GetGameTimer() < printing[src] or false
end

lib.callback.register(NZT.Event('printer:print'), function(src, stationId, key)
    local station = NZT.Station(stationId)
    if not (station and station.printer) then return { ok = false, error = 'Unknown printer' } end

    local job = Bridge.GetJob(src)
    if not Bridge.IsArtistJob(job) then return { ok = false, error = 'Only on-duty artists can use the printer' } end
    if Bridge.JobGrade(job) < (Config.Job.printerGrade or 0) then return { ok = false, error = 'Your grade cannot print stencils' } end

    local pos = GetEntityCoords(GetPlayerPed(src))
    if #(pos - NZT.Vec(station.printer.coords)) > Config.Printer.interactDistance + 1.5 then
        return { ok = false, error = 'You are too far from the printer' }
    end
    if Items.IsPrinting(src) then return { ok = false, error = 'The printer is still feeding' } end

    local design = NZT.Catalog.Get(key)
    if not design then return { ok = false, error = 'Unknown design' } end

    if Config.Printer.requirePaper then
        if not Bridge.Inv.Remove(src, Config.Items.paper, 1) then
            return { ok = false, error = ('You need %s'):format(itemLabel(Config.Items.paper)) }
        end
    end

    printing[src] = GetGameTimer() + Config.Printer.printTime + 500
    NZT.Sound.Play(src, 'printer', { coords = NZT.Vec(station.printer.coords) })
    Wait(Config.Printer.printTime)

    if not Items.GiveStencil(src, design, Bridge.GetName(src)) then
        if Config.Printer.requirePaper then Bridge.Inv.Add(src, Config.Items.paper, 1) end
        return { ok = false, error = 'You cannot carry the stencil' }
    end
    NZT.Debug('printed', design.key, 'for', src)
    return { ok = true, label = design.label }
end)

AddEventHandler('playerDropped', function() printing[source] = nil end)
