```
███╗   ██╗ █████╗ ██╗   ██╗███████╗███████╗███████╗███████╗
████╗  ██║██╔══██╗╚██╗ ██╔╝╚══███╔╝██╔════╝██╔════╝██╔════╝
██╔██╗ ██║███████║ ╚████╔╝   ███╔╝ █████╗  █████╗  █████╗
██║╚██╗██║██╔══██║  ╚██╔╝   ███╔╝  ██╔══╝  ██╔══╝  ██╔══╝
██║ ╚████║██║  ██║   ██║   ███████╗███████╗███████╗███████╗
╚═╝  ╚═══╝╚═╝  ╚═╝   ╚═╝   ╚══════╝╚══════╝╚══════╝╚══════╝
```

# NAYZEEE Radio List

**Version 1.0.0** · **Free** · Support: [discord.gg/nayzeeedev](https://discord.gg/nayzeeedev)

See who is on your radio channel and who is talking. The channel bar sits at the top middle of
the screen: the speaker's portrait on the left, a pixel channel header, the speaker's name with a
signal-noise trail, and a row of portraits on the right. Whoever keys up slides to the front of
the row. When several people talk at once they all slide over, in the order they started.

![NAYZEEE Radio List](preview.jpg)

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
| Server | one state bag handler on pma-voice's `radioChannel`. Joins and leaves send small diffs **only to that channel's members** (and admins monitoring it). No loops, no polling |
| NUI | updates only the nodes that changed. Timers run only while someone talks |

The old script asked the server for names on every join with callbacks and rebuilt the list in
the page. This one keeps names on the server and pushes only what changed.

---

## Requirements
- [pma-voice](https://github.com/AvarianKnight/pma-voice) (any recent version)
- OneSync (standard on every current server)
- Optional: `ox_lib` (notifications), `qbx_core` / `qb-core` / `es_extended`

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
| `/radiolist` | settings panel (`/radiolist hide`, `show`, `toggle`) |
| `/radioname [name]` | your name on the list (empty resets it) |
| `/callsign [cs]` | your callsign (empty clears it) |
| `/channelname [name]` | rename the channel you are on (empty resets it) |
| `/radiolistadmin` | admin monitor |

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

---

## Credits and licence
A ground-up rewrite of [x-radiolist](https://github.com/XProject/x-radiolist) by Project-X
(Mahan Moulaei), which built on JLRP-RadioList. Released under the same **GPL-3.0** licence
(see `LICENSE`). Free to use, change and share; keep it open and keep the credits.

Fonts: Lexend, VT323 and JetBrains Mono under the SIL Open Font Licence (`html/fonts/OFL-*.txt`).
