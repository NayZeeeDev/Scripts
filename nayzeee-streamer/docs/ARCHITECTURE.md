# nayzeee-streamer — Architecture and contracts

This is the developer reference for how the pieces fit together: the Supabase gateway protocol, the database, the Lua
server and client, and the NUI. Names defined here (actions, callbacks, events, config keys, DTO fields, item names,
tables, globals) are contracts between files. Do not rename them.

---------------------------------------------------------------------------------------------------
## 0. Product

A Twitch-style live streaming platform for FiveM roleplay servers, branded in game as **Pulse** (configurable).

- Players go live from in game. The NUI captures the game view into a canvas (FiveM's game-view WebGL binding, §8.7),
  applies a camera "look" by gear tier, and publishes it to **LiveKit** (WebRTC). Mic audio comes from `getUserMedia`
  routed through a WebAudio chain whose quality depends on the microphone tier the player owns.
- Viewers on the **same or other FiveM servers** watch through LiveKit from a laptop, tablet, phone app, a floating
  mini-player, or an in-world TV.
- **Supabase** is the shared multi-server backend: Postgres (all platform data), Storage (avatars, banners, stream
  thumbnails) and ONE Edge Function gateway, `pulse-api`. Game servers never hold the Supabase service role or the
  LiveKit secret. Each FiveM server has its own **server key** and calls the gateway with it.
- Paid currency: **Sparks** (like Bits). Free watch-time points: **Charge** (like channel points). Subscriptions:
  3 tiers paid in Sparks. Streamers earn a revenue share of Sparks as **earnings** and cash out to in-game money on
  their own server.
- Physical studio gear in the world: tripod (with a mounted camera), ring lights (real in-game light), placeable laptop.
  Camera tiers (Webcam → HD → Cinema) raise resolution, fps, bitrate and the look. Mic tiers (Headset → USB → Studio)
  raise audio clarity.

House style (NayZeee scripts, docs.nayzeeedev.com):
- Palette: black, white, teal `#08afa2`, red `#e5484d` (LIVE), amber `#e5a50a` (warnings, Sparks). Font **Lexend**.
  Font Awesome 6 solid icons. Chamfered frames (bottom-right cut corner via clip-path), 1px hairline borders, faint film
  grain, a 2px teal gradient line on top bars, diamond (rotated square) teal bullets, keycap `kbd` hints.
- Copy: short plain sentences, no hype, no emoji in UI strings.
- Lua: `Config.*` tables in `config.lua` (open under escrow), framework auto-detect (ESX Legacy, QBCore, Qbox),
  `ox_lib` + `oxmysql` required, bridges in `bridge/`, ACE permissions `nayzeee.streamer.<tier>`, tables
  `nayzeee_streamer_*` that create themselves, `Config.Debug` prints, placement with a camera-aimed ghost preview:
  **scroll** rotates, **E** confirms, **Backspace** cancels.
- Performance: nothing runs per frame while idle. Per-frame work only while streaming, placing, or within draw
  distance of a lit ring light.

---------------------------------------------------------------------------------------------------
## 1. File layout

```
fxmanifest.lua, config.lua, locales/en.lua, shared/utils.lua
bridge/framework/{server,client}.lua   bridge/inventory/{server,custom}.lua   bridge/notify.lua   bridge/target.lua
bridge/phones/{client,server}.lua + lb-phone.lua yseries.lua qs-smartphone.lua qs-smartphone-pro.lua npwd.lua
                                     gksphone.lua okokphone.lua roadphone.lua
items/{ox_inventory.lua, qb-core.lua, esx.sql}    stream/README.md (custom prop models)
server/api.lua        HTTP client to the gateway (Api)
server/handlers.lua   the `api` callback router, passthrough allowlist (Handlers)
server/main.lua       boot, server.hello, `me`, `account.create`
server/live.lua       live poller, cache, go-live notifications, points tick (LiveState)
server/admin.lua      staff actions
server/screens.lua    TV tuning sync
server/streams.lua    stream.start/scene/heartbeat/end, scene validation
server/economy.lua    wallet.get, sparks.buy, cashout, spark cards
server/gear.lua       placed gear persistence + sync (GearServer)
server/items.lua      usable items, inventory.devices
server/shop.lua       shop.buy
sql/install.sql       local oxmysql tables (gear, cashouts)
client/main.lua       State, ready payload, keybinds, commands, UseItem router, exports
client/nui.lua        every RegisterNUICallback
client/devices.lua    laptop/tablet hold anims + props (Devices)
client/stream.lua     go-live flow, heartbeat, stream deck, privacy (Stream)
client/viewer.lua     watch state, mini-player focus (Viewer)
client/shop.lua       shop peds/blips/targets → NUI shop
client/placement.lua  ghost placement (Placement)
client/gear.lua       local gear props, ring light drawing, targets, panels (GearClient)
client/camera.lua     scenes, DOF, photo booth, ring-light factor (Camera)
client/screens.lua    DUI streams on in-world TVs (Screens)
html/index.html       NUI root page (also loaded inside phone apps with ?frame=phone)
html/screen.html      DUI page for TVs
html/css/{tokens,base,components,shell,views-watch,views-dash,views-account,hud}.css
html/js/main.js  html/js/core/{nui,bus,store,router,dom,format,i18n,sound}.js  html/js/ui/{components,chat,player}.js
html/js/engine/{gameview,compositor,audio,publisher,viewer,uploader}.js
html/js/views/{home,browse,following,search,channel,watch,onboarding,profile,wallet,settings,shop,admin,_kitchen}.js
html/js/views/dashboard/{stream,analytics,community,earnings,interactions}.js
html/js/hud/{hud,deck,miniplayer,panels,booth}.js   html/js/mock/mock.js   html/img/*   html/vendor/* (vendored libs)
supabase/config.toml  supabase/migrations/20261027000000_pulse.sql  supabase/functions/pulse-api/**  supabase/tests/*
```

---------------------------------------------------------------------------------------------------
## 2. Gateway protocol (FiveM server → Supabase Edge Function)

Endpoint: `POST <Config.Network.Url>` (e.g. `https://<ref>.supabase.co/functions/v1/pulse-api`). Deployed with JWT
verification off; the server key authenticates. `GET /health` → `{ ok: true }`.

Headers: `Content-Type: application/json`, `x-pulse-key: <server key>`. Body:
```json
{ "action": "chat.send", "actor": { "ref": "char:ABC123", "name": "Tlay Jones" }, "params": { } }
```
- `actor` is the player the FiveM server vouches for; `ref` is the server-local identity (§6). Server-only actions omit it.
- Response: `{ "ok": true, "data": {...} }` or `{ "ok": false, "error": "<code>", "message": "<text>" }`.
  App errors (including per-action validation codes like `too_long`, `empty`, `handle_invalid`, `bad_image_host`,
  `title_invalid`) are HTTP 200. Malformed request shape → HTTP 400 `bad_request`. Bad/missing key → 401
  `unauthorized`. Rate limit → 429 `rate_limited`. Unexpected failure → 500 `internal` (details only with `PULSE_DEBUG=1`).
- Generic codes: `unauthorized`, `rate_limited`, `internal`, `bad_request`, `not_found`, `forbidden`, `no_account`,
  `banned`, `insufficient_sparks`, `insufficient_points`, `offline`, plus action-specific codes below.
- Timestamps are ISO 8601 UTC strings. Ids are uuid strings except chat message ids (bigint as string).
- Unknown params are dropped. An empty Lua table may arrive as `[]` where an object is expected; the gateway accepts it.

### 2.1 DTOs (camelCase on the wire)

```ts
ServerRef   = { id, slug, tag, name, color }                 // tag 2-6 chars, e.g. "NZRP"
StreamCard  = { id, channelId, handle, name, avatar, accent, verified, partner, title, category, tags: string[],
                language, mature, viewers, startedAt, thumbnail, vertical: boolean, scene, server: ServerRef }
ChannelCard = { id, handle, name, avatar, accent, verified, partner, followers, live: boolean,
                stream: StreamCard|null, server: ServerRef, lastLiveAt }
Channel     = ChannelCard & { bio, banner, socials: {[k]:string}, panels: Panel[], schedule: ScheduleSlot[], tags, language,
                mature, pointsName, pointsIcon, subBadges: SubBadges, chatSettings: ChatSettings, goals: Goal[],
                stats: { followers, subs, totalStreams, totalMinutes }, createdAt,
                viewer: { following, notify, isOwner, isMod, isBanned, bannedUntil, points, sub: Sub|null } }
Panel       = { id, title, body, link?, image? }              // body plain text, max 600
ScheduleSlot= { day: 0-6 (0 = Sunday), start: "HH:MM", end: "HH:MM", title }
SubBadges   = { "1": { name, icon, color }, "2": {...}, "3": {...} }   // icon = Font Awesome name without "fa-"
ChatSettings= { slowMode: seconds (0 off), followersOnly: minutes (-1 off, 0 any follower), subsOnly, emoteOnly,
                linksAllowed, bannedWords: string[] }
Goal        = { id, type: "followers"|"subs"|"sparks", title, target, current }
Sub         = { tier: 1|2|3, months, streak, startedAt, expiresAt, autoRenew, gifted: boolean }
Me          = Channel without `viewer` + { ref, sparks, earnings, cashoutable, handleChangedAt, notificationsOn }
PastStream  = { id, title, category, startedAt, endedAt, durationMin, peakViewers, avgViewers, newFollowers, newSubs,
                sparks, chatMessages, thumbnail }
ChatMessage = { id, kind: "chat"|"system"|"sparks"|"sub"|"gift"|"redeem"|"raid"|"follow", channelId, streamId, body,
                amount?, meta?, sender: { id, handle, name, color, badges: string[], server: { tag, color } } | null, at }
  badges: "broadcaster", "mod", "verified", "partner", "sub:<tier>:<months>", "sparks:<bucket>"
          (bucket 100|1000|5000|10000|100000 of lifetime Sparks given to this channel), "founder" (first 10 subscribers)
Event       = { type, channelId, data, at }                    // §2.3
Poll        = { id, channelId, question, options: [{ text, votes }], totalVotes, endsAt, status: "open"|"closed",
                myVote: number|null, winner: number|null }
Reward      = { id, title, cost, prompt: string|null, color, icon, cooldown, maxPerStream, enabled, sort }
Redemption  = { id, reward: { id, title, cost, color, icon }, account: { id, handle, name, avatar }, input,
                status: "pending"|"done"|"refunded", at }
Activity    = { id, kind: "follow"|"sub"|"resub"|"gift"|"sparks"|"raid"|"redeem", actor: {id,handle,name,avatar}|null, data, at }
LedgerEntry = { id, kind, sparks, earnings, money, note, at }
NetworkSettings = { revenueShare: 0.7, subPrices: {"1":500,"2":1000,"3":2500}, subDays: 30, minCheer: 10,
                    chatMaxLength: 300, handleMin: 3, handleMax: 20, handleCooldownDays: 30, pointsPerMinute: 10,
                    pointsSubMultiplier: 1.2, pointsFollowBonus: 50, categories: [{ id, label, icon }],
                    imageHosts: string[], bannedWords: string[], maxGiftCount: 20, raidMinViewers: 0 }
```
Avatar, banner and thumbnail values are absolute https URLs or `null` (the UI falls back to generated art).

### 2.2 Actions

Legend: **[S]** server-only (no actor), **[A]** needs actor, **[O]** actor must own the channel, **[M]** owner or mod,
**[W]** wrapped by the Lua server (game logic first, then gateway).

Server and discovery
- `server.hello` [S] `{}` → `{ server: ServerRef & { trusted, networkAdmin }, settings: NetworkSettings }`
- `live.poll` [S] `{ since?: iso }` → `{ cursor, live: StreamCard[], wentLive: [{ stream: StreamCard, refs: string[] }] }`
  (`refs`: followers with notify on whose account is on THIS server, for streams started after `since`. Each call also
  ends streams with no heartbeat for 60 s (reason `stale`) and renews/expires subscriptions.)

Accounts and profile
- `account.me` [A] `{ create?, name? }` → `{ account: Me|null }` (create derives a unique handle from the name)
- `account.update` [A] `{ handle?, name?, bio?, avatar?, banner?, accent?, socials?, panels?, schedule?, tags?, language?,
  mature?, pointsName?, pointsIcon?, subBadges?, goals?: [{ id?, type, title, target }], notificationsOn? }` →
  `{ account: Me }`. Errors `handle_taken`, `handle_invalid`, `handle_cooldown`, `bad_image_host`, `too_long`.
- `account.handle_check` [A] `{ handle }` → `{ available, reason?: "taken"|"invalid"|"cooldown" }`
- `media.upload` [A] `{ kind: "avatar"|"banner"|"thumbnail"|"panel", contentType: "image/jpeg"|"image/png"|"image/webp", streamId? }`
  → `{ uploadUrl, method: "PUT", headers, publicUrl }`. Paths `avatars/<accountId>/<rand>.jpg`, `banners/<accountId>/<rand>.jpg`,
  `thumbs/<streamId>.jpg` (upsert; sets the stream thumbnail with `?v=<epoch>`), `panels/<accountId>/<rand>.jpg`.
  Bucket `pulse-media` (public, 2 MB, images only).

Browse
- `browse.home` [A] `{}` → `{ live: StreamCard[] (top 40), following: StreamCard[], categories: [{ id, label, icon, viewers, streams }],
  recommended: ChannelCard[] (12), servers: [ServerRef & { live }] }`
- `browse.live` [A] `{ category?, server?: slug, sort?: "viewers"|"recent", limit?: 60, offset?: 0 }` → `{ streams, total }`
- `browse.search` [A] `{ q }` → `{ channels: ChannelCard[], streams: StreamCard[], categories }`
- `browse.following` [A] `{}` → `{ live: StreamCard[], offline: ChannelCard[] }`
- `channel.get` [A] `{ handle?, id? }` → `{ channel: Channel, stream: StreamCard|null, past: PastStream[] (10) }`

Follow, subs, Sparks, wallet
- `follow.set` [A] `{ channelId, follow, notify? }` → `{ following, notify, followers }` (error `self`; first follow grants pointsFollowBonus once)
- `wallet.get` [A] `{}` → `{ sparks, earnings, cashoutable, lifetimeEarnings, ledger: LedgerEntry[] (25) }`
- `sparks.credit` [S+A] `{ amount, reason: "purchase"|"card"|"admin", money?, note?, accountId? }` → `{ sparks }`
  (`accountId` lets an admin grant target another account on the calling server)
- `sparks.cheer` [A] `{ channelId, amount, message? }` → `{ sparks }` (errors `min_cheer`, `insufficient_sparks`, `self`)
- `sub.buy` [A] `{ channelId, tier, autoRenew? }` → `{ sub, sparks }`
- `sub.gift` [A] `{ channelId, tier, count, handle? }` → `{ gifted: string[], sparks }` (random recipients among accounts
  active in the channel in the last 15 min and not subbed; error `no_recipients`)
- `sub.cancel` [A] `{ channelId }` → `{ sub }` ; `subs.mine` [A] `{}` → `{ subs: [ChannelCard & { sub }] }`
- `cashout.request` [S+A] `{ amount, mode: "all"|"trusted"|"own" }` → `{ txId, amount, earnings, cashoutable }`
  (errors `min_cashout`, `insufficient_earnings`) ; `cashout.refund` [S+A] `{ txId }` → `{ earnings }`

Streams
- `stream.start` [S+A][W] `{ title, category, tags, language, mature, scene, vertical, quality: { width, height, fps, tier }, micTier }`
  → `{ stream: StreamCard, livekit: { url, token } }` (publisher token: join, publish, subscribe, no data, ttl 12 h; ends
  any previous live stream of the channel; errors `banned`, `title_invalid`)
- `stream.update` [O] `{ streamId, title?, category?, tags?, mature?, scene?, vertical?, quality? }` → `{ stream }` (broadcast `stream_update`)
- `stream.heartbeat` [O] `{ streamId, viewers, health?: { bitrate, fps, packetLoss } }` →
  `{ status: "live"|"ended", reason?, stats: { viewers, peak, followers, subs, sparks, chatters, uptime } }`
- `stream.end` [O] `{ streamId, reason? }` → `{ summary: PastStream }` (broadcast `stream_end`, deletes the room)
- `stream.watch` [A] `{ streamId }` → `{ stream, livekit: { url, token }, chat: ChatMessage[] (50, oldest first), poll: Poll|null,
  goals: Goal[], channel: Channel }` (viewer token: subscribe only, ttl 6 h, identity `v_<accountId>_<rand4>`, or
  `v_anon_<rand8>` without an account)
- `points.tick` [S] `{ viewers: [{ ref, streamId }] }` → `{ awarded: [{ ref, channelId, points, total }] }`

Chat and moderation
- `chat.send` [A] `{ channelId, body }` → `{ message }`. Errors `no_account`, `banned`, `timeout` (`until`), `slow` (`wait`),
  `followers_only`, `subs_only`, `emote_only`, `too_long`, `filtered`, `links`, `offline`, `empty`. Broadcast topic `chat`.
- `chat.history` [A] `{ channelId, limit? }` → `{ messages }`
- `chat.delete` [M] `{ channelId, messageId }` ; `chat.timeout` [M] `{ channelId, accountId, seconds, reason? }` → `{ until }` ;
  `chat.ban` [M] `{ channelId, accountId, reason? }` ; `chat.unban` [M] `{ channelId, accountId }` ; `chat.clear` [M] `{ channelId }`
- `chat.settings` [O] `ChatSettings` (partial) → `{ chatSettings }`
- `mods.list` [O] `{}` → `{ mods: ChannelCard[] }` ; `mods.set` [O] `{ handle, mod }` → `{ mods }`
- `bans.list` [M] `{ channelId? }` → `{ bans: [{ account: ChannelCard, until, reason, by, at }] }`
- `user.card` [A] `{ channelId, accountId }` → `{ account: ChannelCard, followingSince, sub, isMod, isBanned, bannedUntil,
  messages: ChatMessage[] (owner/mod only) }`

Interaction
- `rewards.list` [A] `{ channelId }` → `{ rewards }` ; `rewards.save` [O] `{ reward }` → `{ rewards }` (max 20) ;
  `rewards.delete` [O] `{ id }` → `{ rewards }`
- `rewards.redeem` [A] `{ rewardId, input? }` → `{ redemption, points }` (errors `insufficient_points`, `cooldown`, `limit`, `offline`, `disabled`)
- `redemptions.list` [O] `{ status? }` → `{ redemptions }` ; `redemptions.update` [O] `{ id, status: "done"|"refunded" }` → `{ redemption }`
- `poll.create` [O] `{ question, options: 2..5, duration: 30..600 }` → `{ poll }` ; `poll.vote` [A] `{ pollId, option }` → `{ poll }` ;
  `poll.end` [O] `{ pollId }` → `{ poll }`
- `raid.start` [O] `{ handle }` → `{ target: StreamCard, viewers }` (errors `target_offline`, `self`)

Dashboard
- `dash.overview` [O] `{ range: 7|30 }` → `{ totals: { streams, minutes, avgViewers, peakViewers, followers, subs, sparks, earnings },
  daily: [{ date, minutes, avgViewers, peakViewers, followers, subs, sparks }], streams: PastStream[] (20),
  top: { supporters: [{ account: ChannelCard, sparks }], chatters: [{ account: ChannelCard, messages }] } }`
- `dash.followers` [O] `{ offset?, limit? }` → `{ followers: [{ account, since }], total }`
- `dash.subs` [O] `{ offset?, limit? }` → `{ subs: [{ account, sub }], total }`
- `activity.list` [O] `{ limit?, before? }` → `{ items: Activity[] }`

Reports and admin (Lua checks ACE first; the gateway scopes to the calling server unless it is a network admin server)
- `report.create` [A] `{ channelId, streamId?, reason: "harassment"|"hate"|"nsfw"|"spam"|"cheating"|"other", details? }` → `{}`
- `admin.streams` [S] → `{ streams: (StreamCard & { reports })[] }` ; `admin.end_stream` [S] `{ streamId, reason }` ;
  `admin.ban` [S] `{ accountId, banned, reason? }` ; `admin.reports` [S] `{ status? }` →
  `{ reports: [{ id, reason, details, status, at, channel, reporter, streamId }] }` ; `admin.report_update` [S] `{ id, status }` ;
  `admin.verify` [S] `{ accountId, verified?, partner? }` (network admin only) ; `admin.lookup` [S] `{ q }` →
  `{ accounts: (ChannelCard & { banned, ref, serverSlug })[] }`

### 2.3 Realtime events over LiveKit data packets

The gateway publishes JSON to the stream's room (`pulse_<streamId>`) with `RoomService/SendData`, RELIABLE.
Topic `chat` → one `ChatMessage`. Topic `event` → one `Event`:

| type | data |
|---|---|
| `follow` | `{ actor: {handle,name,avatar}, followers }` |
| `sub` | `{ actor, tier, months, streak, message? }` |
| `gift` | `{ actor, tier, count, recipients }` |
| `sparks` | `{ actor, amount, message? }` |
| `raid` | `{ from: {handle,name,avatar}, viewers }` (sent to the TARGET room) |
| `raid_out` | `{ target: StreamCard }` (sent to the raiding room; viewers auto-switch) |
| `redeem` | `Redemption` |
| `poll`, `poll_update`, `poll_end` | `Poll` |
| `goal` | `{ goals }` |
| `stream_update` | `{ stream }` |
| `stream_end` | `{ reason }` |
| `chat_delete` | `{ messageId }` |
| `chat_purge` | `{ accountId }` |
| `chat_clear` | `{}` |
| `settings` | `{ chatSettings }` |

Alerts are rendered on the viewer side (HTML over the video) and on the streamer HUD, not burned into the video.

---------------------------------------------------------------------------------------------------
## 3. Supabase data model

Public schema, tables prefixed `pulse_`, RLS enabled with NO policies, privileges revoked from `anon`, `authenticated`
and `public`, granted to `service_role`. No extensions are required: core `gen_random_uuid()`, core `sha256(bytea)`,
`text` handles with a unique index on `lower(handle)`. Optional `pg_cron` job (commented) sweeps stale streams and
renews subscriptions every minute; the gateway also sweeps lazily on `live.poll`.

Tables:
- `pulse_servers(id, slug unique, name, tag, color, key_hash unique, trusted, network_admin, active, created_at, last_seen)`
- `pulse_settings(key pk, value jsonb)` — row `network` holds NetworkSettings with 12 default categories:
  just-chatting (comments), street-racing (flag-checkered), police "Police & EMS" (shield-halved), crime (mask),
  business (briefcase), music (music), events (calendar-days), irl "IRL" (person-walking), gaming "Arcade" (gamepad),
  creative (palette), talk-show "Talk Shows" (microphone-lines), news (newspaper)
- `pulse_accounts(id, server_id, ref, handle (unique lower), display_name, avatar_url, banner_url, bio, accent, socials, panels,
  schedule, tags, language, mature, verified, partner, points_name 'Charge', points_icon 'bolt', chat_settings, sub_badges,
  goals, notifications_on, sparks >= 0, earnings >= 0, lifetime_earnings, followers_count, subs_count, total_streams,
  total_minutes, last_live_at, handle_changed_at, banned, ban_reason, created_at, updated_at, unique(server_id, ref))`
- `pulse_follows(follower_id, channel_id, notify, created_at)` · `pulse_subs(id, subscriber_id, channel_id, tier, months, streak,
  started_at, expires_at, auto_renew, gifted_by, unique(subscriber_id, channel_id))`
- `pulse_ledger(id bigserial, account_id, kind, sparks, earnings, money, server_id (payer's server), counterparty_id, ref, note, created_at)`
  kinds `purchase card admin cheer cheer_earn sub sub_earn gift gift_earn renew renew_earn cashout cashout_refund`
- `pulse_streams(id, channel_id, server_id, room unique, title, category, tags, language, mature, scene, vertical, quality,
  status, started_at, ended_at, last_heartbeat, viewers, peak_viewers, viewer_sum, viewer_samples, thumbnail_url,
  new_followers, new_subs, sparks, chat_messages, chatters, end_reason)`
- `pulse_chat(id bigserial, channel_id, stream_id, sender_id, server_id, kind, body, amount, meta, deleted, created_at)`
- `pulse_bans`, `pulse_mods`, `pulse_points(account_id, channel_id, points, watch_minutes)`, `pulse_rewards`,
  `pulse_redemptions`, `pulse_polls`, `pulse_poll_votes`, `pulse_activity`, `pulse_reports`, `pulse_raids`

Operator helpers: `pulse_register_server(p_slug, p_name, p_tag, p_color default '#08afa2', p_network_admin default false)
returns text` (creates or rotates the key, returns `pk_` + 48 hex ONCE; only the sha256 hex is stored) and
`pulse_server_by_key(p_key text)` (used by the gateway).

Every action `a.b` maps to one plpgsql function `pulse_act_a_b(p_server uuid, p_actor jsonb, p_params jsonb) returns jsonb`
(`p_actor` null for [S]). It does all DB logic and returns an envelope:
```
{ "ok": true, "data": {...},
  "fx": { "broadcast": [ { "room", "topic": "chat"|"event", "payload" } ],
          "token": { "room", "identity", "name", "publish", "ttl", "metadata"? },     // → data.livekit = { url, token }
          "createRoom": { "name", "emptyTimeout", "maxParticipants" },
          "deleteRoom": "pulse_<streamId>",
          "upload": { "bucket", "path", "contentType", "upsert" } } }                  // → data.uploadUrl/method/headers/publicUrl
{ "ok": false, "error": "<code>", "message": "<text>", ...extra (e.g. wait, until) }
```
The gateway authenticates, validates, calls the function, runs fx in order (createRoom → token → upload → broadcast →
deleteRoom) and merges results into `data`. For `media.upload` it passes `p_params._publicBase` =
`<SUPABASE_URL>/storage/v1/object/public/pulse-media`. A plpgsql `raise exception '<code>'` is mapped to an app error.

Economy rules:
- Sub cost = `subPrices[tier]` Sparks for `subDays` days; buying again extends from `greatest(now(), expires_at)`; tier change is
  immediate; `months` += 1 per purchase or renewal; `streak` resets if expired more than 3 days.
- The streamer earns `floor(cost * revenueShare)`; cheers earn `floor(amount * revenueShare)`; earn rows carry the payer's server.
- `cashoutable(mode)`: `all` = every server, `trusted` = trusted servers, `own` = the account's own server; eligible earn credits
  minus cashouts (plus refunds), clamped to [0, earnings].
- `pulse_renew_subs()` renews expired auto-renew subs if the subscriber has Sparks, else expires them.
- `points.tick` adds `pointsPerMinute * minutes * (subMultiplier if subbed)`.

---------------------------------------------------------------------------------------------------
## 4. Edge Function `pulse-api`

Deno, `npm:@supabase/supabase-js@2` with `SUPABASE_URL` + `SUPABASE_SERVICE_ROLE_KEY`. Secrets: `LIVEKIT_URL` (wss://),
`LIVEKIT_API_KEY`, `LIVEKIT_API_SECRET`; optional `PULSE_DEBUG`, `PULSE_PUBLIC_URL`. `index.ts` exports `handle(req, deps)`;
`lib/`: `types.ts` (Deps), `actions.ts` (registry of every action with kind + validator), `validate.ts`, `fx.ts`,
`livekit.ts` (HS256 JWT via crypto.subtle; Twirp CreateRoom/DeleteRoom/SendData/ListParticipants), `storage.ts`,
`ratelimit.ts` (per server 40/s burst 80; chat per actor 1/s burst 3), `auth.ts` (key cache 60 s, negative 10 s),
`settings.ts` (30 s cache), `db.ts`, `errors.ts`. `supabase/config.toml`: `[functions.pulse-api] verify_jwt = false`.

---------------------------------------------------------------------------------------------------
## 5. Lua server

### 5.1 Config and secrets
Gateway URL: convar `pulse_api_url`, else `Config.Network.Url`. Server key: convar named by `Config.Network.KeyConvar`
(default `pulse_server_key`), set with `set` (never `setr`). Missing → one red console error, resource stays idle,
UI shows "Network not configured".

### 5.2 `Api`
`Api.call(action, params, actor) → ok, dataOrCode, message` (PerformHttpRequest, JSON, `Config.Network.Timeout`, one retry
on network/5xx for read actions: `browse.*`, `channel.get`, `chat.history`, `wallet.get`, `server.hello`, `live.poll`,
`dash.*`, `rewards.list`, `subs.mine`, `account.me` without create). `Api.actor(src) → { ref, name } | nil`. `Api.ready()`.

### 5.3 The `api` callback
`lib.callback.register('nayzeee-streamer:api', function(src, action, params) ... end)` returns
`{ ok = true, data = ... }` or `{ ok = false, error = code, message = text }`. Per-player 8 calls/s, burst 16.
- Local handlers: `me` `{}` → `{ account: Me|nil, isAdmin, network: { ok, server, settings } }` (works with the network down),
  `account.create` `{ name? }` → `{ account }`, `stream.start`, `stream.scene` `{ scene, gearId? }` →
  `{ capture, mic, scene, vertical }`, `stream.heartbeat`, `stream.end`, `sparks.buy` `{ package }`, `cashout` `{ amount }` →
  `{ paid, earnings }`, `wallet.get` (adds `packages`, `cashoutRate`, `currency`, `currencySymbol`, `cashoutMin`,
  `cashoutDailyMax`), `sparkcard.use` `{ item }`, `shop.buy` `{ shopId, item, amount }`, `inventory.devices` →
  `{ cameras: [{ item, label, tier }], mics, laptop, tablet, sparkCards }`, `gear.place` `{ item, coords, heading }`,
  `gear.pickup` `{ id }`, `gear.mount` `{ id, item }`, `gear.unmount` `{ id }`, `gear.update` `{ id, data }`, `gear.list` →
  `{ gear }`, `viewer.set` `{ streamId|nil }`, `screen.tune` `{ key, streamId|nil }`, `screen.list`, `admin.*`
  (+ `admin.give_sparks` `{ accountId, amount }`).
  gear.update ranges: ring light `on`, `brightness` 1-20, `range` 2-12, `temperature` 2700-7500, `color` {r,g,b}|nil;
  tripod `pan` -180..180, `tilt` -45..45, `fov` 15..90, `focus` 0.5..20.
- Passthrough allowlist (actor injected): `account.update`, `account.handle_check`, `media.upload`, `browse.home`,
  `browse.live` (served from the live cache when < 20 s old), `browse.search`, `browse.following`, `channel.get`,
  `follow.set`, `sparks.cheer`, `sub.buy`, `sub.gift`, `sub.cancel`, `subs.mine`, `stream.update`, `stream.watch`,
  `chat.send`, `chat.history`, `chat.delete`, `chat.timeout`, `chat.ban`, `chat.unban`, `chat.clear`, `chat.settings`,
  `mods.list`, `mods.set`, `bans.list`, `user.card`, `rewards.list`, `rewards.save`, `rewards.delete`, `rewards.redeem`,
  `redemptions.list`, `redemptions.update`, `poll.create`, `poll.vote`, `poll.end`, `raid.start`, `dash.overview`,
  `dash.followers`, `dash.subs`, `activity.list`, `report.create`. Anything else → `bad_request`.

### 5.4 Live poller and notifications
Every `Config.Network.PollInterval` s: `live.poll { since = cursor }` → `LiveState` cache. For each `wentLive` entry notify
online players whose ref is listed (skip hidden servers; skip mature when `Config.Network.ShowMature = false`): Bridge
notify + phone notification + client event `wentLive`. Viewers: `viewer.set` records `{ streamId, since }`; every
`Config.Network.PointsInterval` s send `points.tick` for players watching at least 80% of the interval and push `points`
to each awarded player. Live streamers: `LiveState.SetStreamer(src, { streamId, channelId, scene, gearId, startedAt })`; on
`playerDropped` call `stream.end` reason `disconnect` with the cached actor. A heartbeat answer `status = "ended"` sends
`forceEnd` to the client.

### 5.5 Gear
Local table `nayzeee_streamer_gear(id INT AI PK, owner, type, item, model, x, y, z, heading, data LONGTEXT, created_at)`.
`Gear = { id, owner, ownerName, type: "tripod"|"ringlight"|"laptop", item, model, coords: {x,y,z}, heading, data }`
(tripod data `{ camera = item|nil, pan, tilt, fov, focus }`; ring light `{ on, brightness, range, temperature, color }`).
Server validates: item in inventory, player within `Config.Studio.PlaceDistance + 2.0`, per-player limit, owner (or
`Config.Studio.ShareGear`, or admin) for pickup/mount/update. Sync events `gearAdd` (Gear), `gearUpdate` (Gear),
`gearRemove` (id); clients request the list with `gear.list`. `Config.Studio.Persist = false` keeps gear in memory.
Cashout daily totals: `nayzeee_streamer_cashouts(owner, day, amount)`.

### 5.6 Items
`streamer_laptop`, `streamer_tablet`, `stream_webcam` (tier 1), `stream_camera_hd` (2), `stream_camera_cinema` (3),
`stream_mic_headset` (1), `stream_mic_usb` (2), `stream_mic_studio` (3), `stream_tripod`, `stream_ringlight`,
`spark_card_500`, `spark_card_2500`. ox_inventory items use `client = { export = 'nayzeee-streamer.useItem' }`;
ESX/QB register usable items that trigger the client event `useItem`. Spark cards are consumed server-side via `sparkcard.use`.

---------------------------------------------------------------------------------------------------
## 6. Identity
`Config.Identity = 'character'` (default): ref = `'char:' .. <ESX identifier | QB/Qbox citizenid>`. `'license'`: ref =
`'lic:' .. <license without prefix>`. `actor.name` = character full name. Channels are per server + ref; handles are
network-unique.

---------------------------------------------------------------------------------------------------
## 7. Lua client

`State = { ready, device, uiOpen, me, live: { stream, scene, gearId, capture, mic, startedAt }|nil, watching, privacy, placing, booth }`.

- Open: `/<Config.Devices.Command>` (default `pulse`) and item use. With `Config.Devices.RequireDevice` the player needs a
  laptop/tablet item or the phone app. `SendNUIMessage({ action = 'open', data = { device, view?, params? } })` + focus.
- Keybinds (`Config.Keys`): `pulse_deck` (F7) opens the Stream Deck while live, else the app; `pulse_chat` (U) focuses the
  overlay chat; `pulse_privacy` toggles the BRB card; `pulse_scene` cycles scenes.
- Scenes: `gameplay` (no scripted cam; needs a laptop item or a placed laptop within 3 m), `tripod` (own/shared tripod with
  a mounted camera within `Config.Studio.UseDistance`; cam at the lens, heading + pan/tilt, FOV; cinema tier shallow DOF with
  SetUseHiDof every frame), `handheld` (camera prop in hand, selfie cam facing the player, can walk), `phone` (phone selfie,
  vertical 9:16), `orbit` (needs tier ≥ `Config.Scenes.orbit.minTier`; slow orbit around the player). Photo booth for
  avatars/banners. Every 250 ms while live the client sends `stream:light` with the strongest lit ring light facing the subject.
- Go live: NUI `goLive` → `Camera.Check` → `Camera.Start` → api `stream.start` → `stream:start` to the NUI → NUI reports
  `streamState`/`streamStats` → client heartbeats every 15 s → `stream.end` → `stream:stop` + `stream:summary`.
  `capture = { width, height, fps, bitrate (kbps), filter: 'webcam'|'clean'|'cinema'|'phone'|'screen', tier, vertical, dof }`
  `mic = { tier, label, bitrate, highpass, lowpass, compressor, noise, gain, noiseSuppression, echoCancellation }`
- Server → client events (`nayzeee-streamer:client:<name>`): `useItem` (name), `wentLive` (StreamCard), `forceEnd` ({reason}),
  `points` ({channelId, points, total}), `gearAdd`, `gearUpdate`, `gearRemove`, `screenTune` ({key, streamId|nil}),
  `openAdmin`, `notify` (handled only by `bridge/notify.lua`).
- Exports: `useItem(data, slot)`, `IsLive()`, `IsWatching()`, `OpenApp(view, params)`.

---------------------------------------------------------------------------------------------------
## 8. NUI

Vanilla JS ES modules, no build step, ES2020. Root page `html/index.html` is always loaded with a transparent background.
Works in FiveM CEF and in a desktop browser (mock mode, §8.6). Design canvas 1920×1080 with `--s = min(innerWidth/1920,
innerHeight/1080)`; device frames scale with `transform: scale(var(--s))`. User text never goes into innerHTML.

### 8.1 Lua → NUI messages `{ action, data }`
`open {device, view?, params?}`, `close`, `me {account}`, `notify {type,title,message}`, `stream:start {stream, livekit, capture,
mic, scene, vertical}`, `stream:scene {scene, capture?, vertical?}`, `stream:card {card}`, `stream:light {level, temperature}`,
`stream:mute {muted}`, `stream:stop`, `stream:summary {summary}`, `watch:open {streamId, mode}`, `watch:stop`, `deck:open`,
`deck:close`, `chat:focus`, `gear:panel {kind, gear}`, `gear:panelClose`, `placement {active, label}`, `booth:ready {kind}`,
`booth:end`, `points {channelId, points, total}`, `wentLive {stream}`, `hud {visible}`, `shop:open {shop}`, `admin:open`.

### 8.2 NUI → Lua callbacks (`fetch('https://<resource>/<name>')`)
| callback | body | returns |
|---|---|---|
| `ready` | `{ frame }` | init payload §8.3 |
| `api` | `{ action, params }` | `{ ok, data }` / `{ ok:false, error, message }` |
| `close` | `{}` | `{ ok }` |
| `goLive` | `{ title, category, tags, language, mature, scene, gearId? }` | `{ ok, data:{ stream } }` |
| `endStream` | `{}` | `{ ok, data:{ summary } }` |
| `setScene` | `{ scene, gearId? }` | `{ ok }` |
| `setCard` | `{ card }` | `{ ok }` |
| `setMute` | `{ muted }` | `{ ok }` |
| `streamState` | `{ state, error? }` | `{ ok }` |
| `streamStats` | `{ viewers, bitrate, fps, packetLoss }` | `{ ok }` |
| `watchState` | `{ streamId|null, mode }` | `{ ok }` |
| `setFocus` | `{ focus, cursor }` | `{ ok }` |
| `deck` | `{ open }` | `{ ok }` |
| `gearPreview` | `{ id, data }` | `{ ok }` |
| `gearSave` | `{ id, data }` | `{ ok, data:{ gear } }` |
| `booth` | `{ start, kind }` | `{ ok }` |
| `buySparks` | `{ package }` | `{ ok, data:{ sparks } }` |
| `cashout` | `{ amount }` | `{ ok, data:{ paid, earnings } }` |
| `shopBuy` | `{ shopId, item, amount }` | `{ ok }` |
| `waypoint` | `{ x, y }` | `{ ok }` |
| `playFrontend` | `{ name }` | `{ ok }` |

### 8.3 Init payload
```
{ resource, locale: { ...ui strings }, brand: { name, currency, points, accent, tagline },
  config: { categories, cameras: { [item]: { tier, label } }, mics, scenes, packages: [{ sparks, price }], cashoutRate,
            currencySymbol, keys: { deck, chat }, languages, miniPlayer, screens, theme },
  me, isAdmin, network: { ok, server, settings }, live, watching, device, playerName }
```

### 8.4 Module contracts
- `core/nui.js`: `RES` (`?res=` || `GetParentResourceName()` || `window.resourceName` (lb-phone) ||
  `location.hostname.replace(/^cfx-nui-/, '')` || 'nayzeee-streamer'), `IS_FIVEM` (hostname starts with `cfx-nui-` or
  `GetParentResourceName` exists), `FRAME` ('root'|'phone'|'screen'; `?frame=`; in FiveM a frame whose `window.name` is not
  the resource name is never root), `nui(name, data)`, `api(action, params)` (resolves data, throws `ApiError {code, message}`),
  `onMessage(action, fn) → off` (window `message` events `{ action, data }`), `dispatch(action, data)`. The root frame
  relays every Lua message over `BroadcastChannel('nayzeee-streamer')`; other frames listen.
- `core/bus.js`: `on`, `once`, `emit`. Events: `chat`, `event`, `live:state`, `live:stats`, `watch:state`, `me`, `points`, `nav`,
  `mini:open {stream}`, `booth:done {url, kind}`, `booth:cancel`.
- `core/store.js`: `get`, `set`, `patch`, `on`. Keys: `init`, `me`, `device`, `network`, `live`, `watching`, `wallet`, `settings`
  (persisted to localStorage with try/catch).
- `core/router.js`: view modules `export default { name, title, icon, section, render(params, ctx) }` (or an array);
  `navigate(name, params)`, `back()`, `current()`, `onRoute(fn)`; `ctx.onLeave(fn)`.
- `core/dom.js`: `h(tag, props, ...children)`, `icon(name, cls)`, `clear`, `qs`, `qsa`.
- `core/format.js`: `num`, `money`, `duration`, `ago`, `date`, `uptime`.
- `core/i18n.js`: `t(key, fallback, vars)` — every user-visible string; the `ui` table in `locales/en.lua` is generated from these.
- `core/sound.js`: synthesized WebAudio sounds `click notify follow sub sparks raid redeem poll live error`; `setVolume`.
- `ui/components.js`: Avatar, LiveBadge, Badge, ServerTag, Button, IconButton, Chip, Input, Textarea, Select, Toggle, Slider,
  Tabs, Frame, Section, Stat, StreamCard, ChannelCard, ChannelRow, Empty, Skeleton, Spinner, LineChart, BarChart, Sparkline,
  Modal, openModal, confirm, toast, menu, ColorSwatches, KeyCap, ProgressBar, Countdown, SubBadgeIcon.
- `engine/publisher.js`: `startStream`, `updateCapture`, `setCard`, `setLight`, `setMuted`, `stopStream`, `stats`, `micLevel`,
  `captureStill`, `isLive`. `engine/viewer.js`: `watch({ livekit, stream, container, volume, muted }) → Session`.
  `engine/uploader.js`: `uploadImage(blob, { kind, streamId }) → publicUrl`. `engine/gameview.js`: `createGameView(canvas)`.

### 8.5 Routes
Browse: `home`, `browse`, `following`, `search`, `channel`, `watch`. Dashboard: `dash`, `dash-analytics`, `dash-community`,
`dash-earnings`, `dash-interactions`. Account: `onboarding`, `profile`, `wallet`, `settings`, `shop`, `admin`. Dev: `_kitchen`.
Devices: `laptop` (framed laptop screen with sidebar), `tablet` (bezel), `phone` (mobile layout with a bottom tab bar; in our own
frame bottom-right, or filling a phone app iframe).

### 8.6 Mock mode
Outside FiveM, `nui()` routes to `mock/mock.js` (`handleNui(name, data)`, `startMock({ dispatch, bus })`) which implements every
callback and action with sample data. `index.html?device=laptop|tablet|phone&view=<route>&me=1` opens a view directly. A
`livekit.url` starting with `mock://` means demo mode: the viewer shows an animated demo canvas and the publisher captures
locally without connecting.

### 8.7 Game capture (verified in FiveM source)
- Current builds inject `window.CfxGameViewRenderer` into every frame and expose `gl.CFX_BIND_GAME_VIEW` on WebGL2
  contexts. Bind the game to a texture with `texParameterf(TEXTURE_2D, TEXTURE_WRAP_T, gl.CFX_BIND_GAME_VIEW)` then reset
  WRAP_T to CLAMP_TO_EDGE; quad (-1,-1),(1,-1),(-1,1),(1,1) with texcoords (0,1),(1,1),(0,0),(1,0).
- Older builds: WebGL1 hook — after setting MAG/MIN NEAREST and WRAP_S CLAMP, set WRAP_T to CLAMP_TO_EDGE, MIRRORED_REPEAT,
  REPEAT, then reset to CLAMP_TO_EDGE; texcoords (0,0),(1,0),(0,1),(1,1).
- The frame excludes NUI (GTA's own HUD is included). `canvas.captureStream(fps)` works; wait ~3 frames first.
- `getUserMedia({ audio })` shows FiveM's in-game prompt "Capture your microphone" with an Allow button; remembered per
  server + resource.
- Phones: `SendNUIMessage` only reaches our top-level frame. A copy of our page inside a phone iframe gets updates through the
  phone's push API (`SendCustomAppMessage`, `SendAppMessage`, `NuiSendMessage`) as window `message` events, the
  BroadcastChannel relay, and refetching on focus. NUI callback strict mode (default on for GTAV Enhanced) only allows our own
  origin to call our callbacks, which our frames satisfy.

---------------------------------------------------------------------------------------------------
## 9. Shared Lua globals

Shared: `L(key, ...)`, `DebugPrint(...)`, `Utils` (`Round`, `TableCopy`, `Clamp`, `Trim`, `ToVec3`, `FromVec3`,
`GetItemConfig(item) → { kind, tier?, cfg, sparks? }`, `AllItems`, `ItemsOfKind`, `ItemLabel`, `ErrorText(code)`, `IsFinite`,
`PositiveInt`, `Contains`, `Count`, `Distance`, `RotateOffset(offset, heading)`, `LocaleTable`, `Print(level, msg)`),
`PhoneBridges`.

Bridge server: `Framework`, `GetCore`, `GetPlayerObject`, `IsLoaded`, `IsAdmin`, `GetIdentifier`, `GetLicense`, `GetName`,
`GetRef`, `GetSourceFromIdentifier`, `GetSourceFromRef(ref)`, `GetPlayers`, `LoadedPlayers`, `GetMoney`, `AddMoney`,
`RemoveMoney`, `GetItemCount`, `HasItem`, `AddItem`, `RemoveItem`, `CanCarry`, `RegisterUsableItem`, `GetItemLabel`,
`OnPlayerLoaded`, `OnPlayerUnloaded`, `Notify(src, message, type, title)`.
Bridge client: `Framework`, `GetCore`, `IsLoaded`, `OnLoaded`, `OnUnloaded`, `Notify(message, type, title)` (sends the NUI
`notify` while the app is open), `ShowTextUI`, `HideTextUI`, `IsTextUIOpen`.
Target (client): `System`, `AddLocalEntity(entity, options)`, `RemoveLocalEntity(entity, names?)`, `AddSphere(name, coords,
radius, options)`, `RemoveZone(name)`; options `{ name, label, icon, distance, onSelect(entity), canInteract(entity) }`.
Phone (client): `Phone.Name()`, `Phone.Register()`, `Phone.Notify(title, message, icon)`, `Phone.IsOpen()`, `Phone.Open(view)`,
`Phone.Send(action, data)`; (server) `Phone.NotifyPlayer(src, title, message, icon)`.

Server modules: `Api`, `Handlers.Register(action, fn(src, params, actor) → table)`, `Handlers.Ok(data)`, `Handlers.Err(code, msg)`,
`LiveState.SetStreamer/GetStreamer/ClearStreamer/GetCache/Network`, `GearServer.Get(id)`, `GearServer.FindNear(coords, type,
maxDist, owner?)`.
Client modules: `Camera.Check(scene) → ok, err, info`, `Camera.Start(scene, opts) → ok, err`, `Camera.Stop()`, `Camera.Current()`,
`Camera.StartBooth(kind)`, `Camera.StopBooth()`, `Camera.LightFactor() → level, temperature`, `Camera.Preview(gearId, data)`;
`GearClient.Get/All/Nearest(type, maxDist, filter)/ApplyLocal/Set/Remove`; `Placement.Start({ model, item, label, onConfirm(coords,
heading), onCancel }) → bool`, `Placement.Active()`; `Devices.Open(kind, opts)/Close/IsOpen`; `Stream.IsLive/GoLive/SetScene/End/ForceEnd`;
`Viewer.IsWatching()`; `UseItem(name)`.
DUI screen page URL: `https://cfx-nui-<resource>/html/screen.html#` + urlencoded JSON `{ url, token, stream, volume }`.

Error codes with locale strings beyond §2.2: `network`, `not_configured`, `scene_disabled`, `no_device`, `no_item`,
`invalid_item`, `gear_limit`, `not_owner`, `occupied`, `not_live`, `already_live`, `no_money`, `cant_carry`, `invalid_amount`,
`cashout_disabled`, `daily_limit`, `shop_closed`, `busy`, `unknown`, `no_tripod`, `no_camera`, `too_far`, `no_laptop`, `need_tier`.
