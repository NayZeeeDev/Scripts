--[[
    ███╗   ██╗ █████╗ ██╗   ██╗███████╗███████╗███████╗███████╗
    ████╗  ██║██╔══██╗╚██╗ ██╔╝╚══███╔╝██╔════╝██╔════╝██╔════╝
    ██╔██╗ ██║███████║ ╚████╔╝   ███╔╝ █████╗  █████╗  █████╗
    ██║╚██╗██║██╔══██║  ╚██╔╝   ███╔╝  ██╔══╝  ██╔══╝  ██╔══╝
    ██║ ╚████║██║  ██║   ██║   ███████╗███████╗███████╗███████╗
    ╚═╝  ╚═══╝╚═╝  ╚═╝   ╚═╝   ╚══════╝╚══════╝╚══════╝╚══════╝
    NAYZEEE RADIO LIST · config (shared)

    Everything a server owner normally changes lives in this file.
    Server-only hooks (notifications, avatars) are in config_server.lua.
]]

Config = {}

Config.Locale = 'en'
Config.Debug = false

-- 'auto' finds qbx_core, qb-core or es_extended by itself. Force one with
-- 'qbox' | 'qb' | 'esx' | 'standalone'.
Config.Framework = 'auto'

-- The resource name of your pma-voice (change it if you renamed the folder).
Config.VoiceResource = 'pma-voice'

-- Where the list reads channels and talking from:
--   'auto'     nayzeee-radio when it runs, otherwise pma-voice
--   'pma'      pma-voice: mm_radio, ac_radio, nn_radio, plt_radio (Pluto Radio 3D), qb-radio...
--   'nayzeee'  nayzeee-radio (copy integrations/nayzeee-radio/radiolist_bridge.lua into
--              nayzeee-radio/bridge/server/ once)
Config.RadioSource = 'auto'

-- Which radio script puts players back on their channel (Config.Persist):
-- 'auto' | 'mm_radio' | 'pma' (ac_radio, nn_radio, plt_radio and others use pma-voice directly)
Config.RadioScript = 'auto'

-- ═══════════════════════════════════════════════════════════════════
-- Persistent radio: after a disconnect, a server restart (txAdmin
-- schedules too) or a pma-voice restart, players are put back on their
-- last channel once their character loads. Leaving the radio on purpose
-- clears it. nayzeee-radio remembers frequencies itself.
-- ═══════════════════════════════════════════════════════════════════
Config.Persist = {
    enabled = true,
    maxAgeHours = 12,        -- older saves are ignored
    requireItem = true,      -- must still carry one of these items
    items = { 'radio', 'radio_pro', 'radio_military', 'radio_fieldpro' },
    delay = 4000,            -- ms after the character loads
    notify = true,
}

-- ═══════════════════════════════════════════════════════════════════
-- UI defaults. Players can change most of these for themselves in
-- /radiolist (saved on their PC) unless Config.UI.allowPlayerSettings
-- is false.
-- ═══════════════════════════════════════════════════════════════════
Config.UI = {
    allowPlayerSettings = true,

    layout = 'bar',          -- 'bar'  = channel bar at the top middle (speaker slides left)
                             -- 'list' = roster on the right edge
                             -- 'both' = both at once
    barStyle = 'full',       -- channel bar design: 'full' (speaker + header + strip) | 'slim' (one line) | 'dock' (portraits only)
    listStyle = 'roster',    -- list design: 'roster' | 'overlay' (Discord-overlay style) | 'compact' (one line each) | 'cards'
    talkStyle = 'wave',      -- talking indicator: 'wave' (clean voice bars) | 'noise' (glitch trail) | 'ring' (portrait ring only)
    ringColor = 'accent',    -- speaking ring: 'accent' (channel / theme colour) | 'green' (Discord green) | 'custom' (ringCustom)
    skin = 'clear',          -- 'clear' = fully transparent, text and portraits float over the game
                             -- 'glass' = soft see-through fade behind the text
                             -- 'solid' = dark NAYZEEE card
    avatarShape = 'circle',  -- 'circle' | 'square' | 'octagon' | 'hexagon' | 'chamfer' (NAYZEEE cut corner)
    avatarSource = 'auto',   -- 'auto' (Discord > custom > ped headshot > initials) | 'discord' | 'headshot' | 'initials'
    animatedAvatars = true,  -- play animated Discord GIFs (false = still frame)
    scale = 1.0,             -- bar size 0.6 - 1.6
    listScale = 1.0,         -- list size 0.6 - 1.6
    opacity = 1.0,           -- 0.4 - 1.0
    shape = 'cut',           -- NAYZEEE corner family for the glass / solid cards: cut, twin, mirror, bevel, crest, flip, step, blade, notch, round
    snap = true,             -- edit mode snaps to screen edges and centre lines

    barTiles = 9,            -- portraits shown in the bar strip before "+N"
    listRows = 12,           -- rows shown in the list before "+N more"

    showServerId = true,     -- #12 next to names
    showCallsign = true,     -- 1-ADAM-12 chip
    showJob = true,          -- LSPD / EMS tag
    talkersFirst = true,     -- talkers slide to the front (bar) / top (list)
    leetHeader = true,       -- "LSPD CH4NNEL" style header
    glitch = true,           -- scramble + glitch when the speaker changes
    feed = true,             -- "WRENCH JOINED" lines under the bar
    sounds = true,           -- soft blips on join / leave (talking clicks stay pma-voice's)
    volume = 0.35,

    autoHide = false,        -- only show the bar while someone talks ...
    autoHideLinger = 6,      -- ... and for this many seconds after

    hideInPauseMenu = true,
    hideWhenHudHidden = true, -- hides while another script hides the HUD (cutscenes, phone camera...)

    headshots = true,        -- real ped portraits for players near you, monograms for the rest
    maxHeadshots = 16,       -- GTA has a limited number of headshot slots, keep this sane

    showActivity = true,     -- driving / swimming / eating... badge on every portrait
    activityLabels = true,   -- "DRIVING · Sultan" text next to the badge in the list and the bar
    showShots = true,        -- gun callout with recoil + muzzle flash when someone fires
    shotFeed = false,        -- also write "WRENCH FIRING CARBINE RIFLE" lines in the feed
    weaponStyle = 'image',   -- 'image' (inventory render, falls back to silhouette) | 'silhouette'

    -- ── personal look (players change these in /radiolist → Customize) ──
    accentColor = '',        -- '' = channel / job colour, or '#rrggbb'
    textColor = '',          -- '' = white
    ringCustom = '#23d18b',  -- speaking ring when ringColor = 'custom'
    bgColor = '',            -- '' = black glass, or '#rrggbb' for the glass / solid / cards backgrounds
    bgOpacity = 1.0,         -- 0 - 1.5 (multiplies the background opacity)
    fontScale = 1.0,         -- 0.8 - 1.4
    portraitScale = 1.0,     -- 0.7 - 1.5 (strip and list portraits)
    listWidth = 300,         -- 220 - 420 px
    nameFont = 'lexend',     -- 'lexend' | 'mono' | 'pixel'
    nameMode = 'full',       -- 'full' | 'first' | 'initials' | 'callsign' (callsign when they have one)
    namesUpper = false,
    nameMax = 22,            -- longer names are cut with …
    sortMode = 'join',       -- 'join' | 'name' | 'callsign' | 'distance' (talkers still go first)
    selfMode = 'first',      -- 'first' | 'order' | 'hide'
    showHeader = true, showFreq = true, showTimer = true, showHint = true, showMeta = true, showCount = true,
    motion = 'full',         -- 'full' | 'reduced' | 'off'
    shadow = 1.0,            -- 0 - 1.5 text shadow strength (clear skin)
    soundPack = 'soft',      -- 'soft' | 'radio' | 'hacker' | 'off'
    alertVolume = 0.6,       -- panic alarm / ping

    showDistance = true,     -- distance + direction arrow to every member (Config.Distance)
    showTags = true,         -- boss-given tags (K9, AIR-1, SUPERVISOR...)
    jobTheme = true,         -- colour the list with your job / gang theme (Config.Themes)
    history = true,          -- recent transmissions in the tap-key dropdown
}

-- ═══════════════════════════════════════════════════════════════════
-- Portraits
-- Discord avatars (animated GIFs too) need a bot token in server.cfg:
--   set nzrl_discord_token "YOUR_BOT_TOKEN"
-- The bot does not need to be in any server; it only reads public avatars.
-- ═══════════════════════════════════════════════════════════════════
Config.Avatars = {
    discord = true,
    discordSize = 128,       -- 64 | 128 | 256
    cacheHours = 6,          -- how long an avatar is reused before asking Discord again
}

-- ═══════════════════════════════════════════════════════════════════
-- Activities: every member shares what they are doing with their channel.
-- Each client watches only itself and sends changes (never every frame);
-- the server relays them to that channel only. Turn groups off here, or
-- per channel with activities = false in Config.Channels.
-- ═══════════════════════════════════════════════════════════════════
Config.Activities = {
    enabled = true,
    movement = true,   -- standing, walking, running, sprinting, sneaking, swimming, diving, climbing, falling, parachuting, AFK
    vehicles = true,   -- car, emergency vehicle, truck, motorcycle, bicycle, boat, helicopter, plane, train (+ vehicle name)
    combat = true,     -- aiming, reloading, melee, in cover
    shooting = true,   -- gun callout with the weapon image and shot count
    needs = true,      -- eating, drinking, smoking, on the phone
    status = true,     -- down (dead / last stand), cuffed
    vehicleNames = true,
    afkMinutes = 5,    -- standing still this long shows AFK (0 = off)
    -- speed and siren on vehicle badges ("CODE 3 · 84 MPH"). jobs = nil lets everyone share it.
    speed = { enabled = true, unit = 'mph', -- 'mph' | 'kmh'
              jobs = { police = true, sheriff = true, ambulance = true, fire = true } },
    sampleMs = 400,    -- how often a client checks itself (armed players check ammo every 120 ms)
}

-- Weapon pictures for the gun callout. 'auto' uses your inventory's images
-- when it has them (ox_inventory, qb / ps / lj / qs-inventory), otherwise the
-- built-in NAYZEEE silhouettes. Or set a template: {NAME} = WEAPON_PISTOL,
-- {name} = weapon_pistol. Example: 'nui://ox_inventory/web/images/{NAME}.png'
Config.WeaponImages = 'auto'

-- Add-on weapons: { 'WEAPON_GLOCK17', 'Glock 17', 'pistol' }
-- class: pistol, smg, rifle, shotgun, sniper, mg, heavy, throw, melee, misc
Config.CustomWeapons = {
}

-- Hold the key to hide / show the list, tap it to expand the full roster
-- under the bar. Players can rebind every key in Settings > Key Bindings > FiveM.
Config.Keys = {
    peek = 'HOME',
    holdMs = 450,
    ping = '',               -- e.g. 'Z'   (empty = unbound, players pick their own)
    panic = '',              -- e.g. 'F9'
}

-- ═══════════════════════════════════════════════════════════════════
-- Distance + direction to each member. The server sends rounded positions
-- of a channel's members to that channel every rateMs (only to players
-- with the setting on); your client turns them into "320m" and an arrow.
-- ═══════════════════════════════════════════════════════════════════
Config.Distance = {
    enabled = true,
    rateMs = 2500,
    unit = 'm',              -- 'm' | 'ft'
}

Config.Ping = {
    enabled = true,
    cooldown = 5,            -- seconds
    blipSeconds = 30,
    range = 600.0,           -- how far the ping ray goes (you ping where you look)
}

Config.Panic = {
    enabled = true,
    jobs = { police = true, sheriff = true, ambulance = true, fire = true }, -- false = everyone may panic
    requireDuty = true,
    cooldown = 30,
    seconds = 60,            -- how long the alert and blip stay up
    -- also alert these jobs (on duty) on ANY channel, e.g. a civilian panic reaches police
    notifyJobs = { police = true, sheriff = true },
}

-- ═══════════════════════════════════════════════════════════════════
-- Locked channels: the owner (first person on the channel, or the longest
-- there after they leave) or an admin can lock it. 'approve' sends join
-- requests to the owner; 'password' asks for /radiopass. Locks clear when
-- the channel empties. Channels with lockable = false in Config.Channels
-- can never be locked.
-- ═══════════════════════════════════════════════════════════════════
Config.Locks = {
    enabled = true,
    requestSeconds = 60,     -- join requests expire after this
    maxPassword = 24,
}

-- ═══════════════════════════════════════════════════════════════════
-- Tags: bosses give their staff a tag with an icon (saved per character).
-- Icons: star, shield, dog, heli, cross, fire, car, moto, boat, eye, bolt, crown, wrench, badge
-- ═══════════════════════════════════════════════════════════════════
Config.Tags = {
    enabled = true,
    bossOnly = true,         -- true: only framework boss grades (QB isboss / ESX 'boss') may tag
    minGrade = 3,            -- bossOnly = false: bosses OR anyone at / above this grade may tag their own job
    maxLength = 12,
    presets = {              -- quick picks in the panel, per job
        police = { { 'K9', 'dog' }, { 'AIR-1', 'heli' }, { 'SUPERVISOR', 'star' }, { 'SWAT', 'shield' }, { 'TRAFFIC', 'moto' }, { 'DETECTIVE', 'eye' } },
        sheriff = { { 'K9', 'dog' }, { 'AIR-2', 'heli' }, { 'SGT', 'star' }, { 'SRT', 'shield' } },
        ambulance = { { 'MEDIC', 'cross' }, { 'SUPERVISOR', 'star' }, { 'AIR MED', 'heli' }, { 'TRAINEE', 'badge' } },
        fire = { { 'ENGINE', 'fire' }, { 'RESCUE', 'cross' }, { 'CHIEF', 'crown' } },
        mechanic = { { 'TOW', 'wrench' }, { 'LEAD', 'star' } },
    },
}

-- ═══════════════════════════════════════════════════════════════════
-- Job / gang themes: your own job colours the list when you are on a
-- channel without its own colour (open channels). Players can turn it off.
-- ═══════════════════════════════════════════════════════════════════
Config.Themes = {
    enabled = true,
    jobs = {
        police    = { color = '#3b82f6', label = 'LSPD' },
        sheriff   = { color = '#c8a15a', label = 'BCSO' },
        ambulance = { color = '#e5484d', label = 'EMS' },
        fire      = { color = '#f97316', label = 'LSFD' },
        mechanic  = { color = '#e5a50a', label = 'MECH' },
    },
    gangs = {
        ballas    = { color = '#a855f7', label = 'BALLAS' },
        families  = { color = '#22c55e', label = 'FAMILIES' },
        vagos     = { color = '#eab308', label = 'VAGOS' },
    },
}

-- Talk statistics for the admin monitor (talk time, transmissions per player)
Config.Stats = { enabled = true }

Config.Commands = {
    settings = 'radiolist',          -- /radiolist          open settings  (/radiolist edit | hide | show | toggle)
    name = 'radioname',              -- /radioname [name]   your name on the list (empty = reset)
    callsign = 'callsign',           -- /callsign [cs]      your callsign (empty = reset)
    channelName = 'channelname',     -- /channelname [name] rename the channel you are in (empty = reset)
    admin = 'radiolistadmin',        -- /radiolistadmin     monitor every channel
    ping = 'radioping',              -- /radioping          mark where you look for your channel
    panic = 'radiopanic',            -- /radiopanic         panic alert (again to cancel)
    lock = 'channellock',            -- /channellock [off | approve | password <pw>]   owner / admin
    pass = 'radiopass',              -- /radiopass <channel> <password>
    knock = 'radioknock',            -- /radioknock <channel>   ask to join a locked channel
    accept = 'radioaccept',          -- /radioaccept <id>       owner lets a player in
    deny = 'radiodeny',              -- /radiodeny <id>
    tag = 'radiotag',                -- /radiotag <id> [tag] [icon]   bosses tag their staff (empty clears)
}

-- ═══════════════════════════════════════════════════════════════════
-- Who may see the list at all
-- ═══════════════════════════════════════════════════════════════════
Config.Access = {
    mode = 'all',            -- 'all' | 'jobs'
    jobs = {                 -- mode 'jobs': job name = minimum grade
        police = 0,
        sheriff = 0,
        ambulance = 0,
    },
    gangs = {},              -- QB / Qbox gangs that may see it, e.g. { ballas = 0 }
    requireDuty = true,      -- jobs must be on duty
}

-- ═══════════════════════════════════════════════════════════════════
-- Names on the list
-- ═══════════════════════════════════════════════════════════════════
Config.Names = {
    useRPName = true,        -- character name from the framework (FiveM name when false / standalone)
    -- tokens: {name} {first} {last} {initial} (first letter of the last name) {fivem}
    --         {discord} (Discord display name, needs the bot token, see Config.Avatars)
    format = '{first} {last}',

    allowCustom = true,      -- /radioname
    persist = true,          -- keep custom names after reconnecting (per character)
    minLength = 2,
    maxLength = 24,
    cooldown = 10,           -- seconds between changes
    lockOnDuty = true,       -- callsign jobs on duty cannot use a custom name
    blacklist = { 'admin', 'staff', 'owner', 'moderator', 'developer', 'support' },
}

Config.Callsign = {
    enabled = true,
    jobs = { police = true, sheriff = true, ambulance = true, fire = true },
    requireDuty = false,
    maxLength = 10,
    useFrameworkMeta = true,  -- QB / Qbox: read PlayerData.metadata.callsign
    writeFrameworkMeta = true,-- QB / Qbox: /callsign also writes it there (so MDTs etc. see it)
}

-- Job tags and colours (any job not listed shows its framework label in white)
Config.Jobs = {
    police    = { tag = 'LSPD',  color = '#3b82f6' },
    sheriff   = { tag = 'BCSO',  color = '#c8a15a' },
    ambulance = { tag = 'EMS',   color = '#e5484d' },
    fire      = { tag = 'LSFD',  color = '#f97316' },
    mechanic  = { tag = 'MECH',  color = '#e5a50a' },
}

-- ═══════════════════════════════════════════════════════════════════
-- Channels
--   channel = 1          matches 1, and every 1.xx when floor ~= false
--   range   = { 3, 5.99 } matches 3.00 - 5.99
--   exact entries win over floor / range entries.
--
--   label        full name, shown in the list and the admin monitor
--   short        header word in the bar ("{short} CHANNEL")
--   color        accent for this channel (default NAYZEEE teal)
--   hideRoster   members only see the head count, talkers show as ENCRYPTED (no activities either)
--   activities   false = nobody's activity / shots are shared on this channel
--   lockName     players cannot rename it with /channelname
--   jobs / gangs / requireDuty   who may join (only when Config.Restrict is true)
-- ═══════════════════════════════════════════════════════════════════
Config.Channels = {
    { channel = 1, label = 'LSPD Dispatch', short = 'LSPD',  color = '#3b82f6', lockName = true, jobs = { police = 0, sheriff = 0 }, requireDuty = true },
    { channel = 2, label = 'LSPD Tactical', short = 'TAC',   color = '#3b82f6', lockName = true, jobs = { police = 0 }, requireDuty = true },
    { channel = 3, label = 'EMS Dispatch',  short = 'EMS',   color = '#e5484d', lockName = true, jobs = { ambulance = 0 }, requireDuty = true },
    { channel = 4, label = 'Joint Ops',     short = 'JOINT', color = '#a78bfa', lockName = true, jobs = { police = 0, sheriff = 0, ambulance = 0 } },
    { range = { 5, 9.99 }, label = 'Emergency Reserved', short = 'GOV', color = '#94a3b8', lockName = true, jobs = { police = 0, sheriff = 0, ambulance = 0 } },
    { channel = 0.5, label = 'Staff', short = 'STAFF', color = '#08afa2', lockName = true, hideRoster = false, activities = false },
}

-- Channels with no entry above
Config.DefaultChannel = {
    short = 'OPEN',
    label = 'Channel {freq}',
    color = '#08afa2',
}
Config.FreqSuffix = ' MHz'   -- '' to show the plain pma-voice number
Config.FreqDecimals = 2

-- Kick players out of channels they are not allowed in (jobs / gangs above).
-- Leave false when your radio script already restricts channels.
Config.Restrict = false

Config.ChannelNames = {
    allowPlayers = true,     -- /channelname for everyone on the channel
    clearWhenEmpty = true,   -- custom names reset when the last member leaves
    maxLength = 24,
    cooldown = 15,
}

-- ═══════════════════════════════════════════════════════════════════
-- Admin monitor (/radiolistadmin)
-- An ace OR one of the framework groups is enough.
--   add_ace group.admin nayzeee.radiolist.admin allow
-- ═══════════════════════════════════════════════════════════════════
Config.Admin = {
    enabled = true,
    aces = { 'nayzeee.radiolist.admin' },
    groups = { 'admin', 'superadmin', 'god' },   -- ESX groups / QB permissions
    bypassRestrictions = true,                   -- admins may join restricted channels
}

-- Notifications: 'nui' (the radio list's own design, top centre) | 'auto' (ox_lib → framework → GTA feed)
-- | 'ox' | 'esx' | 'qb' | 'gta' | 'custom'. For 'custom' edit Bridge.Notify in bridge/client.lua.
Config.Notify = 'nui'
