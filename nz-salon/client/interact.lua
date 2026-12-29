-- World prompts. Key presses arrive through key mappings, so nothing here runs
-- every frame: a 200 ms scan inside the salon, one second outside it.
Interact = { sources = {}, current = nil }

--- fn() returns a list of { p = point, r = radius, tag, title, sub, use, alt, back, altText, backText }.
function Interact.add(fn) Interact.sources[#Interact.sources + 1] = fn end

local shownKey
local function show(p)
    local key = p and (p.title .. '|' .. (p.sub or '') .. '|' .. (p.altText or '') .. '|' .. (p.backText or '')) or nil
    if key == shownKey then return end
    shownKey = key
    UI.send('prompt', p and { tag = p.tag, title = p.title, sub = p.sub, key = p.key or p.use and Config.Keys.use or p.alt and Config.Keys.alt or Config.Keys.back,
        also = p.altText and { key = Config.Keys.alt, text = p.altText } or nil } or nil)
end

function Interact.refresh()
    if C.busy or not C.near then Interact.current = nil; return show(nil) end
    local me, best, at = GetEntityCoords(PlayerPedId()), 1e9, nil
    for _, source in ipairs(Interact.sources) do
        for _, p in ipairs(source() or {}) do
            local dx, dy, dz = me.x - p.p.x, me.y - p.p.y, me.z - p.p.z
            local d = math.sqrt(dx * dx + dy * dy)
            if d <= (p.r or Config.Radius.use) and math.abs(dz) < 2.5 and d - (p.first and 5 or 0) < best then best, at = d - (p.first and 5 or 0), p end
        end
    end
    Interact.current = at
    show(at)
end

CreateThread(function()
    while true do
        if C.ready then
            local d = #(GetEntityCoords(PlayerPedId()) - V.of(C.layout.door))
            local near = d < Config.Radius.salon
            if near ~= C.near then C.near = near; PushHud(); if not near then show(nil) end end
            World.update(d)
            if near then Interact.refresh() end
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
        if not ok then print('[nz-salon] ' .. tostring(err)) end
        acting = false
        Interact.refresh()
    end)
end

for name, key in pairs({ use = Config.Keys.use, alt = Config.Keys.alt, back = Config.Keys.back }) do
    RegisterCommand('+nzsalon_' .. name, function() press(name) end, false)
    RegisterCommand('-nzsalon_' .. name, function() end, false)
    RegisterKeyMapping('+nzsalon_' .. name, ('%s: %s'):format(Config.Name, ({ use = 'use', alt = 'second action', back = 'put back' })[name]), 'keyboard', key)
end
