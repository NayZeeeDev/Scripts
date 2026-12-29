-- Thin layer over oxmysql so every file reads the same way.
DB = {}

local RESOURCE = GetCurrentResourceName()

function DB.query(sql, values) return MySQL.query.await(sql, values or {}) or {} end
function DB.single(sql, values) return MySQL.single.await(sql, values or {}) end
function DB.scalar(sql, values)
    local value = MySQL.scalar.await(sql, values or {})
    return value -- always exactly one value, so tonumber(DB.scalar(...)) is safe on NULL
end
function DB.insert(sql, values) return MySQL.insert.await(sql, values or {}) end
function DB.update(sql, values) return tonumber(MySQL.update.await(sql, values or {})) or 0 end

--- Runs every query or none of them. Returns true only when the whole set was committed.
--- Each entry is { sql, { values } }.
function DB.transaction(queries)
    if #queries == 0 then return true end
    local set = {}
    for index, entry in ipairs(queries) do
        set[index] = { query = entry[1], values = entry[2] or {} }
    end
    local ok, committed = pcall(MySQL.transaction.await, set)
    if not ok then
        print(('^1[bossmenu] transaction failed: %s^0'):format(committed))
        return false
    end
    return committed == true
end

--- '(?, ?, ?)' for an IN list.
function DB.placeholders(count)
    return '(' .. ('?, '):rep(count):sub(1, -3) .. ')'
end

function DB.like(text)
    return '%' .. text:gsub('([\\%%_])', '\\%1') .. '%'
end

function DB.install()
    local source = LoadResourceFile(RESOURCE, 'sql/install.sql')
    if not source then error('sql/install.sql is missing') end
    local cleaned = ('\n' .. source):gsub('\n%s*%-%-[^\n]*', '\n')
    for statement in cleaned:gmatch('([^;]+);') do
        local sql = Utils.trim(statement)
        local isTrigger = sql:find('^CREATE TRIGGER') ~= nil
        local ok, message = pcall(DB.query, sql)
        if not ok and not isTrigger then error(message, 0) end
        if not ok and isTrigger then
            Utils.debug('audit trigger skipped (already there or no TRIGGER privilege): %s', message)
        end
    end
end
