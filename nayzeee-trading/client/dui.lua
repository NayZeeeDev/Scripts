-- Live ticker on the physical laptop screen, visible to anyone standing nearby.
-- Models with a named screen texture get it replaced (no per-frame cost); others
-- have the page drawn on their screen plane while someone is within range.

ScreenPreview = {}

local PREVIEW = Config.ScreenPreview
local TXD, TXN = 'trading_preview', 'screen'
local OFFSET = 0.0015   -- metres in front of the glass, avoids z-fighting

local dui, texture, replaced = nil, nil, nil
local shown = {}        -- entity -> { quad corners }
local drawing = false

-- Corner points of a model's screen in world space: top-left, top-right, bottom-right, bottom-left.
function ScreenPreview.corners(entity, model)
    local center, normal = model.screenCenterOffset, norm(model.screenNormal)
    local right = norm(cross(-normal, vec3(0.0, 0.0, 1.0)))
    local up = cross(right, -normal)
    local halfW, halfH = right * (model.screenWidth / 2), up * (model.screenHeight / 2)
    center = center + normal * OFFSET
    local function world(p) return GetOffsetFromEntityInWorldCoords(entity, p.x, p.y, p.z) end
    return { world(center - halfW + halfH), world(center + halfW + halfH), world(center + halfW - halfH), world(center - halfW - halfH) }
end

local function start()
    if dui then return end
    dui = CreateDui(('nui://%s/html/dui.html'):format(GetCurrentResourceName()), PREVIEW.width, PREVIEW.height)
    texture = texture or CreateRuntimeTxd(TXD)
    CreateRuntimeTextureFromDuiHandle(texture, TXN, GetDuiHandle(dui))
    TriggerServerEvent('trading:strip', true)
end

local function stop()
    if not dui then return end
    TriggerServerEvent('trading:strip', false)
    if replaced then
        RemoveReplaceTexture(replaced.txd, replaced.txn)
        replaced = nil
    end
    DestroyDui(dui)
    dui = nil
end

local function drawQuad(q)
    local a, b, c, d = q[1], q[2], q[3], q[4]
    DrawSpritePoly(c.x, c.y, c.z, b.x, b.y, b.z, a.x, a.y, a.z, 255, 255, 255, 255, TXD, TXN, 1.0, 1.0, 1.0, 1.0, 0.0, 1.0, 0.0, 0.0, 1.0)
    DrawSpritePoly(a.x, a.y, a.z, d.x, d.y, d.z, c.x, c.y, c.z, 255, 255, 255, 255, TXD, TXN, 0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0)
end

local function drawLoop()
    if drawing then return end
    drawing = true
    while next(shown) do
        for entity, quad in pairs(shown) do
            if DoesEntityExist(entity) then drawQuad(quad) else shown[entity] = nil end
        end
        Wait(0)
    end
    drawing = false
end

-- Called by the prop streamer with the laptops currently within preview range.
function ScreenPreview.update(entities, model)
    if not PREVIEW.enabled then return end
    if not next(entities) then
        shown = {}
        return stop()
    end
    start()
    local screen = model.screenTexture
    if screen then
        if not replaced then
            AddReplaceTexture(screen.txd, screen.txn, TXD, TXN)
            replaced = screen
        end
        return
    end
    local quads = {}
    for entity in pairs(entities) do quads[entity] = shown[entity] or ScreenPreview.corners(entity, model) end
    shown = quads
    CreateThread(drawLoop)
end

RegisterNetEvent('trading:strip', function(rows)
    if dui then SendDuiMessage(dui, json.encode({ rows = rows })) end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then stop() end
end)
