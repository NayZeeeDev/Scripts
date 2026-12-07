if not NAYZEEE_LOCK_OK then return end

--[[
    Spawn flow (contract §6.1 steps 6-8).
      Spawn.Begin(charId, options, mode, isNew)   selector (NUI `spawn` + aerial previews) / direct / custom hand-off
      Spawn.Hover(id)                             aerial preview of an option
      Spawn.Confirm(id)                           nzm:spawn -> departure cutscene -> Spawn.Enter
      Spawn.Enter(coords, house)                  teardown everything, ground-safe teleport, fade in
    House options (contract §13): nzm:spawn replies `house = { system, ref, extra, label, bed, interior }`.
    With Config.WakeUp.enabled + replaceDeparture the departure cutscene is skipped; Spawn.Enter teleports to
    the door, HousingBridge.Enter gets the player inside, then Wake.Play (first-person wake-up) does the fade-in.
]]

Spawn = { options = nil, byId = {}, charId = nil, isNew = false, aerial = false, arrival = nil, busy = false }

function Spawn.Clear()
    Spawn.options, Spawn.byId, Spawn.charId, Spawn.aerial, Spawn.busy, Spawn.list = nil, {}, nil, false, false, nil
end

-- NUI focus off, unless the admin panel is open on top (it releases focus itself when it closes)
local function dropFocus()
    local keep = Admin ~= nil and Admin.open == true
    SetNuiFocus(keep, keep)
end

-- Lobby fully released: entities, cams, lights, timecycle, audio, threads (0.00 resmon from here on)
local function releaseLobby()
    Main.open, Main.mode, Main.busy = false, 'closed', false
    Plates.Stop()
    Cutscene.Stop()
    Scene.Teardown()
    Cam.Stop()
    Lights.Stop()
    Audio.Stop()
    World.Restore()
    World.PauseSync(false)
    dropFocus()
end

-- Ground-safe teleport: stream, wait for collision, stand the root footHeight above the floor
function Spawn.Teleport(c)
    local ped = PlayerPedId()
    if IsEntityAttached(ped) then DetachEntity(ped, true, false) end
    SetEntityCoordsNoOffset(ped, c.x, c.y, c.z, false, false, false)
    SetEntityHeading(ped, c.w or 0.0)
    SetFocusPosAndVel(c.x, c.y, c.z, 0.0, 0.0, 0.0)
    NewLoadSceneStartSphere(c.x, c.y, c.z, 50.0, 0)
    local deadline = GetGameTimer() + 6000
    while not IsNewLoadSceneLoaded() and GetGameTimer() < deadline do Wait(50) end
    NewLoadSceneStop()
    ClearFocus()
    U.Collision(c.x, c.y, c.z, 6000)
    local interior = GetInteriorAtCoords(c.x, c.y, c.z)
    if interior ~= 0 then
        deadline = GetGameTimer() + 4000
        while not IsInteriorReady(interior) and GetGameTimer() < deadline do Wait(50) end
    end
    local floor = U.Floor(c.x, c.y, c.z)
    if floor and math.abs(floor - c.z) < 5.0 then
        SetEntityCoordsNoOffset(ped, c.x, c.y, floor + (Config.Scene.footHeight or 1.0), false, false, false)
    end
end

-- departure.arrival = { anim = { dict, clip, flag }, time } on the player, before the fade-in (§10)
local function arrival(def)
    if not def or not def.anim or not def.anim.dict then return end
    local a = def.anim
    if not DoesAnimDictExist(a.dict) or not pcall(lib.requestAnimDict, a.dict, 2000) then return end
    local ped = PlayerPedId()
    TaskPlayAnim(ped, a.dict, a.clip, 8.0, -4.0, def.time or -1, a.flag or 0, 0.0, false, false, false)
    CreateThread(function()
        Wait(def.time or 1500)
        if IsEntityPlayingAnim(ped, a.dict, a.clip, 3) then StopAnimTask(ped, a.dict, a.clip, 2.0) end
        RemoveAnimDict(a.dict)
    end)
end

local function wakeEnabled() return Config.WakeUp ~= nil and Config.WakeUp.enabled == true end

local function enter(coords, house)
    local isNew = Spawn.isNew
    local arr = Spawn.arrival
    local wake = type(house) == 'table' and wakeEnabled()
    Spawn.arrival = nil
    U.FadeOut(300)
    U.Send('hide', {})
    releaseLobby()
    TriggerServerEvent('nzm:server:spawned')
    Spawn.Teleport(coords)
    U.ShowPlayer()
    if not wake then ClientBridge.Hud(true) end
    ClientBridge.PlayerSpawned(isNew)
    U.Send('close', {})
    Spawn.Clear()
    Main.Reset()
    -- lids shut before the housing hook: some housing scripts fade the screen back in on their own
    if wake then U.Send('wake', { phase = 'closed' }) end
    if type(house) == 'table' then
        local ok, err = pcall(HousingBridge.Enter, house)
        if not ok then print(('^1[nzm] housing enter failed: %s^0'):format(err)) end
    end
    if wake then
        ClientBridge.Hud(false)               -- framework loaded events may have shown a HUD: keep it off until awake
        local ok, err = pcall(Wake.Play, house)
        if not ok then print(('^1[nzm] wake-up failed: %s^0'):format(err)) end
        if IsScreenFadedOut() or IsScreenFadingOut() then DoScreenFadeIn(500) end
        ClientBridge.Hud(true)
        return
    end
    arrival(arr)
    Wait(250)
    DoScreenFadeIn(Config.Spawn.fadeIn or 1200)
end

-- Spawn.entering covers teleport -> housing -> wake-up, so a relog in that window waits for it to finish
function Spawn.Enter(coords, house)
    Spawn.entering = true
    local ok, err = pcall(enter, coords, house)
    Spawn.entering = false
    if not ok then
        print(('^1[nzm] spawn failed: %s^0'):format(err))
        if IsScreenFadedOut() or IsScreenFadingOut() then DoScreenFadeIn(500) end
        ClientBridge.Hud(true)
    end
end

-- Plays the theme departure (unless new / disabled / waking up at home) then enters the world
local function depart(coords, house)
    Main.mode, Main.busy = 'cutscene', true
    dropFocus()
    local theme = Scene.theme
    local wakeHome = house ~= nil and wakeEnabled() and Config.WakeUp.replaceDeparture ~= false
    local cut = Config.Spawn.cutscene and not Spawn.isNew and not wakeHome and theme and theme.departure and Actors.list[1] and Actors.list[1].kind == 'self'
    if cut then
        U.Send('cutscene', { on = true })
        if Spawn.aerial then
            -- The selector camera was far away: back to the lobby (heli or mark) and let it stream
            U.FadeOut(400)
            Scene.Refocus()
            Spawn.aerial = false
        end
        Spawn.arrival = theme.departure.arrival
        Cutscene.Run(theme)
    else
        U.Send('hide', {})
        U.FadeOut(500)
    end
    Spawn.Enter(coords, house)
end

-- Custom spawn resource: cutscene still plays, then the other resource takes over (selector skipped)
local function handoff(charId, isNew)
    Main.mode, Main.busy = 'cutscene', true
    dropFocus()
    local theme = Scene.theme
    if Config.Spawn.cutscene and not isNew and theme and theme.departure and Actors.list[1] then
        U.Send('cutscene', { on = true })
        Cutscene.Run(theme)
    else
        U.Send('hide', {})
        U.FadeOut(400)
    end
    local airborne = Scene.flying
    releaseLobby()
    lib.callback.await('nzm:handoff', false)
    -- in-flight lobby: the player was riding the helicopter ~380 m up; put them on the ground first
    if airborne then Spawn.Teleport(Config.Creation.coords) end
    U.ShowPlayer()
    ClientBridge.Hud(true)
    U.Send('close', {})
    Spawn.Clear()
    Main.Reset()
    TriggerEvent(Config.Spawn.custom.event, charId, isNew)
end

function Spawn.Begin(charId, options, mode, isNew)
    Spawn.Clear()
    Spawn.charId, Spawn.isNew = charId, isNew == true
    if mode == 'custom' then return handoff(charId, Spawn.isNew) end

    if mode == 'together' then
        -- §25 wait for the group leader to pick the spawn (or the server's fallback signal)
        Spawn.tgSignal = nil
        U.Send('busy', { on = true, text = NZ.T('tg_waiting') })
        local deadline = GetGameTimer() + (((Config.Together or {}).spawnTimeout or 120) + 15) * 1000
        while Spawn.tgSignal == nil and GetGameTimer() < deadline do Wait(100) end
        local res = lib.callback.await('nzm:spawn', false, 'together')
        U.Send('busy', { on = false })
        return depart((res and res.coords) or Config.Spawn.firstSpawn, nil)
    end

    if mode ~= 'selector' or not options or #options == 0 then
        local res = lib.callback.await('nzm:spawn', false, mode == 'first' and 'first' or 'last')
        if res and res.isNew ~= nil then Spawn.isNew = res.isNew == true end
        -- The character is already loaded server-side: never strand the player, fall back to the arrival point
        return depart((res and res.coords) or Config.Spawn.firstSpawn, res and type(res.house) == 'table' and res.house or nil)
    end

    Spawn.options = options
    local list = {}
    Spawn.list = list
    for i, o in ipairs(options) do
        Spawn.byId[o.id] = o
        list[i] = { id = o.id, key = o.key, kind = o.kind, label = o.label, desc = o.desc, icon = o.icon,
                    wake = (o.wake == true and wakeEnabled()) or nil, job = o.job == true or nil, fav = o.fav == true or nil }
    end
    -- §26 start on the favourite, else the job spawn, else the first option
    local sel = list[1].id
    local fav, jobPick
    for _, o in ipairs(list) do
        if o.fav and not fav then fav = o.id end
        if o.job and not jobPick then jobPick = o.id end
    end
    sel = fav or (Config.Spawn.jobDefault ~= false and jobPick) or sel
    Main.mode, Main.busy = 'spawn', false
    SetNuiFocus(true, true)
    U.Send('spawn', { options = list, selected = sel, favorites = Config.Spawn.favorites ~= false and not Spawn.isNew })
    Spawn.Hover(sel)
    if IsScreenFadedOut() then U.FadeIn(500) end
end

function Spawn.Hover(id)
    local o = Spawn.byId[id]
    if not o or not o.coords or Main.mode ~= 'spawn' or Spawn.busy then return end
    local c = o.coords
    Spawn.aerial = true
    SetFocusPosAndVel(c.x, c.y, c.z + 60.0, 0.0, 0.0, 0.0)   -- stream the preview area, not the lobby
    Cam.Go(Cam.Aerial(c), Config.Camera.aerial.time or 1500)
end

function Spawn.Confirm(id)
    if Main.mode ~= 'spawn' or Spawn.busy or not Spawn.byId[id] then return false end
    Spawn.busy = true
    local res = lib.callback.await('nzm:spawn', false, id)
    if not res or not res.coords then
        Spawn.busy = false
        return false
    end
    if res.isNew ~= nil then Spawn.isNew = res.isNew == true end
    -- House option: the reply carries the house; an older server without it still gets the wake-up at the door
    local house = type(res.house) == 'table' and res.house or nil
    if not house and Spawn.byId[id].kind == 'house' then house = { label = Spawn.byId[id].label } end
    CreateThread(function() depart(res.coords, house) end)
    return true
end

-- §25 the group leader picked a spawn (fallback = true: leader gone / timed out)
RegisterNetEvent('nzm:client:togetherSpawn', function(fallback)
    Spawn.tgSignal = fallback == true and 'fallback' or 'go'
end)
