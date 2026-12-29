if BankLocked then return end

-- ═══════════════════════════════════════════════════════════
--  BANK SITES
--
--  Config.Sites is one entry per bank: its name, colours, logo
--  and address. A branch names its site in Config.Banks; one that
--  does not is matched by its label ("Paleto Bank" is Blaine
--  County), so a branch list from an older version still works.
-- ═══════════════════════════════════════════════════════════
NZSites = {}

--- A site id that exists, whatever was asked for.
function NZSites.valid(id)
    local sites = Config.Sites or {}
    if id and sites[id] then return id end
    return nil
end

function NZSites.default()
    return NZSites.valid(Config.DefaultSite) or next(Config.Sites or {})
end

--- The site a branch label belongs to, by the words in each site's `match`.
function NZSites.guess(label)
    label = tostring(label or ''):lower()
    for id, s in pairs(Config.Sites or {}) do
        for _, word in ipairs(s.match or {}) do
            if label:find(word:lower(), 1, true) then return id end
        end
    end
    return NZSites.default()
end

--- The site of a row in Config.Banks.
function NZSites.ofBank(bank)
    if not bank then return NZSites.default() end
    return NZSites.valid(bank.site) or NZSites.guess(bank.label)
end

--- Every site as { id, name }, in a steady order, for the Banking Manager's list.
function NZSites.list()
    local out = {}
    for id, s in pairs(Config.Sites or {}) do out[#out + 1] = { id = id, name = s.name or id } end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end
