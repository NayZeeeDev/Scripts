-----------------------------------------------------------------
-- Diamond tester (server)
--
-- What a chain's stones really are never leaves the server until
-- the probe touches them: real diamonds, moissanite (a dual tester
-- lights its red MOISS light) or fake (glass / cubic zirconia).
-- Per chain from the studio (Look > Stones), per item for fakes
-- (metadata stones = '...'), else Config.Tester.DefaultStones.
--
-- A test is the client's mini game, but every reading comes from
-- here, one per stone, no faster than a steady hand can manage, and
-- the item only says "tested" after a full test.
-----------------------------------------------------------------

Tester = {}

local cfg = Config.Tester or {}
local T = Config.Text
local KINDS = { diamond = true, moissanite = true, fake = true, none = true }
local sessions = {}

--- what the stones of this chain item really are
function Tester.stonesOf(key, meta)
    local s = type(meta) == 'table' and meta.stones
    if KINDS[s] then return s end
    s = Registry.stones[key]
    if KINDS[s] then return s end
    return KINDS[cfg.DefaultStones] and cfg.DefaultStones or 'diamond'
end

local function hasTester(src)
    if cfg.RequireItem == false then return true end
    return Inv.Count(src, cfg.Item or 'nz_diamond_tester') > 0
end
Tester.has = hasTester

-- the bar: real stones conduct heat (full bar), so does moissanite (full bar + MOISS), glass and CZ don't
local function reading(stones)
    if stones == 'diamond' then return { bar = 10, moiss = false } end
    if stones == 'moissanite' then return { bar = 10, moiss = true } end
    if stones == 'fake' then return { bar = math.random(2, 4), moiss = false } end
    return { bar = 0, moiss = false }
end

local function begin(src, slot)
    if cfg.Enabled == false then return nil end
    if not hasTester(src) then return nil, T.tester_none end
    if SnatchBusy and SnatchBusy(src) then return nil, T.busy end
    slot = tonumber(slot)
    local meta = slot and Inv.Peek(src, slot)
    local key, letter = Chains.fromMeta(meta)
    if not key then return nil, T.no_chain end
    local id = math.random(100000, 999999999)
    sessions[src] = {
        id = id, slot = slot, serial = meta.serial, key = key, letter = letter, stones = Tester.stonesOf(key, meta),
        probes = {}, count = math.max(1, math.floor(cfg.Stones or 3)), last = GetGameTimer(), started = GetGameTimer(),
    }
    return { id = id, key = key, letter = letter, count = sessions[src].count, label = Chains.label(key, letter),
        hold = cfg.HoldTime or 1400 }
end

lib.callback.register('nzc:tester:begin', function(src, slot)
    local d, why = begin(src, slot)
    if not d and why then Worn.notify(src, why, 'error') end
    return d
end)

lib.callback.register('nzc:tester:probe', function(src, id, index)
    local s = sessions[src]
    index = tonumber(index)
    if not s or s.id ~= id or not index or index < 1 or index > s.count or index % 1 ~= 0 then return nil end
    local now = GetGameTimer()
    -- one stone at a time, no faster than the probe can be held on it
    if now - s.last < math.max(400, (cfg.HoldTime or 1400) - 350) then return nil end
    s.last = now
    s.probes[index] = true
    return reading(s.stones)
end)

lib.callback.register('nzc:tester:finish', function(src, id)
    local s = sessions[src]
    if not s or s.id ~= id then return nil end
    sessions[src] = nil
    local n = 0
    for _ in pairs(s.probes) do n = n + 1 end
    if n < s.count then return nil end
    -- the very chain that was tested, still in that slot
    local meta = Inv.Peek(src, s.slot)
    if not meta or meta.serial ~= s.serial then return { stones = s.stones } end
    local m = Worn.clean(meta)
    m.worn = meta.worn or nil
    m.tested = s.stones
    m = Chains.meta(s.key, s.letter, m)
    local ok, lost = Inv.SetMeta(src, s.slot, m)
    if lost then Worn.toFloor(src, m) end
    if meta.worn then Worn.refresh(src, meta.serial) end
    Logs.send('info', 'Diamond test', ('%s tested %s: %s'):format(Logs.who(src), Chains.label(s.key, s.letter), s.stones))
    return { stones = s.stones, saved = ok or lost }
end)

RegisterNetEvent('nzc:tester:cancel', function() sessions[source] = nil end)
AddEventHandler('playerDropped', function() sessions[source] = nil end)

-- using the tester item: the client asks which chain to test
Inv.HookUseItem(cfg.Item or 'nz_diamond_tester', function(src)
    if cfg.Enabled == false then return end
    if Worn.busy(src) then return end
    local list = {}
    Worn.refresh(src)
    for _, it in ipairs(Inv.Chains(src)) do
        local key, letter = Chains.fromMeta(it.meta)
        if key then
            list[#list + 1] = { slot = it.slot, label = Chains.label(key, letter), worn = it.meta.worn == true, tested = it.meta.tested }
        end
    end
    if #list == 0 then return Worn.notify(src, T.no_chain_pockets or T.no_chain, 'error') end
    TriggerClientEvent('nzc:c:testerPick', src, list)
end)

-- admins: hand out a chain with fake stones (or moissanite), for roleplay
lib.addCommand('givefakechain', {
    help = 'Give a chain with fake stones (/chainlist for keys)',
    params = {
        { name = 'id', type = 'playerId', help = 'Player id' },
        { name = 'chain', type = 'string', help = 'Chain key or part of its name' },
        { name = 'stones', type = 'string', help = 'fake | moissanite | diamond | none', optional = true },
    },
    restricted = false,
}, function(src, args)
    if src > 0 and not Bridge.IsAdmin(src) then return Worn.notify(src, T.no_admin, 'error') end
    local key = args.chain
    if not Chains.exists(key) then
        local q = key:lower()
        for _, k in ipairs(Chains.keys()) do
            if Chains.list[k].label:lower():find(q, 1, true) or k:lower():find(q, 1, true) then key = k break end
        end
    end
    local stones = KINDS[args.stones] and args.stones or 'fake'
    if not Chains.exists(key) then
        if src > 0 then Worn.notify(src, 'No chain matches that.', 'error') else Console.log('error', 'no chain matches "%s"', tostring(args.chain)) end
        return
    end
    local meta = Worn.newMeta(key, nil, args.id)
    meta.stones = stones
    local ok = Inv.CanCarry(args.id, meta) and Inv.Add(args.id, meta)
    local msg = ok and ('Gave %s (%s) to %s'):format(Chains.label(key), stones, GetPlayerName(args.id) or args.id) or 'Could not give it (inventory full?)'
    if src > 0 then Worn.notify(src, msg, ok and 'success' or 'error') else Console.log(ok and 'ok' or 'error', '%s', msg) end
    if ok then Logs.send('admin', 'Fake chain given', ('%s gave %s (%s) to %s'):format(src > 0 and Logs.who(src) or 'console', Chains.label(key), stones, Logs.who(args.id))) end
end)

-- the start-up block: is the tester item installed?
Console.wait('tester')
CreateThread(function()
    Wait(3200)
    if cfg.Enabled == false then
        Console.check('tester', 'info', 'Tester', 'off (Config.Tester.Enabled)')
    elseif Inv.Name == 'ox_inventory' then
        local ok, it = pcall(function() return exports.ox_inventory:Items(cfg.Item or 'nz_diamond_tester') end)
        if ok and it then Console.check('tester', 'ok', 'Tester', ('%s registered'):format(cfg.Item or 'nz_diamond_tester'))
        else Console.check('tester', 'warn', 'Tester', ('"%s" is missing: paste it from install/ox_inventory.lua (and its picture from install/images)'):format(cfg.Item or 'nz_diamond_tester')) end
    else
        Console.check('tester', 'info', 'Tester', ('item "%s" (install/qb-core.lua)'):format(cfg.Item or 'nz_diamond_tester'))
    end
    Console.done('tester')
end)
