# A-Life Stance Dots

Client-side add-on for **Project A-Life [ALIFE NPCS]** (Workshop `3803984183`, mod id `ProjectALifeNPCs`).
Draws an icon over every A-Life NPC's head, and the same icons on the world
map and minimap for the NPCs around you. Red is **only** for people who
will attack you.

| Icon | Status | Meaning |
| --- | --- | --- |
| red crossed swords | `hostile` | hostile to you, or attacking you / your people right now |
| orange warning triangle | `careful` | wary: won't shoot first (A-Life 1.4 fairness), but don't push it |
| yellow dot | `neutral` | leaves you alone unless provoked |
| green dot | `friendly` | will not attack you |
| green shield | `allied` | allied faction, or an allied crew (Jeem standing) |
| blue star | `companion` | in your party, walking with you, or an allied crew following you |
| blue house | `resident` | lives at a base you manage (Jeem residents) |

## Screenshots

| | |
| --- | --- |
| ![Wary survivors in the isometric view](docs/screenshots/iso-careful.png) | ![A friendly survivor's dot sitting with their speech in third person](docs/screenshots/3d-friendly-speech.png) |
| Isometric: wary (orange) survivors crossing the street | Third person ([Project Viewpoint](#project-viewpoint-first--third-person)): a friendly survivor talking |
| ![Hostile raiders with crossed swords in first person](docs/screenshots/3d-hostile-group.png) | ![Hostile raiders up close, mid-attack](docs/screenshots/3d-hostile-attacking.png) |
| First person: a hostile group calling out a warning | First person: the same raiders attacking |
| ![A neutral armed survivor down an alley](docs/screenshots/3d-neutral-armed.png) | ![A wary survivor walking past](docs/screenshots/3d-careful-closeup.png) |
| First person: neutral (yellow) survivor with a gun | 3D view: a wary (orange) survivor up close |

| ![A mixed crowd of hostile, wary, neutral and friendly survivors in the isometric view](docs/screenshots/iso-mixed-crowd.png) | ![The same mixed crowd in third person](docs/screenshots/3d-mixed-crowd.png) |
| Isometric: a mixed crowd, every icon at a glance | Third person: the same crowd |

![Two friendly survivors up close in first person](docs/screenshots/3d-friendly-closeup.png)

On the map ([Map](#map)):

| | | |
| --- | --- | --- |
| ![The crowd's stance icons on the world map](docs/screenshots/map-world.png) | ![Friendly and hostile NPCs on the minimap](docs/screenshots/map-minimap-friendly.png) | ![The crowd on the minimap](docs/screenshots/map-minimap-crowd.png) |
| World map | Minimap | Minimap, smaller icons |

Priority, first hit wins: hostile → companion → resident → allied → stance.
A companion or resident who turns on you goes red.

Works with **Project A-Life 1.4+** (tested with 1.5.6 on Build 42.23) and,
optionally, **Project A-Life - Jeem Extension** (`ProjectALifeJimmy`), which
supplies residents, crew allies and "attacking your people". A-Life 1.5
companions (`memory.companion.owner`) show as the blue star.

## How A-Life distinguishes friendly from hostile

The stance is **per-actor and per-player**, not a property of the spawned
group alone. `ProjectALife.Relations.playerStance(actor, player)` in
`media/lua/server/ProjectALife/Decisions/ALifeRelations.lua` is the authority; it
resolves in this order (first hit wins):

1. `actor.memory.hostileOverride == true` → hostile (admin / scripted force).
2. `actor.memory.hostileToPlayerKeys[playerKey]` → hostile to *that* player only.
3. `Party.friendly` — you joined their group → friendly.
4. Baseline: `actor.memory.spawnStance`, else the faction's word toward players
   via `RelationLayers.towardPlayer` (`relations.player`, profession shifts,
   else `spawn.peaceable` → friendly, otherwise hostile); first contact can
   also seed a personal reputation.
5. `hostileOverride == false` → friendly.
6. Earned reputation (`Reputation.recordedStatus`): hostile always wins;
   friendly / careful / neutral replace the baseline.
7. Timed softeners: `carefulPlayerKeys`, `tolerateUntil`.
8. **Fairness** (`Fairness.stanceFor`): a hostile NPC that may not open fire
   first is reported as `careful`. That is why careful is orange, not red.

Whether an NPC will actually shoot is `Relations.hostileToPlayer` (truces,
robberies, standoffs, fairness, grudges, ordered hunts). This mod paints red
when either says hostile, or when the NPC is in combat targeting you.

NPC-vs-NPC hostility is a different call, `Relations.status(source, target)`:
same `factionId`, same `groupId`, same `outpostId` or a support link means
friendly; otherwise faction `relations` tables, then bloc rules, then the
`spawn.peaceable` flags on both sides.

### Getting at it from the client

* A-Life NPCs are **zombie shells**, so they are in `getCell():getZombieList()`.
* Each shell carries `ProjectALifeUID` / `ALifeUID`, plus `ProjectALifeFactionId`,
  in its mod data and game variables.
* The actor record for a uid is on the client in
  `ProjectALife.Executor.mirror.records[uid]` (the server streams full records
  and the faction definitions it needs via `ALifeMirrorTransport`), and in
  singleplayer also in `ProjectALife.ActorRegistry.read(uid)`.
* Reputation overrides reach the client as the `reputationSync` server command,
  cached in `ProjectALife.StatusStore.reputation`.

So this mod calls `Relations.playerStance` / `hostileToPlayer` /
`Party.friendly` when they are loaded (singleplayer and host) and falls back to
steps 1, 2, 4–6 from the mirrored record, the shared `RelationLayers`, the
network faction catalog and the reputation sync on a multiplayer client.
Checkpoint factions and outpost guards (A-Life's server-only `Checkpoints`)
are mirrored from the faction catalog and the `Outposts_BridgeHostile` sandbox
option, including Fairness's rule that a faction naming you a friend does not
let its guards shoot first. A-Life 1.5 companions (`memory.companion.owner`)
come from the shared `ProjectALife.Companions` and show blue.
Party membership, personal reputation, the rest of fairness and timed truces
stay server-side, so on an MP client a party member shows by faction stance, a
"careful" fairness NPC may show red, and a Tower War NPC an admin forced
friendly shows green. `walkWith` escorts and Jeem residents / allies do reach
the client.

## Install

Copy `ALifeStanceDots/Contents/mods/ALifeStanceDots` into
`%UserProfile%\Zomboid\mods\`, then enable **A-Life Stance Dots** after
Project A-Life in the mod list. It is client-side only; no server changes needed.
Using Project Viewpoint? Copy `ALifeStanceDotsViewpoint` too (see below).

Testing a local build: the game also loads mods from
`%UserProfile%\Zomboid\Workshop\<item>\Contents\mods\`, and a stale copy there
with the same mod id can win over `Zomboid\mods\`. Keep both in sync, and
unsubscribe from the Workshop item while testing.

## Project Viewpoint (first / third person)

[Project Viewpoint](https://steamcommunity.com/sharedfiles/filedetails/?id=3809306528)
draws the world in 3D, so the isometric projection puts icons in the wrong
place. Enable the extra mod **A-Life Stance Dots - Viewpoint**
(`ALifeStanceDotsViewpoint`, shipped in the same Workshop item) alongside
Viewpoint and ZombieBuddy. In first or third person it places each icon with
Viewpoint's own camera; in the isometric view nothing changes.

It carries a small Java bridge (`media/java/client/ALifeStanceDotsViewpoint.jar`,
source in `42/src/`) because Viewpoint does not expose its world-to-screen
projection to Lua; it is exposed to Lua as the class `ALifeStanceDotsViewpoint`
(`pixel(x, y, z, metres)`, `pixelX()`, `pixelY()`). ZombieBuddy 2.3.0+ asks you
to approve the jar the first time, and again whenever it changes.
The bridge reads Viewpoint internals (checked against Viewpoint 0.1.6.1); if a
Viewpoint update renames them the icons hide in 3D and `console.txt` says
`[ALifeStanceDots] Viewpoint camera not found`. If the jar is not loaded at all
the icons also hide in 3D (never drawn in the wrong place) and the log says
`Java bridge is not loaded`.

**Simple Viewpoint Lock** removes the isometric view entirely (single player
included); disable it if you want to switch back with **O**.

Rebuild the jar (no JDK needed, uses the game's Java and the Eclipse compiler):

```
ECJ=/path/to/ecj-3.46.100.jar sh tools/build_viewpoint_jar.sh
```

## Options

Sandbox options, page **A-Life Stance Dots** (new game, or Admin → Sandbox
Options on a running server; synced to every client). On the New Game screen
and in the in-game Admin sandbox panel each group has its own heading.

Out of the box the server decides everything: each player's Options → Mods →
A-Life Stance Dots is greyed out until the server hands a setting back.

On/off settings are a dropdown: **On (Enforced)** or **Off (Enforced)** (the same
for every player, greyed out in their Options → Mods), or **Not Enforced** (each
player decides in Options → Mods).

| Option | Default |
| --- | --- |
| Icons over NPC heads | On (Enforced) |
| NPCs on the map | On (Enforced) |
| Map: only NPCs players have seen | Off (Enforced) |
| Map: residents at any distance | On (Enforced) |
| Map: Hostile / Careful / Neutral / Friendly / Allied / Your group / Your base's residents | On (Enforced) |

Number settings have a **Server override** tick right under them, on by
default. Ticked: every player gets the server's number, greyed out in their
Options → Mods. Unticked: each player picks their own (the map range can still
not go past the server's).

| Option | Default |
| --- | --- |
| Map range (tiles) | 100 |
| Remember seen NPCs (seconds) | 30 |
| Death marker (minutes) | 5 |
| World map icon size | 1.0 |
| Minimap icon size | 0.75 |

Marker style (dots or icons, default icons) and marker height (default 1.15
tiles) are always the server's.

Upgrading from 1.4: the map switches and status options were renamed when they
became dropdowns, so a server that had switched any of them off needs to set
them again. Every setting starts out forced by the server; set a dropdown to
Not Enforced, or untick a Server override, to give it back to players.

## Map

Stance icons on the world map and minimap (`ALifeStanceDotsMap.lua`), drawn
the same way A-Life NPCs on Map hooks the maps; disable that mod to avoid
double markers. Each player's settings are in **Options → Mods → A-Life Stance
Dots**; out of the box the server enforces all of them (see [Options](#options))
and they are greyed out there until the server sets them to Not Enforced or
unticks their Server override.

| Option | Default | Notes |
| --- | --- | --- |
| Show icons over NPC heads | on | off: map icons only |
| Show NPCs on the map | on | |
| NPCs to show on the map | all | per status |
| Map range (tiles) | `100` | 10–250, capped by the server's map range |
| Only NPCs you can see | off | line of sight; out of sight they stay where last seen… |
| Remember seen NPCs (seconds) | `30` | …for this long (5–300) |
| Always show your residents | on | Jeem residents at any distance; multiplayer: actual location only within 250 tiles of you, last known spot beyond |
| Resident death marker (minutes) | `5` | light grey X where a resident died; 0–30, 0 hides it |
| World map icon size | `1` | multiplier, already scaled to screen height |
| Minimap icon size | `0.75` | |

The list refreshes once a second (sightings are noted even with the map
closed). It reads the whole A-Life registry in singleplayer; a multiplayer
client only knows the 250 tiles the server mirrors, so a resident past that
stays at the spot they were last known (it won't follow them or see them die).

**Last known positions.** Project Zomboid only keeps zombies loaded in the
area around a player, and A-Life NPCs are zombie shells, so they follow the
same rule. While an NPC is in that loaded area its marker follows it live.
Once it is outside it, nothing reports where it goes: A-Life keeps the last
position its shell reported, and that is where the marker stays. It moves
again once you get close enough for the game to load the NPC, at which point
it jumps to where the NPC really is. With "Only NPCs you can see" on, markers
only ever show where you last saw them anyway.

## Tuning

`ALifeStanceDots.settings` in
`42/media/lua/client/ALifeStanceDots/ALifeStanceDots.lua`:

| Key | Default | Notes |
| --- | --- | --- |
| `icons` | `true` | fallback when the sandbox option is absent |
| `headHeight` | `1.15` | fallback when the sandbox option is absent |
| `size` | `16` | icon size in UI pixels |
| `alpha` | `0.9` | |
| `range` | `30` | tiles from the player |
| `requireVisible` | `true` | hide icons for NPCs behind walls |
| `cacheMs` | `500` | how long one NPC's status is reused |

Icons are generated by `python tools/make_icons.py` (Pillow). The Workshop
preview is built from Project A-Life's own icon by `python tools/make_preview.py`
(Pillow + Windows' Bahnschrift font) and is marked [UNOFFICIAL].

## Test

```
lua tests/stance_spec.lua
```

No Lua on the box? `python -c "import lupa; lupa.LuaRuntime().execute(open('tests/stance_spec.lua').read())"`,
or LuaJ on the game's Java: `java -cp luaj-jse-3.0.1.jar lua tests/stance_spec.lua`.
Stubs the A-Life / Jeem globals and checks the status priority order, the
Viewpoint projection switch and the map filters (range, sightings, residents,
server limits).
