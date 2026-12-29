Wardrobe = {}

-- Face (0) and hair (2) are never part of a uniform.
local COMPONENTS = { [1] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true, [9] = true, [10] = true, [11] = true }
local PROPS = { [0] = true, [1] = true, [2] = true, [6] = true, [7] = true }

local function cleanParts(raw, allowed, minDrawable)
    local parts, seen = {}, {}
    if type(raw) ~= 'table' then return parts end
    for _, part in ipairs(raw) do
        local id = type(part) == 'table' and Utils.toInt(part.id, 0, 11)
        local drawable = id and allowed[id] and not seen[id] and Utils.toInt(part.drawable, minDrawable, 5000)
        if drawable then
            seen[id] = true
            parts[#parts + 1] = { id = id, drawable = drawable, texture = Utils.toInt(part.texture, 0, 200) or 0 }
        end
    end
    return parts
end

local function getOutfit(ctx, rawId)
    local outfit = DB.single('SELECT * FROM bossmenu_outfits WHERE id = ? AND job = ?', { Utils.toInt(rawId, 1) or -1, ctx.job.name })
    if not outfit then return nil end
    outfit.grades = {}
    for _, row in ipairs(DB.query('SELECT grade FROM bossmenu_outfit_grades WHERE outfit_id = ?', { outfit.id })) do
        outfit.grades[tonumber(row.grade)] = true
    end
    return outfit
end

Security.register('wardrobe:list', { wardrobe = true }, function(ctx)
    local canManage = not ctx.wardrobeOnly and ctx.permissions.manageOutfits == true
    local byId, list = {}, {}
    for _, row in ipairs(DB.query('SELECT id, name, gender, created_by AS createdBy FROM bossmenu_outfits WHERE job = ? ORDER BY name', { ctx.job.name })) do
        row.grades = {}
        byId[row.id] = row
        list[#list + 1] = row
    end
    for _, row in ipairs(DB.query('SELECT outfit_id, grade FROM bossmenu_outfit_grades WHERE job = ? ORDER BY grade', { ctx.job.name })) do
        local outfit = byId[row.outfit_id]
        if outfit then outfit.grades[#outfit.grades + 1] = tonumber(row.grade) end
    end
    local visible = {}
    for _, outfit in ipairs(list) do
        outfit.unlocked = ctx.bypassRank == true
        for _, grade in ipairs(outfit.grades) do outfit.unlocked = outfit.unlocked or grade == ctx.grade end
        if canManage or outfit.unlocked then visible[#visible + 1] = outfit end
    end
    return { outfits = visible, grades = Main.describeGrades(ctx.job), canManage = canManage }
end)

--- Clothing data for previewing or wearing one outfit.
Security.register('wardrobe:data', { wardrobe = true }, function(ctx, data)
    local outfit = getOutfit(ctx, data.id)
    if not outfit then return false, 'That outfit no longer exists.' end
    local canManage = not ctx.wardrobeOnly and ctx.permissions.manageOutfits == true
    if not canManage and not outfit.grades[ctx.grade] then return false, 'Your rank cannot wear this.' end
    return { id = outfit.id, name = outfit.name, gender = outfit.gender, data = Utils.decode(outfit.data, {}) }
end)

Security.register('wardrobe:save', { permission = 'manageOutfits' }, function(ctx, data)
    local name = Utils.toText(data.name, 50)
    if not name then return false, 'Give the outfit a name.' end
    local grades, seen = {}, {}
    for _, raw in ipairs(type(data.grades) == 'table' and data.grades or {}) do
        local grade = Utils.toInt(raw, 0)
        if grade and ctx.job.grades[grade] and not seen[grade] then
            seen[grade] = true
            grades[#grades + 1] = grade
        end
    end
    if #grades == 0 then return false, 'Pick at least one rank.' end

    local id = Utils.toInt(data.id, 1)
    local existing = id and getOutfit(ctx, id)
    if id and not existing then return false, 'That outfit no longer exists.' end
    local clothing, gender = existing and existing.data, existing and existing.gender
    if type(data.outfit) == 'table' then
        local components = cleanParts(data.outfit.components, COMPONENTS, 0)
        if #components == 0 then return false, 'No clothing was captured.' end
        clothing = json.encode({ components = components, props = cleanParts(data.outfit.props, PROPS, -1) })
        gender = data.outfit.gender == 'female' and 'female' or 'male'
    end
    if not clothing then return false, 'No clothing was captured.' end

    if existing then
        local queries = {
            { 'UPDATE bossmenu_outfits SET name = ?, gender = ?, data = ? WHERE id = ?', { name, gender, clothing, id } },
            { 'DELETE FROM bossmenu_outfit_grades WHERE outfit_id = ?', { id } },
        }
        for _, grade in ipairs(grades) do
            queries[#queries + 1] = { 'INSERT INTO bossmenu_outfit_grades (outfit_id, job, grade) VALUES (?, ?, ?)', { id, ctx.job.name, grade } }
        end
        if not DB.transaction(queries) then return false, 'The outfit could not be saved.' end
    else
        local queries = { {
            'INSERT INTO bossmenu_outfits (job, name, gender, data, created_by) VALUES (?, ?, ?, ?, ?)',
            { ctx.job.name, name, gender, clothing, ctx.name },
        }, { 'SET @bossmenu_outfit = LAST_INSERT_ID()' } }
        for _, grade in ipairs(grades) do
            queries[#queries + 1] = { 'INSERT INTO bossmenu_outfit_grades (outfit_id, job, grade) VALUES (@bossmenu_outfit, ?, ?)', { ctx.job.name, grade } }
        end
        if not DB.transaction(queries) then return false, 'The outfit could not be saved.' end
    end
    Audit.log(ctx.job.name, ctx, existing and 'outfit_edit' or 'outfit_add', name)
    Live.push(ctx.job.name, 'wardrobe')
    return { message = ('%s saved.'):format(name) }
end)

Security.register('wardrobe:delete', { permission = 'manageOutfits' }, function(ctx, data)
    local outfit = getOutfit(ctx, data.id)
    if not outfit then return false, 'That outfit no longer exists.' end
    local ok = DB.transaction({
        { 'DELETE FROM bossmenu_outfit_grades WHERE outfit_id = ?', { outfit.id } },
        { 'DELETE FROM bossmenu_outfits WHERE id = ?', { outfit.id } },
    })
    if not ok then return false, 'The outfit could not be removed.' end
    Audit.log(ctx.job.name, ctx, 'outfit_delete', outfit.name)
    Live.push(ctx.job.name, 'wardrobe')
    return { message = ('%s deleted.'):format(outfit.name) }
end)
