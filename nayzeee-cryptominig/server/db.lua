--[[
    nayzeee-cryptominig - database layer. Memory is the truth while the server runs; every change is
    written right away through one ordered queue, so two writes to a row never swap places.
    Empty values travel as '' or 0 and become NULL in SQL (Lua tables can not carry nil).
]]

DB = {}

local queue, head, tail, busy = {}, 1, 0, false

local function push(job)
    tail = tail + 1
    queue[tail] = job
end

local function run(job)
    local ok, err = pcall(function()
        if job.batch then
            MySQL.prepare.await(job.sql, job.params)
        else
            MySQL.query.await(job.sql, job.params)
        end
    end)
    if not ok then print(('^1[nayzeee-cryptominig] database write failed: %s\n%s^0'):format(err, job.sql)) end
end

local function pump()
    if busy then return end
    busy = true
    CreateThread(function()
        while queue[head] do
            local job = queue[head]
            queue[head] = nil
            head = head + 1
            run(job)
        end
        busy = false
    end)
end

function DB.Write(sql, params)
    push({ sql = sql, params = params or {} })
    pump()
end

-- rows = list of parameter lists for the same statement
function DB.Batch(sql, rows)
    if #rows == 0 then return end
    push({ sql = sql, params = rows, batch = true })
    pump()
end

function DB.Insert(sql, params) return MySQL.insert.await(sql, params) end
function DB.Query(sql, params) return MySQL.query.await(sql, params) or {} end

--- Everything still waiting goes out without yielding (resource stop)
function DB.Flush()
    while queue[head] do
        local job = queue[head]
        queue[head] = nil
        head = head + 1
        if job.batch then MySQL.prepare(job.sql, job.params) else MySQL.query(job.sql, job.params) end
    end
end

-- ── statements ──────────────────────────────────────────────────────────────
function DB.SaveFacility(f)
    DB.Write([[UPDATE nayzeee_cryptominig_facilities SET label = ?, shell = ?, price = ?, tier = ?, max_tier = ?, entrance = ?, job = NULLIF(?, ''), gang = NULLIF(?, ''), owner = NULLIF(?, ''), owner_name = NULLIF(?, ''),
        levels = ?, pool = ?, autopay = ?, bill = ?, kwh = ?, bill_next = ?, disconnected = ?, tripped = ?, temp = ? WHERE id = ?]], {
        f.label, f.shell, f.price, f.tier, f.maxTier, json.encode(f.entrance), f.job or '', f.gang or '', f.owner or '', f.ownerName or '',
        json.encode(f.levels), f.pool, f.autopay and 1 or 0, Sim.Round(f.bill, 2), Sim.Round(f.kwh, 3), f.billNext,
        f.disconnected and 1 or 0, f.tripped and 1 or 0, Sim.Round(f.temp, 2), f.id })
end

function DB.SaveComponent(c)
    DB.Write([[INSERT INTO nayzeee_cryptominig_components (serial, facility_id, item, cond, state, holder, equip_id, slot) VALUES (?, NULLIF(?, 0), ?, ?, ?, NULLIF(?, ''), NULLIF(?, ''), NULLIF(?, ''))
        ON DUPLICATE KEY UPDATE facility_id = VALUES(facility_id), cond = VALUES(cond), state = VALUES(state), holder = VALUES(holder),
        equip_id = VALUES(equip_id), slot = VALUES(slot)]],
        { c.serial, c.facility or 0, c.item, Sim.Round(c.cond, 3), c.state, c.holder or '', c.equip or '', c.slot or '' })
end

function DB.DeleteComponent(serial) DB.Write('DELETE FROM nayzeee_cryptominig_components WHERE serial = ?', { serial }) end

function DB.SaveConditions(list)
    local rows = {}
    for _, c in ipairs(list) do rows[#rows + 1] = { Sim.Round(c.cond, 3), c.serial } end
    DB.Batch('UPDATE nayzeee_cryptominig_components SET cond = ? WHERE serial = ?', rows)
end

function DB.SaveEquipment(f, e)
    local r = e.rig
    -- racks keep their rig here, other equipment only whether somebody switched it off
    DB.Write([[INSERT INTO nayzeee_cryptominig_equipment (id, facility_id, item, x, y, z, h, parent, rig) VALUES (?, ?, ?, ?, ?, ?, ?, NULLIF(?, ''), NULLIF(?, ''))
        ON DUPLICATE KEY UPDATE x = VALUES(x), y = VALUES(y), z = VALUES(z), h = VALUES(h), parent = VALUES(parent), rig = VALUES(rig)]],
        { e.id, f.id, e.item, e.x, e.y, e.z, e.h, e.parent or '', r and json.encode({ name = r.name, booted = r.booted, running = r.running, profile = r.profile, coin = r.coin, fault = r.fault, resume = r.resume }) or e.off and '{"off":true}' or '' })
end

function DB.DeleteEquipment(id) DB.Write('DELETE FROM nayzeee_cryptominig_equipment WHERE id = ?', { id }) end

function DB.SaveOrder(f, o)
    DB.Write('INSERT INTO nayzeee_cryptominig_orders (id, facility_id, items, total, buyer, ordered_at, ready_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { o.id, f.id, json.encode(o.items), o.total, o.buyer, o.at, o.ready })
end

function DB.DeleteOrder(id) DB.Write('DELETE FROM nayzeee_cryptominig_orders WHERE id = ?', { id }) end

function DB.SaveWallet(f, coin)
    DB.Write('INSERT INTO nayzeee_cryptominig_wallets (facility_id, coin, balance) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE balance = VALUES(balance)',
        { f.id, coin, Sim.Round(f.wallet[coin], 6) })
end

function DB.SaveCrew(f, m)
    DB.Write([[INSERT INTO nayzeee_cryptominig_crew (facility_id, identifier, name, perms, accepted) VALUES (?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE name = VALUES(name), perms = VALUES(perms), accepted = VALUES(accepted)]],
        { f.id, m.identifier, m.name, json.encode(m.perms), m.accepted and 1 or 0 })
end

function DB.DeleteCrew(f, identifier) DB.Write('DELETE FROM nayzeee_cryptominig_crew WHERE facility_id = ? AND identifier = ?', { f.id, identifier }) end

function DB.SavePrice(coin, p)
    DB.Write('INSERT INTO nayzeee_cryptominig_prices (coin, price, history, updated_at) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE price = VALUES(price), history = VALUES(history), updated_at = VALUES(updated_at)',
        { coin, Sim.Round(p.price, 4), json.encode(p.history), os.time() })
end

function DB.Ledger(f, identifier, kind, amount, note)
    DB.Write([[INSERT INTO nayzeee_cryptominig_ledger (facility_id, identifier, kind, amount, note) VALUES (?, NULLIF(?, ''), ?, ?, NULLIF(?, ''))]], { f.id, identifier or '', kind, math.floor(amount), note or '' })
end
