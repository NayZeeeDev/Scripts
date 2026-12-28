-- Charges, fines and jail time. Amounts always come from config/police.lua, never from the client.
local byId = {}
for _, c in ipairs(Config.Charges) do byId[c.id] = c end

-- [{ id, count }] -> [{ id, label, class, count, fine, jail }], fine, jail
function ResolveCharges(list)
    local out, fine, jail = {}, 0, 0
    for _, c in ipairs(type(list) == 'table' and list or {}) do
        local def = type(c) == 'table' and byId[c.id]
        if def and #out < 20 then
            local n = Int(c.count or 1, 1, 10)
            out[#out + 1] = { id = def.id, label = def.label, class = def.class, count = n, fine = def.fine * n, jail = def.jail * n }
            fine, jail = fine + def.fine * n, jail + def.jail * n
        end
    end
    return out, fine, jail
end

-- kind: 'record' = write it down, 'fine' = and collect the money, 'jail' = fine + jail
Action('justice:apply', 'charges.apply', function(me, d)
    local kind = OneOf(d.kind, { 'record', 'fine', 'jail' }, 'record')
    if kind ~= 'record' and not Can(me, kind == 'jail' and 'jail.issue' or 'fine.issue') then return Fail('Your rank does not allow that.') end
    local p = Bridge.Person(Str(d.identifier, 80))
    if not p then return Fail('Pick a citizen first.') end
    if p.id == me.id then return Fail('You cannot charge yourself.') end
    local charges, fine, jail = ResolveCharges(d.charges)
    if #charges == 0 then return Fail('Add at least one charge.') end
    if Cooldown(('justice:%s:%s'):format(me.id, p.id), 5) then return Fail('Already filed. Wait a few seconds.') end
    local cut = 1 - Int(d.reduction, 0, Config.Police.maxReduction) / 100
    fine, jail = math.floor(fine * cut), math.floor(jail * cut)
    if kind == 'fine' then jail = 0 end

    local target = Bridge.SourceOf(p.id)
    if kind == 'jail' and jail > 0 then
        if not target then return Fail(p.name .. ' is not in the city.') end
        if #(GetEntityCoords(GetPlayerPed(me.src)) - GetEntityCoords(GetPlayerPed(target))) > 60.0 then return Fail(p.name .. ' has to be with you.') end
    end

    local names = {}
    for _, c in ipairs(charges) do names[#names + 1] = c.count > 1 and ('%dx %s'):format(c.count, c.label) or c.label end
    local reason = Str(table.concat(names, ', '), 200)
    local payment, ref, jailed = 'recorded', nil, false
    if kind ~= 'record' and fine > 0 then payment, ref = Services.Charge({ target = p.id, officer = me.src, job = me.job, amount = fine, reason = reason }) end
    if kind == 'jail' and jail > 0 then jailed = Services.Jail(target, jail, me.src, reason) end

    local report = Int(d.report)
    local id = MySQL.insert.await([[INSERT INTO nzm_convictions (identifier, name, kind, charges, fine, jail, note, payment, jailed, report_id, officer, officer_id, created)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)]],
        { p.id, p.name, kind, json.encode(charges), fine, jail, Str(d.note, 250), payment, jailed and 1 or 0, report > 0 and report or nil, me.name, me.id, os.time() })
    if d.serve then
        MySQL.update('UPDATE nzm_warrants SET status = "served", closed_by = ? WHERE identifier = ? AND status = "active"', { me.name, p.id })
        Push('refresh', 'warrants', { service = 'police' })
    end
    if target and kind ~= 'record' then
        Notify(target, 'warning', kind == 'jail' and 'You have been sentenced' or 'You have been fined',
            ('%s%s%s for %s'):format(Config.Currency, fine, kind == 'jail' and jail > 0 and (' and %d months'):format(jail) or '', reason))
    end
    if kind ~= 'record' then Notice.Sentence(p.id, { kind = kind, charges = charges, fine = fine, jail = jail, payment = payment, officer = me.name }) end
    Log(me, kind == 'jail' and 'Sentence' or kind == 'fine' and 'Fine' or 'Criminal record', ('%s: %s'):format(p.name, reason), p.id)
    Webhook('justice', kind == 'jail' and 'Sentence' or 'Charges filed', ('**%s**\n%s\nFine %s%d, jail %d months\nBy %s'):format(p.name, reason, Config.Currency, fine, jail, me.name))
    return { id = id, fine = fine, jail = jail, payment = payment, ref = ref, jailed = jailed, jailScript = Services.JailName() }
end)
