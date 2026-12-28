--[[
    nayzeee-cryptomining - colocation: a tier 3 facility rents free card slots to other facilities. The card
    stays the property of the tenant. Income, cut and power are worked out per card in every step.

    c.d of a rented card: tn tenant facility, tl its name, fe power fee per kWh, cu cut, te / he earned by tenant / host in $
]]

Colo = {}

--- Cards of `f` that stand somewhere else: list of { host, card }
local function rented(f)
    local out = {}
    for _, h in pairs(Facilities.list) do for _, c in pairs(h.components) do if c.d.tn == f.id then out[#out + 1] = { h = h, c = c } end end end
    return out
end

local function tenants(f)
    local out = {}
    for _, c in pairs(f.components) do if c.d.tn then out[#out + 1] = c end end
    return out
end

--- First free slot for one more card, and its rack
local function slotFor(f, item)
    local d = Catalog.Items[item]
    for id, e in pairs(f.equipment) do
        if e.rig and not e.rig.fault and not (e.busy and next(e.busy)) and not f.fires[id] then
            local s = f.live and f.live.stats[id]
            local full = s and s.maxGpus > 0
            for _, k in ipairs(Catalog.Steps) do if k ~= 'gpu' and not Equipment.Parts(f, id)[k] then full = false end end
            if full and s.gpus < s.maxGpus and s.watts + (d and d.watts or 0) <= s.supply then
                for i = 1, Catalog.Items[e.item].slots do
                    local slot = Catalog.GpuSlot(i)
                    if not Equipment.Parts(f, id)[slot] then return e, slot end
                end
            end
        end
    end
end

local function free(f)
    local o = f.s.colo
    if not o.open or f.tier < Config.Colo.tier or not f.owner then return 0 end
    return math.max(0, (o.slots or 0) - #tenants(f))
end

function Colo.View(f)
    local o, mine, offers, away = f.s.colo, {}, {}, {}
    for _, c in ipairs(tenants(f)) do local e = f.equipment[c.equip] mine[#mine + 1] = { serial = c.serial, item = c.item, name = c.d.tl, rack = e and e.rig.name or '', fee = c.d.fe, cut = c.d.cu, earned = Sim.Round(c.d.he or 0) } end
    for _, x in ipairs(rented(f)) do
        local e = x.h.equipment[x.c.equip]
        away[#away + 1] = { serial = x.c.serial, item = x.c.item, host = x.h.label, online = e and Rigs.Active(x.h, e) or false, cond = Sim.Round(x.c.cond, 1), fee = x.c.d.fe, cut = x.c.d.cu, earned = Sim.Round(x.c.d.te or 0) }
    end
    for _, h in pairs(Facilities.list) do
        if h ~= f and free(h) > 0 and slotFor(h, nil) then offers[#offers + 1] = { id = h.id, label = h.label, fee = h.s.colo.fee, cut = h.s.colo.cut, free = free(h), network = Sim.Level('network', h.levels.network) } end
    end
    table.sort(offers, function(a, b) return a.cut < b.cut end)
    table.sort(away, function(a, b) return a.serial < b.serial end)
    table.sort(mine, function(a, b) return a.serial < b.serial end)
    return { can = f.tier >= Config.Colo.tier, open = o.open == true, fee = o.fee or 60, cut = o.cut or 0.15, slots = o.slots or 4, earned = Sim.Round(o.earned or 0), tenants = mine, offers = offers, away = away }
end

--- What the tenants of a rack get out of the coins of this step. Their cards pay the cut and their power.
function Colo.Share(f, e, s, coins, hours)
    local list, total = {}, 0
    for _, c in pairs(Equipment.Parts(f, e.id)) do
        local d = Catalog.Items[c.item]
        if d.cat == 'gpu' then
            local w = d.hash[e.rig.coin] * Sim.ConditionFactor(c.cond) * Silicon.Of(c).hash * ((c.d.f == 'vrm' or c.d.f == 'riser') and 0 or 1)
            total = total + w
            if c.d.tn then list[#list + 1] = { c = c, w = w } end
        end
    end
    if #list == 0 or total <= 0 or coins <= 0 then return 0 end
    local price, out = Market.prices[e.rig.coin].price, 0
    for _, x in ipairs(list) do
        local gross, c = coins * x.w / total, x.c
        local power = (s.each or 0) / 1000 * hours * (c.d.fe or 0) / price
        local net = math.max(0, gross * (1 - (c.d.cu or 0)) - power)
        local t = Facilities.Get(c.d.tn)
        if t then
            t.wallet[e.rig.coin] = t.wallet[e.rig.coin] + net
            DB.SaveWallet(t, e.rig.coin)
            c.d.te, c.d.he = (c.d.te or 0) + net * price, (c.d.he or 0) + (gross - net) * price
            f.s.colo.earned = (f.s.colo.earned or 0) + (gross - net) * price
            out = out + net
        end
    end
    return out
end

--- The card goes back to its owner
function Colo.End(f, c, why)
    local t = Facilities.Get(c.d.tn)
    for _, k in ipairs({ 'tn', 'tl', 'fe', 'cu', 'te', 'he' }) do c.d[k] = nil end
    Components.Put(t or f, c, 'storage')
    if t then
        Log.Add(t, nil, 'colo', c.serial .. ' came back: ' .. why)
        Rigs.Tell(t, 'info', 'Rented slot', c.serial .. ' came back. ' .. why)
        Facilities.Sync(t)
    end
    Log.Add(f, nil, 'colo', 'Lease of ' .. c.serial .. ' ended')
    Rigs.CheckLoad(f)
    Facilities.Sync(f)
    return true
end

function Colo.Clear(f)
    for _, c in ipairs(tenants(f)) do Colo.End(f, c, 'The facility closed') end
    for _, x in ipairs(rented(f)) do Colo.End(x.h, x.c, 'The tenant left') end
    f.s.colo = {}
end

Core.Register('colo:offer', { args = { open = V.bool, slots = V.int(0, 120), fee = V.num(0, Config.Colo.maxFee), cut = V.num(0, Config.Colo.maxCut) }, where = 'laptop', perm = 'colo', limit = { 6, 5000 } }, function(ctx, a)
    local f = ctx.f
    if f.tier < Config.Colo.tier then return false, ('Needs a tier %d facility'):format(Config.Colo.tier) end
    local o = f.s.colo
    o.open, o.slots, o.fee, o.cut = a.open, a.slots, Sim.Round(a.fee, 1), Sim.Round(a.cut, 3)
    DB.SaveFacility(f)
    Log.Add(f, ctx, 'colo', a.open and ('Offers %d slots: $%s per kWh and %d%%'):format(a.slots, o.fee, math.floor(o.cut * 100 + 0.5)) or 'Closed the colocation offer')
    Facilities.Sync(f, false)
    return true
end)

-- the terms on the screen have to be the terms of the lease
Core.Register('colo:rent', { args = { host = V.int(1, 1e9), serial = V.serial, fee = V.num(0, Config.Colo.maxFee), cut = V.num(0, Config.Colo.maxCut) }, where = 'laptop', perm = 'colo', limit = { 6, 5000 } }, function(ctx, a)
    local f, h, c = ctx.f, Facilities.Get(a.host), ctx.f.components[a.serial]
    if not h or h == f or free(h) < 1 then return false, 'This offer is gone' end
    if math.abs(h.s.colo.fee - a.fee) > 0.01 or math.abs(h.s.colo.cut - a.cut) > 0.001 then return false, 'The price or share has changed. Look again' end
    if not c or c.state ~= 'storage' or c.lock or Catalog.Items[c.item].cat ~= 'gpu' then return false, 'Choose a graphics card from your storage' end
    if c.d.f then return false, 'Repair the card first' end
    if Catalog.Items[c.item].tier > h.tier then return false, ('Needs a tier %d facility'):format(Catalog.Items[c.item].tier) end
    local e, slot = slotFor(h, c.item)
    if not e then return false, 'No rack there has a free place with enough power' end
    c.d.tn, c.d.tl, c.d.fe, c.d.cu = f.id, f.label, h.s.colo.fee, h.s.colo.cut
    Components.Put(h, c, 'installed', e.id, slot)
    Log.Add(f, ctx, 'colo', ('Sent %s to %s'):format(c.serial, h.label))
    Log.Add(h, nil, 'colo', ('%s rented a slot in %s'):format(f.label, e.rig.name))
    Rigs.CheckLoad(h)
    Facilities.Sync(h)
    Facilities.Sync(f)
    return true
end)

Core.Register('colo:end', { args = { serial = V.serial }, where = 'laptop', perm = 'colo', limit = { 6, 5000 } }, function(ctx, a)
    local f = ctx.f
    local c = f.components[a.serial]
    if c and c.d.tn then return Colo.End(f, c, 'The host ended the lease') end
    for _, x in ipairs(rented(f)) do if x.c.serial == a.serial then return Colo.End(x.h, x.c, 'You ended the lease') end end
    return false, 'Not found'
end)
