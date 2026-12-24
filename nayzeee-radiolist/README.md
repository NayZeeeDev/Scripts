```
███╗   ██╗ █████╗ ██╗   ██╗███████╗███████╗███████╗███████╗
████╗  ██║██╔══██╗╚██╗ ██╔╝╚══███╔╝██╔════╝██╔════╝██╔════╝
██╔██╗ ██║███████║ ╚████╔╝   ███╔╝ █████╗  █████╗  █████╗
██║╚██╗██║██╔══██║  ╚██╔╝   ███╔╝  ██╔══╝  ██╔══╝  ██╔══╝
██║ ╚████║██║  ██║   ██║   ███████╗███████╗███████╗███████╗
╚═╝  ╚═══╝╚═╝  ╚═╝   ╚═╝   ╚══════╝╚══════╝╚══════╝╚══════╝
```

# NAYZEEE Radio List

**Version 1.5.0** · **Free** · Support: [discord.gg/nayzeeedev](https://discord.gg/nayzeeedev)

See who is on your radio channel and who is talking. The channel bar sits at the top middle of
the screen: the speaker's portrait on the left, a pixel channel header, the speaker's name with a
signal-noise trail, and a row of portraits on the right. Whoever keys up slides to the front of
the row. When several people talk at once they all slide over, in the order they started.

![NAYZEEE Radio List](preview.jpg)

**New in 1.5:** the whole UI follows the NAYZEEE UI template:
- **Scaling:** one scaling unit, so it is pixel-identical at 1080p and scales cleanly to 720p and 4K.
- **Type and icons:** Lexend everywhere, Font Awesome 6 solid icons bundled locally.
- **Colour:** teal as the one accent; red only for Close and destructive actions.
- **Settings window:** pause-menu style, with a sidebar, a key-hint bar and Ctrl+S / Ctrl+E shortcuts.
- **Notifications:** one design for every notification, in a single stack with panic alerts and join requests.
- **Preview:** a browser preview through `html/js/mock.js`.

**New in 1.4:** a rebuilt **settings window** in the NAYZEEE UI design system: sidebar tabs,
option rows with descriptions, style cards with **live previews**, pill segmented controls, round
colour swatches, chips, a Save button with an unsaved-changes dot, and a "save your changes?"
prompt on close.

**New in 1.3:** **persistent radio** (you're put back on your channel after a disconnect or a
server / pma-voice restart), **full player customization** (colours, sizes, fonts, name style,
sorting, what to show, animations, sound packs, quick positions, 3 saved profiles, shareable look
codes), **radio script integrations** (mm_radio, ac_radio, nn_radio, Pluto Radio 3D, nayzeee-radio),
and a clean UI with no watermark.

**New in 1.2:** a cleaner, lighter talking indicator, **7 designs** (bar: Full / Slim / Dock, list:
Roster / Overlay / Compact / Cards), a Discord-overlay look, **distance + direction** to every
member, **ping** and a **panic button**, **speaking history** and talk-time stats for admins,
**locked channels** with join requests or passwords, **boss tags** (K9, AIR-1, SUPERVISOR...),
**speed and siren** for PD / EMS vehicles, **hide / mute** players on your own list, **job themes** and
**Discord webhook logs**.

**New in 1.1:** a see-through design (no background at all by default), **Discord profile pictures
including animated GIFs**, round / square / octagon / hexagon portraits picked by each player, an
**editor** to drag and resize the list anywhere on screen, a **gun callout** with the weapon picture,
recoil and muzzle flash when someone fires, and **live activity badges** (driving, flying, swimming,
eating, drinking, running, on the phone, down and 25 more).

- **ESX · QBCore · Qbox · Standalone**, detected automatically.
- **Built on pma-voice.** No radio script change needed.
- **0.00 ms idle.** Nothing runs every frame. See [Performance](#performance).

---

## Features

### The channel bar (top middle)
- **Speaker portrait** with live equaliser bars, a glitch swap and a name that "decodes" in
  when the speaker changes.
- **Portrait strip.** Talkers slide to the front (several at once if they overlap), you come
  next, then everyone else in join order. Overflow shows as `+N`.
- **Pixel header** in the NAYZEEE style: `LSPD CH4NNEL`, `D3DSEC CH4NNEL` (the leet look can
  be turned off), the frequency, and a red `MONITOR` tag when an admin is watching a channel.
- **Meta line**: callsign, job tag, server id, a `+2 ON AIR` chip when people talk over each
  other, and a talk timer. After a transmission it shows `LAST TX · 4s ago`, then
  `STANDING BY · 5 ON CHANNEL`.
- **Join / leave feed** under the bar, plus optional soft blips (made in the browser, no sound
  files).
- **Hold / tap key** (default `HOME`): hold to hide or show the list, tap to drop down the full
  roster.

### Works with your radio script
| Radio script | How the list follows it | Back on the channel after a restart |
|---|---|---|
| **mm_radio** | pma-voice | through `exports.mm_radio:JoinRadio`, so its screen stays in sync |
| **ac_radio** | pma-voice | pma-voice (ac_radio reads pma-voice's channel) |
| **nn_radio** (NANO Scripts) | pma-voice (your TX channel; nn_radio's F2 roster can stay on) | pma-voice |
| **Pluto Radio 3D** (`plt_radio`) | pma-voice | pma-voice |
| **nayzeee-radio** | its own voice routing, through the bridge file below | nayzeee-radio remembers its own frequencies |
| qb-radio, any other pma-voice radio | pma-voice | pma-voice |

**nayzeee-radio:** copy `integrations/nayzeee-radio/radiolist_bridge.lua` to
`nayzeee-radio/bridge/server/` and restart it. nayzeee-radio already loads that folder and keeps it
open, so nothing else changes. The list then shows your **TX slot** channel and lights up whoever
transmits. (`Config.RadioSource = 'auto'` picks nayzeee-radio by itself when it runs.)

### Persistent radio
- Every time you join a channel it is saved **per character**. After a disconnect, a server restart
  (scheduled txAdmin restarts too) or a **pma-voice restart**, you're put back on it a few seconds
  after your character loads, with a "Back on your radio" notification.
- **Turning the radio off clears it.** Disconnects and restarts never do.
- **Safe by default:** you must still carry a radio item (`Config.Persist.items`), saves older than
  `maxAgeHours` are ignored, and job restrictions and locked channels still apply.
- Your list settings, hidden players and positions are saved on your PC anyway, so the list comes
  back exactly as you left it.

### Notifications
- One design for every message the list shows: server messages (name set, channel locked, no
  permission...), join / leave / down / ping / shots, and the settings window.
  - Types: info (teal), success (green), warning (amber), error (red).
  - Each has a timer bar that runs for exactly as long as it stays on screen. Click to dismiss.
- **One stacked column** at the top centre. When the channel bar sits there, the column starts just
  under it, so nothing ever overlaps.
- **Panic alerts and join requests** are on-screen cards in the same column, with a big
  countdown, a progress bar and the details.
- `Config.Notify = 'nui'` (default) uses it. Set `'auto'`, `'ox'`, `'qb'`, `'esx'` or `'gta'` to send
  messages to another system instead.

### The settings window (`/radiolist`)
- Tabs:
  - **Settings:** General, Style, Colours & Text, Size & Position, Roster, Activity, Sound & Motion, Profiles.
  - **Radio:** Channel, plus Monitor for admins.
- **Style cards with live previews** for the layout, bar and list designs, skins, portrait shapes
  and talking indicators.
- Changes show on the HUD as you click. **Save changes** keeps them; **Close** with unsaved changes
  asks Save / Discard / Keep editing. **Edit layout** drops you into drag-and-resize.
- The Channel tab shows a red badge with pending join requests.
- **Header:** the page title, the version chip and the red Close pill.
- **Sidebar:** group labels with counts, the save state, Save changes and Edit layout.
- **Key-hint bar** at the bottom: `Esc` close, `Ctrl S` save, `Ctrl E` edit layout.
- Lexend and Font Awesome ship with the resource; nothing loads from a CDN.
- **Browser preview:** open `html/index.html` in any browser. `mock.js` answers every NUI callback with
  sample data. Options: `?panel=general|style|colours|size|roster|activity|sound|profiles|channel|admin`,
  `?toasts=1`, `?panic=1`, `?req=1`.

### Customize (each player, `/radiolist`)
| | Options |
|---|---|
| Colours | accent, text, background tint + strength, speaking ring (accent / Discord green / any colour), 16 swatches or any hex |
| Size | text size, portrait size, list width, bar size, list size |
| Names | font (clean / mono / pixel), show as full / first / initials / callsign, uppercase, max length |
| Order | sort by joined / name / callsign / distance, you first / in order / hidden |
| Show | channel header, frequency, talk timer, key hint, info line, member count |
| Motion and sound | animations full / reduced / off, blip packs (soft / radio / hacker / off), blip volume, panic + ping volume, text shadow |
| Position | quick spots (top left / top / top right / bottom, left / right...) or drag it yourself |
| Profiles | 3 saved looks per player, plus **Export / Import** a look code to share with friends |

### Designs (each player picks, all work with every skin and portrait shape)
| Bar | Look |
|---|---|
| **Full** | speaker portrait, pixel header, name + voice wave, portrait strip (the Watch Dogs 2 look) |
| **Slim** | one line: small speaker, header, name, mini strip |
| **Dock** | portraits only with first names (and distances) under them, like a voice-chat dock |

| List | Look |
|---|---|
| **Roster** | two-line rows: name + chips, activity / gun + distance underneath |
| **Overlay** | Discord-overlay style: round portrait + name pill, nothing else |
| **Compact** | one small line per member |
| **Cards** | every member on their own card with a job-coloured edge |

### Talking indicator
- A solid **speaking ring**, a soft **halo that breathes**, one **pulse**, and talkers lift slightly
  in the strip. No more voice pills covering faces.
- Beside the speaker's name: a clean **voice wave** (default), the WD2 **glitch trail**, or
  **ring only**. Ring colour: channel colour or **Discord green**.
- Built to be light: every talking animation moves only `transform` / `opacity`, so the GPU
  composites it with no repaints. No filters on animated elements. The meta line is only rebuilt
  when what it shows actually changes, and the talk timer ticks twice a second.

### Look and feel (each player picks)
- **Styles:** *Clear* (default: no background, portraits and text float over the game with soft
  shadows), *Glass* (a light see-through fade) or *Solid* (the dark NAYZEEE card).
- **Portrait shape:** circle, square, octagon, hexagon or the NAYZEEE cut corner. It applies to
  the speaker, the strip, the list and the dropdown.
- **Edit HUD** (`/radiolist edit`): drag the bar and the list anywhere, **scroll to resize each one
  separately**, snap to the screen centre and edges with guide lines, and reset with one click.
  Everything is saved on the player's PC.

### Discord avatars
- Real Discord profile pictures, **animated GIF avatars play** (players can switch to a still frame).
- One bot token in `server.cfg`; the bot reads public avatars and does not need to be in your guild.
- Queued requests that respect Discord's rate limits, cached for hours (memory + KVP), and the list
  updates itself the moment an avatar arrives.
- Order: Discord → your own URL hook → ped headshot → initials. Players can force *Discord*, *Ped*
  or *Initials*.
- Optional `{discord}` name token to show Discord display names on the list.

### Activities
Every member shows what they are doing, as a badge on their portrait plus a label in the list and
the speaker line (e.g. `DRIVING · Sultan`, `PASSENGER · Maverick`):

| Group | Activities |
|---|---|
| Vehicles | driving, responding (emergency vehicle), trucking, riding (motorcycle), cycling, boating, flying (helicopter / plane), on train, passenger, with the vehicle's name |
| Movement | standing, walking, running, sprinting, sneaking, swimming, diving, climbing, falling, parachuting, skydiving, knocked down, chilling (scenarios), AFK |
| Needs | eating, drinking, smoking, on the phone |
| Combat | aiming, reloading, fighting, in cover |
| Status | down (dead / last stand), cuffed. A red `NAME IS DOWN` line also appears in the feed |

- Each client watches **only itself**, and only while it is on a channel. It sends a change
  only when the activity changes, and movement changes are smoothed so they don't flicker.
- The server validates every report and relays it to that channel only. Turn groups off in
  `Config.Activities`, or per channel with `activities = false`. Hidden-roster channels never
  share activities.
- Eating / drinking come from the usual animations plus the qb / esx consumable events. Other
  scripts can call `SetActivity('eat', 5000)`.

### Shooting
- When someone fires, a **gun callout** drops under their portrait: the weapon picture kicks back
  with recoil, a muzzle flash and ejected shells, plus a running shot count (`×12`) and the weapon
  name. Grenades get a throw animation.
- The portrait flashes orange, the speaker line shows `FIRING · Carbine Rifle ×5`, and the list row
  shows the weapon inline. Optional feed line: `WRENCH FIRING [rifle] CARBINE RIFLE`.
- **Weapon pictures:** your inventory's own images (ox_inventory, qb / ps / lj / qs-inventory are
  found automatically) with built-in NAYZEEE silhouettes as fallback, or silhouettes only.
  100+ GTA weapons are known. Add-on guns go in `Config.CustomWeapons`, and unknown ones still get
  a silhouette from their weapon group.
- Shots are counted from the ammo in the clip (every 120 ms, only while a gun is out), so bursts
  are not missed and nothing runs every frame.

### Ping and panic
- **Ping** (`/radioping` or a key): marks the spot you are looking at (one raycast). Your channel gets
  a blip on the map, a `WRENCH PINGED ↗ 210m` feed line and your portrait flashes.
- **Panic** (`/radiopanic` or a key, again to cancel): your channel **and** on-duty police anywhere
  (`Config.Panic.notifyJobs`) get a red banner with your name, callsign, channel, distance and a
  countdown, an alarm, and a flashing map blip that **follows you** (refreshed every 5 s). Limited to
  emergency jobs by default; the position always comes from the server.

### Distance and direction
- Every member shows how far away they are, with an arrow pointing the way **relative to your
  camera** (list rows, the speaker line, and under the portraits in Dock).
- The server sends rounded positions of a channel's members to that channel every 2.5 s, only to
  players who have it on. Players near you use live positions. Turn off per channel with
  `distance = false`.

### Locked channels
- The channel **owner** (whoever opened it, then the longest-serving member) or an admin can lock it:
  - **Approve joins:** anyone who tunes in is kept on their old channel and the owner gets a request
    card (`AMY WALSH wants in · /radioaccept 51`) plus Accept / Deny buttons in the **Channel** tab.
  - **Password:** players join with `/radiopass <channel> <password>`. Three wrong tries means a
    30 s wait.
- Owners can remove people from a locked channel. Locks clear when the channel empties, and config
  channels can opt out with `lockable = false`.

### Boss tags
- Bosses (or a minimum grade) give people **in their own job** a tag with an icon: K9, AIR-1,
  SUPERVISOR, SWAT, MEDIC, TOW...
- One click from per-job presets in the **Channel** tab, or `/radiotag <id> <tag> [icon]`. Saved per
  character.
- The tag shows as a chip by the name and an icon on the portrait.

### Speed and siren (PD / EMS)
- Drivers of emergency jobs show their speed and siren state on the vehicle badge:
  `RESPONDING · Police Cruiser · CODE 3 · 110 MPH`.
  - **CODE 3** = lights and siren (flashing red / blue chip).
  - **CODE 2** = lights only.
- Speed is sent only when it changes by 10+ (at most every 1.5 s). Jobs are set in
  `Config.Activities.speed.jobs`; set `jobs = nil` for everyone.

### Your own list
- **Hide** anyone from your list, or **mute** them on your radio. Mute silences their radio voice for
  you only, for this session. Both are in the **Channel** tab.
- **Recent transmissions:** the last speakers with how long they talked, in the tap-key dropdown
  and the Channel tab.
- **Job themes:** open channels take your job / gang colour (LSPD blue, EMS red, Ballas purple...).
  Config channels keep their own colour.

### Admin extras
- The monitor now shows **talk time per player and per channel** for the session (time, number of
  transmissions).
- **Discord webhook logs** for admin actions, panics, locks and requests, tags, renames, and
  (optional) every join / leave.

### The side list
- The classic roster card on the right edge (the old x-radiolist position), redone: portraits,
  callsign chips, job tags, ids, a talking bar, and rows that slide to the top while their player
  talks.
- Use the bar, the list, or both. Each player picks for themselves.

### Portraits
- **Real ped headshots** for channel members near you (transparent, so they sit on the brand
  gradient), and you are always included. Everyone else gets a NAYZEEE monogram tinted with
  their job colour until they come into range.
- Headshot slots are capped and freed as soon as someone leaves.
- `ServerConfig.GetAvatar` lets you supply your own image URLs (MDT mugshots, cached Discord
  avatars...).

### Names and callsigns
- RP name from the framework, with a format you choose: `{first} {last}`, `{first} {initial}.`,
  `{fivem}`...
- `/radioname` custom names with length limits, a word blacklist, a cooldown, and optional
  saving per character.
- `/callsign` for the jobs you list. On QB / Qbox it reads and writes
  `PlayerData.metadata.callsign`, so MDTs see it too. ESX and standalone use the list's own
  storage.
- Callsign jobs on duty can be locked to their real name (`Config.Names.lockOnDuty`).

### Channels
- Name channels by exact number, by whole number (`1` covers `1.00` to `1.99`) or by range
  (`5` to `9.99`), each with its own short header word and accent colour.
- `/channelname` for players. Config channels can be locked so nobody renames dispatch.
- **Hidden rosters** (`hideRoster`): members only see the head count, and talkers show as
  `ENCRYPTED` with a lock portrait.
- **Optional restrictions** (`Config.Restrict`): jobs / gangs / duty / minimum grade per
  channel. Whole-number channels are blocked through pma-voice's `addChannelCheck`, and
  decimals and ranges are removed on join.
- **Access control**: show the list to everyone, or only to listed jobs / gangs (on duty).

### Player settings (`/radiolist`)
Saved on the player's PC, so they cost the server nothing:
- Layout (bar / list / both), all **10 NAYZEEE corner shapes**, size, opacity, portrait and row
  counts, blip volume.
- Toggles: server ids, callsigns, job tags, talkers first, H4CK3R header, glitch effects, feed,
  blips, *only while talking* (auto-hide with linger), ped portraits.
- **Move HUD**: drag the bar and the list anywhere. Reset positions with one click.
- With no channel joined, a live preview runs while the panel is open.

### Admin monitor (`/radiolistadmin`)
- Every live channel with its head count and members. Search by channel, name, id or callsign.
- **Monitor** a channel in your bar without joining it. Talk lights are relayed to you, and only
  to you.
- **Move** a player to another channel, **kick** them off the radio, **rename** or reset a
  channel name.
- Ace (`nayzeee.radiolist.admin`) or framework groups. Every action goes through
  `ServerConfig.LogAdmin`.
- From the server console, `radiolistadmin` prints every channel.

### Also
- Hides in the pause menu and while other scripts hide the HUD (cutscenes, cameras).
- Exports for other scripts (below), including `SetPlayerFlag` for small chips like `DOWN` or
  `K9`.
- Fonts ship with the resource (Lexend, VT323, JetBrains Mono), with no CDN.
- Open `html/index.html` in a browser for a live demo with buttons (`?panel=1`,
  `?layout=both`, `?shape=bevel`).

---

## Performance

| Where | What runs |
|---|---|
| Client, not on a channel | **nothing** |
| Client, on a channel | one 500 ms check (pause menu / hidden HUD / portraits of players who walked into range). That reads **0.00 ms** in resmon |
| Talking | pma-voice already sends talk states to every channel member. They go straight to the NUI with **no server round trip** |
| Activities | your own ped is checked every 400 ms (120 ms with a gun out) **only while you are on a channel**. A change is sent only when the activity changes (rate limited server side) |
| Discord | one HTTP request per player per `cacheHours`, queued, cached in KVP across restarts |
| Distance | server: one position per member every 2.5 s, only for channels where someone has it on. Client: 400 ms arrow update while on a channel, NUI message only when a value really changed |
| Ping / panic / locks / tags | event only. The panic refresh loop exists only while a panic is up |
| Server | one state bag handler on pma-voice's `radioChannel`. Joins and leaves send small diffs **only to that channel's members** (and admins monitoring it). No loops, no polling |
| NUI | updates only the nodes that changed. Timers run only while someone talks |

The old script asked the server for names on every join with callbacks and rebuilt the list in
the page. This one keeps names on the server and pushes only what changed.

---

## Requirements
- [pma-voice](https://github.com/AvarianKnight/pma-voice) (any recent version)
- OneSync (standard on every current server)
- Optional: `ox_lib` (notifications), `qbx_core` / `qb-core` / `es_extended`

## Discord avatars (optional)
1. Create an application at the Discord developer portal, add a **Bot**, copy its token.
2. In `server.cfg` (never in a file you share):
   ```cfg
   set nzrl_discord_token "YOUR_BOT_TOKEN"
   ```
3. Players need Discord running when they join, so FiveM sees their `discord:` identifier.

No token? Everything still works with ped headshots and initials.

## Webhook logs (optional)
```cfg
set nzrl_webhook "https://discord.com/api/webhooks/..."
```
Pick which events are logged in `config_server.lua` (`ServerConfig.Webhook.events`).

## Installation
1. Drop `nayzeee-radiolist` into your resources folder.
2. Remove or stop `x-radiolist` (or any other radio list) so you don't get two lists.
3. Add it **after** your framework and pma-voice in `server.cfg`:
   ```cfg
   ensure pma-voice
   ensure qbx_core        # or qb-core / es_extended
   ensure nayzeee-radiolist

   # admin monitor (optional, framework admin groups work too)
   add_ace group.admin nayzeee.radiolist.admin allow
   ```
4. Edit `config.lua` (channels, jobs, names) and restart.

## Commands and keys

| Command / key | What it does |
|---|---|
| `HOME` (hold) | hide / show the list |
| `HOME` (tap) | drop down the full roster for 10 s |
| `/radiolist` | settings panel (`/radiolist edit`, `hide`, `show`, `toggle`) |
| `/radiolist edit` | drag / resize the bar and the list |
| `/radioname [name]` | your name on the list (empty resets it) |
| `/callsign [cs]` | your callsign (empty clears it) |
| `/channelname [name]` | rename the channel you are on (empty resets it) |
| `/radiolistadmin` | admin monitor |
| `/radioping` | ping where you look (bind it in key settings) |
| `/radiopanic` | panic alert, again to cancel (bind it in key settings) |
| `/channellock [off \| approve \| password <pw>]` | owner / admin locks the channel |
| `/radiopass <channel> <password>` | join a password channel |
| `/radioknock <channel>` | ask to join a locked channel |
| `/radioaccept <id>` · `/radiodeny <id>` | answer a join request |
| `/radiotag <id> [tag] [icon]` | boss tags someone in their job (empty clears) |

Players can rebind the key in *Settings > Key Bindings > FiveM*. All command names are in
`Config.Commands`.

## Configuration
Everything is commented in `config.lua`. The main sections:

| Section | For |
|---|---|
| `Config.UI` | defaults for every player setting, and whether players may change them |
| `Config.Keys` | default key, hold time |
| `Config.Access` | everyone, or only jobs / gangs (on duty) |
| `Config.Names` | RP name format, custom names, blacklist, duty lock |
| `Config.Callsign` | which jobs, framework metadata read / write |
| `Config.Jobs` | job tag + colour |
| `Config.RadioSource` · `Config.RadioScript` | which radio the list follows / rejoins through (`'auto'`) |
| `Config.Persist` | persistent radio: on / off, max age, required items, delay |
| `Config.Avatars` | Discord avatars on / off, size, cache time |
| `Config.Distance` | distance + direction, update rate, metres / feet |
| `Config.Ping` · `Config.Panic` | cooldowns, blip time, who may panic, who else gets panics |
| `Config.Locks` | locked channels, request time, password length |
| `Config.Tags` | who may tag, per-job presets |
| `Config.Themes` | job / gang colours |
| `Config.Stats` | talk statistics on / off |
| `Config.Activities` | activity groups, shooting, vehicle names, AFK time, check rate |
| `Config.WeaponImages` | `'auto'`, or your own image path template |
| `Config.CustomWeapons` | add-on weapons (name, label, silhouette class) |
| `Config.Channels` | names, header words, colours, hidden rosters, locks, restrictions |
| `Config.Restrict` | turn job restrictions on (off by default, in case your radio already does it) |
| `Config.Admin` | aces, groups, whether admins bypass restrictions |
| `config_server.lua` | avatar URLs, rename hook, admin log hook |

## For developers

**Client exports**
```lua
exports['nayzeee-radiolist']:SetHidden(true)        -- hide the list (e.g. during your cutscene)
exports['nayzeee-radiolist']:IsHidden()
exports['nayzeee-radiolist']:OpenSettings()
exports['nayzeee-radiolist']:OpenEditor()            -- straight into drag / resize
exports['nayzeee-radiolist']:SetActivity('eat', 5000) -- show an activity for 5 s (your consumables)
exports['nayzeee-radiolist']:GetChannel()            -- number | nil
exports['nayzeee-radiolist']:GetMembers()            -- { { id, name, cs, tag, ... } }
exports['nayzeee-radiolist']:IsTalking(serverId)
```

**Server exports**
```lua
exports['nayzeee-radiolist']:GetChannels()                   -- { { key, channel, count, label } }
exports['nayzeee-radiolist']:GetChannelMembers(1)
exports['nayzeee-radiolist']:GetPlayerChannel(src)
exports['nayzeee-radiolist']:SetChannelName(1, 'Dispatch')   -- nil resets
exports['nayzeee-radiolist']:SetPlayerRadioName(src, 'Ghost')
exports['nayzeee-radiolist']:SetPlayerCallsign(src, '1-ADAM-12')
exports['nayzeee-radiolist']:SetPlayerFlag(src, 'DOWN', '#e5484d')  -- chip next to the name, nil clears
exports['nayzeee-radiolist']:RefreshPlayer(src)
exports['nayzeee-radiolist']:SetPlayerActivity(src, 'phone')        -- push an activity from the server (nil clears)
exports['nayzeee-radiolist']:SetPlayerTag(src, 'K9', 'dog', '#3b82f6') -- tag from your own scripts (nil clears)
exports['nayzeee-radiolist']:ClearSavedChannel(src)                 -- forget the channel to restore (e.g. on jail)
```

Framework code lives only in `bridge/server.lua`. If your fork differs, that is the one file to
edit.

## FAQ
**The list does not show.** Check that pma-voice is started before this resource (the console
says so if it isn't), that `Config.Access.mode` isn't `'jobs'` for a civilian, and that you
didn't hide it (hold the key or `/radiolist show`).

**Portraits are letters, not faces.** Faces need the player's ped to exist on your client,
so players far away show monograms until they come closer. Turn on *Ped portraits* in
`/radiolist`.

**pma-voice is renamed on my server.** Set `Config.VoiceResource`.

**Nobody shows up with nayzeee-radio.** Copy `integrations/nayzeee-radio/radiolist_bridge.lua` into
`nayzeee-radio/bridge/server/` and restart nayzeee-radio. The console prints `radio source: nayzeee`.

**I don't want people back on the radio after a restart.** `Config.Persist.enabled = false`.

**Discord avatars don't show.** Check the console for a token warning, make sure the player has
Discord linked (open before FiveM), and that `Config.Avatars.discord` is true. Players can also have
*Portrait source* set to *Ped* or *Initials* in `/radiolist`.

**Activities feel like metagaming on my server.** Turn off groups in `Config.Activities` (keep
`status` and `shooting` for police channels only by setting `activities = false` on the others), or
set `Config.Activities.enabled = false`.

**Weapon pictures show silhouettes.** Your inventory isn't one of the auto-detected ones; set
`Config.WeaponImages` to its image path, e.g. `'nui://my-inventory/html/images/{name}.png'`.

---

## Credits and licence
A ground-up rewrite of [x-radiolist](https://github.com/XProject/x-radiolist) by Project-X
(Mahan Moulaei), which built on JLRP-RadioList. Released under the same **GPL-3.0** licence
(see `LICENSE`). Free to use, change and share; keep it open and keep the credits.

Fonts: Lexend (UI), VT323 and JetBrains Mono (optional player fonts) under the SIL Open Font Licence (`html/fonts/OFL-*.txt`). Icons: Font Awesome Free 6.5.2 (`html/vendor/fa/LICENSE.txt`).
