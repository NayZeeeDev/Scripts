RES = GetCurrentResourceName()

function Trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

function Has(list, value)
    for _, v in ipairs(list or {}) do if v == value then return true end end
    return false
end

function Started(name)
    local s = GetResourceState(name)
    return s == 'started' or s == 'starting'
end

function Debug(...)
    if Config.Debug then print('^5[nayzeee-mdt]^7', ...) end
end

-- job name -> department, department job name, true when it is the off-duty version
function DepartmentOf(job)
    if not job then return nil end
    if Config.Departments[job] then return Config.Departments[job], job, false end
    local p = Config.OffDutyPrefix
    if p and p ~= '' and job:sub(1, #p) == p and Config.Departments[job:sub(#p + 1)] then
        return Config.Departments[job:sub(#p + 1)], job:sub(#p + 1), true
    end
end

if RES ~= 'nayzeee-mdt' then
    print('^1[nayzeee-mdt] This folder must be named nayzeee-mdt (it is "' .. RES .. '"). Exports, events and the browser MDT will not work.^7')
end
