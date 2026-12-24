-- Trap level + leaderboard (from the original script, rewritten with awaits instead of busy loops).

function getplayerlevelAwait(src)
    local id = Bridge.Identifier(src)
    if not id then return nil end
    local row = MySQL.single.await('SELECT * FROM drug_selling_skills WHERE user = ?', { id })
    if row then return row end
    MySQL.insert.await('INSERT INTO drug_selling_skills (`levelpoints`, `name`, `user`) VALUES (?, ?, ?)', { 0, Bridge.Name(src), id })
    return { levelpoints = 0, name = Bridge.Name(src), user = id }
end

function addlevelpoints(src, amount)
    local id = Bridge.Identifier(src)
    if not id or not amount or amount <= 0 then return end
    local changed = MySQL.update.await('UPDATE drug_selling_skills SET levelpoints = levelpoints + ? WHERE user = ?', { amount, id })
    if changed == 0 then
        MySQL.insert('INSERT INTO drug_selling_skills (`levelpoints`, `name`, `user`) VALUES (?, ?, ?)', { amount, Bridge.Name(src), id })
    end
end

function calculateDrugPriceIncrease(points)
    points = tonumber(points) or 0
    local percent = 0
    for _, data in ipairs(Config.levels) do
        if points >= data.points then percent = data.percentmore else break end
    end
    return percent
end

lib.callback.register('cs_drugselling:getLevel', function(src)
    return getplayerlevelAwait(src)
end)

local board, boardAt = {}, 0
lib.callback.register('cs_drugselling:getLeaderboard', function()
    if os.time() - boardAt > 30 then
        local rows = MySQL.query.await('SELECT name, levelpoints FROM drug_selling_skills ORDER BY CAST(levelpoints AS UNSIGNED) DESC LIMIT ?', { Config.maxDisplayedInLeaderBoard }) or {}
        board = {}
        for _, r in ipairs(rows) do board[#board + 1] = { name = r.name, score = tonumber(r.levelpoints) or 0 } end
        boardAt = os.time()
    end
    return board
end)
