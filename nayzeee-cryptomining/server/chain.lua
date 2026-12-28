--[[
    nayzeee-cryptomining - the made-up block chain behind the coins: difficulty that follows the hashrate of
    the whole server, halvings, news, and how pools and solo mining pay out
]]

Chain = { net = {}, news = {}, effects = {} }
local state = { halvings = 0 }

function Chain.Load()
    local ok, s = pcall(json.decode, DB.Meta('chain') or '')
    if ok and type(s) == 'table' then state = s end
    state.halvings = state.halvings or 0
    state.next = state.next or Core.Now() + Config.Chain.halvingDays * 86400
    for _, c in ipairs(Config.CoinOrder) do Chain.net[c] = 0 end
    Chain.Epoch()
end

local function save() DB.SetMeta('chain', json.encode(state)) end

function Chain.Reward() return math.max(Config.Chain.minReward, Config.Chain.reward ^ state.halvings) end

--- The base price follows the halvings: fewer coins, higher price
function Chain.PriceFactor() return Config.Chain.price ^ math.min(state.halvings, math.floor(math.log(Config.Chain.minReward) / math.log(Config.Chain.reward) + 0.5)) end

--- Sum of what the news do to a coin right now. key = price | yield
function Chain.Effect(coin, key)
    local v, now = 0, Core.Now()
    for _, e in ipairs(Chain.effects) do if e.coin == coin and e.stop > now then v = v + (e[key] or 0) end end
    return v
end

local function apply()
    for _, c in ipairs(Config.CoinOrder) do
        Sim.Chain[c] = Chain.Reward() * (state.diff and state.diff[c] or 1) * (1 + Chain.Effect(c, 'yield'))
    end
end

--- Hashrate of every running rig on the server, per coin
local function count()
    for _, c in ipairs(Config.CoinOrder) do Chain.net[c] = 0 end
    for _, f in pairs(Facilities.list) do
        if f.live then
            for id, e in pairs(f.equipment) do
                if e.rig and f.live.stats[id] and Rigs.Active(f, e) then Chain.net[e.rig.coin] = Chain.net[e.rig.coin] + f.live.stats[id].hash[e.rig.coin] end
            end
        end
    end
end

function Chain.Epoch()
    count()
    state.diff = state.diff or {}
    for _, c in ipairs(Config.CoinOrder) do
        local b = Config.Chain.base[c]
        local want = (b / (b + Chain.net[c])) ^ Config.Chain.difficulty
        state.diff[c] = Sim.Round((state.diff[c] or 1) * 0.4 + want * 0.6, 4)
    end
    state.epoch = Core.Now() + Config.Chain.epochMinutes * 60
    save()
    apply()
end

local function publish(e)
    table.insert(Chain.news, 1, e)
    Chain.news[9] = nil
end

--- entry = one of Config.News.list, or nil for a random one
function Chain.Event(entry, coin)
    local n = entry or Config.News.list[math.random(#Config.News.list)]
    coin = coin or Config.CoinOrder[math.random(#Config.CoinOrder)]
    Chain.effects[#Chain.effects + 1] = { coin = coin, price = n.price, yield = n.yield, stop = Core.Now() + n.minutes * 60 }
    publish({ at = Core.Now(), coin = coin, text = (n.text:gsub('{coin}', Config.Coins[coin].name)), up = n.price + n.yield > 0, price = n.price, yield = n.yield, stop = Core.Now() + n.minutes * 60 })
    apply()
end

function Chain.Halve()
    state.halvings = state.halvings + 1
    state.next = Core.Now() + Config.Chain.halvingDays * 86400
    publish({ at = Core.Now(), text = ('Halving number %d: blocks now pay %d%% of the original reward'):format(state.halvings, math.floor(Chain.Reward() * 100 + 0.5)), up = false, halving = true })
    save()
    apply()
end

--- Once per simulation step
function Chain.Update()
    local now = Core.Now()
    if now >= (state.epoch or 0) then Chain.Epoch() end
    if Config.Chain.halving and now >= state.next and Chain.Reward() > Config.Chain.minReward then Chain.Halve() end
    if #Config.News.list > 0 then
        Chain.at = Chain.at or now + math.random(Config.News.every[1], Config.News.every[2]) * 60
        if now >= Chain.at then Chain.at = nil Chain.Event() end
    end
    for i = #Chain.effects, 1, -1 do if Chain.effects[i].stop <= now then table.remove(Chain.effects, i) apply() end end
    if (Rigs.count or 0) % 60 == 0 then Contracts.Renew() end
end

--- Coins of one step reach the wallet. Pools pay steadily with a small sway, solo mining pays whole blocks.
function Chain.Payout(f, mined, hours)
    local pool, ping = Config.Pools[f.pool], Config.PoolPing[f.pool] or { 30, 0.02 }
    for coin, amount in pairs(mined) do
        if amount > 0 then
            if pool.solo then
                local block = Config.Coins[coin].yield * Config.Chain.soloHours * Chain.Reward()
                local n = math.floor(amount / block)
                if math.random() < amount / block - n then n = n + 1 end
                amount = n * block
                if n > 0 then
                    f.blocks = (f.blocks or 0) + n
                    Log.Add(f, nil, 'block', ('Found a %s block: %.4f coins'):format(Config.Coins[coin].name, amount))
                    Rigs.Tell(f, 'success', 'Block found', ('%.3f %s'):format(amount, Config.Coins[coin].name))
                end
            else
                amount = amount * (1 - pool.fee) * (1 + (math.random() * 2 - 1) * ping[2])
                if pool.luck > 0 and math.random() < pool.luck then amount = amount * (1 + pool.bonus) end
            end
            if amount > 0 then
                f.wallet[coin] = f.wallet[coin] + amount
                DB.SaveWallet(f, coin)
            end
        end
    end
end

function Chain.Pings()
    local out, t = {}, Core.Now()
    for i, k in ipairs(Config.PoolOrder) do
        local p = Config.PoolPing[k] or { 30, 0.02 }
        out[k] = { ms = math.floor(p[1] * (1 + math.sin(t / 37 + i * 2.1) * 0.22)), sway = p[2] }
    end
    return out
end

function Chain.View()
    local out = { reward = Sim.Round(Chain.Reward(), 4), halvings = state.halvings, next = Config.Chain.halving and Chain.Reward() > Config.Chain.minReward and state.next or nil, epoch = state.epoch, coins = {} }
    for _, c in ipairs(Config.CoinOrder) do out.coins[c] = { net = Sim.Round(Chain.net[c]), diff = state.diff and state.diff[c] or 1, yield = Sim.Round(Chain.Effect(c, 'yield'), 3), block = Sim.Round(Config.Coins[c].yield * Config.Chain.soloHours * Chain.Reward(), 4) } end
    return out
end

function Chain.News() return Chain.news end
