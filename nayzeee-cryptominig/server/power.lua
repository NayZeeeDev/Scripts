--[[
    nayzeee-cryptominig - electricity: breaker, bill, reviews, auto-pay
]]

Power = {}

local function reconnect(f)
    if f.disconnected then
        f.disconnected = false
        Rigs.Resume(f)
    end
end

--- Bill review. Runs from the simulation step. Returns true when the supply was cut or restored.
function Power.Review(f)
    local now = Core.Now()
    if f.billNext == 0 then f.billNext = now + Config.Billing.reviewHours * 3600 return end
    if now < f.billNext then return end
    while f.billNext <= now do f.billNext = f.billNext + Config.Billing.reviewHours * 3600 end
    local due = math.floor(f.bill)
    if due <= 0 then return end
    if f.autopay and f.owner then
        local src = FW.Source(f.owner)
        local paid
        if src then paid = FW.Take(src, Config.Money.account, due, 'electricity') else paid = FW.TakeOffline(f.owner, due) end
        if paid then
            f.bill = math.max(0, f.bill - due)
            DB.Ledger(f, f.owner, 'power', -due, 'auto-pay')
            Core.Notify(src, 'success', f.label, ('Electricity bill of $%d was paid'):format(due))
            local back = f.disconnected
            reconnect(f)
            return back
        end
        Core.Notify(src, 'warning', f.label, 'Auto-pay failed: not enough money in the bank')
    end
    if f.bill >= Config.Billing.floor and not f.disconnected then
        f.disconnected = true
        Rigs.StopAll(f, true)
        Rigs.Tell(f, 'error', 'Supply disconnected', ('The open bill of $%d was not paid'):format(due))
        return true
    end
end

Core.Register('power:pay', { where = 'laptop', perm = 'power', limit = { 3, 5000 } }, function(ctx)
    local f = ctx.f
    local due = math.ceil(f.bill)
    if due < 1 then return false, 'There is nothing to pay' end
    if not FW.Charge(ctx.src, due, 'electricity') then return false, 'You can not afford this' end
    f.bill = 0
    DB.Ledger(f, ctx.id, 'power', -due)
    reconnect(f)
    Rigs.Refresh(f)
    DB.SaveFacility(f)
    Facilities.Sync(f)
    return { paid = due }
end)

-- auto-pay spends the owner's money, so only the owner can switch it
Core.Register('power:auto', { args = { on = V.bool }, where = 'laptop', perm = 'owner', limit = { 6, 5000 } }, function(ctx, a)
    ctx.f.autopay = a.on
    DB.SaveFacility(ctx.f)
    Facilities.Sync(ctx.f, false)
    return true
end)

Core.Register('power:reset', { where = 'laptop', perm = 'rigs', limit = { 3, 5000 } }, function(ctx)
    local f = ctx.f
    if not f.tripped then return false, 'The breaker is fine' end
    f.tripped = false
    Rigs.Resume(f)
    DB.SaveFacility(f)
    Facilities.Sync(f)
    return true
end)
