--[[
    NAYZEEE RADIO LIST · server core

    Event driven, no loops. pma-voice sets Player(src).state.radioChannel every
    time someone joins or leaves a channel; one state bag handler turns that
    into small diffs sent only to the people on that channel (and admins who
    monitor it). Talking indicators never touch the server: pma-voice already
    sends them to every channel member.

    CLIENT EVENTS SENT
      nzrl:c:sync  (key, data)     full channel: { key, freq, label, short, color, hidden, count, members, watch }
      nzrl:c:add   (key, member)   nzrl:c:del (key, id)    nzrl:c:upd (key, member)
      nzrl:c:count (key, n)        hidden channels only send the head count
      nzrl:c:meta  (key, meta)     label / short / color changed
      nzrl:c:clear (key)           you left (or may no longer see it)
      nzrl:c:talk  (key, id, on)   talking relay, admin monitors only

    member = { id, name, cs, job, tag, color, av, flag, flagColor }
]]

RL = {}

local Channels = {}   -- [key] = { ch, n, seq, members = { [src] = joinSeq } }
local PlayerKey = {}  -- [src] = key
local Info = {}       -- [src] = member (cached while on a channel)
local Seeing = {}     -- [src] = true when allowed to see the list
local Watch = {}      -- [key] = { [adminSrc] = true }
local Watching = {}   -- [adminSrc] = key
local Flags = {}      -- [src] = { text, color } set by other scripts
local CustomChan = {} -- [key] = label set with /channelname
local NameCache = {}  -- [src] = { identifier, name, cs }
local AvCache = {}    -- [src] = url | false (ServerConfig.GetAvatar runs once per channel join)
local Act = {}        -- [src] = { code, label, passenger } last activity (server/activity.lua)

RL.Channels, RL.PlayerKey, RL.Info, RL.Watch, RL.Watching = Channels, PlayerKey, Info, Watch, Watching
RL.Seeing, RL.Act = Seeing, Act

-- tiny event bus so features (locks, stats, webhook...) live in their own files
local hooks = {}
function RL.On(name, fn) hooks[name] = hooks[name] or {} table.insert(hooks[name], fn) end
function RL.Fire(name, ...)
    local list = hooks[name]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then print(('^1[nayzeee-radiolist] hook %s: %s^7'):format(name, err)) end
    end
end
-- join checks return false (+ handle the message) to keep a player out
function RL.CanEnter(src, key, ch)
    local list = hooks.enter
    if not list then return true end
    for i = 1, #list do
        local ok, allowed = pcall(list[i], src, key, ch)
        if ok and allowed == false then return false end
    end
    return true
end

local voice = Config.VoiceResource or 'pma-voice'

-- Where channel membership + talking come from:
--   'pma'      pma-voice (mm_radio, ac_radio, qb-radio, most radio scripts)
--   'nayzeee'  nayzeee-radio (its own voice routing; see integrations/nayzeee-radio)
local function detectSource()
    local want = Config.RadioSource or 'auto'
    if want ~= 'auto' then return want end
    local st = GetResourceState('nayzeee-radio')
    if st == 'started' or st == 'starting' then return 'nayzeee' end
    return 'pma'
end
RL.Source = detectSource()
function RL.DetectSource() RL.Source = detectSource() return RL.Source end
function RL.Voice() return exports[voice] end

-- ── persistence (resource KVP, no database needed) ─────────────────
local function kvpGet(k)
    local v = GetResourceKvpString(k)
    return v ~= '' and v or nil
end
local function kvpSet(k, v)
    if v then SetResourceKvp(k, v) else DeleteResourceKvp(k) end
end

-- Cached per character; not cached until the framework has loaded one,
-- so a multicharacter menu never pins the wrong id.
function RL.Ident(src)
    local c = NameCache[src]
    if c and c.identifier then return c.identifier end
    local id = Bridge.Identifier(src)
    if not id then
        for _, v in ipairs(GetPlayerIdentifiers(src)) do
            if v:sub(1, 8) == 'license:' then return v end
        end
        return 'src:' .. src
    end
    NameCache[src] = { identifier = id }
    return id
end

local function cache(src)
    RL.Ident(src)
    NameCache[src] = NameCache[src] or {}
    return NameCache[src]
end

function RL.GetCustomName(src)
    local c = cache(src)
    if c.name ~= nil then return c.name or nil end
    local name = Config.Names.persist and kvpGet('name:' .. RL.Ident(src)) or nil
    c.name = name or false
    return name
end

function RL.SetCustomName(src, name)
    cache(src).name = name or false
    if Config.Names.persist then kvpSet('name:' .. RL.Ident(src), name) end
end

function RL.GetCallsign(src)
    local c = cache(src)
    if c.cs ~= nil then return c.cs or nil end
    local cs = kvpGet('cs:' .. RL.Ident(src))
    c.cs = cs or false
    return cs
end

function RL.SetCallsign(src, cs)
    cache(src).cs = cs or false
    kvpSet('cs:' .. RL.Ident(src), cs)
end

-- ── rules ───────────────────────────────────────────────────────────
local function inGroups(list, name, grade)
    if not list or not name then return false end
    local min = list[name]
    if min == nil then return false end
    if min == true then return true end
    return (tonumber(grade) or 0) >= (tonumber(min) or 0)
end

function RL.JobAllowed(info, jobs, gangs, requireDuty)
    if not info then return false end
    if inGroups(jobs, info.job, info.grade) and (not requireDuty or info.duty) then return true end
    if inGroups(gangs, info.gang, info.gangGrade) then return true end
    return false
end

function RL.CanSee(src, fw)
    local a = Config.Access
    if a.mode ~= 'jobs' then return true end
    if Bridge.IsAdmin(src) then return true end
    return RL.JobAllowed(fw or Bridge.Info(src), a.jobs, a.gangs, a.requireDuty)
end

function RL.CanJoin(src, def, fw)
    if not Config.Restrict or not def or (not def.jobs and not def.gangs) then return true end
    if Config.Admin.bypassRestrictions and Bridge.IsAdmin(src) then return true end
    return RL.JobAllowed(fw or Bridge.Info(src), def.jobs, def.gangs, def.requireDuty)
end

function RL.UsesCallsign(fw)
    if not Config.Callsign.enabled or not fw or not fw.job then return false end
    if not Config.Callsign.jobs[fw.job] then return false end
    return not Config.Callsign.requireDuty or fw.duty
end

-- ── member info ─────────────────────────────────────────────────────
local function formatName(src, fw)
    local fivem = GetPlayerName(src) or ('Player ' .. src)
    local discord = RL.DiscordName and RL.DiscordName(src) or nil
    local fmt = Config.Names.format or '{first} {last}'
    if fmt:find('{discord}', 1, true) and discord then
        -- Discord name wins when the format asks for it, even without a character
    elseif not Config.Names.useRPName or not fw then
        return fivem
    end
    local first, last = fw and fw.first or '', fw and fw.last or ''
    if first == '' and last == '' and not (fmt:find('{discord}', 1, true) and discord) then return fivem end
    local tokens = {
        name = first .. ' ' .. last, first = first, last = last,
        initial = last:sub(1, 1), fivem = fivem, discord = discord or fivem,
    }
    -- function replacement: a '%' in a player's name can never break the pattern
    local out = fmt:gsub('{(%a+)}', function(k) return tokens[k] end)
    out = out:gsub('%s+', ' '):match('^%s*(.-)%s*$')
    return out ~= '' and out or fivem
end

function RL.BuildMember(src, fw)
    fw = fw or Bridge.Info(src)
    local usesCs = RL.UsesCallsign(fw)
    local cs = usesCs and (RL.GetCallsign(src) or (fw and fw.callsign)) or nil
    local custom = Config.Names.allowCustom and RL.GetCustomName(src) or nil
    if custom and Config.Names.lockOnDuty and usesCs and fw.duty then custom = nil end
    local jobDef = fw and fw.job and Config.Jobs[fw.job]
    local flag = Flags[src]
    local m = {
        id = src,
        name = custom or formatName(src, fw),
        cs = cs,
        job = fw and fw.job or nil,
        tag = jobDef and jobDef.tag or (fw and fw.jobLabel ~= 'Civilian' and fw.jobLabel ~= 'Unemployed' and fw.jobLabel) or nil,
        color = jobDef and jobDef.color or nil,
        flag = flag and flag.text or nil,
        flagColor = flag and flag.color or nil,
    }
    if m.job == 'unemployed' then m.tag = nil end
    if AvCache[src] == nil then
        local okAv, av = pcall(ServerConfig.GetAvatar, src, RL.Ident(src), m)
        AvCache[src] = okAv and type(av) == 'string' and av ~= '' and av or false
    end
    m.av = AvCache[src] or nil
    local d = RL.DiscordAvatar and RL.DiscordAvatar(src)
    if d then m.dav, m.dava = d.still, d.anim end
    local a = Act[src]
    if a then m.act, m.actx, m.actp, m.spd, m.sir = a.code, a.label, a.passenger, a.speed, a.siren end
    local t = RL.GetTag and RL.GetTag(src)
    if t then m.btag, m.bicon, m.bcolor = t.text, t.icon, t.color end
    return m
end

local function same(a, b)
    return a.name == b.name and a.cs == b.cs and a.tag == b.tag and a.color == b.color
        and a.av == b.av and a.flag == b.flag and a.flagColor == b.flagColor
        and a.dav == b.dav and a.dava == b.dava
        and a.btag == b.btag and a.bicon == b.bicon and a.bcolor == b.bcolor
end

-- ── channel meta ────────────────────────────────────────────────────
function RL.Meta(key)
    local c = Channels[key]
    local ch = c and c.ch or tonumber(key)
    local def = NZRL.Def(ch)
    local d = Config.DefaultChannel
    local label = CustomChan[key] or (def and def.label) or d.label
    return {
        key = key,
        freq = NZRL.Freq(ch),
        label = (label:gsub('{freq}', NZRL.Key(ch))),
        short = (CustomChan[key] and CustomChan[key]:upper()) or (def and def.short) or d.short,
        color = (def and def.color) or d.color,
        hidden = def and def.hideRoster == true or false,
        custom = CustomChan[key] ~= nil,
        configured = def ~= nil,
        lock = RL.LockMode and RL.LockMode(key) or nil,
        owner = c and c.owner or nil,
    }
end

-- What one viewer may see / do, sent to that viewer only:
-- theme (job / gang colours), speed (may share speed + siren), tagger (boss of job), job.
function RL.ViewerFor(src, fw)
    fw = fw or Bridge.Info(src)
    local T, A, G = Config.Themes, Config.Activities or {}, Config.Tags or {}
    local v = { job = fw and fw.job or nil }
    if T and T.enabled ~= false and fw then
        v.theme = (fw.job and T.jobs and T.jobs[fw.job]) or (fw.gang and T.gangs and T.gangs[fw.gang]) or nil
    end
    local sp = A.speed
    v.speed = sp and sp.enabled and (not sp.jobs or (fw and fw.job and sp.jobs[fw.job])) and true or false
    if G.enabled and fw and fw.job and fw.job ~= 'unemployed' then
        v.tagger = fw.boss == true or (not G.bossOnly and (tonumber(fw.grade) or 0) >= (tonumber(G.minGrade) or 99))
        v.presets = v.tagger and G.presets and G.presets[fw.job] or nil
    end
    v.admin = Bridge.IsAdmin(src)
    v.source = RL.Source
    return v
end
local Viewer = {} -- [src] = last viewer table sent
function RL.ViewerOf(src) return Viewer[src] end
local function viewerSig(v)
    return v and table.concat({ tostring(v.theme and v.theme.color), tostring(v.speed), tostring(v.tagger), tostring(v.job), tostring(v.admin) }, '|') or ''
end

-- ── delivery ────────────────────────────────────────────────────────
-- hidden channels: members get counts, admins get everything
local function emit(key, ev, payload, except)
    local c = Channels[key]
    local hidden = RL.Meta(key).hidden
    if c then
        for src in pairs(c.members) do
            if src ~= except and Seeing[src] then
                if hidden and (ev == 'nzrl:c:add' or ev == 'nzrl:c:del') then
                    TriggerClientEvent('nzrl:c:count', src, key, c.n)
                elseif not hidden or ev ~= 'nzrl:c:upd' or payload.id == src then
                    TriggerClientEvent(ev, src, key, payload)
                end
            end
        end
    end
    local w = Watch[key]
    if w then
        for src in pairs(w) do
            if src ~= except then TriggerClientEvent(ev, src, key, payload) end
        end
    end
end
RL.Emit = emit

local function sortedMembers(c)
    local arr = {}
    for src, seq in pairs(c.members) do arr[#arr + 1] = { src, seq } end
    table.sort(arr, function(a, b) return a[2] < b[2] end)
    for i = 1, #arr do arr[i] = Info[arr[i][1]] end
    return arr
end

function RL.Snapshot(key, forSrc, asWatcher)
    local c = Channels[key]
    if not c then return nil end
    local meta = RL.Meta(key)
    local members
    if meta.hidden and not asWatcher then
        members = { Info[forSrc] }
    else
        members = sortedMembers(c)
    end
    meta.count = c.n
    meta.members = members
    meta.watch = asWatcher or nil
    return meta
end

function RL.SendSync(src)
    local key = PlayerKey[src]
    if not key or not Seeing[src] then
        TriggerClientEvent('nzrl:c:clear', src, key or false)
        return
    end
    local snap = RL.Snapshot(key, src, false)
    Viewer[src] = RL.ViewerFor(src)
    snap.viewer = Viewer[src]
    snap.me = src
    TriggerClientEvent('nzrl:c:sync', src, key, snap)
end

-- ── join / leave ────────────────────────────────────────────────────
local function leave(src, silent)
    local key = PlayerKey[src]
    if not key then return end
    PlayerKey[src] = nil
    local c = Channels[key]
    if c and c.members[src] then
        c.members[src] = nil
        c.n = c.n - 1
        if c.n <= 0 then
            Channels[key] = nil
            if Config.ChannelNames.clearWhenEmpty then CustomChan[key] = nil end
        elseif c.owner == src then
            -- ownership passes to the member who has been here longest
            local best, bestSeq
            for m, seq in pairs(c.members) do if not bestSeq or seq < bestSeq then best, bestSeq = m, seq end end
            c.owner = best
        end
        emit(key, 'nzrl:c:del', src)
        if Channels[key] then RL.PushMeta(key) end
        RL.Fire('left', src, key, Channels[key] == nil)
    end
    Info[src], AvCache[src] = nil, nil
    if not silent then TriggerClientEvent('nzrl:c:clear', src, key) end
    NZRL.Debug(('%s left %s'):format(src, key))
end

local function join(src, ch)
    local key = NZRL.Key(ch)
    local fw = Bridge.Info(src)
    local def = NZRL.Def(ch)
    if not RL.CanJoin(src, def, fw) then
        TriggerClientEvent('nzrl:c:notify', src, L('restricted', RL.Meta(key).label), 'error')
        SetTimeout(0, function() pcall(function() RL.Voice():setPlayerRadio(src, 0) end) end)
        return
    end
    local c = Channels[key]
    if not c then
        c = { ch = tonumber(ch), n = 0, seq = 0, members = {}, owner = src }
        Channels[key] = c
    end
    c.seq = c.seq + 1
    c.members[src] = c.seq
    c.n = c.n + 1
    PlayerKey[src] = key
    Info[src] = RL.BuildMember(src, fw)
    Seeing[src] = RL.CanSee(src, fw)
    emit(key, 'nzrl:c:add', Info[src], src)
    RL.SendSync(src)
    RL.Fire('joined', src, key)
    NZRL.Debug(('%s joined %s (%d)'):format(src, key, c.n))
end

function RL.SetChannel(src, ch)
    src = tonumber(src)
    if not src or src <= 0 then return end
    ch = tonumber(ch) or 0
    local newKey = ch > 0 and NZRL.Key(ch) or nil
    local oldKey = PlayerKey[src]
    if oldKey == newKey then return end
    -- locked channel: stay where you were (pma-voice is moved back, no leave / join noise)
    if newKey and not RL.CanEnter(src, newKey, ch) then
        local back = oldKey and Channels[oldKey] and Channels[oldKey].ch or 0
        SetTimeout(0, function() pcall(function() RL.Voice():setPlayerRadio(src, back) end) end)
        return
    end
    if oldKey then leave(src, newKey ~= nil) end
    if newKey then join(src, ch) end
    if oldKey and not newKey then RL.Fire('radiooff', src, oldKey) end
end

-- Recompute one player's row (job, duty, callsign, name...) and push it if it changed.
function RL.Refresh(src)
    src = tonumber(src)
    local key = src and PlayerKey[src]
    if not key then return end
    local fw = Bridge.Info(src)
    if not RL.CanJoin(src, NZRL.Def(Channels[key].ch), fw) then
        TriggerClientEvent('nzrl:c:notify', src, L('restricted', RL.Meta(key).label), 'error')
        pcall(function() RL.Voice():setPlayerRadio(src, 0) end)
        return
    end
    local seeing = RL.CanSee(src, fw)
    local m = RL.BuildMember(src, fw)
    local old = Info[src]
    if not old or not same(old, m) then
        Info[src] = m
        emit(key, 'nzrl:c:upd', m)
    end
    if seeing ~= (Seeing[src] == true) then
        Seeing[src] = seeing
        RL.SendSync(src)
    else
        local v = RL.ViewerFor(src, fw)
        if viewerSig(v) ~= viewerSig(Viewer[src]) then
            Viewer[src] = v
            TriggerClientEvent('nzrl:c:viewer', src, v)
        end
    end
end

-- Re-send every channel's meta (after a rename).
function RL.PushMeta(key)
    local meta = RL.Meta(key)
    emit(key, 'nzrl:c:meta', meta)
end

function RL.SetChannelName(key, label)
    CustomChan[key] = label
    if Channels[key] then RL.PushMeta(key) end
end

-- ── pma-voice hook ──────────────────────────────────────────────────
AddStateBagChangeHandler('radioChannel', nil, function(bagName, _, value)
    if RL.Source ~= 'pma' then return end
    local src = GetPlayerFromStateBagName(bagName)
    if not src or src == 0 then return end
    RL.SetChannel(src, value)
end)

-- Clients ask for a fresh copy after pma-voice tells them they joined or
-- left, in case a state bag update was missed. Rate limited.
local lastResync = {}
RegisterNetEvent('nzrl:s:resync', function()
    local src = source
    local now = GetGameTimer()
    if (lastResync[src] or 0) > now then return end
    lastResync[src] = now + 2000
    local ch = RL.CurrentChannel and RL.CurrentChannel(src) or tonumber(Player(src).state.radioChannel) or 0
    local key = ch > 0 and NZRL.Key(ch) or nil
    if PlayerKey[src] ~= key then
        RL.SetChannel(src, ch)
    else
        if key then Info[src] = RL.BuildMember(src) end
        RL.SendSync(src)
    end
end)

-- Talking: stats / history hooks, and a relay for admins who monitor a
-- channel they are not on.
RegisterNetEvent('pma-voice:setTalkingOnRadio', function(talking)
    local src = source
    local key = PlayerKey[src]
    if not key then return end
    RL.Fire('talk', src, key, talking == true)
    if not Watch[key] then return end
    for admin in pairs(Watch[key]) do
        if admin ~= src then TriggerClientEvent('nzrl:c:talk', admin, key, src, talking == true) end
    end
end)

Bridge.OnChanged(function(src)
    if PlayerKey[src] then RL.Refresh(src) end
end)

Bridge.OnUnloaded(function(src)
    leave(src, false)
    NameCache[src] = nil
end)

AddEventHandler('playerDropped', function()
    local src = source
    leave(src, true)
    if Watching[src] then RL.Unwatch(src) end
    NameCache[src], Seeing[src], Flags[src], lastResync[src], Act[src], Viewer[src] = nil, nil, nil, nil, nil, nil
end)

-- ── admin watch ─────────────────────────────────────────────────────
function RL.Unwatch(src)
    local key = Watching[src]
    if not key then return end
    Watching[src] = nil
    if Watch[key] then
        Watch[key][src] = nil
        if not next(Watch[key]) then Watch[key] = nil end
    end
    TriggerClientEvent('nzrl:c:clear', src, key, true)
end

function RL.WatchChannel(src, key)
    RL.Unwatch(src)
    if not key then return end
    Watching[src] = key
    Watch[key] = Watch[key] or {}
    Watch[key][src] = true
    local snap = RL.Snapshot(key, src, true) or { key = key, count = 0, members = {} }
    snap.watch = true
    TriggerClientEvent('nzrl:c:sync', src, key, snap)
end

-- ── start up: pick up everyone already on a channel ─────────────────
CreateThread(function()
    Wait(1000)
    RL.DetectSource()
    print(('^5[nayzeee-radiolist]^7 radio source: ^2%s^7'):format(RL.Source))
    for _, s in ipairs(GetPlayers()) do
        local src = tonumber(s)
        local ch = (RL.CurrentChannel and RL.CurrentChannel(src)) or tonumber(Player(src).state.radioChannel) or 0
        if ch > 0 then RL.SetChannel(src, ch) end
    end
    if RL.Source == 'pma' and GetResourceState(voice) ~= 'started' then
        print(('^1[nayzeee-radiolist] %s is not started. Set Config.VoiceResource or start it before this resource.^7'):format(voice))
    end

    -- block restricted whole-number channels before anyone joins them
    if Config.Restrict then
        for _, d in ipairs(Config.Channels) do
            if d.channel and (d.jobs or d.gangs) then
                pcall(function()
                    RL.Voice():addChannelCheck(d.channel, function(src) return RL.CanJoin(src, d) end)
                end)
            end
        end
    end
end)

-- ── exports ─────────────────────────────────────────────────────────
exports('GetChannelMembers', function(ch)
    local key = NZRL.Key(ch)
    local c = key and Channels[key]
    return c and sortedMembers(c) or {}
end)

exports('GetPlayerChannel', function(src)
    local key = PlayerKey[tonumber(src)]
    return key and Channels[key] and Channels[key].ch or nil
end)

exports('GetChannels', function()
    local out = {}
    for key, c in pairs(Channels) do out[#out + 1] = { key = key, channel = c.ch, count = c.n, label = RL.Meta(key).label } end
    return out
end)

exports('SetChannelName', function(ch, label)
    local key = NZRL.Key(ch)
    if not key then return false end
    RL.SetChannelName(key, label and NZRL.Clean(label, Config.ChannelNames.maxLength) or nil)
    return true
end)

exports('SetPlayerRadioName', function(src, name)
    src = tonumber(src)
    RL.SetCustomName(src, name and NZRL.Clean(name, Config.Names.maxLength) or nil)
    RL.Refresh(src)
end)

exports('SetPlayerCallsign', function(src, cs)
    src = tonumber(src)
    RL.SetCallsign(src, cs and NZRL.Clean(cs, Config.Callsign.maxLength) or nil)
    RL.Refresh(src)
end)

-- A small chip next to a name, e.g. exports['nayzeee-radiolist']:SetPlayerFlag(src, 'DOWN', '#e5484d')
exports('SetPlayerFlag', function(src, text, color)
    src = tonumber(src)
    if not src then return end
    Flags[src] = text and { text = tostring(text):sub(1, 12), color = color } or nil
    RL.Refresh(src)
end)

exports('RefreshPlayer', function(src) RL.Refresh(src) end)

