-----------------------------------------------------------------
-- Inspect someone's chain
--
-- Third-eye a player wearing (or holding up) a chain > Inspect
-- chain: what it is, what it's worth, who it was made for, whether
-- it was snatched, and what a diamond tester said about it.
-----------------------------------------------------------------

local cfg = Config.Inspect or {}
if cfg.Enabled == false then return end

local TX = Config.Text
local STONES = { diamond = 'Real diamonds', moissanite = 'Moissanite', fake = 'Fake stones (glass / CZ)', none = 'No stones' }

local function canInspect(entity)
    if entity == PlayerPedId() or not IsPedAPlayer(entity) then return false end
    return WornProps.of(entity) ~= nil
end

local function inspect(entity)
    local sid = Util.serverIdOf(entity)
    if not sid then return end
    local d = lib.callback.await('nzc:inspect', false, sid)
    if not d then return CB.Notify(TX.inspect_nothing or 'Nothing to look at.', 'error') end
    local options = {
        { title = d.value, description = TX.inspect_value or 'What it\'s worth', icon = 'tag', readOnly = true },
        { title = d.broken and (TX.inspect_broken or 'Broken') or (TX.inspect_fine or 'In one piece'),
          description = TX.inspect_condition or 'Condition', icon = d.broken and 'link-slash' or 'link', readOnly = true },
    }
    if d.madeFor then options[#options + 1] = { title = d.madeFor, description = TX.inspect_made or 'Made for', icon = 'user-pen', readOnly = true } end
    if d.stolenFrom then options[#options + 1] = { title = d.stolenFrom, description = TX.inspect_snatched or 'Snatched from', icon = 'hand-fist', iconColor = '#e5484d', readOnly = true } end
    options[#options + 1] = {
        title = d.tested and (STONES[d.tested] or d.tested) or (TX.inspect_untested or 'Never tested'),
        description = TX.inspect_tested or 'Diamond tester', icon = 'gem',
        iconColor = d.tested == 'diamond' and '#08afa2' or d.tested and '#e5484d' or nil, readOnly = true,
    }
    lib.registerContext({ id = 'nzc_inspect', title = ('%s · %s'):format(d.label, d.wearer or ''), options = options })
    lib.showContext('nzc_inspect')
end

CB.AddPlayerOptions({
    {
        name = 'nzc_inspect', label = cfg.TargetLabel or 'Inspect chain', icon = 'fa-solid fa-magnifying-glass',
        distance = cfg.Distance or 3.0, canInteract = canInspect,
        onSelect = function(entity) inspect(entity) end,
    },
})

if cfg.Command then
    RegisterCommand(cfg.Command, function()
        local ped = Util.closestInFront(cfg.Distance or 3.0)
        if not ped or not canInspect(ped) then return CB.Notify(TX.inspect_nothing or 'Nothing to look at.', 'error') end
        inspect(ped)
    end, false)
end

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then CB.RemovePlayerOptions({ { name = 'nzc_inspect', label = cfg.TargetLabel or 'Inspect chain' } }) end
end)
