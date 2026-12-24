-- Credit: dealers with `front` give Trusted+ players product now, paid back (dirty money) by a deadline.
if not CSS then return end
-- Late = rep loss and the dealer refuses you until paid. A big debt that stays late = enforcers come looking.
local C = Config.Credit
local now, money = CSS.now, CSS.money
local Fronts = {}          -- [id] = row (open + late + defaulted only)
CSS.Fronts = Fronts

CreateThread(function()
    while not CSS.ready do Wait(100) end
    for _, r in ipairs(MySQL.query.await("SELECT * FROM cs_drug_fronts WHERE status IN ('open', 'late')") or {}) do
        r.owed, r.paid, r.due, r.hit_at, r.qty = tonumber(r.owed), tonumber(r.paid), tonumber(r.due), tonumber(r.hit_at), tonumber(r.qty)
        Fronts[r.id] = r
    end
end)

local function saveFront(f)
    MySQL.prepare('UPDATE cs_drug_fronts SET paid = ?, due = ?, status = ?, hit_at = ? WHERE id = ?', { f.paid, f.due, f.status, f.hit_at, f.id })
end

local function frontOf(identifier, fenceId)
    for _, f in pairs(Fronts) do
        if f.identifier == identifier and f.fence == fenceId and (f.status == 'open' or f.status == 'late') then return f end
    end
end
CSS.frontOf = frontOf

local function left(f) return math.max(0, f.owed - f.paid) end

local function settled(f, src)
    f.status = 'paid'
    saveFront(f)
    Fronts[f.id] = nil
    local fence = Config.Fences[f.fence]
    if src and fence then
        local l = fence.texts and fence.texts.paid
        CSS.SendFenceText(src, f.fence, 'We square. Debt cleared.')
    end
end

-- payouts from a dealer go to what you owe him first; returns how much he kept
function CSS.takeDebt(identifier, fenceId, amount)
    local f = frontOf(identifier, fenceId)
    if not f or amount <= 0 then return 0 end
    local take = math.min(left(f), math.floor(amount))
    f.paid = f.paid + take
    if left(f) <= 0 then settled(f, CSS.sourceOf(identifier)) else saveFront(f) end
    return take
end

-- what the conversation needs: can he front you, what for, and what you owe him
function CSS.creditInfo(src, identifier, fenceId)
    local fence = Config.Fences[fenceId]
    if not C.enabled then return nil end
    local f = frontOf(identifier, fenceId)
    if f then
        return { owes = left(f), due = f.due - now(), late = f.status == 'late', item = f.item, qty = f.qty, dirty = Bridge.GetMoney(src, C.payAccount) }
    end
    if not fence.front or #fence.front == 0 then return nil end
    local idx = CSS.repTier(identifier, fenceId)
    if idx < C.tier then return { locked = Config.Rep.tiers[C.tier].name } end
    local offers = {}
    for i, o in ipairs(fence.front) do
        local info = Config.DrugList[o.item]
        offers[#offers + 1] = { index = i, item = o.item, label = info and info.label or o.item, qty = o.qty, price = o.price, owed = o.qty * o.price, minutes = C.minutes }
    end
    return { offers = offers }
end

-- late with this dealer: he won't deal with you (talk + texts)
function CSS.refusesYou(identifier, fenceId)
    local f = frontOf(identifier, fenceId)
    return f and f.status == 'late' or false
end

lib.callback.register('cs_drugselling:credit:take', function(src, fenceId, index)
    if not C.enabled then return false, 'No credit here.' end
    local fence = Config.Fences[fenceId]
    if not fence or not fence.front then return false, 'He does not front anything.' end
    if not CSS.near(src, fence.coords, Config.FencePedDefaults.interactDistance + 2.5) then return false, 'Get closer.' end
    local identifier = Bridge.Identifier(src)
    local no = CSS.closed('dealers', identifier)
    if no then return false, no end
    if CSS.repTier(identifier, fenceId) < C.tier then return false, ('He only fronts people he trusts (%s).'):format(Config.Rep.tiers[C.tier].name) end
    if frontOf(identifier, fenceId) then return false, 'Pay him back first.' end
    local o = fence.front[tonumber(index) or 0]
    if not o then return false, 'Pick something.' end
    if not Bridge.CanCarry(src, o.item, o.qty) then return false, 'You cannot carry that much.' end
    if not Bridge.AddItem(src, o.item, o.qty) then return false, 'You cannot carry that much.' end
    local owed = o.qty * o.price
    local due = now() + C.minutes * 60
    local id = MySQL.insert.await('INSERT INTO cs_drug_fronts (identifier, fence, item, qty, owed, created, due) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { identifier, fenceId, o.item, o.qty, owed, now(), due })
    Fronts[id] = { id = id, identifier = identifier, fence = fenceId, item = o.item, qty = o.qty, owed = owed, paid = 0, created = now(), due = due, status = 'open', hit_at = 0 }
    CSS.SendFenceText(src, fenceId, ('%s for the %d. You got %d min. Don\'t make me wait.'):format(money(owed), o.qty, C.minutes))
    return true, ('Fronted %dx %s. You owe %s in %d min.'):format(o.qty, (Config.DrugList[o.item] or {}).label or o.item, money(owed), C.minutes), { owed = owed }
end)

lib.callback.register('cs_drugselling:credit:pay', function(src, fenceId, amount)
    local identifier = Bridge.Identifier(src)
    local f = frontOf(identifier, fenceId)
    if not f then return false, 'You do not owe him anything.' end
    local fence = Config.Fences[fenceId]
    if not CSS.near(src, fence.coords, Config.FencePedDefaults.interactDistance + 2.5) then return false, 'Get closer.' end
    amount = math.min(left(f), math.floor(tonumber(amount) or left(f)))
    if amount <= 0 then return false, 'Pay something.' end
    if not Bridge.RemoveMoney(src, C.payAccount, amount, 'front-' .. fenceId) then return false, ('You need %s dirty.'):format(money(amount)) end
    f.paid = f.paid + amount
    local rest = left(f)
    if rest <= 0 then
        if f.status == 'late' then f.status = 'open' end
        settled(f, src)
        return true, ('Paid %s. You are square with him.'):format(money(amount)), { owes = 0 }
    end
    saveFront(f)
    return true, ('Paid %s. You still owe %s.'):format(money(amount), money(rest)), { owes = rest }
end)

-- deadline watch: late -> rep hit + he stops answering; big + still late -> enforcers
CreateThread(function()
    while true do
        Wait(30000)
        local t = now()
        for _, f in pairs(Fronts) do
            local src = CSS.sourceOf(f.identifier)
            if f.status == 'open' and t >= f.due then
                f.status = 'late'
                saveFront(f)
                local pts = CSS.rep(f.identifier, f.fence)
                CSS.setRep(f.identifier, f.fence, math.max(0, pts - C.lateRep))
                if src then CSS.SendFenceText(src, f.fence, ("You're late. %s. Don't hit my line till you pay me."):format(money(left(f)))) end
            elseif f.status == 'late' and left(f) >= C.bigFront and src then
                local first = f.hit_at == 0 and t >= f.due + C.hitAfter * 60
                local again = f.hit_at > 0 and t >= f.hit_at + C.hitEvery * 60
                if first or again then
                    f.hit_at = t
                    saveFront(f)
                    CSS.SendFenceText(src, f.fence, 'You thought I forgot? Look behind you.')
                    TriggerClientEvent('cs_drugselling:client:enforcers', src, { fence = Config.Fences[f.fence].label, e = C.enforcers })
                end
            end
        end
    end
end)

-- the burner Jobs tab
function CSS.frontList(identifier)
    local out = {}
    for _, f in pairs(Fronts) do
        if f.identifier == identifier then
            local fence = Config.Fences[f.fence]
            out[#out + 1] = { id = f.id, label = fence and fence.label or f.fence, item = (Config.DrugList[f.item] or {}).label or f.item, qty = f.qty,
                owes = left(f), owed = f.owed, left = f.due - now(), late = f.status == 'late' }
        end
    end
    table.sort(out, function(a, b) return a.left < b.left end)
    return out
end

-- Boss Panel
function CSS.frontAdmin()
    local out = {}
    for _, f in pairs(Fronts) do
        local src = CSS.sourceOf(f.identifier)
        out[#out + 1] = { id = f.id, name = CSS.Panel.name(f.identifier), identifier = f.identifier, online = src ~= nil, fence = (Config.Fences[f.fence] or {}).label or f.fence,
            item = (Config.DrugList[f.item] or {}).label or f.item, qty = f.qty, owed = f.owed, paid = f.paid, left = f.due - now(), status = f.status }
    end
    table.sort(out, function(a, b) return a.left < b.left end)
    return out
end

function CSS.frontAction(id, action, minutes)
    local f = Fronts[tonumber(id)]
    if not f then return false end
    if action == 'forgive' then
        f.status = 'forgiven'
        saveFront(f)
        Fronts[f.id] = nil
    elseif action == 'paid' then
        f.paid = f.owed
        settled(f, CSS.sourceOf(f.identifier))
    elseif action == 'extend' then
        f.due = math.max(f.due, now()) + (tonumber(minutes) or 30) * 60
        f.status, f.hit_at = 'open', 0
        saveFront(f)
    else
        return false
    end
    return true
end
