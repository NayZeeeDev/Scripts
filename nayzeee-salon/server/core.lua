-- Shared server state, the request router and helpers every module uses.
-- Anything that belongs to one salon lives in its entry of S.salons, created in
-- salons.lua. What is here belongs to players, who can only be in one place.
S = {
    ready = false,
    salons = {},     -- key -> salon
    ids = {},        -- src -> identifier
    names = {},      -- src -> character name
    duty = {},       -- src -> the salon they are clocked in at
    sessions = {},   -- src of the stylist -> service in progress
    bookings = {},   -- src of the customer -> booking
    carry = {},      -- src -> { sal, kind, ... }
    looks = {},      -- identifier -> { hair, nails }
}

local seq = 0
function S.nextId() seq = seq + 1; return seq end

function S.toast(src, text) TriggerClientEvent('nz_salon:toast', src, text) end

-- Requests -----------------------------------------------------------------
-- One net event carries every request. The salon is worked out here from where
-- the player is standing, never taken from the client. A handler receives
-- (src, data, salon) and returns a value, or nil plus a message for the player.
RPC = { handlers = {} }

--- rule: anywhere = no salon needed, staff = clocked in here, owner = owns this
--- one, near = key of a station (dist overrides the usual reach).
function RPC.on(name, rule, fn) RPC.handlers[name] = { rule = rule, fn = fn } end

function RPC.run(src, name, data)
    local h = RPC.handlers[name]
    if not h or not S.ready then return nil, 'The salon is still starting up.' end
    if type(data) ~= 'table' then data = {} end
    local r, sal = h.rule, nil
    if name ~= 'sync' then
        if not S.ids[src] then return nil, 'Your character is still loading.' end
        if not r.anywhere then
            sal = S.sessions[src] and S.sessions[src].sal or S.salonAt(src)
            if not sal then return nil, 'You are not at a salon.' end
            if r.owner and not S.isOwner(sal, src) then return nil, 'Only the owner can do that.' end
            if r.staff and S.duty[src] ~= sal then return nil, 'Clock in at the reception desk first.' end
            if r.near and not S.near(src, sal.layout[r.near], r.dist) then return nil, 'You are too far away.' end
        end
    end
    return h.fn(src, data, sal)
end

local bucket = {}
RegisterNetEvent('nz_salon:rpc', function(id, name, data)
    local src = source
    if type(id) ~= 'number' or type(name) ~= 'string' then return end
    local now, b = GetGameTimer(), bucket[src]
    if not b then b = { left = 40, at = now }; bucket[src] = b end
    b.left = math.min(40, b.left + (now - b.at) * 0.02); b.at = now  -- 20 a second, bursts of 40
    if b.left < 1 then TriggerClientEvent('nz_salon:rpc', src, id, nil, 'Slow down a little.'); return end
    b.left = b.left - 1
    local ok, res, err = pcall(RPC.run, src, name, data)
    if not ok then
        print(('^1[nayzeee-salon] %s failed: %s^0'):format(name, res))
        res, err = nil, 'Something went wrong. Try again.'
    end
    if name == 'desk:open' or name == 'nails:design' then   -- carries pictures, so it is streamed instead of sent in one go
        TriggerLatentClientEvent('nz_salon:rpc', src, 400000, id, res, err)
    else
        TriggerClientEvent('nz_salon:rpc', src, id, res, err)
    end
end)
AddEventHandler('playerDropped', function() bucket[source] = nil end)

-- People and places ----------------------------------------------------------
function S.isAdmin(src) return src == 0 or IsPlayerAceAllowed(src, Config.AdminAce) end
function S.isOwner(sal, src) return sal.owner ~= nil and S.ids[src] == sal.owner end
function S.isStaff(sal, src) return S.isOwner(sal, src) or sal.staff[S.ids[src] or ''] ~= nil end
function S.srcOf(identifier)
    for src, id in pairs(S.ids) do if id == identifier then return src end end
end
function S.dutyCount(sal) local n = 0; for _, at in pairs(S.duty) do if at == sal then n = n + 1 end end; return n end

--- Message everyone clocked in at a salon, and its owner wherever they are.
function S.tellStaff(sal, text, ownerToo)
    for src, id in pairs(S.ids) do if S.duty[src] == sal or (ownerToo and id == sal.owner) then S.toast(src, text) end end
end

function S.pos(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped) end
end

--- Is the player at this point, or at any point of this list?
function S.near(src, at, dist)
    local p = S.pos(src)
    if not p or not at then return false end
    dist = dist or 4.0
    if at.x then return Logic.dist(p, at) <= dist end
    for i, t in ipairs(at) do if Logic.dist(p, t) <= dist then return true, i end end
    return false
end

--- The open-for-use salon whose door is closest, if the player is close to one.
function S.salonAt(src)
    local p, best, at = S.pos(src), Config.Radius.find, nil
    if not p then return end
    for _, sal in pairs(S.salons) do
        if sal.live then
            local d = Logic.dist(p, sal.layout.door)
            if d < best then best, at = d, sal end
        end
    end
    return at
end

-- Money --------------------------------------------------------------------
-- Every payout is written to the ledger. Someone who is offline is paid from it
-- when they next log in.
function S.credit(sal, identifier, amount, kind, service)
    if not identifier or amount <= 0 then return end
    local src = S.srcOf(identifier)
    local paid = src ~= nil and Bridge.add(src, amount, 'salon-' .. kind)
    MySQL.insert.await("INSERT INTO nzsalon_ledger (salon, identifier, kind, service, amount, paid) VALUES (?, ?, ?, NULLIF(?, ''), ?, ?)",
        { sal.id, identifier, kind, service or '', amount, paid and 1 or 0 })
end

local settling = {}
function S.settle(src)
    local id = S.ids[src]
    if not id or settling[id] then return end
    settling[id] = true
    local total = 0
    for _, row in ipairs(MySQL.query.await('SELECT id, amount FROM nzsalon_ledger WHERE identifier = ? AND paid = 0', { id })) do
        -- The row is claimed before the money moves, so it can never be paid twice.
        if S.ids[src] == id and MySQL.update.await('UPDATE nzsalon_ledger SET paid = 1 WHERE id = ? AND paid = 0', { row.id }) > 0 then
            if Bridge.add(src, row.amount, 'salon-owed') then total = total + row.amount
            else MySQL.update.await('UPDATE nzsalon_ledger SET paid = 0 WHERE id = ?', { row.id }) end
        end
    end
    settling[id] = nil
    if total > 0 then S.toast(src, ('$%d from the salon was paid in while you were away.'):format(total)) end
end

-- What a player is holding, visible to everyone nearby -------------------------
function S.setCarry(src, what)
    S.carry[src] = what
    Player(src).state:set('nzCarry', what and { kind = what.kind, product = what.product, count = what.count } or nil, true)
end
