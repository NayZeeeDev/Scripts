--[[
    NAYZEEE RADIO LIST · boss tags (server)

    Bosses (or high grades, see Config.Tags) give people in THEIR job a tag
    with an icon: K9, AIR-1, SUPERVISOR... Saved per character in KVP.

      /radiotag <id> [tag] [icon]       empty tag clears it
      nzrl:s:tag (target, text, icon)   from the panel
      RL.GetTag(src) → { text, icon, color } | nil
]]

local G = Config.Tags or {}
local ICONS = {
    star = true, shield = true, dog = true, heli = true, cross = true, fire = true, car = true, moto = true,
    boat = true, eye = true, bolt = true, crown = true, wrench = true, badge = true,
}

local cache = {} -- [src] = tag | false

function RL.GetTag(src)
    if not G.enabled then return nil end
    local c = cache[src]
    if c ~= nil then return c or nil end
    local raw = GetResourceKvpString('tag:' .. RL.Ident(src))
    local tag = false
    if raw and raw ~= '' then
        local ok, t = pcall(json.decode, raw)
        if ok and type(t) == 'table' and type(t.text) == 'string' then tag = t end
    end
    cache[src] = tag
    return tag or nil
end

local function notify(src, msg, kind) TriggerClientEvent('nzrl:c:notify', src, msg, kind or 'inform') end

local function setTag(src, target, text, icon)
    if not G.enabled then return end
    target = tonumber(target)
    if not target or not GetPlayerName(target) then return notify(src, L('tag_no_player'), 'error') end
    local me, them = Bridge.Info(src), Bridge.Info(target)
    local v = RL.ViewerFor(src, me)
    local admin = Bridge.IsAdmin(src)
    if not admin then
        if not v.tagger then return notify(src, L('tag_denied'), 'error') end
        if not them or them.job ~= me.job then return notify(src, L('tag_job'), 'error') end
    end

    text = NZRL.Clean(text or '', G.maxLength or 12):upper()
    if NZRL.Len(text) > (G.maxLength or 12) then return notify(src, L('cs_long', G.maxLength or 12), 'error') end
    icon = ICONS[icon] and icon or 'badge'

    local key = 'tag:' .. RL.Ident(target)
    if text == '' then
        DeleteResourceKvp(key)
        cache[target] = false
    else
        local job = them and them.job
        local color = (job and Config.Jobs[job] and Config.Jobs[job].color)
            or (job and Config.Themes and Config.Themes.jobs and Config.Themes.jobs[job] and Config.Themes.jobs[job].color) or '#08afa2'
        local t = { text = text, icon = icon, color = color }
        SetResourceKvp(key, json.encode(t))
        cache[target] = t
    end
    RL.Refresh(target)
    notify(src, text ~= '' and L('tag_set', text, GetPlayerName(target)) or L('tag_cleared', GetPlayerName(target)), 'success')
    if target ~= src then notify(target, text ~= '' and L('tag_got', text) or L('tag_lost'), 'inform') end
    RL.Log('tags', text ~= '' and ('Tag ' .. text) or 'Tag cleared', { '**By:** ' .. RL.Who(src), '**Player:** ' .. RL.Who(target), text ~= '' and ('**Icon:** ' .. icon) or '' }, 'blue')
end

RegisterCommand(Config.Commands.tag, function(src, args)
    if src <= 0 then return end
    local target = args[1]
    local icon = args[#args] and ICONS[(args[#args]):lower()] and #args >= 3 and (args[#args]):lower() or nil
    local text = table.concat(args, ' ', 2, icon and #args - 1 or #args)
    setTag(src, target, text, icon)
end, false)

local busy = {}
RegisterNetEvent('nzrl:s:tag', function(target, text, icon)
    local src = source
    local now = GetGameTimer()
    if (busy[src] or 0) > now then return end
    busy[src] = now + 500
    setTag(src, target, type(text) == 'string' and text or '', type(icon) == 'string' and icon or nil)
end)

Bridge.OnUnloaded(function(src) cache[src] = nil end)
AddEventHandler('playerDropped', function() cache[source], busy[source] = nil, nil end)

exports('SetPlayerTag', function(src, text, icon, color)
    src = tonumber(src)
    if not src then return end
    local key = 'tag:' .. RL.Ident(src)
    if not text or text == '' then
        DeleteResourceKvp(key)
        cache[src] = false
    else
        local t = { text = tostring(text):sub(1, 16):upper(), icon = ICONS[icon] and icon or 'badge', color = color or '#08afa2' }
        SetResourceKvp(key, json.encode(t))
        cache[src] = t
    end
    RL.Refresh(src)
end)
