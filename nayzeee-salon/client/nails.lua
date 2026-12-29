-- Nails. Finished sets are real models fixed to the fingertip bones, so they move
-- with the hand and catch the light. While a manicure is under way the nails are
-- drawn instead, because their length, shape and paint change under the tool.
Nails = { active = {}, bare = {} }

-- Fingertip bones, thumb to little finger. On these X runs to the tip and Y goes
-- through the finger: out of its back on the left hand, out of the palm on the right.
local TIPS = { { 4090, 4170, 4186, 4138, 4154 }, { 64017, 64097, 64113, 64065, 64081 } }
local HALF = { 0.0074, 0.0058, 0.0058, 0.0058, 0.0048 }   -- half width per finger, as modelled
local SIZE = { 't', 'm', 'm', 'm', 's' }
local TXD = 'nz_salon_nails'

CreateThread(function()
    local txd = CreateRuntimeTxd(TXD)
    for _, d in ipairs(Config.Designs) do
        CreateRuntimeTextureFromImage(txd, d.id, ('web/img/nails/%s.png'):format(d.id))
    end
    for _, n in ipairs({ 'sign_open', 'sign_closed', 'truck_sign', 'hair1', 'hair2', 'hair3' }) do CreateRuntimeTextureFromImage(txd, n, ('web/img/%s.png'):format(n)) end
end)
Nails.TXD = TXD

-- Fit ----------------------------------------------------------------------------------
Nails.trial = nil   -- values being tried out in /nailfit
function Nails.sex(ped) return GetEntityModel(ped) == joaat('mp_m_freemode_01') and 'm' or 'f' end
function Nails.fit(ped)
    local saved, sex = Nails.trial or GlobalState.nzNailFit, Nails.sex(ped)
    return saved and saved[sex] or Config.Nails.fit[sex]
end

--- Nail i (1-5 left thumb to little, 6-10 right): bone, side, and its fit in metres.
local function seat(fit, i)
    local hand, finger = i <= 5 and 1 or 2, (i - 1) % 5 + 1
    local v = fit[finger]
    return TIPS[hand][finger], hand == 1 and 1.0 or -1.0, v[1] / 1000, v[2] / 1000, v[3] / 1000, v[4] + 0.0, finger
end

--- Position and axes of all ten nails, read straight off the bones.
function Nails.frames(ped)
    local out, fit = {}, Nails.fit(ped)
    for i = 1, 10 do
        local bone, s, x, y, z, tilt, finger = seat(fit, i)
        local c, n = math.cos(math.rad(tilt)) * 0.02, math.sin(math.rad(tilt)) * 0.02
        local p = GetPedBoneCoords(ped, bone, x, s * y, z)
        local dir = V.norm(GetPedBoneCoords(ped, bone, x + c, s * (y - n), z) - p)
        local nor = V.norm(GetPedBoneCoords(ped, bone, x + n, s * (y + c), z) - p)
        out[i] = { p = p, dir = dir, nor = nor, right = V.cross(dir, nor), hw = HALF[finger] }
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

--- A finished set drawn flat, for when the models are not installed.
local function drawSet(ped, n)
    local colour = Logic.find(Config.Polishes, n.c)
    if not colour then return end
    for _, f in ipairs(Nails.frames(ped)) do
        Nails.plate(f, { len = n.l, profile = Logic.nailProfile[n.s], rgb = colour.rgb })
        if n.d then Nails.plate(f, { len = n.l, profile = Logic.nailProfile[n.s], rgb = colour.rgb, design = n.d, lift = 0.0004 }) end
    end
end

-- Finished sets --------------------------------------------------------------------------
-- n = { s = shape, c = colour, d = design, l = mm }. One model per nail, and a second
-- thin one over it for nail art.
local worn = {}   -- ped -> { key, n, want, objects = { nail -> { models } }, drawn }

local function models(n, i, slot)
    local finger = (i - 1) % 5 + 1
    local _, shape = Logic.find(Config.Shapes, n.s)
    local _, colour = Logic.find(Config.Polishes, n.c)
    if not shape or not colour then return end
    if slot then return ('nz_salon_own_%d%d%d'):format(slot, i - 1, shape) end
    local length, best = 2, 1e9
    if not n.d then for i, mm in ipairs(Config.Nails.lengths) do local off = math.abs(mm - (n.l or 17)); if off < best then length, best = i, off end end end   -- art comes in the medium length
    local size = SIZE[finger]
    return ('nz_salon_set_%s%d%d_%02d'):format(size, length, shape, colour - 1), n.d and ('nz_salon_art_%s%d_%s'):format(size, shape, n.d) or nil
end

local function fix(o, ped, i)
    local bone, s, x, y, z, tilt = seat(Nails.fit(ped), i)
    -- The right hand's bones are mirrored, so the nail is rolled over to face out again.
    AttachEntityToEntity(o, ped, GetPedBoneIndex(ped, bone), x, s * y, z, s > 0 and 0.0 or 180.0, 0.0, -s * tilt, false, false, false, false, 2, true)
end

-- Designs people drew themselves -------------------------------------------------------
-- Their models come in four sets, each with a texture of its own that is swapped for
-- the picture of whoever is wearing that set.
local DICT, SETS = 'nz_salon_tex_n', math.min(4, Config.Custom.shown)
local slots, sheets, pictures, order = {}, nil, {}, {}

--- Keep a picture we already have. Only the last few stay in memory.
function Nails.know(id, image)
    if not pictures[id] then
        order[#order + 1] = id
        if #order > 10 then pictures[table.remove(order, 1)] = nil end
    end
    pictures[id] = image
end

--- Swap our textures in. The dictionary stays loaded, so that the swap is never undone.
local function prepare()
    if sheets then return true end
    RequestStreamedTextureDict(DICT, false)
    local start = GetGameTimer()
    while not HasStreamedTextureDictLoaded(DICT) do
        if GetGameTimer() - start > 5000 then return false end
        Wait(50)
    end
    if sheets then return true end
    sheets = {}
    local txd = CreateRuntimeTxd('nz_salon_own')
    for i = 1, SETS do
        sheets[i] = CreateRuntimeTexture(txd, 'sheet' .. i, 800, 480)
        AddReplaceTexture(DICT, 'nz_own' .. i, 'nz_salon_own', 'sheet' .. i)
    end
    return true
end

local function freeSlot() for i = 1, SETS do if not slots[i] then return i end end end

--- Claim a set for this person and put their picture on it. Without one they show plain polish.
local function dress(ped, w)
    local i = freeSlot()
    if not i or not IsModelInCdimage(joaat('nz_salon_own_101')) then return end
    slots[i], w.slot = ped, i
    local id = w.n.own
    if not pictures[id] then
        local image = Call('nails:design', { id = id }, true)
        if image then Nails.know(id, image) end
    end
    if worn[ped] ~= w then return end      -- taken off while it was on its way, which freed the set
    if pictures[id] and prepare() and worn[ped] == w and SetRuntimeTextureImage(sheets[i], pictures[id]) then Wait(150); return end
    if worn[ped] == w then slots[i], w.slot, w.failed = nil, nil, GetGameTimer() end
end

local function strip(ped)
    local w = worn[ped]
    if not w then return end
    worn[ped] = nil
    if w.slot then slots[w.slot] = nil end
    for _, list in pairs(w.objects) do for _, o in ipairs(list) do DeleteEntity(o) end end
end

local drawing = false
local function drawLoop()
    if drawing then return end
    drawing = true
    CreateThread(function()
        local any = true
        while any do
            any = false
            for ped, w in pairs(worn) do if w.drawn then any = true; if DoesEntityExist(ped) then drawSet(ped, w.n) end end end
            Wait(0)
        end
        drawing = false
    end)
end

--- Put the first `count` nails of a set on someone. Safe to call as often as you like.
function Nails.wear(ped, n, count)
    local key = json.encode({ n.s, n.c, n.d or 0, n.l, n.own or 0 })
    local w = worn[ped]
    if w and w.key ~= key then strip(ped); w = nil end
    -- Showing plain polish because no set was free, and now one is.
    if w and n.own and not w.busy and not w.drawn and not w.slot and freeSlot() and GetGameTimer() - (w.failed or -1e9) > 30000 then
        strip(ped); w = nil
    end
    if not w then w = { key = key, n = n, want = 0, objects = {} }; worn[ped] = w end
    w.want = math.max(w.want, count or 10)
    if w.busy or w.drawn then return end
    if not IsModelInCdimage(joaat(models(n, 1) or '')) then w.drawn = true; return drawLoop() end
    w.busy = true
    CreateThread(function()
        if n.own and not w.slot and next(w.objects) == nil then dress(ped, w) end
        local i = 1
        while worn[ped] == w and i <= w.want and DoesEntityExist(ped) do
            if not w.objects[i] then
                local list, at = {}, GetEntityCoords(ped)
                w.objects[i] = list
                for _, name in ipairs({ models(n, i, w.slot) }) do
                    local o = Props.model(name, at)
                    if o and worn[ped] ~= w then DeleteEntity(o); break end      -- taken off while it loaded
                    if o then SetEntityCollision(o, false, false); fix(o, ped, i); list[#list + 1] = o end
                end
            end
            i = i + 1
        end
        w.busy = false
    end)
end

--- Move everything that is on to the current fit.
function Nails.refit()
    for ped, w in pairs(worn) do for i, list in pairs(w.objects) do for _, o in ipairs(list) do if DoesEntityExist(o) then fix(o, ped, i) end end end end
end

-- Who is close enough to bother -------------------------------------------------------------
Nails.preview = nil   -- { ped, n, count } while the machine prints or a fit is being tried
local function scan()
    for _, p in ipairs(GetActivePlayers()) do   -- players already wearing nails when we joined never fire a change
        local id = GetPlayerServerId(p)
        local n = Player(id).state.nzNails
        if n then Nails.active['player:' .. id] = n end
    end
    local cam, found, keep = GetFinalRenderedCamCoord(), {}, {}
    local pre = Nails.preview
    if pre then keep[pre[1]] = true; Nails.wear(pre[1], pre[2], pre[3]) end
    for bag, n in pairs(Nails.active) do
        local net, src, ped = tonumber(bag:match('^entity:(%d+)')), tonumber(bag:match('^player:(%d+)')), nil
        if net then ped = NetworkDoesNetworkIdExist(net) and NetworkGetEntityFromNetworkId(net) or nil
        elseif src then local p = GetPlayerFromServerId(src); ped = p ~= -1 and GetPlayerPed(p) or nil end
        if not ped then Nails.active[bag] = nil end
        local d = ped and ped ~= 0 and #(GetEntityCoords(ped) - cam) or 1e9
        if d < Config.Nails.drawDistance and not keep[ped] and not Nails.bare[ped] then found[#found + 1] = { ped, n, d } end
    end
    table.sort(found, function(a, b) return a[3] < b[3] end)
    for i = 1, math.min(#found, Config.Nails.maxDrawn) do keep[found[i][1]] = true; Nails.wear(found[i][1], found[i][2], 10) end
    for ped, w in pairs(worn) do
        if not keep[ped] or not DoesEntityExist(ped) then strip(ped)
        else
            local seen = IsEntityVisible(ped)
            if seen ~= w.seen then w.seen = seen; for _, list in pairs(w.objects) do for _, o in ipairs(list) do SetEntityVisible(o, seen, false) end end end
        end
    end
end
Nails.scan = scan

AddStateBagChangeHandler('nzNails', nil, function(bag, _, v)
    Nails.active[bag] = v or nil
    CreateThread(scan)
end)
AddStateBagChangeHandler('nzNailFit', 'global', function() CreateThread(Nails.refit) end)
CreateThread(function() while true do scan(); Wait(1000) end end)
AddEventHandler('onResourceStop', function(name) if name == GetCurrentResourceName() then for ped in pairs(worn) do strip(ped) end; if sheets then for i = 1, SETS do RemoveReplaceTexture(DICT, 'nz_own' .. i) end end end end)
