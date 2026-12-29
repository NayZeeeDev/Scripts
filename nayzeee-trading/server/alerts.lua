-- Price, VWAP and RSI alerts. They fire anywhere, with or without a device open.

Alerts = { byOwner = {}, bySymbol = {} }

local KINDS = { price = true, vwap = true, rsi = true }
local RSI_PERIOD = 14

local function add(owner, a)
    a.owner = owner
    Alerts.byOwner[owner][a.id] = a
    Alerts.bySymbol[a.sym] = Alerts.bySymbol[a.sym] or {}
    Alerts.bySymbol[a.sym][a.id] = a
end

local function drop(a)
    if Alerts.byOwner[a.owner] then Alerts.byOwner[a.owner][a.id] = nil end
    if Alerts.bySymbol[a.sym] then Alerts.bySymbol[a.sym][a.id] = nil end
end

local function describe(a)
    local direction = a.cond == 'above' and 'above' or 'below'
    if a.kind == 'vwap' then return ('crossed %s VWAP'):format(direction) end
    if a.kind == 'rsi' then return ('RSI (%s) moved %s %s'):format(a.tf, direction, a.value) end
    return ('traded %s %s'):format(direction, a.value)
end

function Alerts.load(owner)
    if Alerts.byOwner[owner] then return end
    Alerts.byOwner[owner] = {}
    for _, row in ipairs(Database.alertsOf(owner)) do
        if MarketEngine.bySymbol[row.symbol] then
            add(owner, { id = row.id, sym = row.symbol, kind = row.kind, cond = row.cond, value = row.value, tf = row.tf ~= '' and row.tf or nil })
        end
    end
end

function Alerts.unload(owner)
    for _, a in pairs(Alerts.byOwner[owner] or {}) do drop(a) end
    Alerts.byOwner[owner] = nil
end

function Alerts.view(owner)
    local out = {}
    for _, a in pairs(Alerts.byOwner[owner] or {}) do
        out[#out + 1] = { id = a.id, sym = a.sym, kind = a.kind, cond = a.cond, value = a.value, tf = a.tf }
    end
    table.sort(out, function(x, y) return x.id < y.id end)
    return out
end

function Alerts.create(owner, d)
    local s = type(d.symbol) == 'string' and MarketEngine.bySymbol[d.symbol]
    if not s or not KINDS[d.kind] or (d.cond ~= 'above' and d.cond ~= 'below') then return nil, 'Invalid alert' end
    local value, tf = tonumber(d.value), nil
    if d.kind == 'vwap' then
        value = 0
    elseif d.kind == 'rsi' then
        tf = TradeMath.TIMEFRAMES[d.tf] and d.tf or '5m'
        if not value or value <= 0 or value >= 100 then return nil, 'RSI goes from 0 to 100' end
    else
        if not value or value <= 0 or value == math.huge then return nil, 'Enter a price' end
        value = TradeMath.roundTo(value, s.tick)
    end
    local count = 0
    for _ in pairs(Alerts.byOwner[owner]) do count = count + 1 end
    if count >= Config.MaxAlerts then return nil, 'Alert limit reached' end
    local alert = { sym = s.sym, kind = d.kind, cond = d.cond, value = value, tf = tf }
    alert.id = Database.addAlert(owner, alert)
    if not alert.id then return nil, 'Could not save the alert' end
    add(owner, alert)
    return true
end

function Alerts.remove(owner, id)
    local a = Alerts.byOwner[owner] and Alerts.byOwner[owner][tonumber(id)]
    if not a then return end
    drop(a)
    Database.deleteAlert(a.id)
end

local function currentRsi(s, tf)
    local ring, closes = s.candles[tf], {}
    for i = math.max(1, #ring - 120), #ring do closes[#closes + 1] = ring[i][5] end
    return TradeMath.rsi(closes, RSI_PERIOD)[#closes]
end

function Alerts.check()
    for symbol, set in pairs(Alerts.bySymbol) do
        if next(set) then
            local s, rsi = MarketEngine.bySymbol[symbol], {}
            for _, a in pairs(set) do
                local value, level = s.last, a.value
                if a.kind == 'vwap' then
                    level = s.vwap
                elseif a.kind == 'rsi' then
                    rsi[a.tf] = rsi[a.tf] or currentRsi(s, a.tf)
                    value = rsi[a.tf]
                end
                local above = value ~= nil and value >= level
                -- indicator alerts need a real cross, not just being on that side already
                local fires = value ~= nil and above == (a.cond == 'above') and (a.kind == 'price' or a.side == (not above))
                if value ~= nil then a.side = above end
                if fires then
                    drop(a)
                    Database.deleteAlert(a.id)
                    local src = Broker.online[a.owner]
                    if src then
                        local text = ('%s %s. Last %s'):format(symbol, describe(a), s.last)
                        local handled = Config.PhoneHook(src, 'Price alert', text)
                        TriggerClientEvent('trading:alert', src, { id = a.id, sym = symbol, text = text, silent = handled == true })
                    end
                end
            end
        end
    end
end
