local function channels(service)
    return Config.Radio.channels[service] or {}
end

Action('radio:board', 'radio.use', function(me)
    local list, total = {}, 0
    for i, c in ipairs(channels(me.service)) do list[i] = { freq = c.freq, label = c.label, members = {} } end
    local idle = {}
    for src, s in pairs(Staff) do
        if s.service == me.service and s.onDuty then
            local f = Services.GetFreq(src)
            local card = {
                id = s.id, name = s.name, callsign = s.callsign, grade = s.gradeLabel, photo = s.photo, you = s.id == me.id or nil,
                locked = s.id ~= me.id and not (Can(me, 'radio.move') and (me.boss or s.grade < me.grade)) or nil
            }
            local placed
            for _, c in ipairs(list) do
                if math.abs(c.freq - f) < 0.005 and f > 0 then c.members[#c.members + 1] = card placed = true total = total + 1 end
            end
            if not placed then idle[#idle + 1] = card end
            if s.id == me.id then list.mine = placed and f or 0 end
        end
    end
    for _, c in ipairs(list) do table.sort(c.members, function(a, b) return a.name < b.name end) end
    local mine = list.mine or 0
    list.mine = nil
    return { provider = Services.RadioName(), channels = list, idle = idle, mine = mine, onAir = total, canMove = Can(me, 'radio.move'), boss = me.boss, grade = me.gradeLabel }
end)

Action('radio:set', 'radio.use', function(me, d)
    local target = d.id and StaffById(Str(d.id, 80)) or me
    if not target or target.service ~= me.service then return Fail('That unit is not online.') end
    if target ~= me then
        if not Can(me, 'radio.move') then return Fail('Your rank cannot move others.') end
        if not me.boss and target.grade >= me.grade then return Fail(target.name .. ' is above your authority.') end
    end
    local freq = tonumber(d.freq) or 0
    local label
    for _, c in ipairs(channels(me.service)) do if math.abs(c.freq - freq) < 0.005 then label = c.label end end
    if freq ~= 0 and not label then return Fail('That channel is not in the list.') end
    local ok, why = Services.SetFreq(target.src, freq)
    if not ok then return Fail(why) end
    if target ~= me then
        Notify(target.src, 'info', 'Radio', label and ('%s moved you to %s'):format(me.name, label) or ('%s took you off the radio'):format(me.name))
        Log(me, 'Radio move', target.name .. ' to ' .. (label or 'off air'))
    end
    -- radio scripts store the new channel a moment later
    SetTimeout(250, function() Push('radio', nil, { service = me.service }) end)
    return { label = label }
end)
