TradeMath = {}

local floor, max, min, abs, sqrt = math.floor, math.max, math.min, math.abs, math.sqrt

-- ── rounding ────────────────────────────────────────────────────

function TradeMath.roundTo(value, step)
    local n = floor(value / step + 0.5)
    if step >= 1 then return n * step end
    -- divide by the inverse so 0.1-style steps do not accumulate float noise
    return n / floor(1 / step + 0.5)
end

function TradeMath.floorTo(value, step)
    local n = floor(value / step + 1e-7)
    if step >= 1 then return n * step end
    return n / floor(1 / step + 0.5)
end

function TradeMath.cents(value) return floor(value * 100 + 0.5) / 100 end

-- ── contract maths (all results in account currency) ────────────

-- Notional value of `qty` units at `price`.
function TradeMath.notional(inst, qty, price)
    if inst.inverse then return abs(qty) end
    return abs(qty) * price * inst.multiplier
end

-- Profit of a signed quantity between two prices.
function TradeMath.pnl(inst, entry, exit, qty)
    if inst.inverse then return (exit - entry) * qty / exit end
    return (exit - entry) * qty * inst.multiplier
end

-- Positive = cost, negative = maker rebate.
function TradeMath.fee(class, inst, qty, price, isMaker)
    local fees = class.fees
    local rate = isMaker and fees.maker or fees.taker
    local value
    if fees.unit == 'bps' then
        value = TradeMath.notional(inst, qty, price) * rate / 10000
    else
        value = abs(qty) * rate
    end
    if value > 0 then value = max(value, fees.min) end
    return floor(value * 10000 + 0.5) / 10000
end

function TradeMath.initialMargin(class, inst, qty, price, leverage)
    return TradeMath.notional(inst, qty, price) / (leverage or class.leverage)
end

function TradeMath.maintenanceMargin(class, inst, qty, price)
    return TradeMath.notional(inst, qty, price) * class.maintenance
end

-- Price at which equity equals maintenance. `spare` is equity without this
-- position's P&L, minus the maintenance used by every other position.
function TradeMath.liquidationPrice(class, inst, qty, avg, spare)
    if qty == 0 then return nil end
    local rate, price = class.maintenance, nil
    if inst.inverse then
        local denominator = spare + qty - rate * abs(qty)
        if denominator == 0 then return nil end
        price = avg * qty / denominator
    else
        local units = qty * inst.multiplier
        local denominator = units - rate * abs(units)
        if denominator == 0 then return nil end
        price = (avg * units - spare) / denominator
    end
    if price <= 0 or price ~= price or price == math.huge then return nil end
    if (qty > 0 and price >= avg * 50) or (qty < 0 and price >= avg * 50) then return nil end
    return price
end

-- Walks book levels ({ price, size }) and returns filled, average, last price.
-- `limit` stops the walk; `sign` is 1 when buying, -1 when selling.
function TradeMath.walkBook(levels, qty, sign, limit)
    local left, cost, last = qty, 0, nil
    for i = 1, #levels do
        local level = levels[i]
        if left <= 0 or (limit and (level[1] - limit) * sign > 1e-9) then break end
        local take = min(left, level[2])
        if take > 0 then
            cost, left, last = cost + take * level[1], left - take, level[1]
        end
    end
    local filled = qty - left
    if filled <= 0 then return 0, nil, nil end
    return filled, cost / filled, last
end

function TradeMath.slippage(touch, average, sign) return (average - touch) * sign end

-- ── indicators (arrays in, arrays out; nil until warmed up) ─────

function TradeMath.sma(values, period)
    local out, sum = {}, 0
    for i = 1, #values do
        sum = sum + values[i]
        if i > period then sum = sum - values[i - period] end
        if i >= period then out[i] = sum / period end
    end
    return out
end

function TradeMath.ema(values, period)
    local out, k, prev, sum = {}, 2 / (period + 1), nil, 0
    for i = 1, #values do
        if i < period then
            sum = sum + values[i]
        elseif i == period then
            prev = (sum + values[i]) / period
            out[i] = prev
        else
            prev = values[i] * k + prev * (1 - k)
            out[i] = prev
        end
    end
    return out
end

function TradeMath.wma(values, period)
    local out, weight = {}, period * (period + 1) / 2
    for i = period, #values do
        local sum = 0
        for k = 0, period - 1 do sum = sum + values[i - k] * (period - k) end
        out[i] = sum / weight
    end
    return out
end

function TradeMath.rsi(closes, period)
    local out, gain, loss = {}, 0, 0
    for i = 2, #closes do
        local change = closes[i] - closes[i - 1]
        local up, down = max(change, 0), max(-change, 0)
        if i <= period + 1 then
            gain, loss = gain + up / period, loss + down / period
        else
            gain = (gain * (period - 1) + up) / period
            loss = (loss * (period - 1) + down) / period
        end
        if i >= period + 1 then
            out[i] = loss == 0 and (gain == 0 and 50 or 100) or 100 - 100 / (1 + gain / loss)
        end
    end
    return out
end

-- Candles are { t, open, high, low, close, volume, delta }.
function TradeMath.atr(candles, period)
    local out, prev, sum = {}, nil, 0
    for i = 1, #candles do
        local c = candles[i]
        local tr = c[3] - c[4]
        if i > 1 then
            local last = candles[i - 1][5]
            tr = max(tr, abs(c[3] - last), abs(c[4] - last))
        end
        if i <= period then
            sum = sum + tr
            if i == period then prev = sum / period out[i] = prev end
        else
            prev = (prev * (period - 1) + tr) / period
            out[i] = prev
        end
    end
    return out
end

function TradeMath.bollinger(closes, period, width)
    local mid, upper, lower = TradeMath.sma(closes, period), {}, {}
    for i = period, #closes do
        local sum = 0
        for k = i - period + 1, i do sum = sum + (closes[k] - mid[i]) ^ 2 end
        local dev = sqrt(sum / period) * width
        upper[i], lower[i] = mid[i] + dev, mid[i] - dev
    end
    return mid, upper, lower
end

function TradeMath.macd(closes, fast, slow, signal)
    local a, b, line, packed, first = TradeMath.ema(closes, fast), TradeMath.ema(closes, slow), {}, {}, nil
    for i = 1, #closes do
        if a[i] and b[i] then
            first = first or i
            line[i] = a[i] - b[i]
            packed[#packed + 1] = line[i]
        end
    end
    local smooth, sig, hist = TradeMath.ema(packed, signal), {}, {}
    for i, v in pairs(smooth) do
        local at = i + first - 1
        sig[at], hist[at] = v, line[at] - v
    end
    return line, sig, hist
end

function TradeMath.stochastic(candles, period, smooth)
    local k, packed = {}, {}
    for i = period, #candles do
        local hi, lo = -math.huge, math.huge
        for j = i - period + 1, i do hi, lo = max(hi, candles[j][3]), min(lo, candles[j][4]) end
        k[i] = hi == lo and 50 or (candles[i][5] - lo) / (hi - lo) * 100
        packed[#packed + 1] = k[i]
    end
    local d, avg = {}, TradeMath.sma(packed, smooth)
    for i, v in pairs(avg) do d[i + period - 1] = v end
    return k, d
end

-- Volume-weighted average over the whole array (pass one session's candles).
function TradeMath.vwap(candles)
    local pv, volume = 0, 0
    for i = 1, #candles do
        local c = candles[i]
        pv = pv + (c[3] + c[4] + c[5]) / 3 * c[6]
        volume = volume + c[6]
    end
    return volume > 0 and pv / volume or nil
end

-- ── instruments ─────────────────────────────────────────────────

TradeMath.TIMEFRAMES = { ['1m'] = 60, ['5m'] = 300, ['15m'] = 900, ['1h'] = 3600, ['4h'] = 14400, ['1d'] = 86400 }
TradeMath.TF_ORDER = { '1m', '5m', '15m', '1h', '4h', '1d' }

-- 4h and 1d candles are aligned to the trading day, not to UTC midnight.
function TradeMath.bucket(t, seconds)
    if seconds < 14400 then return t - t % seconds end
    local shift = (Config.Sessions.utcOffset - Config.Sessions.dayStart) * 3600
    return t - (t + shift) % seconds
end

-- Fills class defaults into every instrument once.
for _, inst in ipairs(Config.Instruments) do
    local class = Config.Classes[inst.class]
    inst.tick = inst.tick or 0.01
    inst.multiplier = inst.multiplier or 1
    inst.qtyStep = inst.qtyStep or class.qtyStep
    inst.depth = inst.depth or class.depth
    inst.volume = inst.volume or class.volume
end
