-- /traprank and /trapleaderboard (from the original script), plus the XP bar
RegisterNetEvent('cs_drugselling:client:xp', function(d)
    local X = Config.XPBar
    if not X or not X.enabled then return end
    d.segments, d.duration, d.color = X.segments or 15, X.duration or 4500, (X.colors or {})[d.kind] or '#08afa2'
    d.xpColor = (X.colors or {}).xp or '#ffd02e'
    SendNUIMessage({ action = 'xp', data = d })
end)
local canCheck = true

local function levelFor(points)
    local level = 0
    for i, data in ipairs(Config.levels) do
        if points >= data.points then level = i else break end
    end
    return level
end

RegisterCommand(Config.showTrapRank, function()
    if not canCheck then return CS.notify('error', 'Please wait a little before doing this again!') end
    canCheck = false
    SetTimeout(2500, function() canCheck = true end)
    local result = lib.callback.await('cs_drugselling:getLevel', false)
    if not result or not result.levelpoints then return CS.notify('error', 'Failed to retrieve player level.') end
    local lvl = levelFor(tonumber(result.levelpoints) or 0)
    CS.notify('success', 'Rank: ' .. (Config.levels[lvl] and Config.levels[lvl].lable or 'Random'))
end, false)

RegisterCommand(Config.leaderboardCommand, function()
    local board = lib.callback.await('cs_drugselling:getLeaderboard', false) or {}
    if #board == 0 then return CS.notify('error', 'Failed to retrieve leaderboard. [No data to display]') end
    local options = {}
    for i, v in ipairs(board) do
        local lvl = levelFor(v.score)
        options[#options + 1] = {
            title = ('%d. %s'):format(i, v.name or 'Unknown'),
            description = ('Rank: %s\nXP: %d'):format(Config.levels[lvl] and Config.levels[lvl].lable or 'Random', v.score),
            icon = 'star',
        }
    end
    lib.registerContext({ id = 'drug_selling_leaderboard', title = 'Top Trap Stars', options = options })
    lib.showContext('drug_selling_leaderboard')
end, false)
