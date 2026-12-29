-- World prompts. Key presses arrive through key mappings, so nothing here runs
-- every frame: a 200 ms scan inside a salon, one second outside.
Interact = { sources = {}, current = nil }

--- fn() returns a list of { p = point, r = radius, title, sub, use, alt, altText, key, first }.
function Interact.add(fn) Interact.sources[#Interact.sources + 1] = fn end

local function show(p)
    UI.prompt(p and { key = p.key or p.use and Config.Keys.use or Config.Keys.alt, title = p.title, sub = p.sub,
        also = p.altText and { key = Config.Keys.alt, text = p.altText } or nil } or nil)
end

function Interact.refresh()
    if C.busy or not C.near then Interact.current = nil; return show(nil) end
    local me, best, at = GetEntityCoords(PlayerPedId()), 1e9, nil
    for _, source in ipairs(Interact.sources) do
        for _, p in ipairs(source() or {}) do
            local dx, dy, dz = me.x - p.p.x, me.y - p.p.y, me.z - p.p.z
            local d = math.sqrt(dx * dx + dy * dy)
            local rank = d - (p.first and 5 or 0) + (p.last and 50 or 0)
            if d <= (p.r or Config.Radius.use) and math.abs(dz) < 2.5 and rank < best then best, at = rank, p end
        end
    end
    Interact.current = at
    show(at)
end

CreateThread(function()
    while true do
        if C.ready then
            local id, d = C.nearest()
            if id ~= C.id then C.enter(id) end
            if id then
                local near = d < Config.Radius.salon
                if near ~= C.near then
                    C.near = near
                    PushHud()
                    if not near then show(nil); Vacuum.left() end
                end
                World.update(d)
                if near then Interact.refresh() end
            end
        end
        Wait(C.near and 200 or 1000)
    end
end)

local acting = false
local function press(which)
    local p = Interact.current
    if acting or C.busy or not p or not p[which] or IsPauseMenuActive() or IsNuiFocused() then return end
    acting = true
    CreateThread(function()
        local ok, err = pcall(p[which])
        if not ok then print('[nayzeee-salon] ' .. tostring(err)) end
        acting = false
        Interact.refresh()
    end)
end

for name, key in pairs(Config.Keys) do
    RegisterCommand('+nzsalon_' .. name, function() press(name) end, false)
    RegisterCommand('-nzsalon_' .. name, function() end, false)
    RegisterKeyMapping('+nzsalon_' .. name, name == 'use' and 'Salon: use' or 'Salon: second action', 'keyboard', key)
end
