# nayzeee-multicharacter v2 — build contract

Single source of truth for the client Lua, server Lua and the React NUI. Every name below is
exact: keep function names, callback names, message actions and field names identical.

---------------------------------------------------------------------------------------------
## 0. Hard rules

* Every Lua file starts with `if not NAYZEEE_LOCK_OK then return end` (see `lock.lua`).
* Lua 5.4 (`lua54 'yes'`), ox_lib (`lib.callback`, `lib.requestModel`, ...), oxmysql (`MySQL.*.await`).
* **0.00 resmon while playing.** Every loop/thread must end when the lobby closes. No
  `lib.points` `nearby`, no per-frame threads outside the lobby/cutscene. Use `Wait(0)` loops
  only while `Main.open` (lobby) or a cutscene runs.
* All lobby entities are **local** (`CreatePed/CreateObject/CreateVehicle` with network = false)
  and tracked so `Scene.Teardown()` deletes every one of them. Player sits in a private routing
  bucket while in the lobby (server).
* Peds are placed with ground snapping (see §6.3) – never trust a config z blindly.
* Anim dicts stay loaded while the lobby is open (`U.Anim` keeps a refcount set and
  `U.ReleaseAnims()` unloads them on teardown). Never `RemoveAnimDict` right after `TaskPlayAnim`.
* NUI: **never use `backdrop-filter`** (renders as black boxes in FiveM CEF). Glass is faked with
  gradients, 1px inner highlights and a noise layer.
* Server never trusts the client: ownership of every charid is checked against the session.

---------------------------------------------------------------------------------------------
## 1. Folder layout & load order (fxmanifest)

```
shared:  lock.lua, @ox_lib/init.lua, config/config.lua, config/themes.lua, config/moods.lua,
         config/poses.lua, config/weapons.lua, config/pets.lua, config/spawns.lua,
         config/nationalities.lua, locales/*.lua, shared/utils.lua, shared/framework.lua,
         shared/math.lua
server:  @oxmysql/lib/MySQL.lua, config/server.lua,
         bridge/server/common.lua, bridge/server/esx.lua, bridge/server/qb.lua,
         bridge/server/housing.lua, bridge/server/inventory.lua, bridge/server/pets.lua,
         server/db.lua, server/logs.lua, server/slots.lua, server/validate.lua,
         server/buckets.lua, server/characters.lua, server/weapons.lua, server/squads.lua,
         server/main.lua, server/commands.lua, server/exports.lua
client:  bridge/client/framework.lua, bridge/client/appearance.lua, bridge/client/world.lua,
         bridge/client/pets.lua,
         client/utils.lua, client/settings.lua, client/audio.lua, client/camera.lua,
         client/lights.lua, client/scene.lua, client/actors.lua, client/couple.lua,
         client/plates.lua, client/cutscene.lua, client/spawn.lua, client/create.lua,
         client/start.lua, client/main.lua, client/nui.lua, client/relog.lua, client/editor.lua
ui_page: web/dist/index.html   (Vite build output, committed)
files:   web/dist/index.html, web/dist/assets/*.*, web/dist/sounds/*.*
```

Client module tables (globals): `U, Settings, Audio, Cam, Lights, Scene, Actors, Couple,
Plates, Cutscene, Spawn, Create, Start, Main, Editor, ClientBridge, Appearance, World, PetBridge`.
Server: `Bridge, DB, Logs, Slots, Validate, Buckets, Characters, Weapons, Squads, Sessions`.
Shared: `NZ` (utils), `NZ.Rel(base, offset)` math helpers in shared/math.lua.

---------------------------------------------------------------------------------------------
## 2. Shared math — "rel space" (shared/math.lua)

Theme layouts are authored relative to the **main slot** `vec4` (x, y, z, heading).
`offset = vec3(right, forward, up)` where *forward* is the direction the main ped faces.

```lua
NZ.Fwd(h)            -> vec3 forward unit vector for heading h  ( -sin(h), cos(h), 0 )
NZ.Right(h)          -> vec3 right unit vector                  (  cos(h), sin(h), 0 )
NZ.Rel(base, off)    -> vec3 world position of rel offset `off` from vec4 `base`
NZ.RelH(base, off, dh) -> vec4 (world pos, base.w + (dh or 0))   -- for peds/props/vehicles
NZ.HeadingTo(from, to) -> heading (deg) looking from vec3 `from` to vec3 `to`
```
Config values that may be either absolute or relative use this convention:
`{ coords = vec3/vec4 }` = absolute world, `{ offset = vec3, heading = dh }` = relative.

---------------------------------------------------------------------------------------------
## 3. Database (server/db.lua auto-creates; sql/install.sql mirrors it)

```sql
CREATE TABLE IF NOT EXISTS `multichar_characters` (
  `charid`      VARCHAR(64)  NOT NULL,
  `owner`       VARCHAR(64)  NOT NULL,
  `theme`       VARCHAR(32)  NULL,
  `mood`        VARCHAR(32)  NULL,
  `pose`        VARCHAR(32)  NULL,
  `couple_pose` VARCHAR(32)  NULL,
  `weapon`      VARCHAR(64)  NULL,      -- 'auto' | 'none' | 'WEAPON_X'
  `pet`         VARCHAR(32)  NULL,      -- Config.Pets.list id or NULL
  `pet_name`    VARCHAR(24)  NULL,
  `nationality` VARCHAR(48)  NULL,
  `backstory`   VARCHAR(600) NULL,
  `favorite`    TINYINT(1)   NOT NULL DEFAULT 0,
  `disabled`    TINYINT(1)   NOT NULL DEFAULT 0,
  `created_at`  INT UNSIGNED NULL,
  `last_played` INT UNSIGNED NULL,
  `playtime`    INT UNSIGNED NOT NULL DEFAULT 0,
  PRIMARY KEY (`charid`), KEY `owner` (`owner`)
);
CREATE TABLE IF NOT EXISTS `multichar_slots` (
  `owner` VARCHAR(64) NOT NULL, `extra` INT NOT NULL DEFAULT 0, PRIMARY KEY (`owner`)
);
CREATE TABLE IF NOT EXISTS `multichar_squads` (
  `id`             INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `sender`         VARCHAR(64) NOT NULL,             -- charid
  `target`         VARCHAR(64) NOT NULL,             -- charid
  `type`           ENUM('squad','couple') NOT NULL DEFAULT 'squad',
  `status`         ENUM('pending','accepted') NOT NULL DEFAULT 'pending',
  `pending_type`   ENUM('squad','couple') NULL,     -- requested switch, waiting on the other side
  `pending_by`     VARCHAR(64) NULL,                 -- charid that asked for the switch
  `sender_slot`    TINYINT UNSIGNED NULL,            -- where TARGET stands in SENDER's lobby (2..4)
  `target_slot`    TINYINT UNSIGNED NULL,            -- where SENDER stands in TARGET's lobby (2..4)
  `sender_visible` TINYINT(1) NOT NULL DEFAULT 1,
  `target_visible` TINYINT(1) NOT NULL DEFAULT 1,
  `created_at`     INT UNSIGNED NOT NULL,
  `updated_at`     INT UNSIGNED NOT NULL,
  PRIMARY KEY (`id`), UNIQUE KEY `pair` (`sender`,`target`), KEY `target` (`target`)
);
CREATE TABLE IF NOT EXISTS `multichar_codes` (       -- redeem codes / tebex (kept from v1)
  `code` VARCHAR(64) NOT NULL, `slots` INT NOT NULL DEFAULT 1, `uses` INT NOT NULL DEFAULT 1,
  `used` INT NOT NULL DEFAULT 0, `created_at` INT UNSIGNED NULL, PRIMARY KEY (`code`)
);
```
Rules: a character has at most **one accepted couple** link; at most `Config.Squad.maxLinks`
(default 3) accepted links total (couple included). Couple partner always stands in slot 2.

---------------------------------------------------------------------------------------------
## 4. Data shapes

### 4.1 Character (server → client, `nzm:boot` / `nzm:refresh`)
```lua
{
  id, slot, firstname, lastname, name, dob ('YYYY-MM-DD'), age, gender ('m'|'f'),
  nationality, height, backstory, phone,
  job = { name, label, grade, gradeLabel }, cash, bank,
  lastPlayed, playtime, createdAt, favorite, disabled, locked,
  model, skin,                                     -- client only, stripped before NUI
  prefs  = { theme, mood, pose, couplePose, weapon, pet, petName },   -- raw saved values (may be nil)
  weapon = { name, label, class, components = { hash... }, tint } | nil,  -- RESOLVED showcase weapon
  weapons = { { name, label, class } ... },        -- what this char may pick (per WeaponShowcase.mode)
  pet    = { id, model, name } | nil,              -- RESOLVED pet
  pets   = { 'pug', 'husky' ... },                 -- pet ids this char may pick
}
```
### 4.2 Squad (server → client, `nzm:squad:get`)
```lua
{
  links = { {
    id, type = 'squad'|'couple', slot = 2..4, visible = bool,       -- my side of the link
    pendingType = nil|'squad'|'couple', pendingByMe = bool,
    other = { id, name, job = { label }, online = bool,
              model, skin, gender,                                  -- client only
              prefs = { pose, couplePose, weapon }, weapon = <resolved weapon|nil> },
  } ... },
  incoming = { { id, type, from = { id, name }, at } ... },          -- pending, I am target
  outgoing = { { id, type, to   = { id, name }, at } ... },          -- pending, I am sender
}
```
### 4.3 Boot data (`nzm:boot`)
```lua
{ loaded = bool, error = string|nil,
  characters = { Character... },
  slots = { total, used, max, base, extra },
  canDelete = bool, online = n, maxPlayers = n,
  selected = charid|nil,              -- last played
  relog = bool }
```

---------------------------------------------------------------------------------------------
## 5. Server API

### 5.1 lib.callback (client → server)
| name | args | returns |
|---|---|---|
| `nzm:boot` | – | BootData (puts player in lobby bucket) |
| `nzm:refresh` | – | BootData (no bucket change) |
| `nzm:squad:get` | charId | Squad |
| `nzm:squad:search` | charId, query | `{ { id, name, online } ... }` (max 10; excludes own chars & linked) |
| `nzm:squad:request` | charId, targetId, type | `{ ok, msg }` |
| `nzm:squad:respond` | charId, linkId, accept(bool) | `{ ok, msg }` (handles new requests AND type switches) |
| `nzm:squad:remove` | charId, linkId | `{ ok }` (cancel outgoing / remove accepted / decline) |
| `nzm:squad:switch` | charId, linkId, type | `{ ok, msg }` (asks the other side) |
| `nzm:squad:slot` | charId, linkId, slot(2..4) | `{ ok }` (swaps with whoever held that slot) |
| `nzm:squad:visible` | charId, linkId, bool | `{ ok }` |
| `nzm:pref` | charId, key, value | `{ ok, msg, character = Character }` key ∈ theme, mood, pose, couplePose, weapon, pet, petName, favorite, backstory |
| `nzm:play` | charId | `{ ok, msg, skin, model, gender, spawn = SpawnOption[]|nil, mode = 'selector'|'last'|'first'|'custom' }` |
| `nzm:spawn` | optionId or 'first'/'last' | `{ coords = vec4 }` or nil |
| `nzm:create` | slot, form | `{ ok, errors = { field = msg }, msg, charId, gender }` |
| `nzm:delete` | charId, typedName | `{ ok, msg }` |
| `nzm:redeem` | code | `{ ok, msg }` |
| `nzm:handoff` | – | true (custom spawn resource) |

SpawnOption: `{ id, kind = 'last'|'house'|'city'|'first', label, desc, icon, coords = vec4 }`
(coords stays client-side; NUI gets id/kind/label/desc/icon only).

### 5.2 Server events (net)
* `nzm:server:spawned` (client → server) — player is in the world: bucket 0, stage 'playing'.
* `nzm:server:relog` / `nzm:server:quit` (kept from v1).
* `nzm:client:open` (server → client) relog into the lobby.
* `nzm:client:squadInvite` (server → client) `(fromName, type, linkId)` while the target is
  PLAYING: client shows `lib.alertDialog`, answers with `nzm:server:squadAnswer (linkId, accept)`.
* `nzm:client:squadChanged` (server → client) `(charId)` — any link of a char this player owns
  changed; if that char is selected in the lobby, client refetches `nzm:squad:get`.
* `nzm:client:notify` `(msg, type)`.

---------------------------------------------------------------------------------------------
## 6. Client behaviour

### 6.1 Flow
1. `Main.Boot(relog)`: fade out, HUD off, `nzm:boot`, choose initial character
   (`selected` → favorite → first), `Scene.Load(themeFor(char))`, `Actors.Show(char, squad)`.
2. If `Config.StartScreen.enabled and not relog`: `Start.Show()` — camera `theme.cameras.start`
   (slow orbit), NUI `start`. NUI posts `startContinue` → `Start.Continue()`.
3. `Main.OpenLobby()`: NUI `lobby` payload, NUI focus, camera → `Config.Camera.defaultMode`.
4. Selecting another character (`select`): theme differs → fade + `Scene.Load` (rebuild),
   else `Actors.SwapMain(char)` with the walk-in entrance. Squad refetched for that char.
   Empty unlocked slot → creation silhouette (`Create.Start`).
5. Prefs: `previewPref` (live, not saved) / `setPref` (saved; server returns updated Character).
   theme → rebuild scene; mood → `Lights.SetMood`; pose/couplePose/weapon/pet → re-render actors.
6. `play` → `nzm:play` → `Appearance.ApplyPlayer` (player ped still hidden) →
   spawn selector (NUI `spawn`, aerial preview camera `Cam.Aerial`) or direct.
7. `spawnConfirm` → `nzm:spawn` → NUI `cutscene {on=true}` → camera back to lobby (refocus +
   stream) → `Cutscene.Run(theme)` → at `fadeAt` fade to black → `Spawn.Enter(coords)`.
8. `Spawn.Enter`: teardown everything (entities, pets, weapons, props, cams, lights, timecycle,
   audio), `TriggerServerEvent('nzm:server:spawned')`, teleport (ground-safe), visible, unfreeze,
   HUD on, framework spawned events, fade in. NUI `close`.
9. New character: `createSubmit` → `nzm:create` → appearance editor in the world
   (`Config.Creation.coords`) → spawn (selector or first spawn), **no departure cutscene**.

### 6.2 Actors (client/actors.lua)
Slot 1 = selected character. Slots 2..4 = accepted, visible squad links (couple in slot 2).
`pet` slot = character's pet. Each actor: `{ ped, slot, kind = 'self'|'couple'|'squad'|'ghost',
char|other, prop = {entity...}, weapon = name|nil }`.
Pose resolution per actor: couple pose active (slot 1 + slot 2 couple) → `Couple.Play` (both
unarmed, props cleared) → weapon set → weapon class hold anim → pose (with props) → theme
slot default pose.

### 6.3 Ground snapping (U.Ground)
Shape-test down from z+1.2 then z+4.0 (flags 1|16, ignore player), fallback
`GetGroundZFor_3dCoord`; root = floor + `Config.Scene.footHeight` (1.0). Interiors are pinned
(`PinInteriorInMemory` + `IsInteriorReady`) and collision requested before placing.

### 6.4 Camera modes
`squad` (whole lobby), `duo` (slot 1 + 2 when couple pose), `body` (full-body outfit of
selected actor), `face` (upper body). Theme may override any mode with
`cameras[mode] = { offset, lookAt, fov }` (rel space). Idle: subtle sway (`ShakeCam`
'HAND_SHAKE') + slow dolly drift between two close points. DoF on body/face/duo.

---------------------------------------------------------------------------------------------
## 7. NUI protocol

### 7.1 Lua → NUI: `SendNUIMessage({ action = <name>, data = <table> })`
| action | data |
|---|---|
| `start` | `{ serverName, playerName, logo, prompt, socials = { {icon, label} } }` show start screen |
| `lobby` | LobbyPayload — show lobby |
| `data` | LobbyPayload — refresh without changing view |
| `select` | `{ slot }` |
| `squad` | SquadNui (Squad without skins; `other.prefs` dropped) |
| `plates` | `{ items = { { key, x, y, visible, name, sub, badge = 'self'|'partner'|'squad'|'pet', online = true|false|nil } } }` x/y are 0..1 screen |
| `camera` | `{ mode }` |
| `busy` | `{ on, text }` |
| `toast` | `{ type = 'success'|'error'|'info'|'warning', text }` |
| `create` | `{ slot }` creation panel open (camera already moved) |
| `spawn` | `{ options = { {id, kind, label, desc, icon} }, selected }` |
| `cutscene` | `{ on }` — hide everything (letterbox bars allowed) |
| `hide` | `{}` hide all UI (appearance editor etc.) |
| `close` | `{}` lobby finished |
| `audio` | `{ ambience = themeId|nil, muted }` start/stop procedural ambience |
| `settings` | Settings table |

LobbyPayload:
```ts
{ characters: CharacterNui[], slots: { total, used, max, shown }, selected: number,
  canDelete: boolean, theme: string, mood: string, camera: string,
  squad: SquadNui, online: number, maxPlayers: number }
```
CharacterNui = Character without `skin`, `model`, `weapon.components`.
`slots.shown` = how many slot rows the UI lists (used + 1 free + locked teaser, ≤ max).

### 7.2 NUI → Lua: `fetch('https://<resource>/<name>', POST json)` → JSON reply
| name | body | reply |
|---|---|---|
| `ready` | – | UiConfig |
| `startContinue` | – | true |
| `select` | `{ slot }` | true |
| `camera` | `{ mode }` | true |
| `previewPref` | `{ slot, key, value }` | true |
| `setPref` | `{ slot, key, value }` | `{ ok, msg }` |
| `play` | `{ slot }` | true (async; Lua sends `spawn` / toast) |
| `spawnHover` | `{ id }` | true |
| `spawnConfirm` | `{ id }` | `{ ok }` |
| `createStart` | `{ slot }` | `{ ok }` |
| `createGender` | `{ gender }` | true |
| `createCancel` | – | true |
| `createSubmit` | `{ form }` | `{ ok, errors, msg }` |
| `delete` | `{ slot, confirm }` | `{ ok, msg }` |
| `squadSearch` | `{ query }` | `{ results }` |
| `squadRequest` | `{ target, type }` | `{ ok, msg }` |
| `squadRespond` | `{ id, accept }` | `{ ok, msg }` |
| `squadRemove` | `{ id }` | `{ ok }` |
| `squadSwitch` | `{ id, type }` | `{ ok, msg }` |
| `squadSlot` | `{ id, slot }` | `{ ok }` |
| `squadVisible` | `{ id, visible }` | `{ ok }` |
| `settings` | `{ settings }` | Settings |
| `sound` | `{ name }` | true (Lua plays a frontend sound if `Config.Audio.frontend`) |
| `redeem` | `{ code }` | `{ ok, msg }` |
| `quit` | – | true |

UiConfig (reply of `ready`):
```ts
{ version, locale: Record<string,string>, ui: Config.UI subset (serverName, logo, accent,
  accents, socials, keys), start: Config.StartScreen,
  themes: { id, label, description, icon, category, palette: [string,string,string] }[],
  moods: { id, label, icon, swatch }[],
  poses: { id, label, icon, category, prop: boolean }[],
  couplePoses: { id, label, icon }[],
  pets: { id, label, icon, kind }[],
  weapon: { mode, allowNone, allowAuto },
  registration: { nameMin, nameMax, minAge, maxAge, height, nationality, backstory, genders },
  nationalities: string[], cameraModes: string[],
  squad: { enabled, maxLinks, searchMin, couples },
  audio: { ambience, uiSounds }, settings: Settings }
```
Settings (client KVP, `client/settings.lua`):
`{ scale = 1.0, muted = false, uiVolume = 0.6, ambientVolume = 0.35, sway = true, dof = true,
   plates = true, perf = false, bars = true }`

---------------------------------------------------------------------------------------------
## 8. Departure timeline (Config.LobbyThemes[id].departure)

```lua
departure = {
  duration = 9000,     -- hard cap (ms) – runner forces the fade at this point
  fadeAt   = 7600,     -- ms when DoScreenFadeOut starts
  fadeTime = 900,
  camera = {           -- multi-point track, rel space of the main slot; time = interp ms from previous point
    { offset = vec3(...), lookAt = vec3(...), fov = 40.0, time = 0 },
    { offset = vec3(...), lookAt = vec3(...), fov = 34.0, time = 2600, follow = 'vehicle1'|'main'|nil },
  },
  steps = {            -- fired at `at` ms (sorted); unknown `do` = ignored with a debug print
    { at = 0,    ['do'] = 'goodbye' },                    -- couple/squad partners wave, couple pose released
    { at = 0,    ['do'] = 'holster' },                    -- clear weapon + handheld props on main
    { at = 300,  ['do'] = 'enterVehicle', vehicle = 1, seat = -1, speed = 1.2 },
    { at = 300,  ['do'] = 'petEnter',     vehicle = 1, seat = 0 },
    { at = 3600, ['do'] = 'lights',       vehicle = 1 },
    { at = 3800, ['do'] = 'engine',       vehicle = 1 },
    { at = 4400, ['do'] = 'drive',        vehicle = 1, to = vec3(0.0, 40.0, 0.0), speed = 9.0 },
    { at = 0,    ['do'] = 'rotors',       vehicle = 1 },
    { at = 4000, ['do'] = 'fly',          vehicle = 1, to = vec3(0.0, 60.0, 35.0), speed = 12.0 },
    { at = 4000, ['do'] = 'taxi',         vehicle = 1, to = vec3(0.0, 120.0, 0.0), speed = 14.0 },
    { at = 0,    ['do'] = 'walkTo',       to = vec3(...), speed = 1.0 },
    { at = 0,    ['do'] = 'anim',         target = 'main', pose = 'phone', time = 2000 },   -- a Config.Poses id (props included) or dict/clip/flag; time = ms then cleared
    { at = 0,    ['do'] = 'petFollow' },                    -- pet unfreezes and follows the main ped (TaskFollowToOffsetOfEntity)
    { at = 0,    ['do'] = 'ptfx',         asset = 'core', name = 'ent_dst_dust', offset = vec3(...), scale = 1.5, entity = 'vehicle1' },
    { at = 0,    ['do'] = 'sound',        name = 'NAV_UP_DOWN', set = 'HUD_FRONTEND_DEFAULT_SOUNDSET' },
    { at = 0,    ['do'] = 'doors',        vehicle = 1, open = { 0 } },
  },
}
```
Vehicles may define `crew = { { model = 's_m_m_pilot_02', seat = -1 }, ... }` — spawned at build,
`SetPedStayInVehicleWhenJacked`, invisible to nameplates; the crew drives/flies for `drive`/`fly`/`taxi`
when the main character is not in the driver seat. `enterVehicle` passes the exact seat and sets
`SetPedConfigFlag(ped, 184, true)` so no auto-shuffle to the driver seat.

Step targets: `target = 'main'|'partner'|'pet'` (default main). `vehicle = n` = n-th entry of the theme's
`vehicles`. `to`/`offset` are rel space of the main slot. `entity = 'vehicle1'|'main'` attaches ptfx.
Camera point `follow = 'vehicle1'|'main'`: after reaching that point the camera keeps pointing at the
entity (PointCamAtEntity) until the fade.

---------------------------------------------------------------------------------------------
## 9. Theme data (config/themes.lua) — what the client reads
`Config.LobbyThemes[id] = { order, label, description, icon, category, palette, main (vec4), interior,
weather, hour, minute, mood, moods, timecycle, slots = { [2..4] = placement }, pet = placement,
poses = { [slot] = poseId }, props = { { model, offset, heading, collision } }, vehicles = { { model,
offset, heading, color = {p,s}, livery, extras, mods, lights, doorsOpen, crew = { { model, seat } } } },
lights = { tint, scale, rig, extra }, cameras = { start|squad|duo|body|face = { offset, lookAt, fov } },
ambience = { preset, url }, departure = §8 }` — placement = `{ offset, heading }` or `{ coords }`,
resolve with `NZ.Place(main, placement)`.
Other config: `Config.Moods` (array), `Config.Poses` (array), `Config.CoupleAnimations` (array),
`Config.GoodbyeAnim`, `Config.WeaponShowcase`, `Config.Pets`, `Config.Camera`, `Config.Lighting`,
`Config.Audio`, `Config.Squad`, `Config.Spawn`, `Config.StartScreen`, `Config.Scene`, `Config.UI`.
Shared helpers in shared/utils.lua: `NZ.T, NZ.Decode, NZ.Truthy, NZ.Vec, NZ.Copy, NZ.Trim,
NZ.Capitalize, NZ.Theme, NZ.MoodById, NZ.PoseById, NZ.CoupleById, NZ.PetById, NZ.ThemeIds,
NZ.WeaponClass`; shared/math.lua: `NZ.Fwd, NZ.Right, NZ.Rel, NZ.RelH, NZ.Place, NZ.HeadingTo, NZ.Lerp`.

---------------------------------------------------------------------------------------------
## 10. In-flight themes (theme `skydive`)

A theme with `flight` is a moving lobby:
* `vehicles[flight.vehicle]` with `airborne = true` is spawned at `main` + altitude, engine on,
  `SetHeliBladesFullSpeed`, not frozen; its crew pilot loops `flight.route` (TaskHeliMission goto the next
  point when within ~60 m, speed `flight.speed`). The thread lives only while the lobby is open.
  `SetFocusEntity(heli)` so the city streams under it; on teardown `ClearFocus`.
* `theme.seats[slot]` (instead of `slots`): actors are `AttachEntityToEntity(ped, heli, 0, offset, rotation,
  false, false, false, false, 2, true)` and play `seats[slot].anim` (sitting). Weapons/props/poses still apply on top
  only if the pose is upper-body (flag 49) — otherwise the seat anim wins. `pets = false` → no pet.
* `cameras.attach = 'vehicle1'`: every camera offset/lookAt is VEHICLE-local; cams use `AttachCamToEntity`
  + `PointCamAtEntity(cam, heli, lookAt)` (or PointCamAtCoord recomputed). Camera points in `departure.camera`
  may set `attach = 'vehicle1'|'main'` the same way (chase cam on the falling ped).
* Lights follow the live position/heading of the main actor every frame (true for every theme).
* Ground snapping is skipped for attached actors.
* New departure steps: `jump` (detach main, give `GADGET_PARACHUTE`, small push away from the door
  (ApplyForceToEntity / SetEntityVelocity), `TaskSkyDive(ped, true)`), `squadJump` (same for squad actors,
  `spacing` ms apart), `parachute` (`ForcePedToOpenParachute`, or `TaskParachute(ped, true, false)`).
* `departure.arrival = { anim = {dict, clip, flag}, time }` → after `Spawn.Enter` teleports the player and
  BEFORE the fade-in, play that anim on the player ped (if the dict loads), clear it after `time` ms.
  Works for any theme.
* Spawn selector previews move the camera away: on confirm, refocus the heli (SetFocusEntity) and wait
  ~600 ms before the cutscene.

---------------------------------------------------------------------------------------------
## 11. Seasonal / holiday themes (config/holidays.lua, Config.Seasonal)

Holiday themes are ordinary `Config.LobbyThemes` entries with two extra fields:
* `holiday = { month = 1..12, from = 'MM-DD'|nil, to = 'MM-DD'|nil }` — the window it is "in season"
  (default: the whole month; `from > to` wraps the year end).
* `decor = 'snow'|'fireworks'|'hearts'|'clover'|'petals'|'confetti'|'rainbow'|'sparks'|'embers'|'leaves'|'bats'|'harvest'`
  — the UI overlay + card art style.

Server (`server/seasons.lua`, global `Seasons`): `Seasons.Now()` → `{ month, day, active = themeId|nil,
available = { [themeId] = true } }` from the SERVER clock (`os.date('*t')`), honouring
`Config.Seasonal.availability` ('season' = only in its window ± `graceDays`, 'always'). A non-holiday
theme is always available.
* Theme resolution (server fills `prefs.theme`): saved pref if available → active holiday when
  `Config.Seasonal.autoTheme` (before `autoByJob` when `overrideJob`, after otherwise) → `autoByJob` → `defaultTheme`.
  `Config.Seasonal.force = true` puts EVERY character in the active holiday during its window.
* `nzm:pref theme` rejects an unavailable holiday theme (`t_invalid`).
* BootData + LobbyPayload gain `season = { month, active, available = { themeId... } }`.

UiConfig `themes[]` entries gain `holiday` (month number|nil), `decor`, and the UI shows: month badge
(JAN..DEC) on holiday cards, a "Seasonal" category filter, locked cards ("In season Dec 1 – Dec 31") when
not available and `Config.Seasonal.showLocked`, hidden otherwise. UiConfig gains
`seasonal = { enabled, overlay, showLocked }`.

UI overlay: while `view === 'lobby'` and the CURRENT theme has `decor` and `seasonal.overlay` and
`!settings.perf` and `settings.overlay !== false`, a lightweight full-screen canvas draws that decor's
particles (snow drift, falling petals/leaves/hearts/clover, confetti bursts, rising embers/sparks, bats,
firework sparkles). Paused/unmounted in any other view; ≤ 120 particles; requestAnimationFrame only while
mounted. Settings gains `overlay = true`.

## 12. Ambient scene FX (theme.fx)

`theme.fx = { { asset, name, offset = vec3 (rel), jitter = vec3, scale, color = {r,g,b}|nil,
               every = { min, max } (ms, non-looped bursts) | looped = true } ... }`
Client `Scene.StartFx()` after build / `Scene.StopFx()` on teardown: one thread while `Main.open`,
bursts via `UseParticleFxAsset` + `StartParticleFxNonLoopedAtCoord` (+ `SetParticleFxNonLoopedColour`
r/g/b 0..1 before the call), looped via `StartParticleFxLoopedAtCoord` (tracked, removed on stop).
Assets requested once, released on stop. Skipped entirely in performance mode. Rel offsets use the
theme main with z measured from the floor (like props), or vehicle-local for in-flight themes.

## 13. Housing spawns & "wake up at home" (config/housing.lua: Config.Housing, Config.WakeUp)

Server `Housing.Get(src, charId)` → list of `{ id, label, desc, coords = vec4 (door / entrance),
system = 'qb-houses'|'qs-housing'|'ps-housing'|'qbx_properties'|'qb-apartments'|'custom', ref,
extra, bed = vec4|nil, interior = vec4|nil }`. Spawn options for houses:
`{ id = 'house:<n>', kind = 'house', label, desc, icon = 'home', coords, wake = Config.WakeUp.enabled }`
(NUI gets `wake`). `nzm:spawn('house:<n>')` reply adds `house = { system, ref, extra, bed, interior }`.

Client:
* House spawn with `Config.WakeUp.enabled and Config.WakeUp.replaceDeparture` → NO departure cutscene.
* `Spawn.Enter(coords, house)`: teleport to `coords` (door), then `HousingBridge.Enter(house)` runs
  `Config.Housing.enter[system]` (client or server event with args from house fields) and waits up to
  `Config.Housing.enterTimeout` for the player to be moved inside (position changed > 3 m or interior id
  changed). `house.interior` (if any) → direct teleport instead of the hook.
* Then `Wake.Play(house)` (client/wakeup.lua). BED BY PROP: scan `GetGamePool('CObject')` + `GetClosestObjectOfType`
  for every model in `Config.WakeUp.bedProps` within `searchRadius`; nearest wins. Lie point = entry.offset
  (bed-local right/forward/up via GetOffsetFromEntityInWorldCoords) or AUTOMATIC from `GetModelDimensions`:
  centre of the footprint, z = bed min.z + `mattress`, root + `Config.Scene.footHeight` (lie anims expect a
  standing root); heading = entry.heading + bed heading, or automatic along the long axis. `house.bed`
  (server-provided vec4) wins over the scan. No bed → standing wake-up.
  Sequence: black; first-person (`SetFollowPedCamViewMode(4)`, restored after); ped frozen at the lie point
  playing `lie`; `TriggerScreenblurFadeIn(0)`; NUI `wake {phase='closed'}`; fade game in behind the lids;
  `wake {phase='open'}` (two slow blinks ~2.6 s) + `TriggerScreenblurFadeOut(2600)`; look around ~2 s;
  get up: `getUp='blink'` → `wake {phase='blink'}` (lids shut 450 ms), ped placed standing beside the bed
  (side with more floor: shape-test both sides, ground-snapped, facing away from the bed), lids open, play
  `standing` stretch; `getUp='anim'` → `TaskPlayAnimAdvanced(getUpAnim)` at the bed. Then controls back,
  NUI `wake {phase='done'}`. Controls disabled meanwhile (thread ends with the scene). Skippable after 1.5 s.
* Admin `/mc_bed`: lie/stand where the player should lie → copies a `bedProps` entry `{ offset, heading }`
  for the nearest bed prop (or the absolute vec4 if no bed prop is near).

NUI `wake` message: `{ phase = 'closed'|'open'|'blink'|'done', ms }` — eyelid overlay (two soft black lids with
feathered edges + subtle vignette) above everything (z below the veil), `pointer-events: none`.

### 11.1 Extra theme fields used by holiday themes (all themes may use them)
* `couplePose = '<CoupleAnimations id>'` — default couple pose when a linked partner stands in slot 2
  and the character never picked one (character pref still wins; 'none' disables).
* `fx[]` entries may use `names = { ... }` (random pick per burst) instead of `name`, and
  `colors = { {r,g,b}, ... }` (random pick) instead of `color`.
* `lights.extra[]` entries may set `flicker = 0..1` (random intensity jitter per frame, fire/candles)
  and `pulse = seconds` (slow sine breathing). Lights.lua applies them per frame.

### 13.1 Housing systems & server-side enter
Systems: qb-houses, qs-housing, ps-housing, qbx_properties, qb-apartments, vms_housing, rtx_housing, bcs_housing,
ak47_housing (ESX), ak47_qb_housing (QB), nolag_properties (+ Housing.Custom). `Config.Housing.enter[system].side`
may be `'serverExport'`: the CLIENT sends `TriggerServerEvent('nzm:server:enterHouse')` (no args) after its
ground-safe teleport to the door; the SERVER takes the house of the spawn option it approved for this player
(`s.spawnHouse`, set by `nzm:spawn`), and calls `exports[resource][fn](src, <args resolved from the house>)`
in a pcall. Only valid in stage 'spawning'/'playing' within 30 s of `nzm:spawn`, once.

---------------------------------------------------------------------------------------------
## 14. Holiday UI skin (Config.UI.holidaySkin)

When the CURRENT lobby theme has `decor` and `Config.UI.holidaySkin` and the player's setting
`holidaySkin !== false`, the UI root gets `data-decor="<decor>"` and:
* the accent switches to the theme's holiday palette (palette[0] high, palette[1] base, a darker low) — unless
  the player chose a personal colour with `accentMode === 'custom'|'preset'` AND `personalOverHoliday === true`;
* interactive surfaces (character rows/name, Deploy, create row, theme cards, camera chips, rail icons, spawn
  cards, hold buttons, modal primary buttons) get a decor-specific button style + a HOVER ORNAMENT:
  valentine/hearts → a big heart pops out beside the button (pink glow, slight bounce) + tiny hearts float up;
  snow → a snowflake / bauble swings in, frost edge; fireworks → a mini burst sparkles at the corner;
  clover → a shamrock spins in; petals → blossoms drift off; confetti → confetti pop; rainbow → rainbow sweep
  along the edge; embers/sparks → embers rise; harvest/leaves → a leaf tumbles; bats → a bat flutters out.
  Pure CSS/SVG, ≤ 400 ms in, respects prefers-reduced-motion and performance mode (static ornament only).
UiConfig.ui gains `holidaySkin`.

## 15. Personal colours (Config.UI.personalColors)

Settings (client KVP) gain `accentMode = 'server'|'preset'|'custom'`, `accentPreset = '<name>'`,
`accentHex = '#rrggbb'`, `personalOverHoliday = false`, `holidaySkin = true`.
UiConfig.ui gains `personalColors = { enabled, custom, presets = { name = {hi,base,lo} } }`.
Settings modal → "Appearance": swatches for presets, a colour picker when `custom` (hi/lo derived from the
picked base: lighter/darker), live preview, "Use server colour" reset, "Keep my colour during holidays" toggle.

## 16. Character rename (Config.Characters.rename)

Lobby: Characters panel → rename (only when `rename.enabled`). NUI → `rename { slot, firstname, lastname }`
→ reply `{ ok, msg, errors }`. Lua → `lib.callback.await('nzm:rename', false, charId, first, last)`.
Server: session stage 'select', ownership, rate limit, `Validate` name rules (+ uniqueFullName), cooldown
(`multichar_characters.renamed_at`), cost via Bridge money on the OFFLINE character row
(QB: players.money JSON; ESX: users.accounts JSON) — refuse if insufficient. Writes the framework row
(QB/Qbox: players.charinfo firstname/lastname; ESX: users.firstname/lastname). Returns updated Character.
UiConfig gains `rename = { enabled, cooldownDays, cost, account }`; Character gains `renameAvailableAt`
(unix seconds|nil).

## 17. Admin panel (Config.Admin, `/mc_admin`)

Open: server command (ACE `ServerConfig.AdminAce`) → `TriggerClientEvent('nzm:client:admin', src)` →
client opens NUI view `admin` (works in game and over the lobby), NUI focus on; Esc / close button →
NUI posts `adminClose`.
Protocol: NUI posts `admin { action, data }` → Lua forwards `lib.callback.await('nzm:admin', false, action, data)`
→ reply passed back verbatim `{ ok, msg?, data? }`. Server re-checks the ACE (and `Config.Admin.tabAce`) on EVERY
call, validates every argument, logs every write action to `multichar_admin_log`.
Server actions (tab → actions):
* dashboard: `overview` → { online, inLobby, playing, characters, links, codes, beds, season = Seasons.Payload(), override }
* players: `players` → [{ id, name, license, stage, char = { id, name }|nil, ping }], `relog { id }` (force)
* characters: `search { query }` (name LIKE / citizenid / identifier / license / online server id) →
  [{ id, name, owner, slot, job, disabled, online, lastPlayed, playtime }];
  `character { id }` → full detail incl. prefs, links (Squads.Get), renamedAt;
  `rename { id, firstname, lastname }` (bypasses cooldown/cost; same name validation);
  `delete { id }`; `disable { id, value }`; `resetPrefs { id }`; `removeLink { linkId }`
* slots: `slots { target }` (server id or license) → { owner, base, extra, total, sources = { ace, license, discord, codes } };
  `setSlots { target, extra }`, `addSlots { target, amount }`
* codes: `codes` → list; `createCode { code?, slots, uses }` (random code when empty); `deleteCode { code }`
* beds: `beds` → [{ model, label, offset, heading, source = 'config'|'custom', author, updatedAt }];
  `saveBed { model, label, offset = {x,y,z}|nil, heading|nil }` (model: 1–64 chars [%w_]); `deleteBed { model }`
* seasons: `season` → { now = Seasons.Payload(), override, themes = [{ id, label, month }] };
  `setSeasonOverride { theme|nil }` (forces that holiday as active for everyone until cleared; persisted with
  SetResourceKvp; Seasons.Now honours it)
* tools: `doctor` → [{ level = 'ok'|'warn'|'error', text }]; `logs { limit }` → recent admin log rows

DB: `multichar_beds (model VARCHAR(64) PK, label VARCHAR(64), off_x/off_y/off_z FLOAT NULL, heading FLOAT NULL,
author VARCHAR(64), updated_at INT)`, `multichar_admin_log (id PK AI, admin VARCHAR(64), action VARCHAR(32),
target VARCHAR(96), details TEXT, at INT)`, `multichar_characters.renamed_at INT NULL` (ALTER if missing).
Bed sync: server builds `GlobalState.nzmBeds = { [model] = { offset = {x,y,z}|nil, heading|nil, label } }` from
the DB on start and after every save/delete. Client Wake bed list = Config.WakeUp.bedProps merged with
GlobalState.nzmBeds (DB wins; re-read on every Wake.Play / FindBed).

### 17.1 Bed editor (client, admin only — live preview)
NUI posts `adminBed { op, ... }` handled CLIENT-side (client/admin.lua):
* `start { model, offset?, heading? }` → spawn the bed prop (local, frozen, ground-snapped) 2.5 m in front of the
  admin, a preview ped (ClonePed of the admin, local, invincible, frozen) lying on it with `Config.WakeUp.lie`
  at the given or AUTOMATIC lie point (same math as Wake auto), and a scripted orbit camera around the bed;
  the admin ped is hidden + frozen meanwhile. Reply `{ ok, auto = { offset, heading }, dims }`; unknown /
  invalid model → `{ ok=false, msg }`.
* `set { offset = {x,y,z}, heading }` → move the preview ped live (every slider tick).
* `orbit { yaw, pitch, zoom }` (absolute) → camera around the bed.
* `preview { what = 'lie'|'getup'|'stand' }` → play that on the preview ped (getUp uses the configured mode).
* `auto` → reply the automatic placement (and apply it).
* `stop` → delete prop + ped + cam, restore the admin ped, exactly once; also on panel close / resource stop.
The UI then saves with `admin { action = 'saveBed', data = { model, label, offset, heading } }`.
NUI also gets `bedNearby` helper: `adminBed { op = 'nearest' }` → `{ model, offset, heading }` of the nearest bed
prop to the ADMIN's real position (to tune a bed you're standing next to in a real house).

---------------------------------------------------------------------------------------------
## 18. Discord avatars (Config.UI.discordAvatars)

Server (`server/profiles.lua`, global `Profiles`; add to fxmanifest after server/slots.lua):
* On boot (`nzm:boot`) and playerJoining: read `GetPlayerIdentifierByType(src, 'discord')` ("discord:<id>"), then
  `Profiles.Fetch(discordId)` → `GET https://discord.com/api/v10/users/<id>` with header
  `Authorization: Bot <GetConvar(ServerConfig.DiscordTokenConvar)>` via PerformHttpRequest (async, cached in memory
  `cacheMinutes`, and persisted). Avatar URL: hash starting `a_` and `animated` → `https://cdn.discordapp.com/avatars/<id>/<hash>.gif?size=<size>`,
  else `.png`; no hash / no token → default `https://cdn.discordapp.com/embed/avatars/<(id >> 22) % 6>.png`.
  Also keep `global_name`/`username` as `discordName`.
* DB `multichar_profiles (owner VARCHAR(64) PK, discord VARCHAR(32), avatar VARCHAR(255), name VARCHAR(64), updated_at INT)`
  keyed by the framework owner (license) so OFFLINE squad members still show their avatar.
* Payloads: BootData gains `profile = { avatar, name }` (the player's own); every Character gains `avatar`
  (= the owner's avatar — all of a player's characters share it); every squad link `other` gains `avatar`
  (look up by that character's owner). Rate-limit / dedupe Discord calls (one in flight per id, back off on 429
  using `retry_after`).

Client: pass `avatar` through untouched — LobbyPayload characters + squad (SquadNui `other.avatar`), plates items
gain `avatar` (self: own profile avatar; squad/couple: link other.avatar; pets: none), and the `start` payload
gains `avatar` (own).

UI: an `<Avatar src name size ring/>` component: circular img (lazy, `referrerPolicy="no-referrer"`), falls back to
initials on error/missing; animated GIFs just play. Used in: top-right party pill circles (instead of initials),
squad panel rows + squad modal rows + requests/search results where an avatar exists, the selected-character
header card (avatar beside the name), character list rows (small), and NAMEPLATES above the peds (avatar circle at
the left of the name tag; online dot ring). Respect `cfg.ui.discordAvatars.enabled === false` (initials only).

---------------------------------------------------------------------------------------------
## 19. Character archive (Config.Characters.archive)

Deleting a character (player delete, `/mc_delchar`, admin delete) goes through `Archive.Delete(src, charId, c, by)`
(server/archive.lua). With `archive.enabled` and `days > 0` the character is hidden, not wiped:
* QB / Qbox `Bridge.Archive`: `players.license` is prefixed with `nzdel:`, so the citizenid and every table linked to it
  stay intact but neither the core nor the lobby lists it.
* ESX `Bridge.Archive`: the identifier `char<slot>:<owner>` is renamed to `del<time><slot>:<owner>` in every
  `ServerConfig.DeleteTables` table, which frees the slot.
* A row goes into `multichar_archive (id PK AI, charid, original_id, owner, license, name, slot, job, meta TEXT
  (the multichar_characters row as JSON), deleted_by, deleted_at)`; the lobby row is removed, along with squad links
  and the remembered weapon.
Admin actions (Characters tab → Archive): `archive { query }` → `{ enabled, days, rows = [{ id, charId, originalId,
owner, name, slot, job, deletedBy, deletedAt, purgeAt }] }`; `restore { id }` puts the character back in its old slot or
the first free one (`a_no_free_slot` when full), restores the lobby meta, and refreshes the owner's lobby if they're on
it; `purge { id }` deletes it for good (`Bridge.Delete`). Expired rows are purged on start and every hour.
Squad links are **not** restored; players link again.
The delete modal says "staff can restore it for N days" when the archive is on (`UiConfig.archive = { enabled, days }`).

## 20. Character card (Config.CharacterCard)

The lobby header has an ID-card button (and the `I` key) that opens modal `card`. It shows the identity grid (age, DOB,
gender, height, nationality, phone), finances (cash, bank, net worth), activity (playtime, created, last played,
last seen) and the backstory.
Character gains `phone`, `createdAt` and `location`. The server sends `lastPos` (rounded x/y/z); the client turns it
into "street, zone" (GetStreetNameAtCoord + GetLabelText(GetNameOfZone), cached) and strips the coords before the NUI.
UiConfig gains `card = { enabled, money, location, phone }`.

## 21. Birthdays (Config.Birthday)

Character gains `birthday = true` when today (server date) matches the DOB month/day; Feb 29 counts on Feb 28 in
non-leap years. Lobby: a "Happy birthday, <first name>!" banner with CSS confetti (`banner`), a cake pill on the card.
Client (client/birthday.lua), once per character per lobby visit, after the walk-in: the `pose` (Config.Poses id) for
`poseTime` ms unless the character is seated or in a couple pose; `fx` particle bursts around the ped (skipped in
performance mode; a missing asset is skipped after 3 s); `props` (models not in the game are skipped). Everything is tied
to `Actors.seq`, so switching characters cancels it. UiConfig gains `birthday = { enabled, banner }`.

## 22. Outfit picker (Config.Outfits)

Server (server/outfits.lua) reads saved outfits for the listed characters, from whichever exists:
illenium / fivem-appearance `player_outfits` (model, components, props), qb-clothing `player_outfits` (skin JSON),
esx_property dressing in `datastore_data` (name `property`). Only outfits for the character's current model are listed
(`max`). Character gains `outfits = [{ id, label }]` (the skins stay server-side) and `prefs.outfit`.
Customize → Outfit: hover previews (`previewPref { key = 'outfit', value }`), click saves (`setPref outfit`, validated
against the list). The client dresses the lobby ped with `NZ.MergeOutfit(skin, outfit)`.
On deploy (`nzm:play`) `Outfits.Commit` merges the outfit into the character's skin, saves it as the current skin
(`playerskins` active row for QB / Qbox; `users.skin` for ESX), and clears the pref. The character then spawns wearing it.

## 23. Own car in the lobby (Config.LobbyVehicle)

Themes mark their showcase car with `showcase = true` (supercar, street tuner garage and the holiday lobbies with a car).
Server (server/vehicles.lua) lists the character's owned cars: `player_vehicles` (plate, vehicle, mods) for QB / Qbox,
or `owned_vehicles` (plate, vehicle props, type `car`) for ESX. Character gains `vehicles = [{ plate, model, label }]` and
`prefs.vehicle` (plate | `'theme'` | nil = `default`).
Client: before the scene loads, `Scene.pendingOwn` is set; `spawnOne` swaps the showcase car for the owned model when
it's in the game, its class is in `classes` and it's no longer than `maxLength` (GetModelDimensions); then
`lib.setVehicleProperties` applies the mods. `Scene.Showcase(own)` swaps it live when the selected character changes.
Customize → Car lists each car with `ok = false` / "Too big" when it doesn't fit; themes without a showcase spot
show a hint. UiConfig gains `vehicles = { enabled, default }`; themes gain `showcase`.

## 24. Photo mode (Config.Photo)

`P` in the lobby (or the camera button) → NUI `photoStart`. client/photo.lua: hides the UI (Main.mode = 'photo'),
starts a free scripted camera clamped to `radius` around the character and `height` above the floor (WASD,
Q/E down/up, mouse look, scroll zoom, Shift fast), filters on top of the mood (F, `filters[].modifier` timecycles),
depth of field (R toggle, ↑/↓ focus distance, SetUseHiDof), Z/X cycle poses, C cycles moods, H hides hints.
NUI receives `photo { filter, fov, dof, focus, pose, hints, capture }` to draw the HUD.
Space / Enter takes a photo: `exports['screenshot-basic']:requestScreenshot({ encoding = 'jpg', quality })` → NUI `shot { image }`
(preview with Save / Post to Discord / Back). Without screenshot-basic, `capture = false` and the HUD says so.
Gallery: last `gallery` photos in client KVP `nzm_photos` (photoGallery / photoSave / photoDelete).
Discord: latent client → server event `nzm:server:photo` (base64 jpg, ≤ `maxBytes`), cooldown per player, multipart
upload to the webhook in convar `convar` (`nzm_photo_webhook`), with "Lobby photo by <character>".
Esc / Backspace leaves photo mode and restores the lobby camera; scene teardown always stops it.
UiConfig gains `photo = { enabled, discord, gallery }` (`discord` only when the convar is set).

## 25. Deploy together (Config.Together)

Server (server/together.lua, groups in memory):
* `nzm:tgInvite(charId, targetCharId)`: the characters must be linked (Squads.Linked), and the target's owner must be on the
  character screen with that character in their list. The target gets `nzm:client:togetherInvite { from, target }` →
  NUI `tgInvite` (Accept / Decline, expires after `inviteTimeout`).
* `nzm:tgRespond(accept)`: accepting creates the group (inviter = leader) or joins it (up to `maxSize`) and selects the
  invited character for the invitee.
* `nzm:tgReady(charId, on)`: ready with the selected character. When everyone is ready, `state = 'deploying'` and each
  member gets `nzm:client:togetherDeploy(charId)`, which deploys that character.
* On `nzm:play`, a member who is not the leader waits (`mode = 'together'`, "Waiting for the leader to pick a spawn") instead of
  opening the selector. When the leader spawns, `Together.LeaderSpawned` sends `nzm:client:togetherSpawn(false)` and each
  member spawns at the leader's point, side by side (`spacing`, alternating right / left).
* If the leader leaves, drops, or nobody spawns within `spawnTimeout`, members get `togetherSpawn(true)` and open their own selector.
* `nzm:tgLeave`; deploying solo also leaves. Group state is pushed as `nzm:client:together { id, state, members =
  [{ name, ready, leader, me, avatar }], charId, leader }` → NUI `together` (bar above the deploy button).
`joinInCity`: when a linked character is already playing, the spawn selector gains "Join <name>". The coords are read at spawn
time, 1.4 m behind them. UiConfig gains `together = { enabled, joinInCity }`; squad link `other` gains `lobby` (owner is
on the character screen).

## 26. Job spawns & favourite spawns (Config.Spawn.favorites / jobFirst / jobDefault)

Every spawn option gains a stable `key` (`last`, `point:<id>`, `house@<ref>`, `first`); "Join <name>" options have none
and can't be starred. Points with
`job` / `jobs` in config/spawns.lua that match the character's job get `job = true` (JOB tag) and, with `jobFirst`, are
listed straight after last location and homes. `nzm:spawnFav(key)` (NUI `spawnFav`, F or the star) stores the
favourite in `multichar_characters.fav_spawn` ('' clears it). The selector starts on the favourite, else the job spawn
(`jobDefault`), else the first option. Spawn payload gains `favorites`.

## 27. Languages (Config.Locale)

Built in: `en`, `es`, `fr`, `de`, `pt-BR`. `locales/<code>.lua` holds the server strings. Missing keys (admin panel,
commands) fall back to `locales/en.lua` per key. The UI ships the same languages in `web/src/i18n/<code>.ts`
(Partial dictionaries over en.ts). UiConfig gains `lang`; `setLocale(locale, lang)` builds en → language → the
locale file's `ui = {}` overrides, so a server can still change any single string without rebuilding.
