-- The cordless vacuum each salon shares, and the hair it picks up.

function S.releaseVac(sal) sal.vac = {}; S.pushVac(sal) end

RPC.on('vac:dock', { staff = true, near = 'dock' }, function(src, _, sal)
    if sal.vac.holder == src then
        if sal.vac.mode == 'hand' then return nil, 'Attach the extension before you dock it.' end
        S.releaseVac(sal)
        return { holding = false }
    end
    if sal.vac.holder then return nil, 'Someone else has the vacuum.' end
    if S.carry[src] or S.sessions[src] then return nil, 'Your hands are full.' end
    sal.vac = { holder = src, mode = 'floor' }
    S.pushVac(sal)
    return { holding = true }
end)

--- Take the extension off, which stands it on the floor, or click it back on.
RPC.on('vac:mode', {}, function(src, _, sal)
    if sal.vac.holder ~= src then return nil end
    if sal.vac.mode == 'floor' then
        local p = S.pos(src)
        sal.vac.mode, sal.vac.ext = 'hand', { x = p.x + 0.0, y = p.y + 0.0, z = p.z - 1.0 }
    else
        if not S.near(src, sal.vac.ext, 3.0) then return nil, 'The extension is where you left it.' end
        sal.vac.mode, sal.vac.ext = 'floor', nil
    end
    S.pushVac(sal)
    return { mode = sal.vac.mode }
end)

--- Floor hair needs the extension, hair on a chair seat needs it off.
RPC.on('vac:clean', {}, function(src, d, sal)
    local now = GetGameTimer()
    if sal.vac.holder ~= src or now - sal.lastClean < Config.Mess.cleanGap then return nil end
    for i, p in ipairs(sal.piles) do
        if p.id == d.id then
            if (p.k == 's') ~= (sal.vac.mode == 'hand') or not S.near(src, p, 3.0) then return nil end
            sal.lastClean = now
            table.remove(sal.piles, i)
            S.pushPiles(sal)
            S.pushShift(sal)
            return true
        end
    end
end)

--- Anyone who walks off with it is parted from it.
RPC.on('vac:left', { anywhere = true }, function(src)
    for _, sal in pairs(S.salons) do
        if sal.vac.holder == src and not S.near(src, sal.layout.door, Config.Radius.salon) then S.releaseVac(sal) end
    end
    return true
end)
