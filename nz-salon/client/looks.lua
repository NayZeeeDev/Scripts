-- Hair: colour matching, saved looks, walk-in appearance and the drawn sections
-- that make a freehand cut visible at any length.
Looks = {}

--- Nearest entry in GTA's hair palette to an rgb colour.
function Looks.palette(rgb)
    local best, at = 1e9, 0
    for i = 0, GetNumHairColors() - 1 do
        local r, g, b = GetPedHairRgbColor(i)
        local d = Logic.deltaE(rgb, { r, g, b })
        if d < best then best, at = d, i end
    end
    return at
end

function Looks.currentRgb(ped)
    local r, g, b = GetPedHairRgbColor(math.max(0, GetPedHairColor(ped)))
    return { r, g, b }
end

local function sex(ped) return GetEntityModel(ped) == joaat('mp_m_freemode_01') and 'm' or 'f' end

--- hair = { cut = id, rgb = colour }; either may be missing.
function Looks.applyHair(ped, hair, save)
    local cut = hair.cut and Logic.find(Config.Cuts, hair.cut)
    if cut then SetPedComponentVariation(ped, 2, cut[sex(ped)], 0, 0) end
    local tint = hair.rgb and Looks.palette(hair.rgb)
    if tint then
        local light = tint   -- foils: strands a good step lighter than the base
        if hair.foils then light = Looks.palette({ math.min(255, hair.rgb[1] * 1.45 + 45), math.min(255, hair.rgb[2] * 1.45 + 38), math.min(255, hair.rgb[3] * 1.45 + 26) }) end
        SetPedHairColor(ped, tint, light)
    end
    if hair.brow and Config.BrowOverlay[hair.brow] then
        SetPedHeadOverlay(ped, 2, Config.BrowOverlay[hair.brow], 1.0)
        SetPedHeadOverlayColor(ped, 2, 1, math.max(0, GetPedHairColor(ped)), 0)
    end
    if save then
        ClientBridge.saveHair(ped, GetPedDrawableVariation(ped, 2), tint or math.max(0, GetPedHairColor(ped)))
    end
end

function Looks.applySaved(look)
    local ped = PlayerPedId()
    local m = GetEntityModel(ped)
    if look and look.hair and (m == joaat('mp_f_freemode_01') or m == joaat('mp_m_freemode_01')) then Looks.applyHair(ped, look.hair) end
end

--- Dress a walk-in from the numbers the server rolled, so everyone sees the same person.
function Looks.dress(ped, look)
    SetPedHeadBlendData(ped, look.face, look.face, 0, look.skin, look.skin, 0, 0.5, 0.5, 0.0, false)
    for _, c in ipairs(Config.Outfits[look.g][look.outfit]) do SetPedComponentVariation(ped, c[1], c[2], c[3], 0) end
    if look.cut then
        Looks.applyHair(ped, { cut = look.cut, rgb = look.rgb, foils = look.foils })
    else
        SetPedComponentVariation(ped, 2, look.g == 'f' and 4 or 7, 0, 0)
        Looks.applyHair(ped, { rgb = look.rgb, foils = look.foils })
    end
end

local function pedOf(bag)
    local net = tonumber(bag:match('^entity:(%d+)'))
    local src = tonumber(bag:match('^player:(%d+)'))
    local till = GetGameTimer() + 4000
    while GetGameTimer() < till do
        if net and NetworkDoesNetworkIdExist(net) then
            local e = NetworkGetEntityFromNetworkId(net)
            if e ~= 0 then return e end
        elseif src then
            local p = GetPlayerFromServerId(src)
            if p ~= -1 then return GetPlayerPed(p) end
        end
        Wait(100)
    end
end
Looks.pedOf = pedOf

AddStateBagChangeHandler('nzLook', nil, function(bag, _, look)
    if not look then return end
    CreateThread(function()
        local ped = pedOf(bag)
        if ped then Looks.dress(ped, look) end
    end)
end)

-- Drawn hair -------------------------------------------------------------------------
-- Three sections of ribbons down the back of the head, each as long as the
-- server says it is. Shown only while a cut is in progress.
Hair = { active = {}, falls = {} }
local HEAD = 31086

--- Head frame: ear-level point at the back of the skull, right, back, scale.
function Hair.frame(ped)
    local head = GetPedBoneCoords(ped, HEAD, 0.0, 0.0, 0.0)
    local fwd = GetEntityForwardVector(ped)
    local back = V.norm(vector3(-fwd.x, -fwd.y, 0.0))
    return { top = head + back * 0.085 + vector3(0.0, 0.0, 0.02), right = vector3(-back.y, back.x, 0.0), back = back }
end

-- How far the hair sits off the spine at each depth (metres below ear level).
local function bulge(depth)
    if depth < 0.10 then return 0.012 - depth * 0.12 end
    if depth < 0.22 then return (depth - 0.10) * 0.42 end
    return 0.05
end

function Hair.point(f, side, depth) return f.top + f.right * side + f.back * bulge(depth) - vector3(0.0, 0.0, depth) end

--- Corners clockwise from top left as the viewer sees them. GTA only shows the
--- side a triangle winds anticlockwise on, so they are emitted in reverse.
local function quad(a, b, c, d, r, g, bl, al)
    DrawPoly(a.x, a.y, a.z, d.x, d.y, d.z, c.x, c.y, c.z, r, g, bl, al)
    DrawPoly(a.x, a.y, a.z, c.x, c.y, c.z, b.x, b.y, b.z, r, g, bl, al)
end
DrawQuad = quad

function DrawTexQuad(a, b, c, d, r, g, bl, al, tex)
    DrawTexturedPoly(a.x, a.y, a.z, d.x, d.y, d.z, c.x, c.y, c.z, r, g, bl, al, Nails.TXD, tex, 0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0)
    DrawTexturedPoly(a.x, a.y, a.z, c.x, c.y, c.z, b.x, b.y, b.z, r, g, bl, al, Nails.TXD, tex, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.0, 1.0)
end

local SPLIT = { { -0.095, -0.034 }, { -0.034, 0.034 }, { 0.034, 0.095 } }
Hair.SPLIT = SPLIT
local STRANDS, STEP = 5, 0.06

function Hair.draw(ped, lens, rgb)
    local f, m = Hair.frame(ped), Config.Hair.metresPerCm
    for s = 1, 3 do
        local a, b = SPLIT[s][1], SPLIT[s][2]
        local w = (b - a) / STRANDS
        for k = 0, STRANDS - 1 do
            local x, full = a + w * k, lens[s] * m
            local shade = 0.82 + 0.26 * ((k * 7 + s * 3) % 5) / 4      -- strand-to-strand variation
            local r, g, bl = math.min(255, math.floor(rgb[1] * shade)), math.min(255, math.floor(rgb[2] * shade)), math.min(255, math.floor(rgb[3] * shade))
            local d = -0.05
            while d < full do
                local n = math.min(full, d + STEP)
                quad(Hair.point(f, x, d), Hair.point(f, x + w * 1.08, d), Hair.point(f, x + w * 1.08, n), Hair.point(f, x, n), r, g, bl, 255)
                d = n
            end
        end
    end
end

--- The piece that was just cut, dropping to the floor.
function Hair.fall(ped, section, from, to, rgb)
    local f, m = Hair.frame(ped), Config.Hair.metresPerCm
    local mid = (SPLIT[section][1] + SPLIT[section][2]) / 2
    Hair.falls[#Hair.falls + 1] = { p = Hair.point(f, mid, to * m), right = f.right, len = math.min(0.18, (from - to) * m), t = 0.0, rgb = rgb }
end

local drawing = false
local function loop()
    if drawing then return end
    drawing = true
    CreateThread(function()
        while next(Hair.active) or #Hair.falls > 0 do
            local me = GetFinalRenderedCamCoord()
            for bag, h in pairs(Hair.active) do
                if not DoesEntityExist(h.ped) then Hair.active[bag] = nil
                elseif #(GetEntityCoords(h.ped) - me) < 12.0 then Hair.draw(h.ped, h.lens, h.lens.rgb) end
            end
            for i = #Hair.falls, 1, -1 do
                local h = Hair.falls[i]
                h.t = h.t + GetFrameTime()
                local p = h.p - vector3(0.0, 0.0, 2.2 * h.t * h.t) + h.right * (math.sin(h.t * 9.0) * 0.02)
                local a, b = p - h.right * 0.025, p + h.right * 0.025
                local dn = vector3(0.0, 0.0, h.len)
                quad(a, b, b - dn, a - dn, h.rgb[1], h.rgb[2], h.rgb[3], 235)
                if h.t > 0.75 then table.remove(Hair.falls, i) end
            end
            Wait(0)
        end
        drawing = false
    end)
end

AddStateBagChangeHandler('nzHair', nil, function(bag, _, v)
    if not v then Hair.active[bag] = nil; return end
    CreateThread(function()
        local ped = pedOf(bag)
        if not ped then return end
        -- The worn hair is swapped for a short style so only the sections hang down.
        if not Hair.active[bag] then SetPedComponentVariation(ped, 2, Config.Hair.base[sex(ped)], 0, 0) end
        local lens = { v[1] or v['1'], v[2] or v['2'], v[3] or v['3'], rgb = v.rgb }
        local old = Hair.active[bag]
        if old then for s = 1, 3 do if old.lens[s] - lens[s] > 0.3 then Hair.fall(ped, s, old.lens[s], lens[s], lens.rgb) end end end
        Hair.active[bag] = { ped = ped, lens = lens }
        loop()
    end)
end)

--- Start drawing before the first snip has gone through the server, or for the
--- whole of a colour service, where only the stylist needs to see it.
local before
function Hair.preview(ped, lens, rgb)
    before = { ped, GetPedDrawableVariation(ped, 2), GetPedTextureVariation(ped, 2) }
    SetPedComponentVariation(ped, 2, Config.Hair.base[sex(ped)], 0, 0)
    Hair.active['local'] = { ped = ped, lens = { lens[1], lens[2], lens[3], rgb = rgb } }
    loop()
end

function Hair.endPreview()
    if Hair.active['local'] and before and DoesEntityExist(before[1]) then
        SetPedComponentVariation(before[1], 2, before[2], before[3], 0)
    end
    Hair.active['local'], before = nil, nil
end
