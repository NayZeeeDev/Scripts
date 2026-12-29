-- Self-service nail art, saved looks and the shared vacuum.

--- Merge a new cut, colour or set of nails into what is saved for a character.
function S.saveLook(id, look)
    local l = S.looks[id] or {}
    if look.hair then
        l.hair = l.hair or {}
        for k, v in pairs(look.hair) do l.hair[k] = v end
    end
    if look.brow then l.hair = l.hair or {}; l.hair.brow = look.brow end
    if look.nails ~= nil then l.nails = look.nails or nil end   -- false clears them
    S.looks[id] = l
    MySQL.insert('INSERT INTO nz_salon_looks (identifier, hair, nails) VALUES (?, NULLIF(?, \'\'), NULLIF(?, \'\')) ON DUPLICATE KEY UPDATE hair = VALUES(hair), nails = VALUES(nails)',
        { id, l.hair and json.encode(l.hair) or '', l.nails and json.encode(l.nails) or '' })
end

local printing
RPC.on('kiosk:open', { near = 'kiosk' }, function(src)
    if printing and printing.src ~= src then return nil, 'Someone is using the machine.' end
    local l = S.looks[S.ids[src]]
    return { bank = Bridge.bank(src), wearing = l and l.nails or nil }
end)

RPC.on('kiosk:print', { near = 'kiosk' }, function(src, d)
    local K = Config.Kiosk
    if not Logic.find(Config.Shapes, d.shape) or not Logic.find(Config.Polishes, d.colour) or not Logic.find(Config.Designs, d.design) then
        return nil, 'Pick a shape, a colour and a design.'
    end
    if printing then return nil, 'Someone is using the machine.' end
    printing = { src = src }
    local price = d.design == 'none' and K.plain or K.design
    if not Bridge.remove(src, price, 'salon-kiosk') then
        printing = nil
        return nil, ('You need $%d in the bank.'):format(price)
    end
    S.credit(S.owner, math.floor(price * K.ownerShare), 'salon-kiosk')
    MySQL.insert("INSERT INTO nz_salon_log (stylist, customer, kind, score, gross, tip, stylist_cut, owner_cut) VALUES ('', ?, 'kiosk', 0, ?, 0, 0, ?)", { S.ids[src], price, math.floor(price * K.ownerShare) })
    local nails, id = { s = d.shape, c = d.colour, d = d.design, l = K.length }, S.ids[src]
    S.saveLook(id, { nails = nails })
    local time = Logic.round(K.secondsPerNail * 10 * 1000)
    SetTimeout(time, function()
        printing = nil
        if S.ids[src] == id then Player(src).state:set('nzNails', nails, true) end
    end)
    return { price = price, nails = nails, time = time }
end)

RPC.on('kiosk:remove', { near = 'kiosk' }, function(src)
    S.saveLook(S.ids[src], { nails = false })
    Player(src).state:set('nzNails', nil, true)
    return true
end)

-- Vacuum -----------------------------------------------------------------------
local lastClean = 0

function S.releaseVac() S.vac = {}; S.pushVac() end

RPC.on('vac:dock', { staff = true, near = 'dock' }, function(src)
    if S.vac.holder == src then
        if S.vac.mode == 'hand' then return nil, 'Attach the extension before you dock it.' end
        S.releaseVac()
        return { holding = false }
    end
    if S.vac.holder then return nil, 'Someone else has the vacuum.' end
    if S.carry[src] or S.sessions[src] then return nil, 'Your hands are full.' end
    S.vac = { holder = src, mode = 'floor' }
    S.pushVac()
    return { holding = true }
end)

RPC.on('vac:mode', {}, function(src)
    if S.vac.holder ~= src then return nil end
    if S.vac.mode == 'floor' then
        local p = S.pos(src)
        S.vac.mode, S.vac.ext = 'hand', { x = p.x + 0.0, y = p.y + 0.0, z = p.z - 1.0 }
    else
        if not S.near(src, S.vac.ext, 3.0) then return nil, 'The extension is where you left it.' end
        S.vac.mode, S.vac.ext = 'floor', nil
    end
    S.pushVac()
    return { mode = S.vac.mode }
end)

RPC.on('vac:clean', {}, function(src, d)
    local now = GetGameTimer()
    if S.vac.holder ~= src or now - lastClean < Config.Mess.cleanGap then return nil end
    for i, p in ipairs(S.piles) do
        if p.id == d.id then
            if (p.k == 's') ~= (S.vac.mode == 'hand') or not S.near(src, p, 3.0) then return nil end
            lastClean = now
            table.remove(S.piles, i)
            GlobalState.nzPiles = S.piles
            S.pushShift()
            return true
        end
    end
end)
