-- One object per entry in config/salons.lua: ownership, stock, staff, rating and
-- layout from the database, plus whatever is happening inside it right now.

local function merge(cfg, saved)
    if not cfg and not saved then return {} end
    local out = {}
    for k, v in pairs(cfg or {}) do out[k] = v end
    for k, v in pairs(saved or {}) do out[k] = v end
    return out
end

local function create(id, cfg)
    return {
        id = id, cfg = cfg, live = false,
        owner = nil, ownerName = nil, ratingSum = 0.0, ratingCount = 0, layout = {},
        staff = {},      -- identifier -> staff row
        apps = {},       -- identifier -> application row
        stock = {},      -- product -> { uses, present, rack }
        clients = {},    -- id -> walk-in
        piles = {}, boxes = {}, orders = {}, transit = {},
        vac = {},        -- { holder, mode, ext }
        shift = nil,     -- { started, served, revenue, nextAt }
        busy = { chairs = {}, basins = {}, desks = {} },
        lastClean = 0,
    }
end

function S.loadSalon(id, cfg)
    local sal = create(id, cfg)
    MySQL.insert.await('INSERT IGNORE INTO nzsalon_salons (id) VALUES (?)', { id })
    local row = MySQL.single.await('SELECT * FROM nzsalon_salons WHERE id = ?', { id })
    sal.owner, sal.ownerName, sal.ratingSum, sal.ratingCount = row.owner, row.owner_name, row.rating_sum + 0.0, row.rating_count
    sal.saved = row.layout and json.decode(row.layout) or {}
    for _, p in ipairs(Logic.productList) do
        MySQL.insert.await('INSERT IGNORE INTO nzsalon_stock (salon, product, uses, present, rack) VALUES (?, ?, ?, 1, ?)', { id, p.id, Config.Uses, Config.Stock.startRack })
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM nzsalon_stock WHERE salon = ?', { id })) do
        if Logic.products[r.product] then
            sal.stock[r.product] = { uses = math.min(r.uses, Config.Uses), present = r.present == true or r.present == 1, rack = r.rack }
        end
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM nzsalon_staff WHERE salon = ?', { id })) do sal.staff[r.identifier] = r end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM nzsalon_applications WHERE salon = ?', { id })) do sal.apps[r.identifier] = r end
    S.salons[id] = sal
    S.loadOrders(sal, MySQL.query.await('SELECT * FROM nzsalon_orders WHERE salon = ?', { id }))
    S.applyLayout(sal)
    S.pushStock(sal); S.pushShift(sal); S.pushClients(sal); S.pushVac(sal); S.pushBoxes(sal); S.pushPiles(sal)
end

-- Replicated state. Every key ends in the salon's own, and clients follow only
-- the salon they are at.
local function push(sal, key, value) GlobalState[key .. ':' .. sal.id] = value end

--- Config layout with anything placed in game over it. Not live until complete.
function S.applyLayout(sal)
    sal.layout = merge(sal.cfg.layout, sal.saved)
    -- Bottle slots and fixed cameras only fit the stations they were measured for.
    if sal.saved.colourShelf or sal.saved.polishWall then sal.layout.slots = nil end
    if sal.saved.colourShelf or sal.saved.kiosk then sal.layout.cameras = nil end
    sal.live, sal.missing = Logic.placed(sal.layout)
    push(sal, 'nzLayout', { live = sal.live, layout = sal.layout })
end

function S.cleanliness(sal) return math.max(0, 100 - #sal.piles * Config.Mess.perPile) end
function S.rating(sal) return sal.ratingCount > 0 and sal.ratingSum / sal.ratingCount or 5.0 end

function S.rate(sal, stars)
    sal.ratingSum, sal.ratingCount = sal.ratingSum + stars, sal.ratingCount + 1
    MySQL.update('UPDATE nzsalon_salons SET rating_sum = ?, rating_count = ? WHERE id = ?', { sal.ratingSum, sal.ratingCount, sal.id })
end

function S.pushShift(sal)
    local s = sal.shift
    push(sal, 'nzShift', {
        open = s ~= nil, clean = Logic.round(S.cleanliness(sal)), rating = Logic.round(S.rating(sal) * 10) / 10,
        served = s and s.served or 0, revenue = s and s.revenue or 0,
    })
end

function S.pushClients(sal)
    local out = {}
    for _, c in pairs(sal.clients) do
        out[#out + 1] = { id = c.id, seat = c.seat, status = c.status, net = c.net, mood = Logic.mood(c.patience) }
    end
    push(sal, 'nzClients', out)
end

function S.pushStock(sal)
    local out = {}
    for id, s in pairs(sal.stock) do out[id] = { s.uses, s.present and 1 or 0, s.rack } end
    push(sal, 'nzStock', out)
end
function S.pushVac(sal) push(sal, 'nzVac', { holder = sal.vac.holder, mode = sal.vac.mode, ext = sal.vac.ext }) end
function S.pushBoxes(sal) push(sal, 'nzBoxes', sal.boxes) end
function S.pushPiles(sal) push(sal, 'nzPiles', sal.piles) end

-- Stations in use ------------------------------------------------------------
function S.takeStation(sal, kind)
    for i in ipairs(sal.layout[kind]) do
        if not sal.busy[kind][i] then sal.busy[kind][i] = true; return i end
    end
end
function S.freeStation(sal, kind, i) if i then sal.busy[kind][i] = nil end end
