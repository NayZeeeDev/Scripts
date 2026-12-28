--[[
    nayzeee-cryptomining - activity log of a facility: who did what and when
]]

Log = {}
local KEEP = 80 -- lines kept in memory and shown on the laptop

--- who = a request context, a name, or nil for the building itself
function Log.Add(f, who, kind, text)
    if not f then return end
    local name = type(who) == 'table' and FW.Name(who.src) or who or 'Facility'
    local e = { at = Core.Now(), who = tostring(name):sub(1, 80), kind = kind, text = tostring(text):sub(1, 160) }
    table.insert(f.log, 1, e)
    f.log[KEEP + 1] = nil
    DB.Write('INSERT INTO nayzeee_cryptomining_logs (facility_id, at, who, kind, text) VALUES (?, ?, ?, ?, ?)', { f.id, e.at, e.who, kind, e.text })
end

function Log.Load()
    DB.Write('DELETE FROM nayzeee_cryptomining_logs WHERE at < ?', { Core.Now() - Config.LogDays * 86400 })
    for _, f in pairs(Facilities.list) do
        local rows = DB.Query('SELECT at, who, kind, text FROM nayzeee_cryptomining_logs WHERE facility_id = ? ORDER BY at DESC, id DESC LIMIT 80', { f.id })
        for i, r in ipairs(rows) do f.log[i] = { at = r.at, who = r.who, kind = r.kind, text = r.text } end
    end
end
