-- Shared server state, the request router and helpers every module uses.
S = {
    ready = false,
    owner = nil, ownerName = nil, ratingSum = 0.0, ratingCount = 0,
    layout = {},     -- Config.Layout, with anything placed by /salonsetup over it
    ids = {},        -- src -> identifier
    names = {},      -- src -> character name
    duty = {},       -- src -> true while clocked in
    staff = {},      -- identifier -> staff row
    apps = {},       -- identifier -> application row
    stock = {},      -- product -> { uses, present, rack }
    clients = {},    -- id -> walk-in
    sessions = {},   -- src of the stylist -> service in progress
    bookings = {},   -- src of the customer -> booking
    carry = {},      -- src -> { kind, ... }
    looks = {},      -- identifier -> { hair, nails }
    piles = {}, boxes = {},
    vac = {},        -- { holder, mode, ext }
    shift = nil,
}

for k, v in pairs(Config.Layout) do S.layout[k] = v end

local seq = 0
function S.nextId() seq = seq + 1; return seq end

function S.toast(src, text, kind) TriggerClientEvent('nz_salon:toast', src, text, kind or 'info') end

-- Requests -----------------------------------------------------------------
-- One net event carries every request. A handler returns a value, or nil plus a
-- message that is shown to the player.
RPC = { handlers = {} }

function RPC.on(name, rule, fn)
    if not fn then rule, fn = {}, rule end
    RPC.handlers[name] = { rule = rule, fn = fn }
end

function RPC.run(src, name, data)
    local h = RPC.handlers[name]
    if not h or not S.ready then return nil, 'The salon is still starting up.' end
    if type(data) ~= 'table' then data = {} end
    if name ~= 'sync' then
        if not S.ids[src] then return nil, 'Your character is still loading.' end
        local r = h.rule
        if r.owner and not S.isOwner(src) then return nil, 'Only the owner can do that.' end
        if r.staff and not S.duty[src] then return nil, 'Clock in at the reception desk first.' end
        if r.near and not S.near(src, r.near, r.dist) then return nil, 'You are too far away.' end
    end
    return h.fn(src, data)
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
        print(('^1[nz-salon] %s failed: %s^0'):format(name, res))
        res, err = nil, 'Something went wrong. Try again.'
    end
    if name == 'desk:open' or name == 'gallery:list' then   -- these carry photos, so they are streamed instead of sent in one go
        TriggerLatentClientEvent('nz_salon:rpc', src, 400000, id, res, err)
    else
        TriggerClientEvent('nz_salon:rpc', src, id, res, err)
    end
end)

-- People -------------------------------------------------------------------
function S.isOwner(src) return S.owner ~= nil and S.ids[src] == S.owner end
function S.isAdmin(src) return src == 0 or IsPlayerAceAllowed(src, Config.AdminAce) end
function S.isStaff(src) return S.isOwner(src) or S.staff[S.ids[src] or ''] ~= nil end
function S.srcOf(identifier)
    for src, id in pairs(S.ids) do if id == identifier then return src end end
end
function S.dutyCount() local n = 0; for _ in pairs(S.duty) do n = n + 1 end; return n end

function S.pos(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return end
    return GetEntityCoords(ped)
end

--- Is the player at any station of this kind? `at` may also be a point.
function S.near(src, at, dist)
    local p = S.pos(src)
    if not p then return false end
    dist = dist or 4.0
    local target = type(at) == 'string' and S.layout[at] or at
    if target.x then return Logic.dist(p, target) <= dist end
    for i, t in ipairs(target) do if Logic.dist(p, t) <= dist then return true, i end end
    return false
end

-- Money --------------------------------------------------------------------
--- Pays an identifier now if they are online, otherwise on their next login.
function S.credit(identifier, amount, reason)
    if not identifier or amount <= 0 then return end
    local src = S.srcOf(identifier)
    if src and Bridge.add(src, amount, reason) then return end
    MySQL.insert.await('INSERT INTO nz_salon_pending (identifier, amount) VALUES (?, ?) ON DUPLICATE KEY UPDATE amount = amount + VALUES(amount)',
        { identifier, amount })
end

local settling = {}
function S.settlePending(src)
    local id = S.ids[src]
    if not id or settling[id] then return end
    settling[id] = true
    local owed = MySQL.scalar.await('SELECT amount FROM nz_salon_pending WHERE identifier = ?', { id }) or 0
    -- Only what was read is taken off, so a credit landing in between is kept.
    if owed > 0 and MySQL.update.await('UPDATE nz_salon_pending SET amount = amount - ? WHERE identifier = ? AND amount >= ?', { owed, id, owed }) > 0 then
        if Bridge.add(src, owed, 'salon-pending') then
            MySQL.update('UPDATE nz_salon_pending SET settled = ?, settled_at = CURRENT_TIMESTAMP WHERE identifier = ?', { owed, id })
            S.toast(src, ('$%d earned at the salon while you were away is in your bank.'):format(owed), 'good')
        else
            MySQL.update.await('UPDATE nz_salon_pending SET amount = amount + ? WHERE identifier = ?', { owed, id })
        end
    end
    settling[id] = nil
end

-- Replicated state ---------------------------------------------------------
function S.cleanliness() return math.max(0, 100 - #S.piles * Config.Mess.perPile) end
function S.rating() return S.ratingCount > 0 and S.ratingSum / S.ratingCount or 5.0 end

function S.rate(stars)
    S.ratingSum, S.ratingCount = S.ratingSum + stars, S.ratingCount + 1
    MySQL.update('UPDATE nz_salon SET rating_sum = ?, rating_count = ? WHERE id = 1', { S.ratingSum, S.ratingCount })
end

function S.pushShift()
    local s = S.shift
    GlobalState.nzShift = {
        open = s ~= nil, clean = S.cleanliness(), rating = Logic.round(S.rating() * 10) / 10,
        served = s and s.served or 0, revenue = s and s.revenue or 0,
    }
end

function S.pushClients()
    local out = {}
    for _, c in pairs(S.clients) do
        out[#out + 1] = { id = c.id, seat = c.seat, status = c.status, net = c.net, mood = Logic.mood(c.patience) }
    end
    GlobalState.nzClients = out
end

function S.pushVac() GlobalState.nzVac = { holder = S.vac.holder, mode = S.vac.mode, ext = S.vac.ext } end
function S.pushBoxes() GlobalState.nzBoxes = S.boxes end

function S.setCarry(src, what)
    S.carry[src] = what
    Player(src).state:set('nzCarry', what and { kind = what.kind, product = what.product, count = what.count } or nil, true)
end

AddEventHandler('playerDropped', function() bucket[source] = nil end)
