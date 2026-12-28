--[[
    nayzeee-cryptomining - fires. A rack that stays critically hot or whose cables glow gathers risk and
    finally burns. A loop only exists while something is burning.
]]

Fire = {}
local running = false

local function canister(f)
    for id, e in pairs(f.equipment) do
        local c = f.components[id]
        if c and Catalog.Items[c.item].cat == 'suppression' and not e.off and not c.d.empty then return c end
    end
end

local function burnt(f, id, amount)
    for _, c in pairs(Equipment.Parts(f, id)) do
        c.cond = math.max(0, c.cond - amount * (0.5 + math.random()))
        f.dirty = f.dirty or {}
        f.dirty[#f.dirty + 1] = c
    end
end

local function loop()
    if running then return end
    running = true
    CreateThread(function()
        while true do
            Wait(1000)
            local any = false
            for _, f in pairs(Facilities.list) do
                for id, x in pairs(f.fires) do
                    any = true
                    x.age = x.age + 1
                    if not f.equipment[id] then f.fires[id] = nil
                    else
                        burnt(f, id, Config.Fire.damage)
                        if x.age == Config.Fire.suppression then
                            local c = canister(f)
                            if c then
                                c.d.empty = true
                                DB.SaveComponent(c)
                                Fire.Out(f, id, 'canister')
                            end
                        elseif x.age >= Config.Fire.seconds then Fire.Out(f, id, 'burnt') end
                    end
                end
            end
            if not any then break end
        end
        running = false
    end)
end

function Fire.Start(f, id)
    local e = f.equipment[id]
    if not Config.Fire.enabled or not e or not e.rig or f.fires[id] then return end
    f.fires[id] = { age = 0 }
    e.rig.running, e.rig.resume, e.rig.booted, e.rig.fault, e.risk = false, false, false, 'fire', 0
    DB.SaveEquipment(f, e)
    Rigs.Refresh(f)
    Log.Add(f, nil, 'fire', e.rig.name .. ' caught fire')
    Rigs.Tell(f, 'error', 'Fire', e.rig.name .. ' is burning! Go there and put it out')
    Access.Alert(f, 'Fire', e.rig.name .. ' is burning')
    Facilities.Sync(f)
    loop()
end

--- how = hand | canister | burnt. The rack stays switched off until its next first boot check.
function Fire.Out(f, id, how)
    if not f.fires[id] then return end
    f.fires[id] = nil
    local e = f.equipment[id]
    if how == 'canister' then Rigs.Tell(f, 'warning', 'Fire extinguisher', (e and e.rig.name or 'A rack') .. ' was put out by the fire extinguisher. The rig is off')
    elseif how == 'burnt' then
        burnt(f, id, 35)
        if e then e.rig.ch, e.rig.rh = 5, 10 DB.SaveEquipment(f, e) end
        Rigs.Tell(f, 'error', 'Fire', (e and e.rig.name or 'A rack') .. ' burnt out. Many parts are damaged')
    end
    if how ~= 'hand' then Log.Add(f, nil, 'fire', (e and e.rig.name or 'Rack') .. (how == 'canister' and ' was put out by the suppression system' or ' burnt out')) end
    Rigs.SaveWear(f)
    Facilities.Sync(f)
end
