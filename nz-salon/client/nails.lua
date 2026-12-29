-- Nails drawn onto real finger bones. No streamed files are needed, and it
-- works on any ped, so walk-ins and nearby players all show their nails.
Nails = { active = {} }

-- hand, index knuckle, little knuckle, then { middle joint, last joint } thumb to little
local BONES = {
    { 18905, 26611, 26614, { { 4089, 4090 }, { 4169, 4170 }, { 4185, 4186 }, { 4137, 4138 }, { 4153, 4154 } }, 1.0 },
    { 57005, 58867, 58870, { { 64016, 64017 }, { 64096, 64097 }, { 64112, 64113 }, { 64064, 64065 }, { 64080, 64081 } }, -1.0 },
}
local HALF = { 0.0064, 0.0055, 0.0058, 0.0055, 0.0045 }   -- half width per finger, metres
local TXD = 'nz_salon_nails'

CreateThread(function()
    local txd = CreateRuntimeTxd(TXD)
    for _, d in ipairs(Config.Designs) do
        CreateRuntimeTextureFromImage(txd, d.id, ('web/img/nails/%s.png'):format(d.id))
    end
    for _, n in ipairs({ 'sign_open', 'sign_closed', 'truck_sign', 'hair1', 'hair2', 'hair3' }) do CreateRuntimeTextureFromImage(txd, n, ('web/img/%s.png'):format(n)) end
end)
Nails.TXD = TXD

local function bone(ped, id) return GetPedBoneCoords(ped, id, 0.0, 0.0, 0.0) end

--- Position and axes of all ten nail beds: 1-5 left thumb to little, 6-10 right.
--- Everything comes from joint positions, so no bone-axis conventions matter.
function Nails.frames(ped)
    local out = {}
    for h, B in ipairs(BONES) do
        local wrist, index, little = bone(ped, B[1]), bone(ped, B[2]), bone(ped, B[3])
        local up = V.norm(V.cross(index - wrist, little - wrist)) * B[5]   -- out of the back of the hand
        local radial = V.norm(index - little)
        for i, j in ipairs(B[4]) do
            local a, b = bone(ped, j[1]), bone(ped, j[2])
            local dir = V.norm(b - a)
            local nor = i == 1 and up * 0.7 + radial * 0.7 or up             -- a thumb nail faces partly sideways
            nor = V.norm(nor - dir * V.dot(nor, dir))
            out[(h - 1) * 5 + i] = {
                p = b + dir * Config.Nails.setback + nor * Config.Nails.lift,
                dir = dir, nor = nor, right = V.cross(dir, nor), hw = HALF[i],
            }
        end
    end
    return out
end

--- A camera that frames the backs of both hands, wherever the pose puts them:
--- position, rotation and the point it looks at.
function Nails.view(ped, dist)
    local f = Nails.frames(ped)
    local mid, nor = vector3(0.0, 0.0, 0.0), vector3(0.0, 0.0, 0.0)
    for i = 1, 10 do mid = mid + f[i].p; if i ~= 1 and i ~= 6 then nor = nor + f[i].nor end end
    mid, nor = mid / 10.0, V.norm(nor)
    -- Leaning back a little stops a view from straight above having no up direction.
    local pos = mid + V.norm(nor + GetEntityForwardVector(ped) * 0.25) * (dist + #(f[3].p - f[8].p) * 0.75)
    return pos, Stage.lookRot(pos, mid), mid
end

--- One nail plate. o = { len = mm, profile, rgb, alpha, to = 0..1, design, lift }
function Nails.plate(f, o)
    local len, to = o.len / 1000, o.to or 1.0
    local r, g, b, a = o.rgb[1], o.rgb[2], o.rgb[3], o.alpha or 255
    local base = f.p + f.nor * (o.lift or 0.0)
    local pv, pw
    for k, v in ipairs(Logic.nailV) do
        local w = o.profile[k]
        if v > to then
            if not pv or pv >= to then break end
            w = Logic.lerp(pw, w, (to - pv) / (v - pv)); v = to
        end
        if pv then
            local c1, c2 = base + f.dir * (len * pv), base + f.dir * (len * v)
            local r1, r2 = f.right * (f.hw * pw), f.right * (f.hw * w)
            local p1, p2, p3, p4 = c1 - r1, c1 + r1, c2 + r2, c2 - r2       -- anticlockwise seen from above the nail
            if o.design then
                local u1, u2, v1, v2 = 0.5 - pw / 2, 0.5 + pw / 2, 1.0 - pv, 1.0 - v
                local u3, u4 = 0.5 + w / 2, 0.5 - w / 2
                DrawTexturedPoly(p1.x, p1.y, p1.z, p2.x, p2.y, p2.z, p3.x, p3.y, p3.z, 255, 255, 255, a, TXD, o.design, u1, v1, 1.0, u2, v1, 1.0, u3, v2, 1.0)
                DrawTexturedPoly(p1.x, p1.y, p1.z, p3.x, p3.y, p3.z, p4.x, p4.y, p4.z, 255, 255, 255, a, TXD, o.design, u1, v1, 1.0, u3, v2, 1.0, u4, v2, 1.0)
            else
                DrawPoly(p1.x, p1.y, p1.z, p2.x, p2.y, p2.z, p3.x, p3.y, p3.z, r, g, b, a)
                DrawPoly(p1.x, p1.y, p1.z, p3.x, p3.y, p3.z, p4.x, p4.y, p4.z, r, g, b, a)
            end
        end
        pv, pw = v, w
    end
end

--- A finished set: { s = shape, c = colour, d = design, l = mm }.
function Nails.set(ped, n, count)
    local colour = Logic.find(Config.Polishes, n.c)
    if not colour then return end
    local profile, order = Logic.nailProfile[n.s], count or 10
    for i, f in ipairs(Nails.frames(ped)) do
        if i <= order then
            Nails.plate(f, { len = n.l, profile = profile, rgb = colour.rgb })
            if n.d then Nails.plate(f, { len = n.l, profile = profile, rgb = colour.rgb, design = n.d, lift = 0.0004 }) end
        end
    end
end

-- Everyone's saved nails -----------------------------------------------------------
-- A slow scan decides who is close enough; the per-frame loop only exists while
-- somebody is.
local close, drawing = {}, false
local function loop()
    if drawing then return end
    drawing = true
    CreateThread(function()
        while next(close) do
            for ped, n in pairs(close) do if DoesEntityExist(ped) then Nails.set(ped, n) end end
            Wait(0)
        end
        drawing = false
    end)
end

AddStateBagChangeHandler('nzNails', nil, function(bag, _, v) Nails.active[bag] = v or nil end)

CreateThread(function()
    while true do
        -- Players already wearing nails when we joined never fire a change.
        for _, p in ipairs(GetActivePlayers()) do
            local id = GetPlayerServerId(p)
            local n = Player(id).state.nzNails
            if n then Nails.active['player:' .. id] = n end
        end
        close = {}
        local found = {}
        if next(Nails.active) then
            local cam = GetFinalRenderedCamCoord()
            for bag, n in pairs(Nails.active) do
                local net, src, ped = tonumber(bag:match('^entity:(%d+)')), tonumber(bag:match('^player:(%d+)')), nil
                if net then ped = NetworkDoesNetworkIdExist(net) and NetworkGetEntityFromNetworkId(net) or nil; if not ped then Nails.active[bag] = nil end
                elseif src then local p = GetPlayerFromServerId(src); ped = p ~= -1 and GetPlayerPed(p) or nil; if not ped then Nails.active[bag] = nil end end
                local d = ped and ped ~= 0 and #(GetEntityCoords(ped) - cam) or 1e9
                if d < Config.Nails.drawDistance then found[#found + 1] = { ped, n, d } end
            end
            -- Every nail is drawn by hand each frame, so a crowd is kept within budget.
            table.sort(found, function(a, b) return a[3] < b[3] end)
            for i = 1, math.min(#found, Config.Nails.maxDrawn) do close[found[i][1]] = found[i][2] end
            if next(close) then loop() end
        end
        Wait(1000)
    end
end)
