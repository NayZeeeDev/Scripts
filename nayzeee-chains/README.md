# nayzeee-chains — install & guide

> **New here? Read [HOW-TO-USE.md](HOW-TO-USE.md) first:** installing, adding a chain in 3 steps, custom chains for one player.

Chains you can buy, craft, wear, flex, throw, set down, give, swap and snatch. Any chain **clothing** you download is
converted into a **prop** by the built-in converter (chainkit), with every texture kept.

## 1. Dependencies

| Required | Optional |
|---|---|
| `ox_lib` | `ox_target` or `qb-target` (third-eye options) |
| `ox_inventory`, `qb-inventory` or `qs-inventory` (item metadata) | `screenshot-basic` (icon studio) |
| ESX, QBCore, Qbox (or none, with ox_inventory) | |

```
ensure ox_lib
ensure ox_inventory
ensure ox_target
ensure screenshot-basic
ensure nayzeee-chains
# no "ensure nayzeee-chainprops": the script starts it after converting new chains on start (one restart is enough)
```

Admins need the studio permission (or be in an admin group, `config_server.lua`):

```
add_ace group.admin nayzeee.chains allow
```

The converter creates and restarts `nayzeee-chainprops` by itself. Let it run those commands:

```
add_ace resource.nayzeee-chains command.refresh allow
add_ace resource.nayzeee-chains command.ensure allow
add_ace resource.nayzeee-chains command.restart allow
```

Newer FXServer builds also block starting other programs and writing into other resources. Let the script run
the converter and copy chain pictures:

```
add_unsafe_child_process_permission "nayzeee-chains"
add_filesystem_permission nayzeee-chains write ox_inventory
add_filesystem_permission nayzeee-chains write nayzeee-chainprops
```

If the console says *could not write into ox_inventory/web/images*, your FXServer build restricts
cross-resource writes. Add this and restart:

```
add_filesystem_permission nayzeee-chains write ox_inventory
```

## 2. The item

One item for **every** chain: `install/ox_inventory.lua` (or `install/qb-core.lua`). Which chain it is, its
texture, its name and its picture are in the metadata, so new chains never need new items.

## 3. Add chains

1. Put each chain in `chains/<Chain Name>/`: its `.ydd` and every `_diff_` `.ytd` texture.
2. `/chainstudio` → **Convert** → **Build**. (On start, `AutoScan` + `AutoBuild` do this for you.)
3. Nothing to fit: the chain **fits itself** (below). Pictures: chainkit already drew one per texture. For nicer
   ones: **Icon** tab → *Every chain*.

### Automatic fit

Clothing chains are skinned to a ped bone (nearly always `SKEL_Spine3`): the game moves the clothing with that bone,
relative to where the bone sits in the skeleton's **rest pose**. The script ships that rest pose
(`shared/skeleton.lua`, the freemode skeleton's body bones) and chainkit records each chain's bone and where it sat,
so the prop is attached with exactly the clothing's own offset from the bone. It moves the way the clothing does,
whatever pose the character is in, male or female. **Nothing is streamed as clothing.**

The one thing checked in game is how GTA turns a rotation into attach angles: once per player, ever (invisible
markers on a bone, three test turns), then kept in KVP. Holding a chain up works the same way: it hangs from the hand
the hold pose raises, with its top in the fingers.

A fit saved in the studio always wins over it.

`/givechain [id] [name]` gives one, `/chainlist` lists them all.

### Crafting materials

The store's **Craft** tab pays in items instead of money (`Config.Store.Craft`, `gold_bar` + `diamond` by
default). Use items your server already has, or add them to your inventory.

### Chains people wear as clothing

Chains in your clothing packs (`mp_m_freemode_01_pack^teef_###_u.ydd`) can be converted too:
list those resources in `Config.ScanResources`. The accessory slot also holds ties and scarves, so name
the chain packs instead of scanning everything. Once converted, a chain someone wears from the clothing store
can be **snatched**: it comes off their outfit and the snatcher gets it as an item (`Config.Snatch.Clothing`).
Hook your appearance script into `Config.OnClothingChainRemoved` so it's saved.

---

## The converter (chainkit)

`tools/chainkit` is a small CodeWalker.Core program the server runs. For each chain it:

- reads the high detail mesh out of the clothing `.ydd`, strips the rigging (and notes which bone moved it, for the
  automatic fit)
- moves the pivot to the **centre of the chain** (so it turns in place, sits right on a table and in the
  hand) and remembers where it sat on the body, which is what **From clothing** uses
- keeps the chain's own normal + specular maps (`normal_spec`), so gold and diamonds still shine
- makes **one prop per texture** (`_a_`, `_b_`, …): props can't swap textures the way clothing does
- writes `nayzeee-chainprops/stream/*.ydr`, one `nzc_chains.ytyp`, `chainmap.json` and an icon per prop,
  loads every file back to check it, and only rebuilds what changed

Ready-to-run programs for Linux and Windows go in `tools/chainkit/linux-x64` and `tools/chainkit/win-x64`
(in the release zip). See [`tools/README.md`](tools/README.md) to build them yourself.

## The studio — `/chainstudio` (admin)

**Fit** — *On the neck* and *In the hand*, each with:
- **Start from**: *From clothing* (exactly where the clothing sat, on the bone it was rigged to: the same as the
  automatic fit), *Neck*, *Long chain*; in the hand
  *Automatic* (what players get without a saved fit), *Dangle right / left*, *In the fist*
- **Move** left/right, forward/back, up/down (relative to the character) with step sizes; hold to repeat
- **Rotate** Turn / Tilt / Lean around the **chain's own centre**
- **Bone**, **Exact values**, *config.lua* copy, *Last saved*, *Default*
- **Pose** preview for the hand fit
- Keys: arrows / PgUp / PgDn move, Q E turn, R F tilt, Z C lean, SHIFT ×5, ALT fine, CTRL+S save,
  drag to orbit, scroll to zoom

Fits are saved **per body**: on a male ped you save the male fit, on a female ped the female one (each falls
back to the other). Everything goes to `data/overrides.json` and reaches every player live.

**Look** — name, value, a name per texture (Gold, Iced, …), *Put one in my pockets*.

**Icon** — the backpack icon studio for chains: chroma box under the map, backdrop and angle chips, zoom,
*This chain* / *Every chain* (every texture). Keyed in the NUI, saved to `icons/` and `ox_inventory/web/images`
as `<prop>.png`, which is what the item's `metadata.image` points at.

**Convert** — what's new / changed / removed, *Check again*, *Build*, *Rebuild all*, *Redraw icons*, live progress.

---

## Playing

| | |
|---|---|
| **Wear** | use the chain in your inventory (drag it to use) → its menu → *Put on*. Like a backpack, a worn chain **stays in your inventory** (it says *WEARING*): drop it, trade it or stash it and it comes off your neck. Stays on through relogs. `/chain` (K) opens the same menu |
| **Take off** | `/chain` → *Take off* |
| **Hold up** | `/chain` → *Hold up* (or `/chainhold`). It hangs from the hand the pose raises and **swings** as you move, turn and stop, on everyone's screen (`Config.Hold.Physics`). **G** throw, **E** set down, **BACKSPACE** put it back on |
| **Throw** | aims where you look, arcs, bounces off walls. Lands on the ground, or a player standing there **catches** it |
| **Set down** | ghost follows where you look: **E** place, **SCROLL** turn (SHIFT fine), **↑ ↓** tilt, **BACKSPACE** cancel. Works from the neck, the hand or straight from your pockets |
| **Pick up** | third-eye the chain (*Pick up*, *Pick up & wear*) or **E** without a target script |
| **Wear someone else's** | it's just an item: snatch it, catch it, pick it up, put it on |
| **Give / swap** | `/chain` → *Give*, *Put it on them*, *Swap chains*; they accept with **Y** |
| **Snatch** | third-eye a player → *Snatch Chain* (or `/snatch`). A tug of war: both mash **SPACE**, the server moves the rope. Grab from behind for a head start. Cuffed / hands up / downed players can't fight back. 15% of the time the chain **snaps** and hits the floor for anyone to grab |

## Diamond tester

A first-person mini game with its own prop (a dual diamond / moissanite tester: chrome probe, LED bar, knurled cap,
grip, clip). Use the **Diamond Tester** item (or *Test the stones* in a chain's menu). Facing a table or counter, you
lay a velvet pad on it and stand; anywhere else you kneel and lay it on the ground. The chain lies face up on the pad
under a warm jeweller's lamp, the tester in your hand, the view through a loupe. Aim the probe with the mouse (scroll
leans in), hold **LMB** on each marked stone and keep it there (hands shake a little): the LED bar warms up, then
reads, and the panel keeps a reading per stone.

How a chain lies on the pad and where its stones are comes from its mesh: chainkit works out how it settles when
it's taken off the neck and set down (as low as its shape lets it, face up, nothing sinking into the pad) and finds
the stones on it. Chains converted by an older chainkit are converted once more, by themselves, on the next start.
Props added by hand in `Config.Chains` lie by their size instead.

| Stones | Reading |
|---|---|
| Real diamonds | full bar, green beep |
| Moissanite | full bar **and** the red MOISS light |
| Fake (glass / CZ) | stalls in the amber zone |

After every stone, the chain item says what it is (*tested: real diamonds*), and **Inspect chain** shows it.
What a chain's stones are is set in the studio (**Look → Stones**, players never see it), per item with
`/givefakechain [id] [chain] fake|moissanite`, else `Config.Tester.DefaultStones`. The server keeps the answer:
readings come one per stone, no faster than a steady hand, and only a full test marks the item.

Install the item (`install/ox_inventory.lua` / `install/qb-core.lua`) and copy `install/images/nz_diamond_tester.png`
into your inventory's images. The prop is streamed by this resource (`stream/`, made by `tools/testerkit`).

## Inspect a chain

Third-eye a player wearing (or holding) a chain → **Inspect chain** (or `/inspectchain`): name, value, condition,
who it was made for, who it was snatched from and what a diamond tester said (`Config.Inspect`).

## The jewelry store

Walk up to the jeweller (or `/chainstore`): the camera moves over the counter and the chains float above it
on a tilted display. **A / D**, the arrows or the wheel browse, drag spins, **T** tries it on your character,
**ENTER** buys, **ESC** leaves. Set the spot with `/chainstorehere` (admin) → `Config.Store.Locations`.

| Tab | |
|---|---|
| **Buy** | cash or bank (`Config.Store.Currency`). Price per chain in the studio's Look tab |
| **Craft** | the same chain for materials instead of money |
| **Repair** | chains that **snapped** in a snatch come off *broken*: they can't be worn until the jeweller fixes them (`Config.Store.Repair`) |

### Exclusive chains (tied to a game license)

Studio → **Look** → **Owners** → pick the player(s). From then on:

- only those players' **game licenses** see the chain in the store, and only they can buy it (the server
  checks the license on every purchase; other players never even receive the owners' licenses)
- anyone else can only get one by **snatching** it from them, or if an owner **gives** it away
- the item says who it was made for, and who it was snatched from

No owners = anyone can buy it. Untick *For sale* to take a chain out of the store completely.

## Giving

The chain's menu → **Hand to someone**, **Put it on them** (straight on their neck, theirs goes in their pockets) or **Swap chains**
(you both wear one: couples). Pocket chains have a give button too. The other player gets a prompt:
**Y** accept, **X** decline (rebindable). Nothing moves until they accept.

## illenium-appearance

The chains **you list** in `Config.Appearance.Block` are jewellery: the clothing store won't put them on and
says *"This chain must be purchased at the jewelry store."* Nothing else is blocked. List one chain by its key
(`/chainlist`, or the studio's Look tab), some numbers of a pack, or a whole pack. Install the 3-step addon in
[`install/illenium-appearance`](install/illenium-appearance/README.md). Other clothing scripts:
`Config.Appearance.Enforce` takes a blocked chain back off within two seconds.

## Exports (server)

```lua
exports['nayzeee-chains']:GetWornChain(src)          -- { chain, variant, label, metadata, holding } | nil
exports['nayzeee-chains']:GiveChain(src, key, letter)
exports['nayzeee-chains']:TakeWornChain(src)         -- takes it off, returns its metadata (yours to keep)
exports['nayzeee-chains']:DropChain(metadata, coords)
exports['nayzeee-chains']:GetChains()
```

Client: `exports['nayzeee-chains']:IsJewelleryDrawable(ped, drawable)` (accessory slot 7), used by the
illenium addon.

## Preview the UI in a browser

Open `web/index.html` in Chrome or Edge. Outside the game it loads `web/js/mock.js`, which fills every screen with
sample chains and answers every button, so you can click through the whole UI. In game that file is never loaded.
Pick a screen with the address hash: `#store` `#craft` `#repair` `#studio` `#look` `#icon` `#convert` `#tester`
`#result` `#tug` `#offer` `#hint` `#confirm` `#toasts`. `Config.UI.Scale` still zooms everything.

## Performance

| Thread | Idle | Busier when |
|---|---|---|
| Everyone's chains | 2000ms | someone in range wears one (500ms; statebag changes redraw at once) |
| Chains on the ground | 3000ms | some placed (1500ms) |
| Placing / holding / tug | — | only while you do it |
| Studio / icon box | — | studio open |

Converting runs in its own process, so the server thread never waits on it.
