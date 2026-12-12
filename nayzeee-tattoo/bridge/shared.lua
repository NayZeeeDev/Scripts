--[[
    ═══════════════════════════════════════════════════════════════════════════
    NAYZEEE TATTOO - Bridge (shared)
    ═══════════════════════════════════════════════════════════════════════════

    OPEN FILE (escrow_ignore). Detects the framework and target resource.

      Bridge.Framework   'qbx' | 'qb' | 'esx' | 'standalone'
      Bridge.TargetName  'ox_target' | 'qb-target' | nil
      Bridge.Started(resource)
      Bridge.IsArtistJob(job)   job = { name, grade, onDuty } → bool
      Bridge.JobGrade(job)
]]

Bridge = Bridge or {}

function Bridge.Started(res)
    local state = GetResourceState(res)
    return state == 'started' or state == 'starting'
end

local function detectFramework()
    local forced = Config.Framework
    if forced and forced ~= 'auto' then return forced end
    if Bridge.Started('qbx_core') then return 'qbx' end
    if Bridge.Started('qb-core') then return 'qb' end
    if Bridge.Started('es_extended') then return 'esx' end
    return 'standalone'
end

local function detectTarget()
    local forced = Config.Target
    if forced and forced ~= 'auto' then return forced end
    if Bridge.Started('ox_target') then return 'ox_target' end
    if Bridge.Started('qb-target') then return 'qb-target' end
    return nil
end

Bridge.Framework = detectFramework()
Bridge.TargetName = detectTarget()

-- job = { name, grade, onDuty }
function Bridge.IsArtistJob(job)
    if not Config.Job.required then return true end
    if type(job) ~= 'table' or not job.name then return false end
    local ok = false
    for _, n in ipairs(Config.Job.names) do if n == job.name then ok = true break end end
    if not ok then return false end
    if Config.Job.requireDuty and job.onDuty == false then return false end
    return true
end

function Bridge.JobGrade(job)
    if not Config.Job.required then return 99 end
    return type(job) == 'table' and tonumber(job.grade) or 0
end

local cachedCore
function Bridge.Core()
    if cachedCore then return cachedCore end
    if Bridge.Framework == 'qb' or Bridge.Framework == 'qbx' then
        local ok, core = pcall(function() return exports['qb-core']:GetCoreObject() end)
        cachedCore = ok and core or nil
    elseif Bridge.Framework == 'esx' then
        local ok, core = pcall(function() return exports['es_extended']:getSharedObject() end)
        cachedCore = ok and core or nil
    end
    return cachedCore
end
