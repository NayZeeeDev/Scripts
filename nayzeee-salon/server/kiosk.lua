-- The Nail Art Studio machine, and the looks saved to each character.

--- Merge a new cut, colour or set of nails into what is saved for a character.
function S.saveLook(id, look)
    local l = S.looks[id] or {}
    if look.hair then
        l.hair = l.hair or {}
        for k, v in pairs(look.hair) do l.hair[k] = v end
    end
    if look.nails ~= nil then l.nails = look.nails or nil; S.dropDesigns(id, l.nails and l.nails.own) end   -- false clears them
    S.looks[id] = l
    MySQL.insert("INSERT INTO nzsalon_looks (identifier, hair, nails) VALUES (?, NULLIF(?, ''), NULLIF(?, '')) ON DUPLICATE KEY UPDATE hair = VALUES(hair), nails = VALUES(nails)",
        { id, l.hair and json.encode(l.hair) or '', l.nails and json.encode(l.nails) or '' })
end

RPC.on('kiosk:open', { near = 'kiosk' }, function(src, _, sal)
    if sal.printing and sal.printing ~= src then return nil, 'Someone is using the machine.' end
    local l = S.looks[S.ids[src]]
    return { wearing = l and l.nails or nil }
end)

RPC.on('kiosk:print', { near = 'kiosk' }, function(src, d, sal)
    local K, id = Config.Kiosk, S.ids[src]
    if not Logic.find(Config.Shapes, d.shape) or not Logic.find(Config.Polishes, d.polish) or (d.design ~= nil and not Logic.find(Config.Designs, d.design)) then
        return nil, 'Pick a shape, a colour and a design.'
    end
    local own = type(d.own) == 'table' and d.own or nil
    if own then
        local ok, why = S.checkDesign(own.image)
        if not ok then return nil, why end
    end
    if sal.printing then return nil, 'Someone is using the machine.' end
    sal.printing = src
    local price = own and Config.Custom.price or d.design and K.design or K.plain
    if not Bridge.remove(src, price, 'salon-kiosk') then
        sal.printing = nil
        return nil, ('You need $%d in the bank.'):format(price)
    end
    S.credit(sal, sal.owner, math.floor(price * K.ownerShare), 'machine')
    local nails = { s = d.shape, c = d.polish, d = not own and d.design or nil, own = own and S.keepDesign(id, own.image, own.links) or nil, l = K.length }
    S.saveLook(id, { nails = nails })
    local time = Logic.round(K.secondsPerNail * 10 * 1000)
    SetTimeout(time, function()
        sal.printing = nil
        if S.ids[src] == id then Player(src).state:set('nzNails', nails, true) end
    end)
    return { price = price, nails = nails, time = time }
end)

RPC.on('kiosk:remove', { near = 'kiosk' }, function(src)
    local l = S.looks[S.ids[src]]
    if not l or not l.nails then return nil, 'You are not wearing any nails.' end
    S.saveLook(S.ids[src], { nails = false })
    Player(src).state:set('nzNails', nil, true)
    return true
end)
