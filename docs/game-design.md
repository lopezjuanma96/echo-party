# Game Design

This is a living design outline, not a promise of final content or balance.

## Vision

Echo Party is a single-player roguelite that recreates the satisfaction of a
large, interdependent MMO party. The player creates that party over multiple
runs, one adventurer at a time.

The central question is not only "How strong can this hero become?" but "What
does the party need me to leave behind?"

## Design Pillars

1. **Interdependence over self-sufficiency.** Jobs solve different problems,
   and difficult encounters require combinations of roles and abilities.
2. **The party is progression.** A failed run can still create a valuable new
   party member or extend an existing echo's build history.
3. **Authored history, autonomous action.** The player owns each echo's build;
   predictable tactical rules control it during combat.
4. **Meaningful roster pressure.** Limited party and memorial capacity makes
   keeping, replacing, and preserving heroes consequential.
5. **Readable complexity.** Combat must communicate intent, targets, ranges,
   cooldowns, and synergies clearly as party size grows.

## Vocabulary

- **Active hero:** the only directly controlled adventurer in the current run.
- **Echo:** a previous active hero returning under computer control.
- **Build history:** ordered job, attribute, and skill choices by level.
- **Party roster:** echoes available at the start of the next run, subject to
  the current party-size limit.
- **Memorial:** persistent storage for selected echoes outside the active
  roster. "Podium" remains an alternative name to test with players.

## Run Loop

1. Start as a level-one novice with the selected echoes.
2. Explore and fight encounters designed around party roles.
3. Gain levels and choose attributes and skills.
4. At the advancement level, select a first job.
5. Find equipment and consumables that last for this run.
6. Defeat a milestone encounter or die.
7. Record the active hero's ordered build history.
8. Compose the next party: add or replace an echo, use a preservation item,
   or move a hero through a memorial slot.
9. Begin again with a new novice.

## Rooms

A run walks a short sequence of authored rooms: three combat rooms, then the
**Trial Hall**, whose door leads to the open arena (see Prototype Enemy
Population), where the run continues until the active hero dies. There is no
victory ending yet.

- A combat room has finite waves and no replacement enemies. The next wave
  arrives only when the living enemy count falls to that wave's limit (zero
  unless stated); there are no wave timers. Room enemies have 1 second of spawn
  grace.
- Each living echo that walks in brings one authored **reinforcement** group per
  wave (`per_echo` in `RoomCatalog`: a Drifter, a pair of Skitters, a Slinger, a
  Hexcaller or a Brute, by room and slot). Reinforcements give no XP, so a room is
  worth the same to every party and a solo run is unchanged. Without them a party
  of three ended these rooms before the hero could act (playtest, 2026-12-28).
- When every wave is dead, a door opens on the east wall. The active hero walks
  into it to leave, so the player chooses when to go. It does nothing while the
  game is paused (a pending level-up choice does not stop it; the choice comes
  along). Echoes arrive with the hero at their follow anchors.
- A transition clears bolts, darts, and effects, clears echo focus and regroup,
  and resets the command address to `All`. Each echo keeps its strategy (a
  holding echo holds at its arrival spot). Cooldowns carry over, and a
  defeated echo stays defeated.
- Health carries over, then walking into a room heals the hero and each living
  echo by a share of maximum health: 25% in rooms 2 and 3, 100% in the Trial
  Hall, so a Trial is always met at full health.
- The Trial starts on entering the Trial Hall. The door stays closed until it
  is cleared.
- The closed gate has bars and a keyhole. When it opens, gold chevrons mark
  the lit threshold or point east from the screen edge if it is out of view.
  The run line shows the room number (`Run 3 · Room 2/4`), `Loot on floor`
  while a pickup waits (see [Run Loot](#run-loot)), `Exit east ▶` while
  the door is open, and `Beyond the Trial` in the open arena.
- Each run's room choices and enemy seeds come from the persisted hero number
  (`1000 + number × 7919`), so relaunching mid-run repeats them.

| # | Room | Entry | Waves | Pillars | Exit XP |
| --- | --- | --- | --- | --- | --- |
| 1 | Gate Yard | (-360, 0) | Drifters at (60, ±180), then at (220, ±60) | none | 200 (level 3, job choice) |
| 2 | Slinger Walk | (-360, 0) | Slinger at (220, -120), then a Skitter pack at (180, 140) | two, left of centre | 290 |
| 2 | Skitter Pens | (-360, 0) | Skitter pack at (220, 100), then a Slinger at (240, -80) | three, centre and east | 290 |
| 3 | Bell Vestry | (-360, 0) | Hexcaller at (140, -20), then a Brute at (140, 40) | four, around the spawns | 440 (level 5) |
| 3 | Brute Yard | (-360, 0) | Brute at (200, -160), then a Hexcaller at (220, 160) | one large block in the centre | 440 (level 5) |
| 4 | Trial Hall | (0, 0) | this run's Trial | none | plus Trial XP |

The run seed picks one room from each of tiers 2 and 3. Both rooms of a tier
grant the same XP, and every enemy in a combat room must die, so the hero
enters each tier with the same XP in every run. These are the hero's totals;
each echo has half.

Every room uses the same 1800×1100 outer walls; rooms differ by entry point and
pillars. Pillars are small squares (64 px, or one 96 px block) that block
actors, bolts, and darts. Melee reaches past them, and no one has
line-of-sight checks or pathfinding, so a shot can be spent on a pillar. Room
enemies and echoes slide along a pillar face at any angle instead of stopping.
Spawn centres are at least 320 pixels from the room's entry. Pillars are at
least 80 pixels from every spawn centre, entry, echo anchor, and exit, and 160
pixels from the walls; the Trial Hall and the open arena have none.

### Run matrix

`tests/run_matrix.gd` plays whole runs with a deterministic bot, using the
seeds of hero numbers 1 (Skitter Pens, Bell Vestry, Bell Court) and 2 (Slinger
Walk, Brute Yard, Slinger Gallery). Echoes replay level-5 records and, earning half the XP, arrive at the Trial
at level 3 or 4. The bot
walks out of a Brute slam or Hexcaller circle 0.3 s after it appears; it never
dodge-rolls or sidesteps darts. Each cell is the clear time and the hero's HP
when the room ends. The hero entered every room at 100 of 100 HP. The last
column is the same run with `--no-evade`, a bot that stands in every telegraph.

| Party (hero + echoes) | No. | Gate Yard | Room 2 | Room 3 | Trial | Without evading |
| --- | --- | --- | --- | --- | --- | --- |
| Vanguard | 1 | 5.4 s, 90 | Pens 4.3 s, 100 | Vestry 8.3 s, 100 | cleared 16.7 s, 94 | Trial failed 7.9 s |
| Vanguard | 2 | 4.4 s, 90 | Walk 3.5 s, 100 | Yard 11.0 s, 100 | failed 17.9 s | Trial failed 15.9 s |
| Arcanist | 1 | 5.4 s, 90 | Pens 3.2 s, 100 | Vestry 8.5 s, 100 | cleared 17.1 s, 100 | Trial cleared 17.1 s, 100 |
| Arcanist | 2 | 4.4 s, 90 | Walk 3.0 s, 100 | Yard 7.7 s, 100 | cleared 25.5 s, 100 | Trial cleared 24.9 s, 45 |
| Mender | 1 | 5.4 s, 90 | Pens 6.2 s, 100 | Vestry 9.6 s, 100 | cleared 22.4 s, 100 | Trial failed 27.2 s |
| Mender | 2 | 4.4 s, 90 | Walk 5.8 s, 100 | Yard 10.4 s, 100 | cleared 26.8 s, 100 | Trial cleared 25.6 s, 80 |
| Vanguard + Mender | 1 | 5.8 s, 100 | Pens 4.5 s, 100 | Vestry 6.5 s, 100 | cleared 16.5 s, 100 | Trial cleared 16.4 s, 94 |
| Vanguard + Mender | 2 | 6.4 s, 100 | Walk 5.1 s, 100 | Yard 7.7 s, 94 | cleared 28.3 s, 80 | Trial cleared 28.3 s, 80 |
| Mender + Vanguard | 1 | 5.8 s, 100 | Pens 5.4 s, 100 | Vestry 8.2 s, 100 | cleared 16.9 s, 100 | Trial cleared 16.9 s, 78 |
| Mender + Vanguard | 2 | 6.4 s, 100 | Walk 6.0 s, 100 | Yard 9.2 s, 100 | cleared 24.9 s, 70 | Trial cleared 29.9 s, 62 |
| Vanguard + Mender + Arcanist | 1 | 6.9 s, 90 | Pens 5.9 s, 100 | Vestry 7.8 s, 89 | cleared 17.9 s, 100 | Trial cleared 17.4 s, 71 |
| Vanguard + Mender + Arcanist | 2 | 5.5 s, 90 | Walk 5.5 s, 100 | Yard 10.1 s, 82 | cleared 27.8 s, 100 | Trial cleared 27.9 s, 80 |
| Mender + Vanguard + Arcanist | 1 | 6.9 s, 90 | Pens 7.3 s, 100 | Vestry 8.6 s, 100 | cleared 17.8 s, 100 | Trial cleared 17.9 s, 83 |
| Mender + Vanguard + Arcanist | 2 | 5.5 s, 90 | Walk 5.7 s, 100 | Yard 12.6 s, 100 | cleared 24.9 s, 100 | Trial cleared 24.9 s, 100 |

Every solo job reaches the Trial Hall and no combat room comes near the 90 s
limit; a whole run is 33–49 s of fighting. A bot that never leaves a slam or
circle takes a solo Vanguard into the Trial nearly dead and loses there.

Recorded 2026-12-28, after echo tactics, echo spells, Vanguard armour and the
early-room reinforcements. Solo rows moved only through armour. Parties of two
and three spend 1 to 7 s longer in most rooms than before, which is what the
reinforcements are for, and no echo dies in any row. Open balance questions:

- the evading bot still clears both Trials solo as an Arcanist or a Mender, and
  Bell Court as a Vanguard, although Trials are meant to need a party;
- echoes may now be too safe. Before this pass they died in telegraphs, which is
  what the playtest complained about, so nothing was tuned back before a human
  tries it.

## Run Loot

Loot lasts for one run and belongs to the active hero only. The hero has a
**charm** slot (a passive that gives a weak version of a party role) and an
**item** slot (one single-use effect). Both start every run empty.

| Stable ID | Name | Charm effect |
| --- | --- | --- |
| `clapper_charm` | Clapper Charm | A basic hit on a casting enemy interrupts it, then the charm recharges for 8 s. |
| `salve_knot` | Salve Knot | A basic hit heals the most wounded living echo within 240 px by 6, at most every 2 s. Never heals the hero. |
| `splinter_bead` | Splinter Bead | Once per attack, the nearest enemy hit also deals 50% of that hit to other enemies within 72 px. No effect on the Staff. |

| Stable ID | Name | Item effect (one use) |
| --- | --- | --- |
| `rally_flask` | Rally Flask | Restores 40% of maximum health to the hero and to each living echo within 240 px. |
| `hush_powder` | Hush Powder | Interrupts every casting enemy within 320 px, dealing 1 damage to each. |

| Cleared room | Offer (take at most one) |
| --- | --- |
| 1, Gate Yard | two charms |
| 2, either room | one consumable |
| 3, either room | the third charm, or the other consumable |
| Trial Hall, open arena | nothing |

- Each run rotates the charm pool and the consumable pool by the run seed, and
  offers follow that order. They never depend on what was picked and draw no
  random numbers, so a hero number always offers the same items, room 3 never
  repeats a room 1 charm, and its consumable is never the one room 2 offered.
  Consecutive heroes are offered a different pair of charms in room 1, and six
  in a row see every pair with either consumable first. Nothing drops if the
  hero is dying.
- **Stand on a pickup for 0.75 s to take it.** Leaving the 36 px circle resets
  the meter, and a pickup that appears under the hero waits until they step off.
  There is no key and no inventory. Taking into a full slot destroys the old
  item, which the pickup warns about. Taking one removes the whole offer.
  Each visible card shows name, kind, take meter and any replacement. The
  nearest pickup within 180 px also shows its effect, so inspection can
  happen outside the take circle. Cards move clear of HUD panels.
- The door opens whether or not anything was taken. Leaving the room, dying, or
  starting a run removes the pickups.
- The Clapper is not spent by a weapon that already interrupts (the Lance), by
  splash damage, or on an enemy that is not casting or is still in spawn grace.
  It is spent on any other direct basic hit on a caster, even one whose damage
  would have broken the cast anyway.
- Only direct basic hits trigger charms: not splash damage, and not a hit on an
  enemy in spawn grace. Salve Knot also keeps its charge when no echo in range
  is hurt, and its healing counts as the hero's in the Trial report. Splinter
  damage never interrupts, even from the Lance.
- Recharges carry between rooms, and a newly taken charm arrives ready. The
  charm's name marks where it fired, and the weapon panel shows it as ready or
  recharging.
- **`use_item` (`F`, or controller left shoulder) spends the held consumable**,
  and only when it has an effect: with nobody wounded in range (Rally Flask) or
  nobody casting in range (Hush Powder) it stays held and says so. It does
  nothing with an empty slot, during a dodge roll, while paused, or while combat
  input is held back after a modal. The item carries through rooms, the Trial,
  and the open arena until used. The Flask's healing counts as the hero's in the
  Trial report. Hush skips enemies still in spawn grace and does not spend a
  charm. The F slot stays in place and shows Empty, the held item or the
  last spent item (e.g. `Rally used`) through room transitions. Trying an
  empty slot during live play briefly shows `No item held`.
- Loot never changes a build. Echoes hold none and pick up nothing, the hero's
  record and the save are the same with or without it, and it is lost on death.
- Items do not count as covering a Trial need and do not change the job-choice
  star. The Full Trial panel keeps an uncovered need marked missing and names the
  held charm that helps: `✗ INTERRUPT` / `Missing · Clapper helps`. Clapper
  helps interrupt, Salve sustain, and Splinter area. Salve is named only while
  the party has a living echo, because it never heals the hero. Consumables are
  not named on the panel.

### Loot results

Recorded 2026-12-28 with the run matrix above. Both matrices take loot with a
flag (see `README.md`). These are bot results, a tuning proxy and not a
playtest. Party letters are the hero first, then the echoes: **V**anguard,
**A**rcanist, **M**ender. No item number was changed after this run.

The bot goes for a casting enemy while a Clapper is ready, throws Hush 0.3 s
into a cast in range, and drinks the Flask when anyone in range is at 40% health
or less.

**Trial scenarios** (`court_matrix.gd`, both Trials at level 5). A cell is hero
HP, then echo HP, at the clear, or `fail` and the time. Bold marks an outcome
that differs from the run without loot.

| Bell Court | None | Clapper | Salve | Splinter | Rally | Hush |
| --- | --- | --- | --- | --- | --- | --- |
| A+A+V | 10 · 120/101 | 43 · 120/107 | 10 · 120/107 | 10 · 120/101 | 58 · 120/114 | 10 · 120/101 |
| A+M | 120 · 120 | 120 · 120 | 120 · 120 | 120 · 120 | 120 · 120 | 120 · 120 |
| A+M+V | 98 · 120/101 | 120 · 120/107 | 98 · 120/113 | 98 · 120/101 | 98 · 120/101 | 98 · 120/101 |
| M+A+A | 15 · 120/120 | 95 · 120/120 | 15 · 120/120 | 15 · 120/120 | 63 · 120/120 | 15 · 120/120 |
| M+V | 98 · 107 | 120 · 114 | 98 · 114 | 98 · 114 | 98 · 107 | 98 · 107 |
| V+A | 48 · 120 | 48 · 120 | 48 · 120 | 54 · 120 | 96 · 120 | 48 · 120 |
| V+M | 108 · 120 | 108 · 120 | 108 · 120 | 108 · 120 | 108 · 120 | 108 · 120 |
| V+M+A | 74 · 120/120 | 74 · 120/120 | 74 · 120/120 | 74 · 120/120 | 74 · 120/120 | 36 · 120/120 |
| V+M+V | 112 · 120/120 | 112 · 120/120 | 112 · 120/120 | 59 · 120/120 | 93 · 120/120 | 70 · 120/120 |
| V solo | fail 4.9 s | fail 4.9 s | fail 4.9 s | fail 4.9 s | fail 10.5 s | fail 4.9 s |
| V+V | 118 · 120 | 118 · 120 | 118 · 120 | 118 · 120 | 118 · 120 | 72 · 114 |

| Slinger Gallery | None | Clapper | Salve | Splinter | Rally | Hush |
| --- | --- | --- | --- | --- | --- | --- |
| A+M | 120 · 120 | 120 · 120 | 120 · 120 | 120 · 120 | 120 · 120 | 120 · 120 |
| A+V | 120 · 114 | 120 · 114 | 120 · 120 | 120 · 120 | 120 · 114 | 120 · 114 |
| M+V | 75 · 72 | 75 · 72 | 50 · 116 | 50 · 92 | 75 · 72 | 75 · 72 |
| V+A | 42 · 95 | 42 · 95 | 42 · 95 | 42 · 95 | 90 · 95 | 42 · 95 |
| V+M | 74 · 120 | 74 · 120 | 74 · 120 | 54 · 95 | 74 · 120 | 74 · 120 |
| V+M+A | 100 · 95/120 | 100 · 95/120 | 80 · 119/120 | 100 · 95/120 | 100 · 95/120 | 100 · 95/120 |
| V+M+V | 84 · 120/120 | 84 · 120/120 | 84 · 120/120 | 84 · 120/120 | 84 · 120/120 | 78 · 120/100 |
| V solo | fail 15.5 s | fail 15.5 s | fail 15.5 s | fail 15.5 s | fail 20.7 s | fail 15.3 s |
| V+V | fail 21.4 s | fail 21.4 s | fail 21.4 s | fail 21.4 s | **4 · 112** | fail 21.4 s |

**Whole runs** (`run_matrix.gd`). A cell is the Trial's clear time and hero HP.
`Seeded` takes the first pickup of each room; the other columns give that one
item when Gate Yard clears. A consumable can be spent before the Trial.

| Party | No. | None | Seeded | Clapper | Salve | Splinter | Rally | Hush |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| V | 1 | 16.7 s, 94 | 16.3 s, 94 | 16.7 s, 94 | 16.7 s, 94 | 16.3 s, 100 | 16.7 s, 94 | 16.7 s, 94 |
| V | 2 | fail 17.9 s | fail 24.2 s | fail 17.9 s | fail 17.9 s | fail 17.9 s | fail 24.2 s | fail 17.9 s |
| A | 1 | 17.1 s, 100 | 16.5 s, 100 | 17.1 s, 100 | 17.1 s, 100 | 16.5 s, 100 | 17.1 s, 100 | 17.1 s, 100 |
| A | 2 | 25.5 s, 100 | 25.5 s, 100 | 25.5 s, 100 | 25.5 s, 100 | 25.5 s, 100 | 25.5 s, 100 | 25.5 s, 100 |
| M | 1 | 22.4 s, 100 | 20.0 s, 100 | 20.8 s, 84 | 22.4 s, 100 | 19.4 s, 100 | 22.4 s, 100 | 22.4 s, 100 |
| M | 2 | 26.8 s, 100 | 26.8 s, 100 | 25.3 s, 75 | 26.8 s, 100 | 26.3 s, 100 | 26.8 s, 100 | 26.8 s, 100 |
| V+M | 1 | 16.5 s, 100 | 16.5 s, 100 | 16.5 s, 100 | 16.5 s, 100 | 16.5 s, 100 | 16.5 s, 100 | 16.5 s, 100 |
| V+M | 2 | 28.3 s, 80 | 28.3 s, 80 | 28.3 s, 80 | 28.3 s, 80 | 28.2 s, 92 | 28.3 s, 80 | 25.9 s, 100 |
| M+V | 1 | 16.9 s, 100 | 16.6 s, 100 | 17.0 s, 100 | 16.9 s, 100 | 16.6 s, 100 | 16.9 s, 100 | 16.9 s, 100 |
| M+V | 2 | 24.9 s, 70 | 24.9 s, 70 | 24.9 s, 70 | 24.9 s, 70 | 24.9 s, 70 | 24.9 s, 70 | 24.9 s, 70 |
| V+M+A | 1 | 17.9 s, 100 | 17.5 s, 94 | 17.9 s, 100 | 17.9 s, 100 | 18.1 s, 94 | 17.9 s, 100 | 17.5 s, 94 |
| V+M+A | 2 | 27.8 s, 100 | 28.1 s, 92 | 27.8 s, 100 | 27.8 s, 100 | 27.8 s, 100 | 28.1 s, 92 | 27.8 s, 100 |
| M+V+A | 1 | 17.8 s, 100 | 17.7 s, 100 | 18.2 s, 100 | 17.8 s, 100 | 17.7 s, 100 | 17.8 s, 100 | 17.8 s, 100 |
| M+V+A | 2 | 24.9 s, 100 | 24.9 s, 100 | 24.9 s, 100 | 24.9 s, 100 | 24.9 s, 100 | 24.9 s, 100 | 24.9 s, 100 |

- **Rally Flask** is the only item that wins a lost Trial: Vanguard + Vanguard
  in the Gallery, with the hero at 4 HP. That is within the guardrail (no failed
  row cleared with more than half health). Solo Vanguard still fails, later.
- **Hush Powder** changes no outcome. It changes which casts land and where
  everyone stands afterwards, for better (Vanguard + Mender in run 2: 80 to
  100 HP) or worse (Vanguard + Mender + Arcanist in the Court: 74 to 36 HP).
- **Clapper Charm** never fires for a Lance hero, as designed, and changes no
  outcome. It helps most where the hero ends low: Mender + Arcanist + Arcanist
  in the Court goes from 15 to 95 HP. A Mender bot that chases casters with it
  takes more damage in whole runs (100 HP to 84 and 75).
- **Salve Knot** and **Splinter Bead** change no outcome. Echoes now stay near full
  health, so Salve has little to heal. Splinter speeds up a solo Mender by up to
  3 s.

### Field Drops

Killed enemies sometimes leave an instant-use drop on the floor. These are not
charms or items: they never enter a loadout, have no slot, key or panel, and
are used by walking over them. They come from the player's playtest request for
health and freezing drops, the way Vampire Survivors does it. All numbers below
are provisional.

| Stable ID | Name | Drop chance | Effect |
| --- | --- | --- | --- |
| `ember_heart` | Ember Heart | 12% of kills | Heals the hero and each living echo in the room for 12% of maximum health. |
| `frost_bell` | Frost Bell | 2% of the kills that did not drop a heart | Freezes every living enemy in the room for 2.5 s. |

- **Collecting.** Only the hero collects, by coming within 30 px. Within 90 px a
  drop slides toward the hero at 360 px/s, faster than the hero walks (260). Echoes
  never collect. Collecting shows a callout (`Ember Heart +12%`, `Frost Bell!
  Frozen 2.5 s`) and the usual heal effect on each healed actor. It does not
  credit the hero's healing in the Trial report.
- **Waiting.** A drop with nothing to do is not spent: a heart waits while the hero and
  every living echo are at full health, a bell while no enemy is alive. A waiting
  drop does not slide toward the hero. It still expires.
- **On the floor.** At most 4 at once; a drop that would be a fifth is skipped (its
  numbers are still drawn). Each lasts 12 s and blinks for the last 3 s. They are
  drawn in pixels with no text: a sea-glass heart with a brass core and a cobalt
  bell, each inside a pale ring, apart from the gold diamond and square of charms
  and items.
- **Where.** Combat rooms, Trials and the open arena, at the spot where the enemy
  fell. They are cleared on every room transition, on the hero's death and on a
  new run. Nothing drops while the hero is going down. Enemies removed without
  being killed (a cleared room, a trimmed population) drop nothing.
- **Determinism.** The roll has its own random stream, seeded from the run seed and
  the room index (`FieldDropTable.seed_for`), read once per kill in kill order. A
  kill takes one number, or two when it did not drop a heart, whether or not the
  floor has room. No other stream is read, so a room's enemies, waves, Trial and
  loot are the same with or without drops. Kill order comes from combat, so drops
  differ between two plays of a room only as far as the fight does.
- **Balance check.** The bots do not seek drops but walk over some. Against the
  matrices from before drops, no outcome, clear time, cast count or healing figure
  moved; only HP at the end of some rows rose (hero and echoes, never fell).
  Passive-hero Trials (`court_matrix.gd -- --idle`) are identical.

**Freeze** is a status on every enemy (`EnemyActor.apply_freeze(seconds)`,
`is_frozen()`), made to be reused by other sources, such as a mage ability.

- A frozen enemy does not move, attack, deal contact damage or advance any
  timer (windup, cast, cooldown, stun), and resumes where it was when it
  thaws. A cast held in the middle stays held.
- It still takes damage, an interrupting hit still breaks a frozen cast, and a
  frozen enemy can be killed. Darts already in flight keep flying.
- Applying it again keeps the longer time left; a shorter freeze never cuts a
  longer one. Spawn grace is not behaviour and keeps counting down under a
  freeze, so a freeze never extends the invulnerable spawn-in.
- It is shown by a pale ice shell over the body with a crown of three shards,
  so the colour is not the only cue; the shell blinks for the last 0.6 s. It
  tints through `modulate`, never the body colour, so a Brute's recover grey or
  a hit flash is the same after the thaw. `is_frozen` is in every enemy's MCP
  state.

## Echo Rules

An echo is not a recording of exact movement or button presses. Its build is
replayed deterministically at each level, while a job-specific tactical policy
chooses movement, targets, and abilities.

Tactical behavior should be inspectable and adjustable through a small set of
priorities, such as protecting the active hero, maintaining distance, healing
below a health threshold, or focusing marked enemies. Machine learning is out
of scope until conventional AI has proven insufficient.

If an echo exceeds the highest level in its build history, the player chooses
its next attribute when it levels. That choice extends the echo's history for
future runs. This is part of party progression, not a temporary run bonus.

Extension is a live choice on the echo's character sheet (see Level-Ups).
The sheet shows the live job, recorded job and recorded level. Only levels
beyond the record offer Might or Vitality. An echo cannot change equipment,
reassign earlier choices or choose another job. Each new choice
replaces the echo's record in the roster immediately and becomes durable at the
next save point (until the sheets close it can still be undone, which restores
the earlier record). A defeated echo, or one whose hero falls while its choice is
open, keeps only the levels it chose. Failure still counts as progression.

### Current Echo Runtime

Active-hero defeat snapshots a strict, ordered `HeroRecord`, increments the
persistent hero number, and starts a full-health level-1 Novice with Knife and
0 XP once the roster screen (see Death And Roster Resolution) is resolved.
Normal play starts with one party slot and one memorial slot; Trial clears
unlock their second slots.

Every echo starts as a level-1 Novice and applies its recorded attribute or job
choice automatically at each level, deriving the same stats and loadout in order
rather than restoring the fallen hero's terminal state immediately. Each enemy
reward grants its full XP once to the active hero and `ECHO_XP_RATE` (half) of
it to every living echo, so echoes reach each recorded choice later than the
hero: the hero has a job after Gate Yard, while an echo gets its own only
around the end of room 3 and meets the Trial at level 3 or 4 of a level-5
record. The echo's AI and its replayed build are untouched; only the pace
changes, which keeps the living hero doing the work in the first rooms. Past
the end of its record an echo keeps gaining levels, each one pending until the
player chooses its attribute (see Echo Rules). In Full, a star follows
the live level on its numbered world badge while a choice is pending.

Echoes use slot-specific follow anchors and deterministic target and
range-aware weapon selection within a leash around the active hero. Vanguard
closes to melee range; Arcanist approaches when out of range and retreats when
an enemy is too close. Mender prioritizes Mend for a friendly at 60% health or
less, retreats from nearby enemies, and limits pursuit to a support leash. Each
echo also casts its job's spells by the policies under Spells, from the same
level the hero would have them. An
echo carrying an interrupting weapon prefers a casting enemy within 450 pixels,
switches to that weapon in range, and shows the `interrupt` intent. Manual focus
still wins. Echoes take damage independently; a defeated echo is absent and
stops receiving XP for the remainder of that run without removing its slot
mate.

#### Echo Tactics

Targeting and weapons above choose what an echo fights; tactics decide where it
stands while it does. The rules as shipped (`src/echo/echo_tactics.gd`, driven
from `echo.gd`; enemies expose what they are about to hit as plain data through
`get_threat()`, and live darts through the `enemy_shots` group):

- **Telegraphed circles.** An echo inside a Brute slam (88 px) or a Hexcaller
  circle (110 px, where the cast started) leaves by the cheapest exit it can
  reach before the circle resolves, and keeps going until 7 px clear. It notices
  a circle 0.25 s after it appears, so it looks alive and not psychic. The exit
  avoids other circles, dart lanes, walls, pillars and the enemy crowd, and is
  kept for hysteresis so it does not flip direction. An echo that cannot get out
  in time does not start a pointless run. A Vanguard (an interrupting weapon)
  stays inside a hex when its lance can land before the cast ends, with 0.2 s to
  spare, and interrupts instead. Walking, the echo bends around live circles
  instead of into them, and goes back in once the slam has landed.
- **Darts.** After 0.25 s an echo steps sideways out of a dart in flight or a
  Slinger's locked aim line when it can clear the lane before the dart arrives.
  One dodge starts a 1.5 s cooldown, so close or repeated darts still land.
- **Ranged and support spacing.** Arcanist (180 px) and Mender (140 px) back off
  when any enemy is that close, not only the target. Each enemy within 1.5 times
  that distance pushes, the nearer harder, and a pull toward the hero's side
  (and, for the Mender, toward its allies, inside the support leash) bends the
  retreat. Walls and pillars add a penalty to directions that run into them, so
  a cornered echo slides along the wall or turns into the room. The backing off
  keeps going until the nearest enemy is 15% past the trigger. Both keep
  attacking while they move.
- **Always.** Evading outranks approach and attack movement but never the shot:
  an echo still fires when its target is in range. Focus, regroup, the leash and
  Mend keep their priority; regroup is not interrupted. Spells other than Mend
  wait while the echo is sidestepping.

Echoes do not collide with each other or with enemies, only with walls and
pillars, so an exit is blocked only by those.

### Echo Commands

The mouse wheel cycles the command address `All → Echo 1 → Echo 2 → All`,
limited to spawned slots. It returns to `All` after every command and when the
addressed echo falls. Middle-click an enemy to focus the addressed echoes; the
purple target ring identifies the selected enemy and shows each focusing echo's
slot. Focus ends when that enemy dies, leaves the active hero's leash, or
regroup is ordered.

Every echo has one **strategy**, shown as its command (`get_command_status()`;
focus and regroup show instead while they are active, and the world label then
adds the strategy). Focus only means a marked enemy.

| Strategy | Behaviour |
|---|---|
| `follow` (default) | The job tactics above, balanced. |
| `press` | Aggressive. Stays on its current target until it is gone, backs off from a crowding enemy only at half the usual distance, pursues a support leash 1.6 times longer, and evades only telegraphed circles, not darts. |
| `keep_back` | Cautious. Fights from the far side of the hero, away from the enemies near them (80 px behind), and never walks up to an enemy: it shoots what comes in range and backs off at 1.5 times the usual distance or 65% of weapon range, whichever is larger. It evades circles and darts (0.4 s dart cooldown). It fires only with no circle or dart about to hit it and no enemy within 90 px, and below 35% health it stops attacking and runs until it is back above 50% (Mend still lands). A Vanguard on `keep_back` guards the hero: it engages only enemies within 280 px of them. |
| `hold` | Guards its remembered point. Still attacks anything within its longest weapon range (not only enemies near the hero), does not chase, steps out of circles, darts and (ranged and support) contact, within 170 px of the point, and returns to the point once no enemy stands within 110 px of it. |

`E` (`echo_strategy`) cycles `follow → press → keep_back → follow` for the
addressed echoes; on `All`, every addressed echo moves to the strategy after the
first addressed echo's, so a mixed party converges. Pressing it on a holding echo
ends hold and moves on from the strategy it had. `Q` toggles hold for the addressed
echoes: on `All`, the command holds everyone unless everyone is already
holding, in which case it releases everyone, and leaving hold returns each echo
to the strategy it had before. Each echo remembers its own hold point, the spot
where `Q` was pressed. `R` clears focus, then moves the addressed echoes back to
their follow anchors; it keeps the strategy (a holding echo's point becomes where
it stops) before normal tactical behavior resumes. Strategies reset to `follow`
on a new run and survive room transitions. Per-slot
HUD rows expose command, tactical intent, cooldowns, and health. A short world
label (`ECHO 2 · Lv 5`, plus the command when it is not follow) sits higher for
each later slot, and focus-marker digits distinguish the echoes.

The wheel strip always shows All, 1 and 2. A light square marks the recipient on
the strip, beside the echo and on its Compact row. All marks every living echo.
A 1.8-second acknowledgement shows the command and the reset. Each row
shows live identity, health and strategy separately from focus.
Compact shows the cause of defeat when available and collapses the rows
four seconds after the last echo falls. World badges and tracks move apart
when actors coincide. Focus-marker digits distinguish the echoes.

### Echo Intent Feedback

The echo shows what it is doing, and how soon it can act again, without a
dedicated inspection screen. A status overlay below the echo shows its health,
the selected weapon's cooldown, and one pip per known spell that fills as the
spell recharges and turns solid when ready. Both modes show an
intent glyph. Full adds a matching line to the target. Each glyph has its own
shape so colour is never the only signal:

| Intent | Glyph | Colour |
|---|---|---|
| attack | crossed lines | red |
| approach | chevron toward the target | cyan |
| retreat | chevron away from the target | orange |
| hold | two bars | grey |
| follow | three dots | blue |
| regroup | ring with dot | blue |
| heal | plus | green |
| cast | four-pointed burst | teal |
| interrupt | zigzag | yellow |
| evade | diamond | pink |
| idle | none | none |

The shown intent changes at most every 0.25 seconds. During a fight, waiting on
weapon cooldown shows as attack (or interrupt against a casting target) rather
than hold; the hold stance still shows hold. Full lists the intent with its
target and range (`Interrupt → Hexcaller · 212 px`, `Mend → Hero 2 · 38%`,
`Frost Ring → Drifter · 96 px`) and every cooldown (`Mace Ready · Sling 0.4s ·
Mend 3.4s`; a ready spell shows only its name). When Mend lands, the
healed ally also gets a green ring and a floating amount, not only the caster.

## Death And Roster Resolution

When the active hero falls, the run ends and the roster screen can open before
the next run. The rules as shipped:

- **Who qualifies.** Only a hero who chose a job (level 3 or later) becomes the
  candidate. A hero that never advanced has no role, is not offered, and a
  one-line notice says so.
- **When the screen opens.** It opens when there is a candidate or the memorial
  holds at least one hero (so swapping stays reachable after a short run).
  Otherwise the next run starts at once. The tree is paused while it is open.
- **Placement is mandatory.** A candidate must be placed or discarded before the
  run can start. Capacity starts at 1 party slot and 1 memorial slot. The first
  Trial clear earns `party_slot_2`; the third total clear earns
  `memorial_slot_2`. An earned slot is usable at the next resolution, never by
  adding an echo to a run in progress.

| Action | Result |
| --- | --- |
| candidate → empty party or memorial slot | joins or is stored |
| candidate → occupied party slot | takes the slot; the occupant goes to the first free memorial slot, else is **lost** |
| candidate → occupied memorial slot | takes it; the occupant is **lost** |
| party ↔ memorial, party ↔ party | swap (party order sets slot numbers) |
| party/memorial → empty slot of the other zone | moves |
| discard candidate | costs one Echo Anchor; roster and memorial unchanged |

A move that loses a hero shows that hero's name and needs a second confirming
press; lost heroes are gone for good. Moves that lose nobody commit at once and
can be undone by moving the heroes again. When both zones are full the screen
says so up front (placing the candidate replaces someone for good), repeats it
when the candidate is picked, and names the displaced hero in the confirmation.
Refusing a candidate with a discard needs an Echo Anchor and a second confirming
press.

**Echo Anchor.** A run-only preservation item (`anchor`) spent on the roster
screen to discard the fallen hero. Each Trial clear grants one, up to a maximum
of one held. It is saved only as part of an open resolution's `pending` entry;
an unspent Anchor is dropped when the next run begins. Later loot tables may
replace the clear-award source without changing the item rules.

The screen is kept short; the full roster is five calm rows. Each row reads
`Hero N · Job · Lv L` (the recorded level; see below). One line names the next
Trial with its needs as icons marked ✓ or ✗ for the party's jobs, and a
`Missing INTERRUPT: Vanguard` line appears only when a need is open. The
provider breakdown (`Roster covers: INTERRUPT ✓ Vanguard · …`) is behind the
Details toggle (`D`). The next roster unlock is shown only while there is one.
Keys sit on the buttons: `1`–`5` rows, `X` discard, `Enter` confirm or start,
`Esc` cancel, `T` return to title, `D` details.

The line under the title gives the death: `Hero 10 fell as an Arcanist. Killed by Slinger
dart.` The cause is the enemy whose damage last landed on the hero (Slinger dart,
Hexcaller field, Brute slam, Skitter bite); it is left out when none is known and
is not kept in the save. The candidate row explains a level gap: a hero who reached
level 12 with the level-12 choice unspent is recorded at level 11, shown as
`Reached 12 · recorded 11 · 1 choice unspent`. The recording rule is unchanged
(only levels with a chosen attribute or job count). A screen restored from a save
cannot show that note.

**Discard.** The button carries everything the player needs: `Discard Hero 7 ·
needs 1 Echo Anchor · 0 held [X]`. With no Anchor it is disabled and says `Clear
a Trial to earn one`. The first press arms it and Confirm takes its place; Esc
cancels.

**Input guard.** The screen ignores clicks and keys until every combat input
(both attacks, the four spells, dodge, item, focus) is released and 0.4 s have
passed since it opened. Rapid attack clicks at the moment of death therefore
cannot select or move a roster row.

**Return to title.** `T`, the `Return to title` button, or `Esc` when there is
nothing to cancel leaves for the title with the resolution still pending. Every
committed move or discard is saved at once with `pending` and the current Anchor
count, so Continue (or a closed window) reopens the same decision with the same
candidate, Anchors and roster, including moves already made on the screen. A
selection that is not yet committed is dropped. Esc always cancels a selection
or a pending loss first.

Memorial heroes are frozen: they do not gain XP, extend their history, or join
runs. M3 caps both zones at two slots; larger parties remain a later readability
question.

**Persistence.** Hero numbering, unlock IDs, per-Trial clear counts, party and
memorial records persist across launches. The save points are death after chosen
extensions are committed and `pending` is set, every committed roster move or
discard while the resolution is open (`pending` stays set), confirmed resolution
with `pending` cleared, and Trial clear with its unlock award. Reopening with a
pending entry restores that resolution and its Anchor before the first run.
Closing mid-run abandons the run and any unsaved extension choices. Both
pause menu exits follow this rule and leave the last save intact.

## Progression Layers

Permanent progression should create options rather than simply multiply
damage:

- new echoes and extended build histories;
- party slots up to the M3 cap of two;
- memorial slots up to the M3 cap of two;
- new jobs, skills, enemies, regions, and encounter combinations; and
- additions to the possible loot pool.

Equipment is found, equipped, and lost within a run. Unlocks may add items to
future drop pools, but should not guarantee stronger starting equipment.

### Prototype Attribute Rules

The current vertical slice uses stable attribute IDs `might` and `vitality`.
Heroes begin at level 1 with 0 XP, 100 max health, 25 attack damage, and the
`novice` job. Every level grants exactly one ordered build choice. Level 2
offers Might or Vitality. Level 3 is the advancement level at 200 total XP and
offers `vanguard`, `arcanist`, or `mender` instead of an attribute. Level 4 and
every later level return to attributes; progression is temporarily unlimited in
this prototype. Might adds 5 attack damage; Vitality adds 20 max health and
raises current health by the same amount rather than fully healing. Derived
stats and job state are replayed from the same ordered `choices` array.

**Armour** is a job trait, so it covers a hero and an echo alike: a Vanguard takes
20% less damage from every source. Other jobs have none. The character sheet
states it on one line with the job's spells and the level any locked one opens.

**Experience.** The first four levels cost 100 XP each, so a hero is level 5 at
400 XP and the rooms' totals do not move. From level 5 each level costs more:
leaving level `L` costs `100 + 25 × (L − 4)²`.

| Level | 5 | 6 | 7 | 8 | 9 | 10 | 12 | 15 | 20 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| XP to the next level | 125 | 200 | 325 | 500 | 725 | 1,000 | 1,700 | 3,125 | 6,500 |
| Total XP on reaching it | 400 | 525 | 725 | 1,050 | 1,550 | 2,275 | 4,600 | 11,025 | 32,900 |

Kill XP also fades for a recipient that out-levels the content: full up to level
8, then falling in a straight line to nothing at level 20, for each hero or
echo by its own level (never below 1 while the fade is above zero). The Full HUD
shows the multiplier next to the XP (`XP 30 / 500 · ×0.83`). Rewards that are
not kills are not faded. This replaces the earlier flat 100 XP per level, which
let a party in the open arena climb from level 20 to 45 and become impossible to
kill. Echoes earn half of each reward (see Current Echo Runtime), the hero all
of it. Saves written under the flat curve are migrated by schema version 2: a
record keeps its level and its choices.

### Level-Ups

**Changes an established rule.** Level-ups, the job choice and echo extension
used to open a forced modal the moment XP crossed a threshold. At the user's
request (playtest, 2026-12-15: levels came so fast the screen kept interrupting
play) they are now deferred:

- XP raises the level at once, but the choice waits. Nothing opens by itself and
  nothing pauses; derived stats and the job change when the choice is made.
- A **level-up indicator** appears at the bottom centre while any choice waits,
  with pulsing gold chevrons, a count of all waiting levels and the shortcut
  `[C / RB]`. A second line splits the count between the hero and each
  pending echo by slot. A sea-glass diamond marks a pending echo extension.
- The `level_up` action (`C`, or the controller's right shoulder button `RB`)
  opens character sheets and pauses combat. They are character sheets first
  (stats, equipment, job, recorded history), so they open whenever play is live,
  with or without choices waiting; the indicator above only shows while
  something waits. The hero stays on the left. Up to two living echoes appear beside the hero, pending
  first in slot order. Larger parties page through pairs of echoes. The order
  stays fixed until the sheets close.
- Each badge counts the character's waiting levels. Start on the first pending
  character in queue order (hero, then echoes by slot). Choose any character
  with a pending level. Its next choice applies immediately and in level order.
  When more than one character has levels waiting, the header names the owners
  and their counts (`Player ×1   Echo 2 ×2`).
- **Undo.** While the sheets stay open, the choices made in this visit can be
  taken back, newest first, per character: an `Undo [Z / X]` button on that
  sheet (shown only when it has something to undo), the `Z` key, or controller
  `X` for the focused character. It covers the hero's attribute picks, the hero's
  job choice and an echo's history extensions; recorded levels and choices from
  an earlier visit are never offered. Undo removes the last entry of the
  `choices` list, so the level is pending again and every derived number and the
  loadout are replayed from the shorter list: undoing the job returns the
  Novice with the Knife. Weapon selection and every cooldown stay as they were;
  nothing is reset or refunded. Undoing Vitality takes the same 20 off current
  and maximum health, never below 1 (and never above what it was), so
  pick-and-undo cannot heal. An echo's roster record returns to the record it
  had before the pick. Undo writes no save: it only changes what a later save
  point (death, resolution, Trial clear) would record. Closing the sheets makes
  everything final. Undo works with the "only between fights" rule on; only
  spending waits for a clear room. Reassigning a recorded history stays out of
  scope.
  At hero level 3 the three jobs replace the attribute buttons. A sheet with
  no choice pending is read-only. The last choice does not close the sheets:
  they refresh in place, every badge reads "up to date" and they stay open until
  the player closes them.
- Press the same key, `Esc`, controller Start or `B` to close. Unspent
  choices stay pending and play resumes. The sheets cannot open behind the
  pause menu, roster screen or defeat transition.
- A waiting choice does not stop the exit door and goes with the hero into the next
  room. It does stop the Trial from starting (level 5 with no choice pending), so
  the job is chosen first. A hero who falls keeps only the levels it chose, as
  before: dying with the job unchosen leaves no record to inherit, and an echo
  that falls loses its waiting levels.
- **Optional rule, off by default: levels only between fights.** With it on the
  choices can only be spent while no enemy is alive. The sheets still open for
  viewing; their `+` and job buttons are disabled and the header and each
  waiting column say `clear the room first`. The indicator shows the same text
  instead of the pulse and key until the room is clear. The switch is
  `LevelUpPolicy.REQUIRE_CLEAR_DEFAULT` / `Main.level_up_requires_clear`.
  This rule has no player-facing setting yet. In the open arena the window
  is the moment between a full clear and the next respawn.

## Encounter Philosophy

Enemies should create explicit role checks rather than merely gaining health:

- armor that rewards magic or armor breaking;
- dangerous casts that reward interruption;
- swarms that reward area control;
- focused pressure that rewards protection and healing;
- positioning mechanics that reward mobility; and
- linked enemies that require coordinated target priority.

Early encounters should be survivable by a novice alone. Later encounters may
be intentionally unreasonable without complementary echoes.

## Combat And Controls

Combat is real-time and movement is directly controlled with a keyboard or
controller. The initial keyboard scheme uses `WASD` or arrow keys for movement
and `Space` for a directional dodge roll. Click-to-move remains a possible
alternative control scheme rather than the default.

`use_item` spends the held consumable (see [Run Loot](#run-loot)): `F`, or the
controller's left shoulder button.

**Attacks and spells.** The mouse carries two attacks and the number keys carry
the spells. `basic_attack` (left click) swings the first loadout weapon and
`secondary_attack` (right click) the second; both are always live, each with its
own cooldown, and holding a button repeats its attack whenever it comes off
cooldown. There is no selected weapon for the player. `spell_1` to `spell_4`
(keys `1` to `4`) cast the four spell slots (see [Spells](#spells)). The middle
button (`echo_focus`) focuses an enemy for the echoes and the wheel still cycles
the echo being addressed; `E` is only `echo_strategy`. Range and targeting rules
belong to the spell, not to its keybinding, and every action is remappable.

### In-run HUD

`hud_detail` (F10) and **HUD detail** in Pause switch between Compact
(default) and Full. Compact keeps HP numbers, job portraits, level, XP
progress, echo commands, room and exit state and a loot reminder when
relevant. At or below 30% health the hero also shows HP in the world.
Full adds the run number, exact XP and fade, echo intent, targets, distances,
individual cooldowns, Trial providers and reports. Pause also shows the run
number. Moving under a panel can move the panel without fading vital numbers.

Both modes show two attack slots (`LMB`, `RMB`) with independent cooldowns and
mark interrupting attacks with “breaks casts”. The four spell slots (`1` to `4`)
distinguish empty (the job has no spell there), locked (the job has one and the
level is too low), ready, cooling and targeting (the key is held and aiming). The
hero reports them through `HeroActor.get_hotbar_entries()`: always four entries
of `{id, name, icon, cooldown_fraction, seconds_left, state, unlock_level}`.

**HUD size** in Pause cycles Auto (default), Small (82%), Normal (100%) and
Large (114%). Auto uses the inverse square root of the actual canvas stretch
clamped to 80–112%. The top row can shrink further to fit. These preferences
affect the in-run HUD and pickup cards. World scale, sheets and roster stay
unchanged. Both settings persist in `user://settings.cfg` separately from
progress. Headless runs use memory by default.

### Pause

The `pause` action (Esc or controller Start) opens the menu during live play
and resumes from its main page. Combat, movement and timers stop while the
menu is open. Resume has initial focus. Controls shows the title menu guide.
Esc, Start or controller B returns from the guide or a quit confirmation.
Quit to title and Quit game each warn that unsaved progress will be lost
and focus Back until the player chooses to leave.

While the character sheets (see Level-Ups) or roster resolution is open, the
pause menu cannot open: `Esc` or controller Start/`B` closes the panel, and `Esc`
still cancels a roster selection. The three-second Trial warning continues
uninterrupted and cannot open the pause menu.

### Basic Attacks

Basic attacks come from the equipped weapon rather than the hero's job. A
weapon may be restricted to one or more jobs, but it grants the same basic
attack to every job allowed to equip it. Basic attacks cost no mana, require a
direction and an attack input, and use a weapon-specific internal cooldown.

The default mouse scheme aims relative to the active hero. The left button
attacks with the first weapon of the loadout and the right button with the
second; each has its own cooldown, so one is never blocked by the other's. After
any attack the other button waits a shared 0.12 seconds, so a single stroke
cannot land both hits. This maps naturally to aiming with a gamepad's right
stick and two triggers. An echo has no buttons: it still picks its weapon by
range and by the need to interrupt, and the shared lockout does not apply to it.

Basic attacks may be melee shapes such as an arc or thrust, or physical ranged
attacks such as a bolt that travels until it hits something or reaches its
maximum distance.

The prototype has seven stable weapon IDs. Novices equip only `knife`, a short,
quick melee arc; their right click therefore does nothing. Vanguards equip
`sword`, a medium and wider melee arc, and `lance`, a long and narrow melee
thrust. Arcanists equip `wand`, a shorter and quicker projectile, and `staff`,
a longer and slower projectile. Menders equip `mace`, a wide melee arc, and
`sling`, a medium-range projectile. Advancing changes the loadout immediately.
Weapons use progression-derived attack damage
multiplied by their `damage_multiplier`; both Mender weapons use the default
0.8 multiplier, so 25 base damage deals 20.

Two weapons carry role flags:

- `lance` hits are marked `interrupts`, which breaks an enemy cast outright.
- `staff` bolts splash for 60% damage on other enemies within 80 pixels of an
  enemy hit. Wall hits do not splash.

Basic attacks are otherwise single-target, so splash makes the staff the
Arcanist's answer to packs.

### Spells

Spells are learned from jobs by level and cost nothing but their cooldown (there
is no mana yet). Each is data (`SpellDefinition`, the `.tres` files under
`src/combat/spells/`, stable IDs): id, display name, cooldown, targeting mode,
cast range, area radius, icon, colour and the numbers of its effect. Every
number below is provisional and lives in those resources.

A job lists a spell for each of the four slots, and the hero's or echo's level
decides whether it is known yet. Nothing is saved: the spells follow from job
and level, so undoing a job choice removes them. The level used is the live level
(a level whose attribute is still waiting counts). Slots 3 and 4 stay empty.

| Job | Level 3, slot 1 | Level 6, slot 2 |
|---|---|---|
| Mender | `mend` | `sanctuary` |
| Vanguard | `guard` | `shield_bash` |
| Arcanist | `frost_ring` | `meteor` |

| Spell | Targeting | Cooldown | Range | Area | Effect |
|---|---|---|---|---|---|
| `mend` | friend | 6 s | 240 | none | heals 60, or 30 on the caster |
| `sanctuary` | ground | 14 s | 320 | 100 | a circle for 5 s that heals friendlies inside 8 per second |
| `guard` | around_self | 10 s | none | 130 | 2.5 s: friendlies in the circle take 60% less damage |
| `shield_bash` | enemy | 7 s | 90 | none | 1.5 times attack damage, interrupts, knocks back 90 px; freezes nothing |
| `frost_ring` | around_self | 12 s | none | 150 | freezes enemies inside for 1.5 s (a frozen cast pauses, it does not break) |
| `meteor` | ground | 11 s | 480 | 110 | after a 0.9 s telegraph, 2.5 times attack damage to every enemy inside; never hurts friendlies |

Only Vanguard spells interrupt, so the roles stay interdependent (Design Pillar
1): Meteor can break a cast only by damage, never by itself. Guard multiplies
with Vanguard armour (a guarded Vanguard takes 0.8 x 0.4 = 32% of a hit) and
does not stack with a second Guard: the strongest applies, an equal one refreshes
the time. Spell damage gives normal kill credit, never hits an enemy still
spawning in, and does not trigger charms (only direct basic hits do). Healing
counts in the Trial report like Mend.

**Targeting modes** (`self`, `around_self`, `friend`, `enemy`, `ground`):

- `friend`: the friendly nearest the cursor within about 60 px and in range; else
  (a tap with nothing aimed) the most wounded friendly in range, ties to the
  active hero, then to node name. Aiming at yourself works. A healing spell
  needs a wounded target: an aimed full-health friend falls back to the most
  wounded one.
- `enemy`: the enemy nearest the cursor within about 80 px and in range, else
  the nearest in range. Enemies still spawning in are not targets.
- `ground`: the cursor, clamped to cast range from the caster and then inside
  the room (24 px from the walls).
- `self` and `around_self`: cast at once, centred on the caster.

**Casting as the player.** Pressing a spell key starts aiming: the range, the
area under the cursor and the chosen target are previewed, and the hotbar slot
reads *targeting*. Releasing casts there, so a quick tap casts at once. Right
click or `Esc` while held cancels; that input is consumed, so it neither attacks
nor opens the pause menu, and a right button still held afterwards stays quiet
until it is let go. `self` and `around_self` spells cast on press and keep
showing their radius while the key is held. A spell that is cooling says how
long; an invalid cast spends nothing and says why (`No one needs healing`,
`No enemy in range`, `No enemies in range`).

Friendly spell areas and telegraphs must read differently from enemy ones in
colour *and* shape (see art-direction.md: red slam teeth and magenta hex
lozenges are enemy language). `SpellVisual` and `SpellPreview` draw them; the
rules never read either.

**Echo spell policies** (`src/echo/echo_spells.gd`; one small rule per spell, no
clock or randomness, one cast per tick, never while the echo is sidestepping a
threat, and the cast is validated again so a stale target spends nothing). The
echo shows a cast as the `cast` intent, named after the spell.

- `mend`: for a friendly at or under 60% health, the most wounded first (unchanged).
- `sanctuary`: two or more friendlies under 75% near one spot, or the hero under
  50% while Mend is cooling; the circle goes where it covers the most missing
  health and only where it is within 320 px.
- `guard`: a telegraph about to land (inside 0.6 s) or a dart on course (arriving
  inside 0.6 s) for a friendly within 130 px, or the hero under 50% with an enemy
  within 80 px of them.
- `shield_bash`: on a casting enemy within 90 px that the echo's Lance cannot
  answer now (cooling, or not pointed at it); else on a Brute winding up beside a
  squishy friend (a non-frontline job, or anyone under 50%).
- `frost_ring`: two enemies, or one Brute, within 130 px of the caster; a
  `keep_back` echo uses it on a single enemy.
- `meteor`: on the densest cluster of three or more enemies in range, else on a
  casting enemy standing still; it aims where they are, with no lead.

Echoes learn each spell at the same level as the hero, from their live level.

## Initial Jobs

The combat proof uses three first jobs:

- **Vanguard:** holds attention, interrupts, and protects allies with Guard.
- **Arcanist:** deals ranged damage, freezes crowds and drops Meteors on clusters.
- **Mender:** provides backline sustain with weak offense, Mend and Sanctuary.

Jobs have exclusive weapon loadouts and grant spells by level (see
[Spells](#spells)). Vanguard uses Sword/Lance and has Guard and Shield Bash,
Arcanist uses Wand/Staff and has Frost Ring and Meteor, and Mender uses
Mace/Sling and has Mend and Sanctuary. Mana and passives are not implemented yet.

Each job lists capability tags that Trials check: Vanguard provides
`interrupt` and `area`, Arcanist provides `area` and `range`, and Mender
provides `sustain`. Novice provides none.

Names and spells are placeholders. The jobs test whether recorded and newly
controlled heroes form meaningfully different parties.

## Prototype Enemy Population

The open arena, reached beyond the Trial, maintains a population of seven
enemies. Each defeated enemy awards
its XP once to the current active run, regardless of whether the active hero
or echo made the kill, and is replaced after a short delay. Spawn choices use
fixed seeds, stay inside the arena, avoid the active hero, and prefer
separation from existing enemies. Because spawning follows paused simulation
time, replacements cannot appear behind the open character sheets.

It fills on arrival; a Skitter pack can take the first fill above seven.

**The crowd grows.** Because kill XP stops mattering by about level 18, the open
arena has to be able to end a run another way: every 30 s of time spent in it
(paused time excluded) adds one enemy to the target population, up to 16 in
total, and the clock starts over whenever a run enters the arena. It never adds to
an arena a fixture emptied, nor while a Trial is warning or active. In
`tests/arena_soak.gd` a Mender with two echoes at the level cap held out for about
ten minutes; parties whose echoes fall early, and solo heroes, die in the first two
minutes.

Enemy variants test specific party skills. The arena mix depends on the active
hero's level, and a separate seeded type stream chooses each variant, so
spawn positions stay reproducible:

A normal run arrives well past level 4; the lower rows apply to fixtures that
start in the arena.

| Level | Mix |
| --- | --- |
| 1–2 | Drifters only |
| 3 | Drifter 55 / Skitter pack 25 / Slinger 20 |
| 4+ | Drifter 40 / Skitter pack 20 / Slinger 15 / Brute 15 / Hexcaller 10 |

The variants:

- **Drifter** (`drifter`): a red square that wanders and deals contact damage.
  50 HP, 50 XP.
- **Skitter** (`skitter`): an orange triangle that tests area damage. It
  spawns in packs of four within a 40-pixel cluster, pulses during a 0.8 s
  spawn grace, then chases the nearest friendly and deals 8 contact damage
  every 0.6 s. 45 HP, 10 XP each, so a level-5 hero cannot one-shot it.
  - A pack takes one replacement slot, but its members count individually
    toward the population afterward. The arena can briefly exceed seven until
    enough enemies die.
- **Brute** (`brute`): a dark-red octagon that tests protection.
  - It chases the nearest friendly. Within 70 pixels it winds up for 0.9 s,
    behind a red ground circle that fills and flashes dark crimson at the end.
  - The slam deals 50 to every friendly within 88 pixels. The Brute then
    recovers for 0.7 s, desaturated and stationary, before a 0.8 s cooldown.
  - It deals no contact damage and cannot be interrupted. 600 HP, 70 XP.
  - A moving hero can leave the circle in time, but an echo standing in melee
    takes the slam.
- **Hexcaller** (`hexcaller`): a magenta hexagon that tests interruption and
  range. It keeps about 340 pixels from the nearest friendly (flees below 240,
  approaches above 440).
  - It casts for 2.0 s. At cast start it locks a radius-110 magenta circle on
    the nearest friendly's position; the circle stays there and fills with
    progress. On resolve, every friendly inside takes 55.
  - A white radius-34 break ring and a 44×4 cast bar mark the cast as
    interruptible. A `lance` hit breaks it, as do 60 cumulative damage during
    the cast (for example, three Mender hits of 20). A break cancels the cast,
    stuns it for 1.5 s, and shows a floating "INTERRUPTED" for 0.8 s.
  - The first cast comes 1.0 s after spawn grace, with a 2.0 s cooldown after
    each cast. 140 HP, 80 XP.
- **Slinger** (`slinger`): a teal diamond that tests range and protection. It
  keeps about 380 pixels from the nearest friendly (flees below 260).
  - Every 2.4 s it fires at the friendly with the lowest health fraction within
    600 pixels, nearest on ties. A 0.6 s windup shows a red aim line that tracks
    its target for 0.45 s and freezes for the last 0.15 s. The line ends at the
    target with a small marker rather than continuing through other friendlies.
  - The dart travels at 420 for up to 640 pixels, stops at walls, and deals 14
    to the first friendly it touches. A dodge-rolling hero takes none. 45 HP,
    50 XP.

Telegraph colours follow one rule: red or orange marks incoming damage, white
marks interruptible, and green or cyan marks friendly effects. The Brute's
last-0.1-second outline is therefore dark crimson, not white. Every telegraph
lasts at least 0.6 seconds. Each variant also differs in shape, so recognising
it does not depend on colour alone.

## Trial: The Bell Court

A Trial is a scripted encounter that names the party needs it checks. The first
is **The Bell Court** (`bell_court`), which needs **interrupt, area, and
sustain**. Odd hero numbers face Bell Court and even hero numbers face
**Slinger Gallery** (`slinger_gallery`). Rotation uses the persisted hero number
and happens before roster resolution, so its Next Trial line, coverage and job
advice name the next run. Closing and reopening preserves the selection. Either
Trial fires once per run when the hero walks into the Trial Hall, the fourth
room, at level 5 with no level choice pending. It also fires in run 1 with no
echo (decision G5), so the first hero meets it with only their own job.

- **Warning (3.0 s).** A banner names the Court and its needs. The Trial Hall
  is empty until the Court begins.
- **Active.** Every Court enemy spawns with 1.0 s of spawn grace.
  - At t=0: two Brutes at (-150, -170) and (360, -150), and a Hexcaller at
    (420, 150).
  - At t=4 s: a Skitter pack of four at (-440, 220).
  - At t=12 s: a Skitter pack of four at (460, 230).
  - With **two echoes present at the start**, the Court adds two Hexcallers at
    t=0 at (-330, 250) and (520, -40), plus a Brute at t=8 at (300, 250).
    Every Court enemy has 1.25 times its normal maximum health (Brute 750,
    Hexcaller 175, Skitter 56.25); damage is unchanged. With zero or one echo,
    the original waves and stats are completely unchanged.
  - These centres and the 40-pixel pack jitter stay on-screen and outside the
    HUD panels when the player is at the arena centre.
  - Pack jitter and enemy seeds come from the encounter's own seeded random
    stream (seed 7117), so the Court replays identically.
- **Cleared** when every wave has spawned and no Court enemy is alive. The
  east door opens to the open arena. Rewards are kill XP (300, or 530 with the two-echo spawns),
  one Echo Anchor (maximum one held), and any capacity unlock earned by the
  total clear count.
- **Failed** if the active hero is defeated first. The next hero faces the other
  Trial; the failure report still names the fallen hero's Court.

Intended outcomes, from which the Court is tuned:

| Party | Covers | Expectation |
| --- | --- | --- |
| Vanguard + Mender | interrupt, area, sustain | clears; margin may vary by player/echo order |
| Vanguard + Arcanist | interrupt, area | no sustain; fails or clears only thinly |
| Arcanist + Mender | area, sustain | no reliable interrupt; circles land, heals offset some |
| Vanguard + Vanguard | interrupt, area | no sustain; fails or clears only thinly |
| Novice or solo | little or none | usually fails |
| Two-echo parties with Vanguard and Mender | interrupt, area, sustain | two-echo Court clears at echo levels 4 to 7, with tighter margins than a one-echo Court |
| Arcanist + Arcanist + Vanguard | interrupt, area | no sustain; fails or clears only thinly |
| Mender + Arcanist + Arcanist | area, sustain, range | no reliable interrupt; circles land, so it should fail or clear only thinly (the default bot clears it at level 5 with 15 HP) |

Results of 2026-12-28 are in [Loot results](#loot-results), column None. One row
misses its target: **Vanguard + Vanguard** clears with the hero at 118 HP instead of
thinly. Two armoured Vanguards that interrupt and Guard do not need healing there.
It stays as is until a human playtest.

The Vanguard echo prioritises casters and uses the Lance, so it interrupts
without help. The Arcanist echo does not interrupt, though a player-controlled
Arcanist can break casts with the Wand. The deterministic harness bot is only a
balance proxy; human playtesting remains the exit-condition evidence.

## Trial: The Slinger Gallery

**Slinger Gallery** (`slinger_gallery`) checks **interrupt, area, and range**.
Vanguard + Arcanist covers all three; Vanguard + Mender misses range. It uses
existing enemies and the same Trial Hall start, 3-second warning, 1-second spawn
grace, clear/failure rules and report as Bell Court. Seed **9203** controls enemy
seeds and any pack jitter. Positions below are world coordinates with the hero
at (0, 0); at 1280×720 that maps to screen (640, 360).

| Earliest active time | Enemies and spawn centres |
| --- | --- |
| 0 s | Three Slingers: (360, -30), (540, 120), (-440, 280); two Hexcallers: (-330, 260), (520, 0) |
| 8 s, once at most two enemies survive | Four Skitters: (300, 80), (410, 80), (300, 190), (410, 190) |
| 18 s, once at most two enemies survive | Three Slingers: (-330, 150), (240, 280), (-540, 280); Hexcaller: (540, 270) |

The Skitters form a loose square and converge into a melee pack. Each is an
explicit single spawn, so the catalog's retained **40 px** pack-jitter radius
adds no displacement to this layout. The optional wave `max_alive: 2` gate
prevents delayed groups from stacking into a mob: at most **six** enemies are
alive, including the large-party opening. Times are lower bounds, not forced
reinforcements while the previous group remains intact.

Gallery-only `enemy_overrides` apply before an enemy enters the tree:

| Enemy | Move speed | Flee below | Approach above | Base max HP | Dart damage |
| --- | --- | --- | --- | --- | --- |
| Slinger | 300 px/s | 300 px | 360 px | 45 | 25 |
| Hexcaller | 160 px/s | 250 px | 400 px | 140 (scene default) | — |

These are exported properties applied by stable enemy ID through an explicit
numeric allow-list. Other properties, unknown keys, nonnumeric/negative/nonfinite
values, and nonpositive maximum health are ignored. The open arena and Bell
Court retain their scene speeds (100/85), distances, Slinger damage (14), and
other constants. Gallery Slingers (300 px/s) outrun echoes (220) and the hero
(260) between their unchanged 0.6 s windups; their 300 px flee threshold still
puts them within Sling/Wand/Staff range, so ranged weapons answer them and pure
melee does not. The arena walls remain at x=±900, y=±550; spawn centres start at least
248 px from a wall, but eventual cornering remains possible. No wall AI changed.

With **two echoes present at encounter start**, add one Slinger at t=0 at
**(265, -302)** and multiply every Gallery enemy's maximum health by **1.25**:
Slinger/Skitter **56.25**, Hexcaller **175**. Damage and movement do not scale
further. Zero- and one-echo parties get the base five-enemy opening and health.
All spawn centres, complete potential jitter bounds, bodies and 40 px clearance
fit on screen and clear the supplied HUD panels at the arena centre; Hexcaller
bounds include the break ring and cast bar. All distinct spawn centres,
including later and extra waves, are at least **100 px** apart beyond jitter.
Every ranged spawn is at least **320 px** from centre.

Clearing awards kill XP (**580**, or **630** with two echoes), one Echo Anchor
(maximum one held), and capacity unlocks based on total clears across both
Trials. There are **13** base enemies, or **14** with two echoes. The failure
report keeps the Gallery name when the next hero rotates to Bell Court.

| Party (active hero first) | Intended outcome | Default bot result |
| --- | --- | --- |
| Vanguard + Arcanist | clear | clears at 25.3 s; hero 42 HP, echo 95 HP |
| Arcanist + Vanguard | clear | clears at 22.6 s; hero 120 HP |
| Vanguard + Mender | fail or clear thinly | **miss:** clears at 25.2 s, hero 74 HP (the Mender's Sling is ranged) |
| Mender + Vanguard | fail or clear thinly | **miss:** clears at 26.4 s, hero 75 HP (the Mender's Sling is ranged) |
| Vanguard + Vanguard | fail or clear thinly | fails at 21.4 s |
| Solo Vanguard | fail or clear thinly | fails at 15.5 s |
| Vanguard + Mender + Arcanist | clear | clears at 29.2 s; hero 100 HP |
| Vanguard + Mender + Vanguard | fail or clear thinly | **miss:** clears at 25.8 s, hero 84 HP (Sling, Mend, and two Vanguards with Guard) |
| Arcanist + Mender (no interrupt) | may clear, with meaningful pressure | clears at 21.6 s, hero 120 HP; comfortable |
| Idle hero, any tested party | fail | **miss:** four fail; idle parties with a Mender echo, two echoes, or a Vanguard with an Arcanist echo (its Meteor) clear. Every idle party still fails Bell Court |

The coordinator retuned the overrides after Slice 7b (see "Slice 7c" in the M3
plan). Every pure-melee party fails, at echo levels 4, 5 and 7. Every party
with an Arcanist clears, and so does every party with a Mender, because the
Mender's Sling is a ranged weapon even though `range` is not one of the
Mender's capability tags. Whether the Gallery should treat the Sling as a
range answer, or the Mender's tags should change, is an open question for
human playtesting. Rendered readability and roster-swapping playtests remain
pending.

### Telling the player what is needed (decision G4)

Testers must be able to see the need before they choose a job:

- **Trial panel.** Compact shows the Trial, trigger level and recorded
  coverage in a single strip until the countdown, then the timer during
  combat and a short result on clear. The Trial and report disappear on
  entry to the open arena. Full shows `TRIAL · Bell Court · Lv 5` or
  `TRIAL · Slinger Gallery · Lv 5` with chips
  for that Trial's needs (INTERRUPT / AREA / SUSTAIN or INTERRUPT / AREA / RANGE).
  A covered chip reads `✓ NEED` and the covering job; an uncovered chip reads
  `✗ NEED` and `Missing`, so state never relies on colour alone. Coverage uses
  every roster echo's final recorded job in slot order plus the active hero's
  job once chosen. Recorded jobs count from the start of the run, before echoes
  replay their choices, because the panel is for planning the active hero's job. While resolution is
  open, the fallen hero's job does not count toward the next Trial's coverage;
  the roster screen updates its own coverage after each move.
- **Job choice.** At level 3 each job button lists the uncovered needs it fills,
  e.g. `Fills Trial need: SUSTAIN ★`. Every option that fills a need gets the ★.
- **Trial report.** For 10 seconds after a clear or at the start of the next
  run after failure, F10 gives access to Full's report. A previous run is
  labelled explicitly. The report lists casts landed and broken, damage taken per
  enemy (hero and echo totals), healing done, each echo's survival by slot and
  job, and a `Missing: SUSTAIN → Mender provides SUSTAIN` line for each
  uncovered need.

## Open Design Questions

- Do repeated extension modals (up to three per level when both echoes are past
  their records) cause fatigue? If so, move extension choices to the roster
  screen; the domain call is the same.
- What party size remains readable without turning the player into a raid
  manager?
- How much procedural generation helps replayability without weakening
  authored role checks?

## Explicit Non-Goals For The First Milestone

- imitation learning or reinforcement learning;
- a large procedural world;
- persistent equipment;
- more than two echoes at a time;
- advanced job tiers;
- online multiplayer; and
- final art, audio, story, or balance.
