-----------------------------------------------------------------
-- Job bags (server)
--
-- * job / grade / duty checks (via the framework bridge + integrations)
-- * the SAME bag comes back every shift: its stash id is remembered
--   per character, so handing a bag in never loses what was inside
-- * starter kits added the first time a bag is issued
-- * auto-issue on duty, auto-return off duty (optional)
-- * police "Search backpack" on cuffed / downed / hands-up players
-----------------------------------------------------------------

local ox = exports.ox_inventory
local cfg = Config.Jobs or {}

local function kvpKey(src, bagKey)
    return ('jobbag:%s:%s'):format(Framework.getIdentifier(src), bagKey)
end

--- Fill a fresh job bag with its configured kit. Unknown items are skipped.
local function giveKit(bagKey, bagid)
    local bag = Config.Backpacks[bagKey]
    if not cfg.giveKit or not bag or type(bag.kit) ~= 'table' then return end

    local id = PrepareStash(bagKey, bagid)
    for _, entry in ipairs(bag.kit) do
        local name, count = entry[1] or entry.name, entry[2] or entry.count or 1
        if name and NZBridge.GetItemInfo(name) then
            ox:AddItem(id, name, count)
        elseif name then
            Console.log('warn', 'kit item "%s" for %s does not exist in ox_inventory, skipped', name, bagKey)
        end
    end
end

--- Hand a job bag to a player, reusing their previous one if they had it.
--- Returns true when the item was added.
function IssueJobBag(src, bagKey, variant)
    if not Bags.isJobBag(bagKey) then return false end

    local key = kvpKey(src, bagKey)
    local bagid = GetResourceKvpString(key)
    local fresh = not bagid
    if fresh then
        bagid = ('%s%s'):format(os.time(), math.random(100000, 999999))
    end

    local meta = { bagid = bagid, issued = true }
    if variant and Bags.variant(bagKey, variant) then meta.variant = tonumber(variant) end

    if not NZBridge.AddItem(src, Bags.itemName(bagKey), 1, Bags.stamp(bagKey, meta)) then return false end

    SetResourceKvp(key, bagid)
    if fresh then giveKit(bagKey, bagid) end

    Integrations.each('onIssue', src, bagKey, ('backpack_%s'):format(bagid))
    return true
end

--- Take a job bag back in. The stash is kept for next shift.
function ReturnJobBag(src, bagKey)
    local items = NZBridge.GetItems(src) or {}
    for _, item in pairs(items) do
        if Bags.keyOf(item) == bagKey then
            if item.metadata and item.metadata.bagid then
                SetResourceKvp(kvpKey(src, bagKey), item.metadata.bagid)
            end
            return NZBridge.RemoveItem(src, item.name, 1, item.slot)
        end
    end
    return false
end

--- Job bags this player's job is allowed, best grade match first.
local function bagsForJob(job)
    local out = {}
    if not job or not job.name then return out end
    for key in pairs(Config.Backpacks) do
        if Bags.isJobBag(key) and Bags.jobAllows(key, job) then out[#out + 1] = key end
    end
    table.sort(out)
    return out
end

-----------------------------------------------------------------
-- job / duty changes
-----------------------------------------------------------------

Framework.onJobChange(function(src, job)
    -- wearing a bag you're no longer allowed takes it off your back
    RefreshBagState(src)

    if not cfg.autoIssue and not cfg.autoReturn then return end

    local onDuty = job and job.onDuty
    local held = FindBagItem(src)

    local heldKey = Bags.keyOf(held)
    if cfg.autoReturn and heldKey and Bags.isJobBag(heldKey) then
        if not Bags.jobAllows(heldKey, job) or not onDuty then
            if ReturnJobBag(src, heldKey) then
                TriggerClientEvent('nayzeee-backpack:notify', src, Strings.job_returned, 'inform')
            end
            held = nil
        end
    end

    if cfg.autoIssue and onDuty and not held then
        local key = bagsForJob(job)[1]
        if key and IssueJobBag(src, key) then
            TriggerClientEvent('nayzeee-backpack:notify', src, Strings.job_issued, 'success')
        end
    end
end)

-----------------------------------------------------------------
-- police search
-----------------------------------------------------------------

local search = cfg.policeSearch or {}

local function isPolice(src)
    local job = Framework.getJob(src)
    if not job then return false end
    for _, j in ipairs(search.jobs or {}) do
        if j == job.name then return not cfg.requireDuty or job.onDuty end
    end
    return false
end

RegisterNetEvent('nayzeee-backpack:policeSearch', function(targetId)
    local src = source
    targetId = tonumber(targetId)
    if not search.enabled or not targetId or targetId == src then return end
    if not isPolice(src) then return end

    local a, b = GetPlayerPed(src), GetPlayerPed(targetId)
    if a == 0 or b == 0 then return end
    if #(GetEntityCoords(a) - GetEntityCoords(b)) > (search.distance or 2.0) + 1.5 then return end

    local item = FindBagItem(targetId)
    if not item or not item.metadata or not item.metadata.bagid then
        return TriggerClientEvent('nayzeee-backpack:notify', src, Strings.search_none, 'error')
    end

    local slot, bagid = item.slot, item.metadata.bagid
    Locks.gate(src, item.metadata, {
        bag = Bags.keyOf(item),
        police = true,
        near = function()
            local a2, b2 = GetPlayerPed(src), GetPlayerPed(targetId)
            return a2 ~= 0 and b2 ~= 0 and #(GetEntityCoords(a2) - GetEntityCoords(b2)) <= (search.distance or 2.0) + 1.5
        end,
        open = function()
            local now = NZBridge.GetItemBySlot(targetId, slot)
            if not now or not now.metadata or now.metadata.bagid ~= bagid then return end
            local a2, b2 = GetPlayerPed(src), GetPlayerPed(targetId)
            if a2 == 0 or b2 == 0 or #(GetEntityCoords(a2) - GetEntityCoords(b2)) > (search.distance or 2.0) + 1.5 then return end
            local key = Bags.keyOf(now)
            if not key then return end
            if Logs then Logs.search(src, targetId, key) end
            local stash = PrepareStash(key, bagid)
            AllowStash(src, stash)
            TriggerClientEvent('nayzeee-backpack:open', src, stash)
        end,
        getMeta = function()
            local now = NZBridge.GetItemBySlot(targetId, slot)
            return now and now.metadata
        end,
        save = function(m)
            NZBridge.SetItemMetadata(targetId, slot, m)
            RefreshBagState(targetId)
        end,
    })
end)
