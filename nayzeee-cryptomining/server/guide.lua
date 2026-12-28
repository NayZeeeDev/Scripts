--[[
    nayzeee-cryptomining - which of the first steps comes next. Worked out from the facility itself, so it is always
    right, whoever of the crew did it. Ends with the first sale and never comes back.
]]

local function complete(f, id)
    local parts = Equipment.Parts(f, id)
    for _, s in ipairs(Catalog.Steps) do if not parts[s == 'gpu' and 'gpu_01' or s] then
        if s ~= 'gpu' then return false end
        for slot in pairs(parts) do if slot:sub(1, 3) == 'gpu' then return true end end
        return false
    end end
    return true
end

--- { step = step number, id = rack to work on } or nil when there is nothing left to explain
function Guide.Next(f)
    local s = f.s
    if not Config.Guide.enabled or not f.owner or s.guide == 'done' then return nil end
    -- places that were running before there was a guide do not need one
    if s.guide ~= 'on' then if next(f.equipment) or next(f.components) then return nil end s.guide = 'on' end
    if not s.main then return { step = 1 } end
    local rack, ready, booted
    for id, e in pairs(f.equipment) do
        if e.rig then
            if not rack or id < rack then rack = id end
            if complete(f, id) then ready = true end
            if e.rig.booted and (e.rig.running or e.rig.resume or s.ran) then booted = true end
        end
    end
    if s.sold then s.guide = 'done' DB.SaveFacility(f) return nil end
    if not rack then
        for _, c in pairs(f.components) do if Catalog.Items[c.item].cat == 'rack' then return { step = Guide.Index.place } end end
        for _, o in ipairs(f.orders) do for item in pairs(o.items) do
            if Catalog.Items[item] and Catalog.Items[item].cat == 'rack' then return { step = Guide.Index.wait, pickup = o.mode == 'pickup' or nil } end
        end end
        return { step = Guide.Index.order }
    end
    if booted then s.ran = true return { step = Guide.Index.sell } end
    if ready then return { step = Guide.Index.start } end
    return { step = Guide.Index.build, rack = rack }
end

--- The first coins were sold
function Guide.Sold(f)
    if f.s.sold then return end
    f.s.sold = true
    DB.SaveFacility(f)
end
