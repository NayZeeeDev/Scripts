Bridge = {}

function Bridge.IsDown()
    local ped = PlayerPedId()
    if IsEntityDead(ped) then return true end
    local s = LocalPlayer.state
    if s.isDead or s.dead or s.isdead or s.inlaststand then return true end
    if Started('nayzeee-ambulance') then
        local ok, down = pcall(function() return exports['nayzeee-ambulance']:isPlayerDowned() end)
        if ok and down then return true end
    end
    return false
end
