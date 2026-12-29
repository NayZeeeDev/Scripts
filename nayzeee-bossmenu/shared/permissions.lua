Permissions = {}

-- Order matters: this is the order the switches show in.
Permissions.LIST = {
    { key = 'viewStats',        label = 'View statistics',   hint = 'Dashboard tiles, activity chart and who is online' },
    { key = 'viewTransactions', label = 'View transactions', hint = 'Ledger, spending chart and CSV copy' },
    { key = 'depositFunds',     label = 'Deposit funds',     hint = 'Move own money into the safe' },
    { key = 'withdrawFunds',    label = 'Withdraw funds',    hint = 'Take money out and pay other businesses' },
    { key = 'hireEmployees',    label = 'Hire employees',    hint = 'Invite players to the company' },
    { key = 'fireEmployees',    label = 'Fire employees',    hint = 'Dismiss online and offline staff' },
    { key = 'promoteEmployees', label = 'Promote employees', hint = 'Promote or demote lower ranks' },
    { key = 'manageSalaries',   label = 'Manage salaries',   hint = 'Custom pay, bonuses and the forecast' },
    { key = 'orderSupplies',    label = 'Order supplies',    hint = 'Spend safe money in the store' },
    { key = 'manageOutfits',    label = 'Manage outfits',    hint = 'Create and edit rank uniforms' },
}

Permissions.KEYS = {}
for _, entry in ipairs(Permissions.LIST) do Permissions.KEYS[entry.key] = true end

--- Keeps only known keys and forces booleans, so nothing else from a client table can be stored.
function Permissions.sanitize(raw)
    local clean = {}
    if type(raw) ~= 'table' then return clean end
    for key in pairs(Permissions.KEYS) do
        if raw[key] == true then clean[key] = true end
        if raw[key] == false then clean[key] = false end
    end
    return clean
end

function Permissions.all()
    local full = {}
    for key in pairs(Permissions.KEYS) do full[key] = true end
    return full
end

function Permissions.count(perms)
    local total = 0
    for key in pairs(Permissions.KEYS) do
        if perms and perms[key] == true then total = total + 1 end
    end
    return total
end

--[[ Override rules, in order:
     1. The highest grade of a job (the owner) and admins hold every permission.
     2. A per-employee override beats the grade, in both directions.
     3. Otherwise the grade switch decides. Anything missing is off.          ]]
function Permissions.resolve(gradePerms, overrides, isOwner)
    if isOwner then return Permissions.all() end
    local result = {}
    for key in pairs(Permissions.KEYS) do
        local override = overrides and overrides[key]
        if override ~= nil then
            result[key] = override == true
        else
            result[key] = (gradePerms and gradePerms[key]) == true
        end
    end
    return result
end
