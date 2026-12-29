--[[ Shift tracking and the AFK guard.
     Idle detection runs on the server from the ped position and camera, so a client cannot fake activity. ]]
Duty = {}

local states = {}
local accrued = {} -- [job][citizenId] = paid seconds waiting for the next payday
local lastFlush = 0

local function today() return os.date('%Y-%m-%d') end

function Duty.isOnDuty(src) return states[src] ~= nil and states[src].onDuty end
function Duty.isIdle(src) return states[src] ~= nil and states[src].isIdle end
function Duty.accrual(job, citizenId) return accrued[job] and accrued[job][citizenId] or 0 end

function Duty.setAccrual(job, citizenId, seconds)
    accrued[job] = accrued[job] or {}
    accrued[job][citizenId] = seconds
end

function Duty.forgetAccrual(job, citizenId)
    if accrued[job] then accrued[job][citizenId] = nil end
end

--- Every tracked player of a company, on or off duty.
function Duty.staff(job)
    local list = {}
    for src, state in pairs(states) do
        if state.job == job then list[#list + 1] = { source = src, id = state.id, name = state.name, onDuty = state.onDuty, isIdle = state.isIdle } end
    end
    return list
end

local function addSaveQueries(queries, state)
    if state.active > 0 then
        queries[#queries + 1] = {
            'INSERT INTO bossmenu_attendance (job, citizenid, day, seconds) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE seconds = seconds + VALUES(seconds)',
            { state.job, state.id, state.day, state.active },
        }
    end
    if state.shiftId then
        queries[#queries + 1] = {
            'UPDATE bossmenu_shifts SET active_seconds = active_seconds + ?, idle_seconds = idle_seconds + ?, last_tick = ? WHERE id = ?',
            { state.active, state.idle, os.time(), state.shiftId },
        }
    end
    queries[#queries + 1] = {
        'UPDATE bossmenu_employees SET accrued_seconds = ?, last_seen = NOW() WHERE job = ? AND citizenid = ?',
        { math.floor(Duty.accrual(state.job, state.id)), state.job, state.id },
    }
end

local function save(list)
    local queries, taken = {}, {}
    for _, state in ipairs(list) do
        addSaveQueries(queries, state)
        taken[#taken + 1] = { state = state, active = state.active, idle = state.idle }
        state.active, state.idle = 0, 0 -- cleared before the await so ticks during the write are kept
    end
    if DB.transaction(queries) then return end
    for _, entry in ipairs(taken) do
        entry.state.active = entry.state.active + entry.active
        entry.state.idle = entry.state.idle + entry.idle
    end
end

--- Writes buffered hours. minAge skips the write when the last one is newer than that many seconds.
function Duty.flush(minAge)
    if minAge and os.time() - lastFlush < minAge then return end
    lastFlush = os.time()
    local list = {}
    for _, state in pairs(states) do
        if state.active > 0 or state.idle > 0 then list[#list + 1] = state end
    end
    if #list > 0 then save(list) end
end

local function openShift(state)
    state.day = today()
    state.shiftId = DB.insert('INSERT INTO bossmenu_shifts (job, citizenid, clock_in, last_tick) VALUES (?, ?, ?, ?)',
        { state.job, state.id, os.time(), os.time() })
end

local function closeShift(state)
    local shiftId = state.shiftId
    save({ state })
    state.shiftId = nil
    if shiftId then DB.update('UPDATE bossmenu_shifts SET clock_out = ? WHERE id = ?', { os.time(), shiftId }) end
end

--- Starts or refreshes tracking after login, a job change or a rank change.
function Duty.load(src, player)
    local state = states[src]
    if state and (state.id ~= player.id or state.job ~= player.job.name) then
        states[src] = nil
        closeShift(state)
        local movedCompany = state.id == player.id
        if movedCompany and not Bridge.hasMultipleJobs and not Multijob.adapter then Main.forgetStaff(state.job, state.id) end
        state = nil
    end
    if not Registry.get(player.job.name) then return end
    if state then
        state.name = player.name
        if player.job.onDuty ~= nil and player.job.onDuty ~= state.onDuty then Duty.apply(src, player.job.onDuty) end
        return
    end
    local onDuty = player.job.onDuty
    if onDuty == nil then onDuty = Config.duty.defaultOnDuty end
    state = {
        id = player.id, name = player.name, job = player.job.name, onDuty = onDuty,
        active = 0, idle = 0, day = today(), movedAt = os.time(), isIdle = false,
    }
    states[src] = state
    Main.ensureStaffRow(state.job, player)
    if not (accrued[state.job] and accrued[state.job][state.id]) then
        Duty.setAccrual(state.job, state.id, tonumber(DB.scalar(
            'SELECT accrued_seconds FROM bossmenu_employees WHERE job = ? AND citizenid = ?', { state.job, state.id })) or 0)
    end
    if onDuty and states[src] == state then openShift(state) end
end

function Duty.unload(src)
    local state = states[src]
    if not state then return end
    states[src] = nil
    closeShift(state)
end

--- Applies a duty state without talking back to the framework.
function Duty.apply(src, onDuty)
    local state = states[src]
    if not state or state.onDuty == onDuty then return end
    state.onDuty, state.movedAt, state.isIdle = onDuty, os.time(), false
    if onDuty then openShift(state) else closeShift(state) end
    Main.pushSelf(src)
    TriggerClientEvent('bossmenu:push', src, { topic = 'duty', onDuty = onDuty })
    Live.push(state.job, 'roster')
end

function Duty.toggle(src)
    local state = states[src]
    if not state then return nil end
    return Security.withLock('duty:' .. src, function()
        local onDuty = not state.onDuty
        Duty.apply(src, onDuty)
        Bridge.setDuty(src, onDuty)
        Main.notify(src, onDuty and 'success' or 'info', onDuty and 'Clocked in' or 'Clocked out',
            onDuty and 'Your hours and pay are counting.' or 'Hours and pay are paused.')
        return onDuty
    end)
end

function Duty.touch(src)
    if states[src] then states[src].movedAt = os.time() end
end

local function hasMoved(src, state)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    local coords, camera = GetEntityCoords(ped), GetPlayerCameraRotation(src)
    local moved = not state.coords or Utils.distance(coords, state.coords) > 0.5 or Utils.distance(camera, state.camera) > 1.0
    state.coords, state.camera = coords, camera
    return moved
end

local function tick(src, state, seconds)
    if hasMoved(src, state) then state.movedAt = os.time() end
    local isIdle = os.time() - state.movedAt >= Config.duty.idleMinutes * 60
    if isIdle ~= state.isIdle then
        state.isIdle = isIdle
        if state.onDuty then
            Main.notify(src, isIdle and 'warning' or 'info', isIdle and 'Hours paused' or 'Hours running',
                isIdle and 'You have been idle for a while. Move to keep earning.' or 'Welcome back, your shift continues.')
            Live.push(state.job, 'roster')
        end
    end
    if isIdle then
        if state.onDuty then state.idle = state.idle + seconds end
        return
    end
    if state.onDuty then state.active = state.active + seconds end
    local rate = state.onDuty and 1 or Config.paycheck.offDutyRate
    local limit = Config.paycheck.intervalMinutes * 60
    Duty.setAccrual(state.job, state.id, math.min(limit, Duty.accrual(state.job, state.id) + seconds * rate))
end

function Duty.tickAll(seconds)
    local rolled = {}
    for src, state in pairs(states) do
        if state.day ~= today() then rolled[#rolled + 1] = state end
        tick(src, state, seconds)
    end
    if #rolled == 0 then return end
    save(rolled) -- credited to the day the shift started on, then the new day begins
    for _, state in ipairs(rolled) do state.day = today() end
end

function Duty.start()
    -- shifts left open by a crash end at their last recorded tick
    DB.query('UPDATE bossmenu_shifts SET clock_out = GREATEST(last_tick, clock_in) WHERE clock_out = 0')
    CreateThread(function()
        while true do
            Wait(Config.duty.tickSeconds * 1000)
            Duty.tickAll(Config.duty.tickSeconds)
            Duty.flush(Config.duty.flushMinutes * 60)
        end
    end)
end

function Bridge.hooks.dutyChanged(src, onDuty)
    if Main.ready then Duty.apply(src, onDuty == true) end
end

Security.register('duty:toggle', { wardrobe = true, limit = { 4, 10 } }, function(ctx)
    local onDuty = Duty.toggle(ctx.src)
    if onDuty == nil then return false, 'You have no shift to toggle here.' end
    return { onDuty = onDuty }
end)

exports('IsOnDuty', function(src) return Duty.isOnDuty(src) end)
