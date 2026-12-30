-- Dead or down, and cuffed (server)
-- Scripts of others say it in different ways: an export, a value on the player (state bag) or the metadata of QBCore and Qbox.
Adapters.medical['wasabi_ambulance'] = function(src) return exports.wasabi_ambulance:isPlayerDead(src) end
Adapters.police['nayzeee-police'] = function(src) return exports['nayzeee-police']:IsCuffed(src) end
Adapters.police['wasabi_police'] = function() end      -- it says it on the player

local DEAD, DEAD_META = { 'isDead', 'dead', 'isdead', 'inLastStand', 'inlaststand' }, { 'isdead', 'inlaststand' }
local CUFFED = { 'isCuffed', 'handcuffed', 'cuffed', 'isHandcuffed', 'ishandcuffed' }

local function flagged(src, names)
    local state = Player(src).state
    for _, name in ipairs(names) do if state[name] == true then return true end end
    return false
end
local function asked(kind, src)
    local name, fn = Core.Pick(kind)
    if not fn then return nil end
    local ok, yes = Core.Try(name .. ' ' .. kind, fn, src)
    if ok and yes ~= nil then return yes == true or yes == 1 end
end
local function qb() return Core.Framework == 'qbcore' or Core.Framework == 'qbox' end

-- without asking another script: cheap enough to look at everybody every second
local down = {}      -- [source] = true, from the metadata of QBCore and Qbox
local function looksDead(src)
    local ped = GetPlayerPed(tostring(src))
    if ped ~= 0 and DoesEntityExist(ped) and GetEntityMaxHealth(ped) > 0 and GetEntityHealth(ped) <= 0 then return true end
    return down[src] == true or flagged(src, DEAD)
end

-- dead, or lying on the ground waiting for a medic
local function isDead(src)
    src = Core.Src(src)
    if not src or not GetPlayerName(tostring(src)) then return false end
    local said = asked('medical', src)
    if said ~= nil then return said end
    if looksDead(src) then return true end
    if qb() then for _, key in ipairs(DEAD_META) do if API.GetMetadata(src, key) == true then return true end end end
    return false
end
Core.Expose('IsDead', isDead)

-- esx_policejob only knows it in the player's game: use IsCuffed on the client there
Core.Expose('IsCuffed', function(src)
    src = Core.Src(src)
    if not src or not GetPlayerName(tostring(src)) then return false end
    if asked('police', src) == true or flagged(src, CUFFED) then return true end
    return qb() and API.GetMetadata(src, 'ishandcuffed') == true
end)

-- ═══════════════════════════════════════════════════════════
--  EVENTS   Seen by the server itself, so a player's game cannot make it up or leave it out.
-- ═══════════════════════════════════════════════════════════
local W = { died = {}, revived = {} }
local nextId, dead, running = 0, {}, false

AddEventHandler('QBCore:Player:SetPlayerData', function(d)
    local src = type(d) == 'table' and Core.Src(d.source)
    if not src then return end
    local meta = d.metadata or {}
    down[src] = meta.isdead == true or meta.inlaststand == true or nil
end)

local function tell(kind, src)
    for _, w in pairs(W[kind]) do Core.Try(w.owner .. ' ' .. kind, w.fn, src) end
end
local function start()
    if running then return end
    running = true
    CreateThread(function()
        for _, id in ipairs(GetPlayers()) do dead[Core.Src(id)] = isDead(id) end      -- who lies there already is not news
        while next(W.died) or next(W.revived) do
            Wait(1000)
            for _, id in ipairs(GetPlayers()) do
                local src = Core.Src(id)
                local now = API.IsLoaded(src) and looksDead(src)
                if now ~= (dead[src] == true) then
                    dead[src] = now
                    tell(now and 'died' or 'revived', src)
                end
            end
        end
        running = false
    end)
end
local function watch(kind, fn)
    if not Core.IsFunction(fn) then return false end
    nextId = nextId + 1
    W[kind][nextId] = { owner = GetInvokingResource() or Core.Name, fn = fn }
    start()
    return true
end
-- fn(source), within about a second. Down and waiting for a medic counts as died: it is told once, not again when they bleed out.
Core.Expose('OnPlayerDied', function(fn) return watch('died', fn) end)
Core.Expose('OnPlayerRevived', function(fn) return watch('revived', fn) end)

AddEventHandler('onResourceStop', function(res)
    for _, list in pairs(W) do for id, w in pairs(list) do if w.owner == res then list[id] = nil end end end
end)
AddEventHandler('playerDropped', function()
    local src = tonumber(source) or 0
    dead[src], down[src] = nil, nil
end)
