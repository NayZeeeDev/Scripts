-- Everything that crosses between Lua and the page.
Nui = { isOpen = false }

local REQUEST_TIMEOUT = 15000
local pending = {}
local nextId = 0

function Nui.send(action, data)
    SendNUIMessage({ action = action, data = data })
end

--- Asks the server and waits for the answer. Returns ok, result (a message when ok is false).
function Nui.request(name, data)
    nextId = nextId + 1
    local id, answer = nextId, promise.new()
    pending[id] = answer
    TriggerServerEvent('bossmenu:request', id, name, data)
    SetTimeout(REQUEST_TIMEOUT, function()
        if not pending[id] then return end
        pending[id] = nil
        answer:resolve({ false, 'The server did not answer in time.' })
    end)
    local result = Citizen.Await(answer)
    return result[1], result[2]
end

RegisterNetEvent('bossmenu:response', function(id, ok, result)
    local answer = pending[id]
    if not answer then return end
    pending[id] = nil
    answer:resolve({ ok, result })
end)

--[[ Opening and closing ----------------------------------------------------]]

function Nui.open(payload)
    Nui.isOpen = true
    SetNuiFocus(true, true)
    Nui.send('open', payload)
end

function Nui.close()
    if not Nui.isOpen then return end
    Nui.isOpen = false
    Preview.stop()
    SetNuiFocus(false, false)
    Nui.send('close')
    TriggerServerEvent('bossmenu:closed')
end

--- Hides the page without ending the session, used while placing points in the world.
function Nui.suspend(isSuspended)
    SetNuiFocus(not isSuspended, not isSuspended)
    Nui.send('suspend', { suspended = isSuspended })
end

--- Key hints at the bottom of the screen while no menu is open. nil clears them.
local shownHints
function Nui.hints(hints)
    local signature = hints and json.encode(hints) or ''
    if signature == shownHints then return end
    shownHints = signature
    Nui.send('hints', { hints = hints or {} })
end

--- Copies text through the page, because the game itself has no clipboard native.
function Nui.copy(text)
    Nui.send('copy', { text = text })
end

RegisterNetEvent('bossmenu:open', function(payload) Nui.open(payload) end)
RegisterNetEvent('bossmenu:forceClose', function() Nui.close() end)
RegisterNetEvent('bossmenu:push', function(data) if Nui.isOpen then Nui.send('push', data) end end)
RegisterNetEvent('bossmenu:notify', function(data) Nui.send('toast', data) end)

--[[ Callbacks from the page ------------------------------------------------]]

--- Wraps a handler so the page always gets { ok, data } or { ok = false, error }.
local function register(name, handler)
    RegisterNUICallback(name, function(data, cb)
        CreateThread(function()
            local ok, result = handler(type(data) == 'table' and data or {})
            if ok then return cb({ ok = true, data = result or {} }) end
            cb({ ok = false, error = result or 'That did not work.' })
        end)
    end)
end

register('request', function(data)
    if type(data.name) ~= 'string' then return false end
    return Nui.request(data.name, data.data)
end)

register('close', function()
    Nui.close()
    return true
end)

register('itemImages', function(data)
    return true, Images.resolve(type(data.names) == 'table' and data.names or {})
end)

register('studioStart', function(data)
    if data.id then
        local ok, outfit = Nui.request('wardrobe:data', { id = data.id })
        if not ok then return false, outfit end
        if outfit.gender ~= Clothing.gender() then return false, ('This outfit is made for a %s character.'):format(outfit.gender) end
        Preview.start()
        Clothing.preview(outfit.data)
    else
        Preview.start()
    end
    Wait(100)
    return true, Clothing.describe()
end)

register('studioSet', function(data)
    local id, drawable, texture = tonumber(data.id), tonumber(data.drawable), tonumber(data.texture) or 0
    if not Preview.isActive or not id or not drawable then return false end
    if data.isProp then Clothing.setProp(id, drawable, texture) else Clothing.setComponent(id, drawable, texture) end
    Wait(0)
    return true, Clothing.describe()
end)

register('studioCamera', function(data)
    Preview.setView(data.view)
    return true
end)

register('studioRotate', function(data)
    Preview.rotate(tonumber(data.delta) or 0)
    return true
end)

register('studioCapture', function() return true, Clothing.capture() end)

register('studioStop', function()
    Preview.stop()
    return true
end)

register('wardrobeWear', function(data)
    local ok, outfit = Nui.request('wardrobe:data', { id = data.id })
    if not ok then return false, outfit end
    if outfit.gender ~= Clothing.gender() then return false, ('This outfit is made for a %s character.'):format(outfit.gender) end
    Preview.stop()
    Uniform.wear(outfit.data)
    return true, { message = ('You are wearing %s.'):format(outfit.name) }
end)

register('wardrobeCivilian', function()
    Preview.stop()
    if not Uniform.takeOff() then return false, 'You are not wearing a uniform.' end
    return true, { message = 'You are back in your own clothes.' }
end)

register('placeStart', function(data) return Placement.start(data) end)
register('placeHere', function() return true, Placement.here() end)
register('placeGoto', function(data) return Placement.goTo(data) end)
register('placeCopy', function(data)
    Nui.copy(('vector4(%.2f, %.2f, %.2f, %.2f)'):format(tonumber(data.x) or 0, tonumber(data.y) or 0, tonumber(data.z) or 0, tonumber(data.heading) or 0))
    return true
end)

--[[ Hire invites: answered with keys, so the player keeps control of their character ]]

local invite

local function answerInvite(isAccepted)
    if not invite then return end
    invite = nil
    Nui.send('hireClosed')
    TriggerServerEvent('bossmenu:hireAnswer', isAccepted)
end

RegisterNetEvent('bossmenu:hirePrompt', function(data)
    local current = {}
    invite = current
    data.acceptKey, data.declineKey = Config.hire.acceptKey, Config.hire.declineKey
    Nui.send('hirePrompt', data)
    SetTimeout(data.seconds * 1000, function()
        if invite ~= current then return end
        invite = nil
        Nui.send('hireClosed')
    end)
end)

RegisterCommand('bossmenu_accept', function() answerInvite(true) end, false)
RegisterCommand('bossmenu_decline', function() answerInvite(false) end, false)
RegisterKeyMapping('bossmenu_accept', 'Accept a job invite', 'keyboard', Config.hire.acceptKey)
RegisterKeyMapping('bossmenu_decline', 'Decline a job invite', 'keyboard', Config.hire.declineKey)
