--[[ Facilities: every note, bundle and stack. Model names come from shared/config.lua (Config.MoneyProps), sizes are
     measured in game, so whatever is configured lies flush on its surface. ]]

Money = {}

local sizes = {} -- use -> { { name, lo, hi } }

--- Measured models of one use. Loads them once, so only from a thread.
function Money.Models(use)
    if sizes[use] then return sizes[use] end
    local out = {}
    local function add(list)
        for _, name in ipairs(list) do
            local hash = Site.Model(name)
            if hash then
                local lo, hi = GetModelDimensions(hash)
                SetModelAsNoLongerNeeded(hash)
                if hi.x - lo.x > 0.004 and hi.y - lo.y > 0.004 then out[#out + 1] = { name, lo, hi } end
            end
        end
    end
    add(Config.MoneyModels(use))
    if use == 'bulk' then add(Config.MoneyModels('bundle')) end -- small shelves still get something that fits
    if #out == 0 then print(('^3[%s] none of the cash models for "%s" is streamed, check Config.MoneyProps^7'):format(NZ.Resource, use)) end
    sizes[use] = out
    return out
end
function Money.Preload() for _, use in ipairs({ 'loose', 'note', 'bundle', 'bulk' }) do Money.Models(use) end end

--- First model that fits into w x d x h with its long side along x. Nothing fits: the smallest one.
--- Returns { name, lo, hi, turn, w, d, tall }
function Money.Pick(use, w, d, h, skip)
    local small, best
    for _, m in ipairs(Money.Models(use)) do
        local a, b, c = m[3].x - m[2].x, m[3].y - m[2].y, m[3].z - m[2].z
        local turn = b > a and 90.0 or 0.0
        if turn > 0 then a, b = b, a end
        local r = { m[1], m[2], m[3], turn, w = a, d = b, tall = c }
        if a <= w and b <= d and c <= h then
            if not skip or skip <= 0 then return r end
            skip, best = skip - 1, r
        end
        if not small or a * b * c < small.w * small.d * small.tall then small = r end
    end
    return best or small
end

--- Puts a model with the middle of its underside at v, in the space of `ent`
function Money.Set(e, m, ent, v, yaw, tilt)
    if not e or not DoesEntityExist(e) then return end
    local turn = m[4] + (yaw or 0.0)
    local a, cx, cy = math.rad(turn), (m[2].x + m[3].x) / 2, (m[2].y + m[3].y) / 2
    local p = GetOffsetFromEntityInWorldCoords(ent, v[1] - (cx * math.cos(a) - cy * math.sin(a)), v[2] - (cx * math.sin(a) + cy * math.cos(a)), v[3] - m[2].z)
    SetEntityCoordsNoOffset(e, p.x, p.y, p.z, false, false, false)
    SetEntityRotation(e, m[4] == 0 and (tilt or 0.0) or 0.0, m[4] ~= 0 and (tilt or 0.0) or 0.0, (GetEntityHeading(ent) + turn) % 360.0, 2, true)
end
function Money.Put(m, ent, v, yaw)
    if not m then return nil end
    local e = Site.Put(m[1], GetEntityCoords(ent), 0.0, false)
    if e then Money.Set(e, m, ent, v, yaw) end
    return e
end

--- Stacks on the shelves of a machine: list of { model, offset, heading } for client/ops/world.lua
function Money.Shelves(item, fill)
    local out, shelves = {}, Catalog.Shelves[item]
    if not shelves or fill <= 0 then return out end
    for i, p in ipairs(Cash.Fill(shelves, Money.Models(item == 'table_pack' and 'bundle' or 'bulk'), fill, Config.MoneyProps.perShelf)) do
        out['cash' .. i] = { p.name, { p.x, p.y, p.z }, p.h }
    end
    return out
end

---------------------------------------------------------------------------------------------------
-- loose bills in a drum
---------------------------------------------------------------------------------------------------
--- set = { list = { { e, m, i, y } }, reach }
function Money.Drum(item, body)
    local s, n = Catalog.Seats[item].drum, Config.MoneyProps.drumNotes[item] or 8
    local set = { seat = s, list = {} }
    local models = Money.Models('loose')
    if #models == 0 then return set end
    local r = s[4] * 0.955
    local depth = r * 0.75
    for i = 1, n do
        local m = models[i % 3 == 0 and (i // 3 - 1) % #models + 1 or 1] -- two single notes for every pile
        local a, b, c = m[3].x - m[2].x, m[3].y - m[2].y, m[3].z - m[2].z
        -- the bill turns around the axis of the drum: x and z of the model have to clear the wall, y the front and the back
        local half = math.sqrt(a * a + c * c) / 2
        if half < r * 0.62 and b < depth * 0.8 then
            local e = Site.Put(m[1], GetEntityCoords(body), 0.0, false)
            if e then
                local room = depth - b - 0.03
                set.list[#set.list + 1] = { e = e, m = m, i = i, reach = r * 0.90 - half, y = s[2] + 0.035 + b / 2 + room * (((i * 0.41) % 1)), lean = ((i * 0.73) % 1 - 0.5) * 24.0 }
            end
        end
    end
    return set
end
--- t = seconds on the network clock, nil = the drum stands still
function Money.Tumble(set, body, h, t)
    for _, n in ipairs(set.list) do
        if DoesEntityExist(n.e) then
            local x, z, a
            if t then x, z, a = Cash.Tumble(t, n.i, n.reach) else x, z, a = Cash.Rest(n.i, n.reach) end
            local m, k = n.m, math.rad(a)
            local cx, cz = (m[2].x + m[3].x) / 2, (m[2].z + m[3].z) / 2
            local ox, oz = cx * math.cos(k) + cz * math.sin(k), -cx * math.sin(k) + cz * math.cos(k)
            local p = GetOffsetFromEntityInWorldCoords(body, set.seat[1] + x - ox, n.y - (m[2].y + m[3].y) / 2, set.seat[3] + z - oz)
            SetEntityCoordsNoOffset(n.e, p.x, p.y, p.z, false, false, false)
            SetEntityRotation(n.e, t and n.lean * math.sin(t * 2.0 + n.i) * 0.5 or 0.0, a % 360.0, h + 0.0, 2, true)
        end
    end
end
function Money.Clear(set) if set then for _, n in ipairs(set.list) do Site.Del(n.e) end end end

--- A bundle in the hand while cash is moved around
local hand
function Money.Hand(on)
    if hand then Site.Del(hand) hand = nil end
    if not on then return end
    local m = Money.Pick('bundle', 0.24, 0.16, 0.12)
    if not m then return end
    local ped = PlayerPedId()
    hand = Site.Put(m[1], GetEntityCoords(ped), 0.0, false)
    if hand then AttachEntityToEntity(hand, ped, GetPedBoneIndex(ped, 28422), 0.0, 0.0, -0.02, 0.0, 0.0, 90.0, true, true, false, true, 1, true) end
end
