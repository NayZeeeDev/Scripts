if not NAYZEEE_LOCK_OK then return end

-- Deleted-character archive (CONTRACT §19). A deleted character is hidden from the framework + lobby
-- (Bridge.Archive) and kept for Config.Characters.archive.days; admins can restore it, or it's purged.
Archive = {}

local function cfg() return Config.Characters.archive or {} end

function Archive.Enabled()
    local c = cfg()
    return c.enabled ~= false and (tonumber(c.days) or 0) > 0
end

local function dropFromSessions(charId)
    for _, s in pairs(Sessions) do
        local c = s.byId and s.byId[charId]
        if c then
            s.byId[charId] = nil
            if s.bySlot and s.bySlot[c.slot] == c then s.bySlot[c.slot] = nil end
            if s.raw then s.raw[charId] = nil end
        end
    end
end

-- Delete a character: archived when enabled, else deleted for good.
-- c = the framework character (needs owner / slot / name). by = admin license or 'player'.
-- Returns true or false, msgKey
function Archive.Delete(src, charId, c, by)
    if not Archive.Enabled() then
        local ok, done = pcall(Bridge.Delete, src, charId)
        if not ok then print(('^1[nzm] delete failed: %s^0'):format(done)) end
        if not ok or not done then return false, 't_error' end
        DB.Delete(charId)
    else
        local meta = DB.Get(charId) or {}
        local owner = (c and c.owner) or meta.owner
        local slot = c and c.slot
        local ok, archived, license = pcall(Bridge.Archive, charId, owner, slot)
        if not ok then print(('^1[nzm] archive failed: %s^0'):format(archived)) end
        if not ok or not archived then return false, 't_error' end
        local job = c and type(c.job) == 'table' and c.job.label or nil
        MySQL.insert.await([[INSERT INTO `multichar_archive`
            (charid, original_id, owner, license, name, slot, job, meta, deleted_by, deleted_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)]],
            { archived, charId, owner or '?', license, c and Characters.Name(c) or nil, slot, job,
              json.encode(meta), tostring(by or 'player'):sub(1, 64), os.time() })
        DB.Delete(charId)
    end
    Squads.Purge(charId)
    Weapons.Forget(charId)
    dropFromSessions(charId)
    return true
end

local function rowOut(r)
    local days = tonumber(cfg().days) or 7
    return {
        id = r.id, charId = r.charid, originalId = r.original_id, owner = r.owner, name = r.name or '?',
        slot = tonumber(r.slot), job = r.job, deletedBy = r.deleted_by, deletedAt = tonumber(r.deleted_at),
        purgeAt = tonumber(r.deleted_at) + days * 86400,
    }
end

-- Admin list: newest first, optional owner / name filter
function Archive.List(query)
    query = type(query) == 'string' and NZ.Trim(query) or ''
    local rows
    if query ~= '' then
        local like = '%' .. Bridge.LikeEscape(query) .. '%'
        rows = MySQL.query.await([[SELECT * FROM `multichar_archive` WHERE `name` LIKE ? OR `owner` LIKE ? OR `original_id` = ?
            ORDER BY deleted_at DESC LIMIT 100]], { like, like, query })
    else
        rows = MySQL.query.await('SELECT * FROM `multichar_archive` ORDER BY deleted_at DESC LIMIT 100')
    end
    local out = {}
    for _, r in ipairs(rows or {}) do out[#out + 1] = rowOut(r) end
    return out
end

-- First free slot for an owner (the original one when it's still free), up to the hard slot cap
local function freeSlot(owner, wanted)
    local used = {}
    for _, c in ipairs(Bridge.FetchByOwner(owner) or {}) do if c.slot then used[c.slot] = true end end
    local max = math.max(Config.Slots.max or 5, 1)
    if wanted and wanted >= 1 and wanted <= max and not used[wanted] then return wanted end
    for i = 1, max do if not used[i] then return i end end
end

-- Restore -> true, { charId, slot, name, owner } or false, msgKey
function Archive.Restore(id)
    local r = MySQL.single.await('SELECT * FROM `multichar_archive` WHERE id = ?', { id })
    if not r then return false, 'not_found' end
    local slot = freeSlot(r.owner, tonumber(r.slot))
    if not slot then return false, 'a_no_free_slot' end
    local ok, newId, msg = pcall(Bridge.Unarchive, r, slot)
    if not ok then print(('^1[nzm] restore failed: %s^0'):format(newId)) end
    if not ok or not newId then return false, msg or 't_error' end
    DB.RestoreMeta(newId, r.owner, NZ.Decode(r.meta))
    MySQL.update.await('DELETE FROM `multichar_archive` WHERE id = ?', { id })
    -- the owner may be sitting in the lobby: refresh their character list
    for src, s in pairs(Sessions) do
        if s.owner == r.owner and s.stage == 'select' then TriggerClientEvent('nzm:client:lobbyRefresh', src) end
    end
    return true, { charId = newId, slot = slot, name = r.name, owner = r.owner }
end

-- Delete for good -> true or false, msgKey
function Archive.Purge(id)
    local r = MySQL.single.await('SELECT * FROM `multichar_archive` WHERE id = ?', { id })
    if not r then return false, 'not_found' end
    local ok, done = pcall(Bridge.Delete, 0, r.charid)
    if not ok then print(('^1[nzm] purge failed: %s^0'):format(done)) end
    if not ok or not done then return false, 't_error' end
    MySQL.update.await('DELETE FROM `multichar_archive` WHERE id = ?', { id })
    return true, r
end

-- Expired archives are deleted for good on start and every hour
local function purgeExpired()
    local days = tonumber(cfg().days) or 7
    if days <= 0 then return end
    local rows = MySQL.query.await('SELECT id FROM `multichar_archive` WHERE deleted_at < ? LIMIT 200', { os.time() - days * 86400 }) or {}
    for _, r in ipairs(rows) do Archive.Purge(r.id) end
    if #rows > 0 then print(('^3[nzm] purged %d archived character(s) older than %d days^0'):format(#rows, days)) end
end

CreateThread(function()
    DB.Wait()
    Wait(15000)
    while true do
        local ok, err = pcall(purgeExpired)
        if not ok then print(('^1[nzm] archive purge failed: %s^0'):format(err)) end
        Wait(3600000)
    end
end)
