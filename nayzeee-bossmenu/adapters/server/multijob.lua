-- Keeps a separate multijob resource in step with hires, fires and rank changes.
Multijob = {}

local call = Banking.call
local ADAPTERS = {}

ADAPTERS.ps = {
    set = function(id, job, grade)
        call('ps-multijob', 'AddJob', id, job, grade)
        call('ps-multijob', 'UpdateJobRank', id, job, grade)
    end,
    remove = function(id, job) call('ps-multijob', 'RemoveJob', id, job) end,
    -- people who hold the job but are currently working somewhere else
    members = function(job)
        local list = {}
        local path = ('$."%s"'):format(job)
        local ok, rows = pcall(DB.query, [[SELECT m.citizenid, JSON_UNQUOTE(JSON_EXTRACT(m.jobdata, ?)) AS grade, p.charinfo
            FROM multijobs m JOIN players p ON p.citizenid = m.citizenid
            WHERE JSON_VALID(m.jobdata) AND JSON_EXTRACT(m.jobdata, ?) IS NOT NULL]], { path, path })
        if not ok then return list end
        for _, row in ipairs(rows) do
            local info = Utils.decode(row.charinfo, {})
            list[#list + 1] = {
                id = row.citizenid, grade = tonumber(row.grade) or 0,
                name = Utils.trim(('%s %s'):format(info.firstname or '', info.lastname or '')),
            }
        end
        return list
    end,
    migrateQueries = function(job, moves)
        local path = ('$."%s"'):format(job)
        local level = 'CAST(JSON_UNQUOTE(JSON_EXTRACT(jobdata, ?)) AS SIGNED)'
        local queries = {}
        for _, pair in ipairs(moves) do
            queries[#queries + 1] = {
                'UPDATE multijobs SET jobdata = JSON_SET(jobdata, ?, ?) WHERE JSON_VALID(jobdata) AND ' .. level .. ' = ?',
                { path, pair.to + Bridge.PARK, path, pair.from },
            }
        end
        queries[#queries + 1] = {
            ('UPDATE multijobs SET jobdata = JSON_SET(jobdata, ?, %s - ?) WHERE JSON_VALID(jobdata) AND %s >= ?'):format(level, level),
            { path, path, Bridge.PARK, path, Bridge.PARK },
        }
        return queries
    end,
    clearQueries = function(job)
        local path = ('$."%s"'):format(job)
        return { { 'UPDATE multijobs SET jobdata = JSON_REMOVE(jobdata, ?) WHERE JSON_VALID(jobdata) AND JSON_EXTRACT(jobdata, ?) IS NOT NULL', { path, path } } }
    end,
}

function Multijob.init()
    local name = Config.detect('multijob')
    Multijob.adapter = ADAPTERS[name]
    Multijob.name = ADAPTERS[name] and name or 'none'
end

function Multijob.set(id, job, grade)
    if Multijob.adapter then Multijob.adapter.set(id, job, grade) end
end

function Multijob.remove(id, job)
    if Multijob.adapter then Multijob.adapter.remove(id, job) end
end

function Multijob.members(job)
    return Multijob.adapter and Multijob.adapter.members(job) or {}
end

function Multijob.migrateQueries(job, moves)
    return Multijob.adapter and Multijob.adapter.migrateQueries(job, moves) or {}
end

function Multijob.clearQueries(job)
    return Multijob.adapter and Multijob.adapter.clearQueries(job) or {}
end
