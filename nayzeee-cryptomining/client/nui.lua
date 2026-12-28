--[[
    nayzeee-cryptomining - UI glue: laptop, entrance card, bench panel, registry
]]

Nui = { open = nil }

local ready = promise.new()

--- Names, prices and models the pages need. Sent once when the page has loaded.
local function static()
    local kits = {}
    for i, k in ipairs(Catalog.Kits) do kits[i] = { id = k.id, label = k.label, desc = k.desc, tier = k.tier, items = k.items, price = Catalog.KitPrice(k), full = math.floor(Catalog.KitPrice(k) / (1 - (k.discount or 0)) + 0.5) } end
    local shells = {}
    for id, s in pairs(Config.Shells) do shells[id] = { label = s.label, minTier = s.minTier, rows = s.rows } end
    return {
        supplies = Catalog.Supplies, supplyOrder = Catalog.SupplyOrder, tabOf = Catalog.TabOf, tuning = Config.Tuning, wiring = Config.Wiring, trade = Config.Trade, coloRules = Config.Colo, access = { tries = Config.Access.tries }, freight = { discount = Config.Freight.discount }, candle = Config.Market.candle, priceMinutes = Config.Market.priceMinutes, chainRules = { solo = Config.Chain.soloHours, reward = Config.Chain.reward },
        circuits = { row = Catalog.CircuitLabel('row1') }, cameras = (function() local o = {} for id, s in pairs(Config.Shells) do o[id] = #s.cameras end return o end)(),
        categories = Catalog.Categories, items = Catalog.Items, order = Catalog.Order, steps = Catalog.Steps, kits = kits, tabs = Catalog.Tabs, labels = Assembly.Labels(),
        coins = Config.Coins, coinOrder = Config.CoinOrder, pools = Config.Pools, poolOrder = Config.PoolOrder,
        profiles = Config.Profiles, profileOrder = Config.ProfileOrder, infra = Config.Infrastructure, infraOrder = Config.InfraOrder,
        levels = Config.Levels, factor = Config.UpgradeFactor, maxTier = Config.MaxTier, shells = shells,
        tierRacks = Config.TierRacks, tierPrice = Config.TierPrice, sim = { warm = Config.Sim.warm, ambient = Config.Sim.ambient, warn = Config.Sim.warn, throttle = Config.Sim.throttle, fault = Config.Sim.fault },
        minCondition = Config.Bench.minCondition, radius = Config.Distance.entranceRadius, entranceR = Config.Distance.entrance, delivery = Config.Delivery, resell = Config.ResellRate, sellFee = Config.Market.sellFee,
        guide = Guide.Steps,
        version = GetResourceMetadata(GetCurrentResourceName(), 'version', 0),
    }
end

RegisterNUICallback('ready', function(_, cb)
    cb(static())
    if ready then ready:resolve(true) ready = nil end
end)

-- values from the Server economy panel, on top of the config files
RegisterNetEvent('nayzeee-cryptomining:economy', function(e)
    Economy.Apply(e)
    SendNUIMessage({ action = 'static', data = static() })
end)

local function open(page, data)
    if ready then Citizen.Await(ready) end
    Nui.open = page
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', page = page, data = data })
end

local IDLE = 'anim@heists@prison_heiststation@cop_reactions'

--- Straight in front of the laptop screen, as close as the window of the page is large: the page then
--- sits exactly on the screen of the model.
local function screen(ms)
    local ent = Room.LaptopEntity()
    if not ent then return end
    local L, fov = Props.Laptop, 40.0
    local share = 0.90 * math.min(1.0, GetAspectRatio(false) / (16 / 9))
    local d = L.h / 2 / math.tan(math.rad(fov / 2)) / share
    Room.Camera(GetOffsetFromEntityInWorldCoords(ent, L.at[1] + L.normal[1] * d, L.at[2] + L.normal[2] * d, L.at[3] + L.normal[3] * d), GetOffsetFromEntityInWorldCoords(ent, L.at[1], L.at[2], L.at[3]), fov, ms)
end

function Nui.Close()
    if not Nui.open then return end
    local was = Nui.open
    Nui.open = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    if was == 'laptop' then
        Nui.cctv = nil
        Room.CameraOff(700)
        ResetEntityAlpha(PlayerPedId())
        StopAnimTask(PlayerPedId(), IDLE, 'cop_b_idle', 2.0)
        if Grid.inside then CreateThread(function() Grid.Call('laptop:close') end) end
    end
end

function Nui.Entrance(id)
    if Nui.open then return end
    local d = Grid.Try('entrance', { id = id })
    if d then open('entrance', d) end
end

function Nui.Laptop()
    if Grid.Busy() or not Grid.inside then return end
    local d = Grid.Try('laptop:open')
    if not d then return end
    Nui.open = 'laptop' -- nothing else may start during the glide
    if Grid.LoadAnim(IDLE) then TaskPlayAnim(PlayerPedId(), IDLE, 'cop_b_idle', 3.0, -3.0, -1, 49, 0.0, false, false, false) end
    screen(900)
    Wait(620)
    if Nui.open ~= 'laptop' then return end
    SetEntityAlpha(PlayerPedId(), 0, false) -- the camera is where the head is
    open('laptop', d)
end

-- CCTV: the page steps back and the corner camera takes over
RegisterNUICallback('cctv', function(a, cb)
    cb({})
    if Nui.open ~= 'laptop' or not Grid.inside then return end
    local s, o = Config.Shells[Grid.inside.shell], Grid.Origin()
    local c = s.cameras[tonumber(a.index) or 0]
    if c then
        ResetEntityAlpha(PlayerPedId())
        Room.Camera(vector3(o.x + c[1], o.y + c[2], o.z + c[3]), vector3(o.x + c[4], o.y + c[5], o.z + c[6]), 72.0, 0)
        SetTimecycleModifier('scanline_cam_cheap')
        SetTimecycleModifierStrength(1.0)
        Nui.cctv = true
    elseif Nui.cctv then
        Nui.cctv = nil
        SetEntityAlpha(PlayerPedId(), 0, false)
        SetTimecycleModifier(Room.state and Room.state.light and Config.Room.lit or Config.Room.dark)
        SetTimecycleModifierStrength(Config.Room.strength)
        screen(0)
    end
end)

RegisterNetEvent('nayzeee-cryptomining:push', function(d)
    if Nui.open == 'laptop' then SendNUIMessage({ action = 'push', data = d }) end
end)

RegisterCommand(Config.Admin.command, function()
    if Grid.Busy() then return end
    local d = Grid.Try('admin:open')
    if d then open('admin', d) end
end, false)
TriggerEvent('chat:addSuggestion', '/' .. Config.Admin.command, 'Facility registry (admins)')

-- ── callbacks ───────────────────────────────────────────────────────────────
RegisterNUICallback('close', function(_, cb)
    cb({})
    if Bench.active then Bench.Close() elseif Panel.open then Panel.Close() elseif Service.open then Service.Close() else Nui.Close() end
end)

-- requests the pages may pass on. The server checks every one of them again.
local PASS = {}
for _, n in ipairs({ 'buy', 'invite:answer', 'infra:upgrade', 'tier:upgrade', 'crew:invite', 'crew:perms', 'crew:remove', 'storage:take', 'storage:store', 'storage:resell',
    'equip:toggle', 'equip:store', 'rig:boot', 'rig:power', 'rig:set', 'rig:tune', 'rig:night', 'climate:set', 'shell:upgrade', 'cash:withdraw', 'trade:create', 'trade:cancel', 'list:create', 'list:cancel', 'list:buy', 'contract:accept', 'contract:drop',
    'plan:save', 'plan:delete', 'colo:offer', 'colo:rent', 'colo:end', 'freight:claim', 'access:enter', 'access:set', 'access:pass', 'access:revoke', 'pool:set', 'market:order', 'wallet:sell', 'power:pay', 'power:auto', 'power:reset',
    'admin:list', 'admin:create', 'admin:save', 'admin:owner', 'admin:reset', 'admin:delete', 'admin:gear', 'admin:economy', 'admin:economy:save', 'admin:economy:reset' }) do PASS[n] = true end

RegisterNUICallback('request', function(d, cb)
    if type(d) ~= 'table' or not PASS[d.name] then return cb({ ok = false, err = 'Unknown request' }) end
    cb(Grid.Call(d.name, d.args))
end)

-- planner figures: the same formulas the server uses, no round trip needed
RegisterNUICallback('project', function(d, cb)
    local ok, r = pcall(Sim.Project, d.build, d.now, d.prices)
    cb(ok and r or {})
end)

RegisterNUICallback('enter', function(d, cb)
    cb({})
    Nui.Close()
    Grid.Enter(d.id)
end)

RegisterNUICallback('place', function(d, cb)
    cb({})
    Nui.Close()
    Wait(150)
    if Catalog.IsPlaceable(d.item) then Ghost.Place(d.item, d.serial) end
end)

RegisterNUICallback('bench:install', function(d, cb) cb({ ok = Bench.Install(d.slot, d.serial, d.item) }) end)
RegisterNUICallback('bench:remove', function(d, cb) cb({ ok = Bench.Remove(d.slot) }) end)

RegisterNUICallback('coords', function(_, cb)
    local p, h = GetEntityCoords(PlayerPedId()), GetEntityHeading(PlayerPedId())
    cb({ x = Sim.Round(p.x, 2), y = Sim.Round(p.y, 2), z = Sim.Round(p.z, 2), h = Sim.Round(h, 1) })
end)

RegisterNUICallback('teleport', function(d, cb)
    local r = Grid.Call('admin:teleport', { id = d.id })
    cb(r)
    if not r.ok then return end
    Nui.Close()
    local e, ped = r.data.to, PlayerPedId()
    DoScreenFadeOut(250)
    while not IsScreenFadedOut() do Wait(10) end
    Wait(300)
    SetEntityCoords(ped, e.x + 0.0, e.y + 0.0, e.z + 0.0, false, false, false, false)
    SetEntityHeading(ped, e.h + 0.0)
    Wait(400)
    DoScreenFadeIn(400)
end)
