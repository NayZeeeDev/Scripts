-- Dead or down, and cuffed (client): the player themself. Check again on the server before it matters.
local esxDead = false      -- esx_ambulancejob has no function for it
AddEventHandler('esx:onPlayerDeath', function() esxDead = true end)
AddEventHandler('esx:onPlayerSpawn', function() esxDead = false end)
RegisterNetEvent('esx_ambulancejob:revive', function() esxDead = false end)

local function flagged(...)
    for _, name in ipairs({ ... }) do if LocalPlayer.state[name] == true then return true end end
    return false
end
local function ask(res, name)
    if not Core.Started(res) then return nil end
    local ok, yes = Core.Try(res .. ' ' .. name, function() return exports[res][name](nil) end)
    if ok and yes ~= nil then return yes == true or yes == 1 end
end

Core.Expose('IsDead', function()
    if IsPedDeadOrDying(PlayerPedId(), true) then return true end
    local said = ask('wasabi_ambulance', 'isPlayerDead')
    if said ~= nil then return said end
    return esxDead or flagged('isDead', 'dead', 'isdead', 'inLastStand', 'inlaststand') or API.GetMetadata('isdead') == true or API.GetMetadata('inlaststand') == true
end)

Core.Expose('IsCuffed', function()
    local ped = PlayerPedId()
    return IsPedCuffed(ped) == true or IsPedCuffed(ped) == 1 or ask('nayzeee-police', 'IsHandcuffed') == true or ask('wasabi_police', 'IsHandcuffed') == true or flagged('nzpCuffed', 'isCuffed', 'handcuffed', 'cuffed', 'isHandcuffed', 'ishandcuffed')
        or API.GetMetadata('ishandcuffed') == true or IsEntityPlayingAnim(ped, 'mp_arresting', 'idle', 3) == true or IsEntityPlayingAnim(ped, 'mp_arresting', 'idle', 3) == 1
end)
