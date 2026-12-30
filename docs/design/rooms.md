# Zones, Rooms And Objectives

Part of [Game Design](../game-design.md). Numbers are provisional.

## The shape of a run

- A run crosses three zones in order: the **Old Court**, the **Sunken Cloister**
  and the **Ember Foundry**. Each zone is four rooms and then its **Trial**. That is
  15 rooms; the 16th place is the open arena.
- The Old Court keeps today's rooms in its pools: the Gate Yard first, and the
  XP per slot is 200, 90, 150, 70, so level 4 comes with the Gate Yard, the job early in
  the second room and level 6 by the end of the third (440 XP; the fourth room brings 510).
- The Cloister pays 100, 110, 120, 130 per slot, the Foundry 130, 140, 150, 160.
- Rooms that fill the same slot of a zone pay the same XP, so the door a hero takes
  never changes how fast they level.
- The run seed picks one or two rooms from a slot's pool for each place. The hero
  number picks the zone's Trial from its list: Bell Court or Slinger Gallery, then
  Drowned Choir, then Foundry Heart.
- Later zones are harder in three ways: the rooms are tougher mixes, enemies carry
  more health, and the party takes more damage.

| Zone | Enemy health | Damage taken | Floor |
| --- | --- | --- | --- |
| Old Court | ×1.0 | ×1.0 | pale stone, flagstones |
| Sunken Cloister | ×1.25 | ×1.15 | cool grey-blue, ripples |
| Ember Foundry | ×1.5 | ×1.3 | warm dark, iron grate |

A zone's **Trial** takes 60% of the extra (Foundry Trial: ×1.3 health, ×1.18 damage),
because the Trials were tuned on their own. The open arena after "Walk on" keeps the
last zone's full numbers. Fixtures and scenarios outside a run use ×1.0.

Clearing any zone's Trial counts toward the party and memorial slots, and is saved at
once together with the zone's first-clear equipment. The Trial panel names the next
zone's Trial, and what the party lacks for it, from that zone's first room.

## Doors

- The exit of most rooms shows **two doors**. Each says the kind of the next room
  (Fight, Survive, Find, Destroy, Hunt, Defend, Trial) and its reward. Both are
  chosen from the run seed alone (same seed, same doors).
- A door's reward is one of: **Charm** (two charms on the floor, take one),
  **Consumable** (both consumables, take one), **Equipment** (a random piece you do
  not own yet is unlocked at once), **Healing** (the party heals half its health),
  **Echo XP** (every living echo gains 120 XP, after its own fade).
- The first room has one door, the room before a Trial has one, and a Trial has one.
  The first room always pays the charm pair, as today. A hero with no echoes is not
  offered Echo XP; a player who owns every piece is not offered Equipment.
- Rewards replace the fixed tier table in the loot rules. Charm and consumable
  offers use no random numbers: the run seed and the room's place rotate the pools.
- Pickups stand 520 px in from the exit wall, spread across it, and move to the
  nearest free ground (100 px clear of pillars, doors and walls) when something is
  in the way.

## Room shapes

Rooms are no longer one 1800×1100 box. Each has its own size, pillars, a door wall
(east, north or south) and an entry on the opposite wall. Everything that used the
arena box now reads the room: walls, camera limits, spell targeting, the enemy
spawner, echo tactics, field drops, the door and objective arrows.

| Shape | Rooms |
| --- | --- |
| Long hall (aspect ≥ 3) | Hex Hall 3000×800, Choir Steps 3200×800, Cold Forge 3000×800 |
| Ring around a solid centre | Drowned Ossuary 2300×1500 (840×460 block), Crucible Run 2000×1400 (700×400 block), Ladle Hall 2200×1500 (680×440 block) |
| Small square | Cellar Stair, Silent Belfry, Bell Foundry 1300×1300; Reed Walk 1500×1000; Furnace Row 1500×950 |
| Tall hall | Pale Gallery 1300×2400, Sluice Gate 1300×2400 |
| Very large | Archive Loft 2600×1500, Lantern Cloister 2800×1700, Ash Warrens 2900×1700 |

Exits are on the east in 14 rooms, north in 6 and south in 5; every zone uses at
least two walls. No room is smaller than 1300×800. A far camera shows up to 1920×1080 of
the world, so a smaller room is centred with a dark backdrop around it.

## Zone hazards (the same for friend and foe, always telegraphed)

- **Slow water** (the Cloister, and the Court is dry): standing in a pool cuts
  `move_speed` to ×0.55 for heroes, echoes and monsters alike, and gives it back the
  moment they step out. Pools are drawn with waves, not just a colour.
- **Vents** (the Foundry): a ring of the given radius (100–110 px) is drawn 1.4 s
  before each flare. The flare lasts 0.35 s and deals 24 damage to everything inside
  (the hero's damage is scaled by the zone like all damage). The first flare comes
  4 s into the room and vents are staggered across the period (6–8 s). Echoes read
  the warning as a circle threat and walk out. No vent sits on the entry or a door.

## Objectives

One small runner beside the room runner runs the room's objective. In every kind
but `clear`, monsters stream in from the room's edges at the room's rate and stop
when the objective is done; the monsters left stop and fade without paying XP.

| Kind | What it asks | Streams |
| --- | --- | --- |
| Clear | kill every wave | no |
| Survive | stay alive for N seconds (45 to 55) | yes |
| Find | touch 3 lost clappers hidden among 8 authored places in a large room, at least 500 px apart; an arrow points at the nearest one after 35 s without progress, and finding one resets the wait | yes |
| Destroy | break N hex totems (2 or 3; 360 health in the Court, 420 in the Cloister, 380 in the Foundry; zones do not scale totems) | yes |
| Hunt | kill a marked elite (extra health, sometimes an elite modifier; a gold mark over its head); a room may give it a guard; an arrow points at it after 12 s without progress | yes, near the elite when it has a guard |
| Defend | keep the old bell alive while it tolls (60 to 65 s); if it falls the room does not fail: after 6 s it rings again at half health and the toll starts over | yes |

- A **hex totem** is an enemy (every attack, spell and echo targets it). Every 7 s it
  shows a magenta circle of radius 120 for 1.6 s, then pulses 22 damage to every
  friendly actor inside. The arrow is the totem's HP bar plus a "Totem" arrow.
- The **old bell** is a friendly actor, so monsters that chase "the nearest friend"
  go for it. It has 500–720 health, cannot be healed or walked through, and takes
  hits like a hero.
- A **stream monster** is something the stream spawned. The cap is on stream
  monsters alive at once (the room's cap, plus one per living echo); the room's
  authored monsters are extra. Stream monsters come from the chosen edges, at least
  380 px from the hero when there is room for that, never inside a pillar.
- **XP is predictable.** Each room has an `xp` budget and pays exactly it, once:
  authored monsters share 100% of it in a `clear` room and 40% in the others; stream
  monsters pay half their usual XP, to at most 40% of the room; whatever has not
  been paid when the objective completes is paid at that moment. Killing nothing,
  killing everything, a party of one or of four: the same total.
- **Echoes**: a Vanguard echo (and any frontline echo that is not holding) goes for
  the nearest hex totem once nothing else is within 220 px, and in a bell room goes
  for the monster nearest the bell within 700 px. Holding echoes already hit what
  reaches their post and are left alone. Backline and support echoes keep their
  usual choice. Echoes walk out of totem pulses and vent warnings.
- Reinforcements for a larger party (`per_echo`) exist only in `clear` rooms, and
  pay 0 XP.

## Bonus goals

About 6 rooms in 10 (not the first room, not a Trial) carry one optional goal chosen
from the run seed: **Clear in under N s** (the room's par, 40–75 s; not in survive or
defend rooms), **No echo falls** (needs an echo), **Take at most 3 hits** (hero hits),
**Break 2 casts** (needs a caster in the room). The notice on entering the room names it
and the Full HUD keeps a line for it; a goal
that can no longer be met says "✗ missed" at once and costs nothing; a met one says
"✓ done". A met goal is paid with the room's reward:

- hits and casts goals unlock an extra equipment piece (a seeded one the party does
  not own),
- time and no-fall goals improve the door's reward: charm or consumable offers gain
  one item of the other class; healing is full; echo XP is doubled.

## After the third Trial

The last Trial's exit has two doors: **Go home** (End the run) and **Walk on** (Endless
arena).

- **Go home** is a victory: the hero wakes in the hub and is offered to the roster
  exactly like a fallen one.
- **Walk on** is today's endless open arena, at the Foundry's full numbers.

Each cleared Trial adds to `zone_clears` in the save (`"old_court": 2`). The **first**
clear of a zone also unlocks a random equipment piece the party does not own, with a
callout. Equipment is saved at the next save point.

## HUD

- The run line names the zone and room: `Run 3 · Sunken Cloister 2/5 · Tide Vault ·
  Loot on floor · Exit ▲` (the arrow follows the wall the door is on).
- A second line shows the objective and its progress: "Hold out · 31 s", "Find the
  lost clappers 1/3", "Break the hex totems 1/2", "Kill the marked Slinger · 64%",
  "Keep the bell alive · 52 s · 80%". A third small line shows the bonus goal.
- Compact mode stays quiet: no objective line in a plain clear room, no bonus line.
  The full HUD shows both.
- Open doors on the north and south walls get an edge-of-screen arrow (the east door
  keeps the arena's own pointer). The arrows stay clear of the HUD column.

## The Trial and an unspent level choice

The Trial Hall still waits while the hero has an unspent **level** choice, and the
objective line now says why: "Choose your level-up to begin the Trial (C)". The key
comes from the input map. The line goes the moment the choice is spent. An unspent
**skill point** never blocks a Trial (points can be kept). Later zones' Trials start
as soon as the party arrives and nothing is pending.


## Teaching the new enemies

A zone's first room asks about one or two new enemies, never the whole set. Flooded Nave
shows the Shieldbearer, then Cinderlings, then one Burrower; Reed Walk is Cinderlings with
an occasional Burrower. The Chanter, Bellringer and Twin Wisp wait for later slots. Elites
appear from the fourth slot of zones two and three, and as the marked target of some hunts.
The rooms were first tuned against stand-in monsters; with the real ones the first room of
zone two killed almost every party, which is what this rule fixes.

## The arena after Walk on

The crowd grows by one every 30 s up to 16. After that, every further 30 s adds 12% health
to enemies that spawn and 10% to all damage taken, without a limit. From hero level 8 the
arena draws from all eleven enemies.
