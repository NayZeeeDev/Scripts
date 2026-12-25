--[[ Pharmacy: the price list and the checkout live here; the client only sends item keys and amounts. ]]

local cfg = Config.Pharmacy
local last = {}

local function no(err, ...) return { ok = false, err = err or 'err.request', args = { ... } } end

local function productsFor(src)
    local out, medic = {}, EMS.IsMedic(src)
    for _, pr in ipairs(cfg.products) do
        local def = Config.ItemDefs[pr.item]
        if def and (not pr.medic or medic) then
            local name = Config.Items[pr.item] or pr.item
            out[#out + 1] = { id = pr.item, label = def.label, text = def.description, category = def.category, price = pr.price,
                medic = pr.medic, image = def.image or name }
        end
    end
    return out
end

lib.callback.register('ems:pharmacy:open', function(src, pointId)
    if not EMS.Points.Check(src, pointId, 'pharmacy', 4.0) then return no('err.too_far') end
    return { ok = true, products = productsFor(src), categories = cfg.categories, max = cfg.maxPerItem, accounts = cfg.accounts,
        cash = Bridge.GetMoney(src, 'cash'), bank = Bridge.GetMoney(src, 'bank') }
end)

lib.callback.register('ems:pharmacy:buy', function(src, pointId, cart, account)
    if not EMS.Points.Check(src, pointId, 'pharmacy', 5.0) then return no('err.too_far') end
    if type(cart) ~= 'table' or not EMS.Util.has(cfg.accounts, account) then return no() end
    local now = GetGameTimer()
    if last[src] and now - last[src] < 1000 then return no() end
    last[src] = now
    local allowed, lines, total, seen = {}, {}, 0, {}
    for _, pr in ipairs(productsFor(src)) do allowed[pr.id] = pr end
    for _, line in ipairs(cart) do
        local pr = type(line) == 'table' and allowed[line.id]
        local n = type(line) == 'table' and EMS.Util.num(line.n, 1, cfg.maxPerItem)
        if not pr or not n or n % 1 ~= 0 or seen[line.id] or #lines >= cfg.maxLines then return no() end
        seen[line.id] = true
        lines[#lines + 1] = { id = pr.id, name = Config.Items[pr.id] or pr.id, label = pr.label, n = math.floor(n), price = pr.price }
        total = total + pr.price * n
    end
    if #lines == 0 then return no() end
    for _, l in ipairs(lines) do
        if not Bridge.Inv.CanCarry(src, l.name, l.n) then return no('pharmacy.no_space', l.label) end
    end
    if not Bridge.RemoveMoney(src, account, total, 'ems-pharmacy') then return no('pharmacy.no_money') end
    local refund = 0
    for _, l in ipairs(lines) do
        if not Bridge.Inv.AddItem(src, l.name, l.n) then refund = refund + l.price * l.n l.failed = true end
    end
    if refund > 0 then Bridge.AddMoney(src, account, refund, 'ems-pharmacy-refund') end
    total = math.floor(total - refund)
    if total > 0 then
        local pt = EMS.Points.Get(pointId)
        local dept = pt and EMS.Dept.Get(pt.department)
        if dept and dept.job then Bridge.Society.Add(dept.job, total) end
        MySQL.prepare('INSERT INTO ems_pharmacy_orders (identifier, `lines`, total, account) VALUES (?, ?, ?, ?)',
            { Bridge.GetIdentifier(src), json.encode(lines), total, account })
    end
    return { ok = total > 0, err = total <= 0 and 'pharmacy.no_space' or nil, args = { '' }, total = total, refund = refund,
        cash = Bridge.GetMoney(src, 'cash'), bank = Bridge.GetMoney(src, 'bank') }
end)

AddEventHandler('playerDropped', function() last[source] = nil end)
