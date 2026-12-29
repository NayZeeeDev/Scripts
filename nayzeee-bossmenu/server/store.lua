Store = {}

local TEMPLATE_MODES = { manual = true, schedule = true, lowstock = true }
local reportedFull = {}
local lowStockWarned = {}

local function findItem(job, itemId)
    for _, item in ipairs(job.items) do
        if item.id == itemId then return item end
    end
    return nil
end

local function getStash(job, stashId)
    local point = job.points[stashId]
    if point and point.kind == 'stash' then return point end
    return nil
end

--- Merges duplicate lines and checks every one of them against the live catalog. Prices never come from the client.
local function buildLines(ctx, job, raw)
    if type(raw) ~= 'table' or #raw == 0 then return nil, 'Your cart is empty.' end
    if #raw > Config.store.maxCartLines then return nil, 'That is too many different items for one order.' end
    local lines, byItem = {}, {}
    for _, entry in ipairs(raw) do
        local item = type(entry) == 'table' and findItem(job, Utils.toInt(entry.id, 1) or -1) or nil
        local quantity = item and Utils.toInt(entry.qty, 1, Config.store.maxLineQuantity)
        if not item then return nil, 'An item in your cart is no longer sold.' end
        if not quantity then return nil, ('Pick between 1 and %d of %s.'):format(Config.store.maxLineQuantity, item.label) end
        if ctx and not ctx.bypassRank and ctx.grade < item.minGrade then
            return nil, ('Your rank cannot order %s.'):format(item.label)
        end
        local line = byItem[item.id]
        if line then
            line.qty = line.qty + quantity
        else
            line = { id = item.id, item = item.item, label = item.label, qty = quantity, price = item.price, minutes = item.deliveryMinutes }
            byItem[item.id] = line
            lines[#lines + 1] = line
        end
        if line.qty > Config.store.maxLineQuantity then
            return nil, ('Pick between 1 and %d of %s.'):format(Config.store.maxLineQuantity, item.label)
        end
    end
    return lines
end

--- ctx is nil for orders placed by a schedule or a low-stock rule.
function Store.place(job, ctx, stashId, rawLines, source, templateId)
    if Inventory.name == 'none' then return false, 'No supported inventory is running, so nothing could be delivered.' end
    local stash = getStash(job, stashId)
    if not stash then return false, 'Pick a stash for the delivery.' end
    local lines, reason = buildLines(ctx, job, rawLines)
    if not lines then return false, reason end

    local total, minutes = 0, 0
    for _, line in ipairs(lines) do
        total = total + line.price * line.qty
        minutes = math.max(minutes, line.minutes >= 0 and line.minutes or job.deliveryMinutes)
        line.minutes = nil
    end
    local id, now = Finance.reference('ORD'), os.time()
    local encoded = json.encode(lines)
    local insert = {
        [[INSERT INTO bossmenu_orders (id, job, stash, items, pending, total, source, template_id, ordered_by, ordered_name, created_at, deliver_at)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)]],
        { id, job.name, stash.id, encoded, encoded, total, source, templateId or 0, ctx and ctx.id or '', ctx and ctx.name or 'Auto restock', now, now + minutes * 60 },
    }
    if total == 0 then
        if not DB.transaction({ insert }) then return false, 'The order could not be saved.' end
    else
        local ok, failure = Finance.move({ {
            job = job, amount = -total, type = 'order', actor = ctx or { id = '', name = 'Auto restock' },
            memo = ('%d %s to %s'):format(#lines, #lines == 1 and 'item' or 'items', stash.label), reference = id,
        } }, { insert })
        if not ok then return false, failure end
    end
    Audit.log(job.name, ctx, 'order', ('%s for %s'):format(id, Utils.money(total)))
    if ctx then Audit.checkVelocity(job.name, ctx, 'order', total) end
    Live.push(job.name, 'orders')
    return { id = id, total = total, deliverAt = now + minutes * 60, message = ('Order placed for %s.'):format(Utils.money(total)) }
end

--[[ Deliveries ------------------------------------------------------------]]

local function getDropPoint(job, stashId)
    local fallback = getStash(job, stashId) or getStash(job, job.defaultStash)
    if fallback then return fallback end
    for _, point in pairs(job.points) do
        if point.kind == 'stash' then return point end
    end
    return nil
end

local function finishDelivery(job, order, point)
    DB.update("UPDATE bossmenu_orders SET status = 'delivered', pending = '[]', delivered_at = ? WHERE id = ?", { os.time(), order.id })
    reportedFull[order.id] = nil
    Audit.log(job.name, nil, 'delivery', ('%s arrived at %s'):format(order.id, point.label))
    Inbox.push(job.name, 'delivery', 'success', 'Delivery arrived', ('Order %s is in %s.'):format(order.id, point.label), true)
    Live.push(job.name, 'orders')
end

local function postponeDelivery(job, order, remaining, reason)
    DB.update("UPDATE bossmenu_orders SET status = 'pending', pending = ?, deliver_at = ? WHERE id = ?",
        { json.encode(remaining), os.time() + Config.store.retryMinutes * 60, order.id })
    Live.push(job.name, 'orders')
    if reportedFull[order.id] then return end
    reportedFull[order.id] = true
    Inbox.push(job.name, 'delivery', 'warning', 'Delivery waiting', ('Order %s: %s'):format(order.id, reason))
end

local function deliver(order)
    -- claiming the row first means a delivery can never run twice
    if DB.update("UPDATE bossmenu_orders SET status = 'delivering' WHERE id = ? AND status = 'pending'", { order.id }) ~= 1 then return end
    local job = Registry.get(order.job)
    if not job then return end
    local remaining = Utils.decode(order.pending, {})
    local point = getDropPoint(job, order.stash)
    if not point then return postponeDelivery(job, order, remaining, 'there is no stash to deliver to.') end
    local index = 1
    while remaining[index] do
        if Inventory.add(point, remaining[index].item, remaining[index].qty) then
            table.remove(remaining, index)
            -- progress is saved after every line, so a crash halfway cannot hand out the same line again
            DB.update('UPDATE bossmenu_orders SET pending = ? WHERE id = ?', { #remaining > 0 and json.encode(remaining) or '[]', order.id })
        else
            index = index + 1
        end
    end
    if #remaining == 0 then return finishDelivery(job, order, point) end
    postponeDelivery(job, order, remaining, ('%s has no room for %d more %s.'):format(point.label, #remaining, #remaining == 1 and 'item' or 'items'))
end

function Store.deliverDue()
    for _, order in ipairs(DB.query("SELECT id, job, stash, pending FROM bossmenu_orders WHERE status = 'pending' AND deliver_at <= ? ORDER BY deliver_at LIMIT 25", { os.time() })) do
        local ok, message = pcall(deliver, order)
        if not ok then print(('^1[bossmenu] delivery %s failed: %s^0'):format(order.id, message)) end
    end
end

--[[ Restock templates -----------------------------------------------------]]

local function toTemplate(row)
    return {
        id = row.id, name = row.name, stash = row.stash, items = Utils.decode(row.items, {}), mode = row.mode,
        everyHours = tonumber(row.every_hours) or 0, nextRun = tonumber(row.next_run) or 0, createdBy = row.created_by,
    }
end

--- Drops lines whose catalog item was removed, so one old item does not block the rest.
local function getTemplateLines(job, template)
    local lines = {}
    for _, line in ipairs(template.items) do
        if findItem(job, line.id) then lines[#lines + 1] = { id = line.id, qty = line.qty } end
    end
    return lines
end

local function reportFailedRestock(job, template, reason)
    Inbox.push(job.name, 'restock', 'warning', 'Restock skipped', ('%s: %s'):format(template.name, reason))
end

function Store.runSchedules()
    for _, row in ipairs(DB.query("SELECT * FROM bossmenu_restock WHERE mode = 'schedule' AND next_run <= ?", { os.time() })) do
        local job, template = Registry.get(row.job), toTemplate(row)
        -- moved forward before ordering, so a failing order is not retried every few seconds
        DB.update('UPDATE bossmenu_restock SET next_run = ? WHERE id = ?', { os.time() + math.max(1, template.everyHours) * 3600, template.id })
        if job then
            local ok, reason = Store.place(job, nil, template.stash, getTemplateLines(job, template), 'schedule', template.id)
            if not ok then reportFailedRestock(job, template, reason) end
        end
    end
end

local function getShortLines(job, template, stash)
    local lines = {}
    for _, line in ipairs(template.items) do
        local item = findItem(job, line.id)
        local count = item and (line.min or 0) > 0 and Inventory.count(stash, item.item)
        if count and count < line.min then lines[#lines + 1] = { id = line.id, qty = line.qty } end
    end
    return lines
end

function Store.checkLowStock()
    for _, row in ipairs(DB.query("SELECT * FROM bossmenu_restock WHERE mode = 'lowstock'")) do
        local job, template = Registry.get(row.job), toTemplate(row)
        local stash = job and getStash(job, template.stash)
        local isOnTheWay = DB.scalar("SELECT 1 FROM bossmenu_orders WHERE template_id = ? AND status IN ('pending', 'delivering') LIMIT 1", { template.id }) ~= nil
        local lines = stash and not isOnTheWay and getShortLines(job, template, stash) or {}
        if #lines > 0 then
            local ok, reason = Store.place(job, nil, template.stash, lines, 'lowstock', template.id)
            if ok then lowStockWarned[template.id] = nil end
            if not ok and os.time() - (lowStockWarned[template.id] or 0) > 3600 then
                lowStockWarned[template.id] = os.time()
                reportFailedRestock(job, template, reason)
            end
        end
    end
end

function Store.start()
    DB.query("UPDATE bossmenu_orders SET status = 'pending' WHERE status = 'delivering'")
    CreateThread(function()
        local nextLowStock = os.time() + 60
        while true do
            Wait(Config.store.checkSeconds * 1000)
            Store.deliverDue()
            Store.runSchedules()
            if os.time() >= nextLowStock then
                nextLowStock = os.time() + Config.store.lowStockMinutes * 60
                Store.checkLowStock()
            end
        end
    end)
end

--[[ Requests --------------------------------------------------------------]]

Security.register('store:get', { permission = 'orderSupplies' }, function(ctx)
    local job = ctx.job
    local orders = DB.query([[SELECT id, stash, items, pending, total, status, source, ordered_name AS orderedBy, created_at AS createdAt,
        deliver_at AS deliverAt, delivered_at AS deliveredAt FROM bossmenu_orders WHERE job = ?
        ORDER BY FIELD(status, 'delivering', 'pending') DESC, created_at DESC LIMIT 30]], { job.name })
    for _, order in ipairs(orders) do
        order.items = Utils.decode(order.items, {})
        order.pending = Utils.decode(order.pending, {})
        order.total = tonumber(order.total)
    end
    local templates = {}
    for _, row in ipairs(DB.query('SELECT * FROM bossmenu_restock WHERE job = ? ORDER BY name', { job.name })) do
        templates[#templates + 1] = toTemplate(row)
    end
    return {
        items = job.items, stashes = Main.describeStashes(job), grades = Main.describeGrades(job), orders = orders, templates = templates,
        balance = Banking.get(job.society), defaultStash = job.defaultStash, deliveryMinutes = job.deliveryMinutes,
        maxQuantity = Config.store.maxLineQuantity, now = os.time(),
    }
end)

Security.register('store:pay', { permission = 'orderSupplies', limit = { 4, 10 } }, function(ctx, data)
    return Store.place(ctx.job, ctx, Utils.toInt(data.stash, 1) or -1, data.lines, 'manual')
end)

Security.register('store:cancel', { permission = 'orderSupplies', limit = { 4, 10 } }, function(ctx, data)
    local id = Utils.toText(data.id, 16)
    local order = id and DB.single('SELECT id, items, pending, total FROM bossmenu_orders WHERE id = ? AND job = ?', { id, ctx.job.name })
    if not order then return false, 'That order does not exist.' end
    if #Utils.decode(order.items, {}) ~= #Utils.decode(order.pending, {}) then return false, 'Part of this order has already arrived.' end
    if DB.update("UPDATE bossmenu_orders SET status = 'cancelled' WHERE id = ? AND status = 'pending' AND pending = ?", { id, order.pending }) ~= 1 then
        return false, 'This order can no longer be cancelled.'
    end
    local total = tonumber(order.total) or 0
    if total > 0 then
        local ok, reason = Finance.move({ { job = ctx.job, amount = total, type = 'refund', actor = ctx, memo = 'Order cancelled', reference = id } })
        if not ok then
            DB.update("UPDATE bossmenu_orders SET status = 'pending' WHERE id = ? AND status = 'cancelled'", { id })
            return false, reason
        end
    end
    Audit.log(ctx.job.name, ctx, 'order_cancel', ('%s refunded %s'):format(id, Utils.money(total)))
    Live.push(ctx.job.name, 'orders')
    return { message = ('Order cancelled, %s refunded.'):format(Utils.money(total)) }
end)

Security.register('store:saveTemplate', { permission = 'orderSupplies' }, function(ctx, data)
    local name = Utils.toText(data.name, 50)
    if not name then return false, 'Give the template a name.' end
    if not TEMPLATE_MODES[data.mode] then return false, 'Pick how this template runs.' end
    local stash = getStash(ctx.job, Utils.toInt(data.stash, 1) or -1)
    if not stash then return false, 'Pick a stash for the delivery.' end
    local lines, reason = buildLines(ctx, ctx.job, data.items)
    if not lines then return false, reason end
    local minimums = {}
    for _, entry in ipairs(data.items) do minimums[entry.id] = Utils.toInt(entry.min, 0, 100000) or 0 end
    local items, hasMinimum = {}, false
    for index, line in ipairs(lines) do
        items[index] = { id = line.id, qty = line.qty, min = minimums[line.id] or 0 }
        hasMinimum = hasMinimum or items[index].min > 0
    end
    if data.mode == 'lowstock' and not hasMinimum then return false, 'Set a minimum for at least one item.' end
    local hours = data.mode == 'schedule' and Utils.toInt(data.everyHours, 1, 720) or 0
    if data.mode == 'schedule' and hours == 0 then return false, 'Pick between 1 and 720 hours.' end
    local nextRun = hours > 0 and os.time() + hours * 3600 or 0
    local id = Utils.toInt(data.id, 1)
    if id then
        DB.update('UPDATE bossmenu_restock SET name = ?, stash = ?, items = ?, mode = ?, every_hours = ?, next_run = ? WHERE id = ? AND job = ?',
            { name, stash.id, json.encode(items), data.mode, hours, nextRun, id, ctx.job.name })
    else
        local existing = tonumber(DB.scalar('SELECT COUNT(*) FROM bossmenu_restock WHERE job = ?', { ctx.job.name })) or 0
        if existing >= 30 then return false, 'Remove an old template first.' end
        DB.insert('INSERT INTO bossmenu_restock (job, name, stash, items, mode, every_hours, next_run, created_by) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            { ctx.job.name, name, stash.id, json.encode(items), data.mode, hours, nextRun, ctx.name })
    end
    Audit.log(ctx.job.name, ctx, 'restock_save', ('%s (%s)'):format(name, data.mode))
    Live.push(ctx.job.name, 'orders')
    return { message = 'Template saved.' }
end)

local function findTemplate(ctx, rawId)
    local row = DB.single('SELECT * FROM bossmenu_restock WHERE id = ? AND job = ?', { Utils.toInt(rawId, 1) or -1, ctx.job.name })
    return row and toTemplate(row)
end

Security.register('store:runTemplate', { permission = 'orderSupplies', limit = { 4, 10 } }, function(ctx, data)
    local template = findTemplate(ctx, data.id)
    if not template then return false, 'That template no longer exists.' end
    return Store.place(ctx.job, ctx, template.stash, getTemplateLines(ctx.job, template), 'template', template.id)
end)

Security.register('store:deleteTemplate', { permission = 'orderSupplies' }, function(ctx, data)
    local template = findTemplate(ctx, data.id)
    if not template then return false, 'That template no longer exists.' end
    DB.query('DELETE FROM bossmenu_restock WHERE id = ?', { template.id })
    Audit.log(ctx.job.name, ctx, 'restock_delete', template.name)
    Live.push(ctx.job.name, 'orders')
    return { message = 'Template removed.' }
end)
