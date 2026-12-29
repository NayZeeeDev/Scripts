-- Discord logs. Messages are queued and sent in batches, so trading never waits on Discord.

Logs = {}

local SETTINGS = ServerConfig.Logs
local COLORS = { info = 0x08AFA2, good = 0x3DD68C, warn = 0xF0B43C, bad = 0xE5484D }
local CHANNELS = { 'money', 'trades', 'accounts', 'alerts', 'admin' }
local SEND_EVERY, MAX_WAITING, MAX_TRIES = 2000, 200, 4
local MAX_EMBEDS, MAX_CHARS = 10, 5500      -- Discord allows 10 embeds and 6000 characters per message

local queues = {}        -- webhook -> { embeds..., tries, retryAt, dropped }
local dead = {}          -- webhooks Discord refused
local dayProfit = {}     -- owner -> { key, total, flagged }

local function webhookFor(channel)
    local link = SETTINGS.channels[channel]
    if link == false then return nil end
    if not link or link == '' then link = SETTINGS.webhook end
    if not link or link == '' or dead[link] then return nil end
    if not link:match('^https://[%w%.]*discord%.com/api/webhooks/%d+/') and not link:match('^https://[%w%.]*discordapp%.com/api/webhooks/%d+/') then
        dead[link] = true
        print(('[trading] The Discord webhook for "%s" logs is not a valid link. Check server/settings.lua'):format(channel))
        return nil
    end
    return link
end

-- Player-written text must not be able to format, link or ping.
local function plain(value, limit)
    local text = tostring(value == nil and '-' or value):gsub('[%c]', ' ')
    text = Security.cleanText(text, limit or 200) or '-'
    return (text:gsub('([\\%*_~`|>%[%]%(%)#@<])', '\\%1'))
end

function Logs.money(amount)
    local text = ('%d'):format(math.floor(math.abs(amount) + 0.5)):reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
    return (amount < 0 and '-$' or '$') .. text
end

local function who(owner, src)
    src = src or Broker.online[owner]
    local lines = {}
    if src and GetPlayerName(src) then
        lines[1] = ('**%s** (ID %s)'):format(plain(GetPlayerName(src), 60), src)
        lines[2] = 'Character: ' .. plain(Bridge.getName(src), 60)
    end
    lines[#lines + 1] = 'Trader: ' .. plain(Accounts.names[owner], 30)
    lines[#lines + 1] = 'Character ID: ' .. plain(owner, 80)
    if SETTINGS.identifiers and src then
        local discord, license = GetPlayerIdentifierByType(src, 'discord'), GetPlayerIdentifierByType(src, 'license')
        if discord then lines[#lines + 1] = ('Discord: <@%s>'):format(discord:gsub('%D', '')) end
        if license then lines[#lines + 1] = plain(license, 80) end
    end
    return table.concat(lines, '\n')
end

local function size(embed)
    local total = #embed.title + #(embed.description or '')
    for _, f in ipairs(embed.fields) do total = total + #f.name + #f.value end
    return total
end

-- entry: { title, color, owner, src, text, fields = { { name, value } } }
function Logs.send(channel, entry)
    local link = webhookFor(channel)
    if not link then return false end
    local embed = {
        title = entry.title, description = entry.text and plain(entry.text, 500) or nil, color = COLORS[entry.color or 'info'],
        fields = {}, timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ'),
    }
    if entry.owner then embed.fields[1] = { name = 'Player', value = who(entry.owner, entry.src), inline = false } end
    for _, f in ipairs(entry.fields or {}) do embed.fields[#embed.fields + 1] = { name = f[1], value = plain(f[2]), inline = true } end

    local queue = queues[link]
    if not queue then queue = { tries = 0, retryAt = 0, dropped = 0 } queues[link] = queue end
    if #queue >= MAX_WAITING then table.remove(queue, 1) queue.dropped = queue.dropped + 1 end
    queue[#queue + 1] = embed
    return true
end

local function takeBatch(queue)
    local batch, chars = {}, 0
    while #batch < MAX_EMBEDS and queue[1] do
        local length = size(queue[1])
        if #batch > 0 and chars + length > MAX_CHARS then break end
        batch[#batch + 1], chars = table.remove(queue, 1), chars + length
    end
    return batch
end

local function deliver(link, queue)
    local batch = takeBatch(queue)
    local note = queue.dropped > 0 and ('%d older log entries were skipped.'):format(queue.dropped) or nil
    queue.sending, queue.dropped = true, 0
    PerformHttpRequest(link, function(status, body, headers)
        queue.sending = false
        if status >= 200 and status < 300 then queue.tries = 0 return end
        if status == 401 or status == 403 or status == 404 then
            dead[link], queues[link] = true, nil
            return print('[trading] Discord refused a webhook (deleted or wrong link). Those logs are off until the next restart')
        end
        queue.tries = queue.tries + 1
        if status == 400 or (status ~= 429 and queue.tries >= MAX_TRIES) then
            queue.tries = 0
            return print(('[trading] %d Discord log entries could not be sent (status %s)'):format(#batch, status))
        end
        -- rate limited or unreachable: put them back in order and wait
        for i = #batch, 1, -1 do table.insert(queue, 1, batch[i]) end
        local wait = headers and tonumber(headers['Retry-After'] or headers['retry-after']) or 2 ^ queue.tries
        queue.retryAt = os.time() + math.ceil(math.min(wait, 120)) + 1
    end, 'POST', json.encode({ content = note, embeds = batch, allowed_mentions = { parse = json.decode('[]') } }), { ['Content-Type'] = 'application/json' })
end

function Logs.flush()
    for link, queue in pairs(queues) do
        if queue[1] and not queue.sending and os.time() >= queue.retryAt then deliver(link, queue) end
    end
end

CreateThread(function()
    while true do
        Wait(SEND_EVERY)
        Logs.flush()
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then Logs.flush() end
end)

-- ── what gets logged ────────────────────────────────────────────

function Logs.transfer(title, a, src, amount, fields, color)
    if amount < SETTINGS.minTransfer then return end
    Logs.send('money', { title = title, color = color or 'info', owner = a.owner, src = src, fields = fields })
end

-- Every closed trade passes through here; paper accounts are ignored.
function Logs.trade(a, symbol, trade)
    if a.kind == 'paper' then return end
    local net = trade.realized - trade.fees
    if math.abs(net) >= SETTINGS.bigTrade then
        Logs.send('trades', { title = net > 0 and 'Big win' or 'Big loss', color = net > 0 and 'good' or 'bad', owner = a.owner, fields = {
            { 'Result', Logs.money(net) }, { 'Symbol', symbol }, { 'Side', trade.side }, { 'Account', a.kind }, { 'Balance', Logs.money(a.balance) },
        } })
    end
    if a.kind == 'evaluation' then return end
    local day = dayProfit[a.owner]
    local key = Treasury.dayKey()
    if not day or day.key ~= key then day = { key = key, total = 0 } dayProfit[a.owner] = day end
    day.total = day.total + net
    if day.total >= SETTINGS.unusualProfit and not day.flagged then
        day.flagged = true
        Logs.send('alerts', { title = 'Unusual profit today', color = 'warn', owner = a.owner, fields = { { 'Profit today', Logs.money(day.total) }, { 'Last trade', ('%s %s'):format(symbol, Logs.money(net)) } } })
    end
end

function Logs.liquidation(a, symbol, why)
    if a.kind == 'paper' then return end
    Logs.send('trades', { title = 'Position liquidated', color = 'bad', owner = a.owner, fields = { { 'Symbol', symbol }, { 'Reason', why }, { 'Balance', Logs.money(a.balance) } } })
end

function Logs.test()
    local sent = {}
    for _, channel in ipairs(CHANNELS) do
        if Logs.send(channel, { title = 'Test message', text = ('The "%s" logs arrive in this channel.'):format(channel) }) then sent[#sent + 1] = channel end
    end
    return sent
end
