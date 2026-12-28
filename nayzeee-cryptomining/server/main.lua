--[[
    nayzeee-cryptomining - start-up, loops, player lifecycle, exports
]]

local function ready()
    Schema.Install()
    -- values from the Server economy panel, on top of the config files
    local ok, saved = pcall(json.decode, DB.Meta('economy') or '')
    if ok and type(saved) == 'table' then Economy.Apply(Economy.Clean(saved)) end
    Grid.Update(0)
    Chain.Load()
    Market.Load()
    Facilities.Load()
    Trades.Load() Listings.Load() Contracts.Load() Plans.Load() Access.Load() Log.Load()
    for _, f in pairs(Facilities.list) do Rigs.Refresh(f) end
    Chain.Epoch()
    Facilities.SendPublic()
    local n = 0
    for _ in pairs(Facilities.list) do n = n + 1 end
    Core.Log('info', ('ready: %d facilities, framework %s, inventory %s'):format(n, FW.name, Inv.name))
end

CreateThread(function()
    math.randomseed(os.time() + GetGameTimer())
    local ok, err = pcall(ready)
    if not ok then Core.Log('error', 'could not prepare the database: ' .. tostring(err)) return end

    CreateThread(function()
        while true do Wait(Config.Sim.tick * 1000) Rigs.Tick() end
    end)
    CreateThread(function()
        while true do Wait(4000) Core.Watch() end
    end)
    CreateThread(function()
        while true do Wait(5000) Market.CheckDeliveries() end
    end)
    CreateThread(function()
        while true do Wait(Config.Market.priceMinutes * 60000) Market.Move() end
    end)
end)

-- the entrances are the only thing a client may know without being let in
RegisterNetEvent('nayzeee-cryptomining:hello', function()
    local src = source
    if Core.Hello(src) and Facilities.ready then
        TriggerClientEvent('nayzeee-cryptomining:economy', src, Economy.Get())
        Facilities.SendPublic(src)
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    Bench.Drop(src)
    Work.Drop(src)
    Freight.Drop(src)
    Core.sessions[src] = nil
    Core.Forget(src)
    FW.Forget(src)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for src, s in pairs(Core.sessions) do SetPlayerRoutingBucket(src, s.bucket or 0) end
    for _, j in pairs(Freight.jobs) do if j.src then Freight.Drop(j.src) end end
    for _, f in pairs(Facilities.list) do Rigs.SaveWear(f) History.Save(f) end
    DB.Flush()
end)

-- a character that logs out inside loses the session; the client puts them back at the entrance
local function unloaded(src)
    src = src or source
    if Core.sessions[src] then Facilities.Eject(src, true) end
    FW.Forget(src)
end
AddEventHandler('QBCore:Server:OnPlayerUnload', unloaded)
AddEventHandler('esx:playerLogout', unloaded)

FW.WhenReady(function()
    for item, d in pairs(Catalog.Items) do
        if Catalog.Cat[d.cat].place then
            Inv.Usable(item, function(src, serial) TriggerClientEvent('nayzeee-cryptomining:useItem', src, item, serial) end)
        end
    end
end)

-- placing from the pockets with an inventory that has no metadata: which serial is it?
Core.Register('carried', { args = { item = V.key(Catalog.Items) }, where = 'inside', perm = 'build', limit = { 5, 5000 } }, function(ctx, a)
    for _, s in ipairs(Inv.List(ctx.src)) do if s.item == a.item then return { serial = s.serial } end end
    return false, 'You do not have this part'
end)

-- ── exports for other server scripts ────────────────────────────────────────
local api = {}
local function export(name, fn) exports(name, fn) api[name] = fn end

export('GetFacilities', function()
    local out = {}
    for _, f in pairs(Facilities.list) do
        out[#out + 1] = { id = f.id, label = f.label, owner = f.owner, tier = f.tier, online = f.live and f.live.online or 0, load = f.live and f.live.load or 0 }
    end
    return out
end)
export('GetPlayerFacility', function(src) return Core.sessions[src] and Core.sessions[src].id or nil end)
export('GetCoinPrice', function(coin)
    for id, c in pairs(Config.Coins) do if c.ticker == coin then coin = id end end -- old id or shown ticker
    return Market.prices[coin] and Market.prices[coin].price or nil
end)

-- scripts written for the earlier resource name keep working: exports.nz_grid:GetFacilities()
for _, old in ipairs({ 'nayzeee-cryptominig', 'nz_grid' }) do
    if GetResourceState(old) ~= 'started' then
        for name, fn in pairs(api) do AddEventHandler(('__cfx_export_%s_%s'):format(old, name), function(set) set(fn) end) end
    end
end
