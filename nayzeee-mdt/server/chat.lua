-- Department chat: text, photos and shared locations.
local function row(r)
    r.data = Decode(r.data)
    return r
end

function ChatHistory(service, limit, before)
    local rows = MySQL.query.await('SELECT id, author, author_id, kind, body, data, created FROM nzm_chat WHERE service = ? AND id < ? ORDER BY id DESC LIMIT ' .. Int(limit, 1, 80), { service, before or 2147483647 }) or {}
    local out = {}
    for i = #rows, 1, -1 do out[#out + 1] = row(rows[i]) end
    return out
end

Action('chat:history', 'chat.use', function(me, d)
    return { messages = ChatHistory(me.service, 60, Int(d.before) > 0 and Int(d.before) or nil), online = Units(me.service, true) }
end)

Action('chat:send', 'chat.use', function(me, d, remote)
    me.chats = me.chats or {}
    local now, recent = os.time(), {}
    for _, t in ipairs(me.chats) do if now - t < 10 then recent[#recent + 1] = t end end
    me.chats = recent
    if #recent >= 6 then return Fail('You are sending messages too fast.') end

    local kind, body, data = 'text', Str(d.text, 500), {}
    if d.photo then
        local ref = PhotoRef(d.photo)
        if not ref then return Fail('That photo cannot be sent.') end
        kind, data.photo = 'photo', ref
    elseif d.location then
        if remote then return Fail('Share your location from inside the game.') end
        local pos = GetEntityCoords(GetPlayerPed(me.src))
        kind, data.x, data.y = 'location', math.floor(pos.x * 10) / 10, math.floor(pos.y * 10) / 10
        data.street = Str(d.street, 80)
    elseif body == '' then return Fail('Write a message first.') end
    recent[#recent + 1] = now

    local id = MySQL.insert.await('INSERT INTO nzm_chat (service, author, author_id, kind, body, data, created) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { me.service, me.name, me.id, kind, body, json.encode(data), now })
    Push('chat', { id = id, author = me.name, author_id = me.id, kind = kind, body = body, data = data, created = now }, { service = me.service, everyone = true })
    return { id = id }
end)

Action('chat:delete', 'chat.use', function(me, d)
    local r = MySQL.single.await('SELECT author_id, service FROM nzm_chat WHERE id = ?', { Int(d.id) })
    if not r or r.service ~= me.service then return Fail('That message is gone.') end
    if r.author_id ~= me.id and not Can(me, 'chat.moderate') then return Fail('Your rank does not allow that.') end
    MySQL.update.await('DELETE FROM nzm_chat WHERE id = ?', { Int(d.id) })
    Push('chat:delete', Int(d.id), { service = me.service })
end)
