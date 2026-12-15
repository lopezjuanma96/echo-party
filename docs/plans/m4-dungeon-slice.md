# M4 Dungeon Slice Plan: Room Sequence

Working implementation plan for the first M4 item, "a small sequence of authored
or assembled rooms". Sonnet 5.5 drafted it (design role). When a slice lands, its
decisions move into `docs/game-design.md`, `docs/architecture.md`, `README.md`,
and `docs/roadmap.md` in the same change. This file is not the source of truth
for shipped rules.

Out of scope: equipment and loot, the multi-role boss, onboarding and the run
summary. This plan only leaves hooks for them (section E).

## A. Shape Of A Run

Today: one arena, a renewable population of seven, and a Trial that fires when
the hero reaches level 5. After this work:

| # | Room | Contents | Hero XP at exit |
|---|---|---|---|
| 1 | `gate_yard` | 4 Drifters in two waves | 200 (level 3, job choice) |
| 2 | `slinger_walk` or `skitter_pens` | Slinger and Skitter pack | 290 |
| 3 | `bell_vestry` or `brute_yard` | Hexcaller and Brute, one at a time | 440 (level 5) |
| 4 | `trial_hall` | Bell Court or Slinger Gallery, unchanged | Trial XP |
| + | `open_arena` | Today's renewable arena, until death | open-ended |

Each room is cleared, a door opens on the east wall, and the active hero walks
through it. Every enemy must die, so XP on entering each room is the same in
every run.

## B. Facts Verified In The Code

- `EnemySpawner` fills `target_population` in its own `_ready()` (before
  `Main._ready()`), and renews it in `_process`. Its `enemy_defeated` signal is
  the XP path. With a target of 0 it never adds replacements.
- `EncounterDirector.start_encounter` saves the spawner target, sets it to 0, and
  restores it on clear. It owns its own enemies.
- `Main._update_encounter` triggers the Trial from level alone, anywhere.
- XP rewards: Drifter 50, Skitter 10, Slinger 50, Brute 70, Hexcaller 80. Level
  3 is 200 XP, level 5 is 400 XP.
- Trial layouts assume the hero at (0, 0). Level-5 Trial scenarios start the
  director directly; they do not depend on the arena population.
- Camera limits are ±900 × ±550 around a 1280×720 view. The left HUD column
  covers screen x 20–423, so an entry point on the west wall would put the hero
  under it.
- Bolts and darts collide with layer 1 (walls). Melee ignores walls. Enemies and
  echoes have no pathfinding or line-of-sight check.
- `test_echo`, `test_party`, and `test_mender` take `Enemies.get_child(0)`;
  `test_mender` damages it at once. `test_encounter` expects a level-5 `Main`
  with no scenario to start the Trial.
- The baseline on `47b1ca8`: all 13 `tests/test_*.gd` files pass, and both
  `court_matrix.gd` tables run (Bell: two solo/duplicate failures; Gallery:
  three failures).

## C. Decisions

All are provisional until the user confirms them.

- **Decision R1 (provisional): finite waves and a clear-to-open door replace the
  renewable population before the Trial.** A room then has an end and a known XP
  budget. Alternative: keep renewal and open the door after a kill quota.
- **Decision R2 (provisional): four rooms, three combat plus the Trial.** It
  keeps a run to a few minutes and still teaches each threat once. Alternative:
  three rooms (merge 2 and 3) or five.
- **Decision R3 (provisional): assembled from authored rooms.** The tier order is
  fixed; the run seed picks one room from each tier's pool (tiers 2 and 3 have
  two). Alternative: one hand-authored sequence, or generated layouts.
- **Decision R4 (provisional): no per-level wave bands; the room tier is the
  level band.** XP on entry is deterministic, so a band table would have one
  reachable row per room. Alternative: `min_level`/`max_level` on each wave.
- **Decision R5 (provisional): the Trial is the final room and starts on entry.**
  The hero is always level 5 by then with choices applied, so the level-5 role
  check is unchanged. Alternative: keep the level trigger in any room.
- **Decision R6 (provisional): clearing the Trial opens a door to `open_arena`,
  today's renewable population, and the run still ends only on death.** Death and
  roster resolution stay untouched and history extension stays farmable.
  Alternative: a victory ending that records the living hero (better once the
  boss and run summary exist).
- **Decision R7 (provisional): the active hero walks into the open door; echoes
  arrive with them.** No new control, and the player chooses when to leave (to
  wait for Mend). Alternative: advance automatically after a delay.
- **Decision R8 (provisional): health carries over, with a heal on entry of 25%
  of max in rooms 2 and 3 and 100% in the Trial room.** Attrition matters between
  rooms while Trials keep the full-health assumption they were tuned with.
  Defeated echoes stay defeated. Alternative: full heal on every room, or none.
- **Decision R9 (provisional): a transition clears focus, hold, and regroup and
  resets the address to `All`; cooldowns are left as they are.** A held echo in
  an empty new room would look broken. Alternative: keep the hold stance.
- **Decision R10 (provisional): the run seed is derived from the persisted hero
  number.** Runs are reproducible and there is no save-format change; a mid-run
  relaunch repeats the sequence. Alternative: a random seed stored in the save,
  with a schema migration.
- **Decision R11 (provisional): every room keeps the 1800×1100 outer walls;
  rooms differ by entry point and a few small square pillars.** Walls, camera,
  and echo movement keep working. The Trial room and `open_arena` have no
  pillars. Alternative: varied room sizes and interior walls, which need
  pathfinding.
- **Decision R12 (provisional): the next wave spawns when the living enemy count
  falls to the wave's `max_alive` (default 0); no wave timers.** A lone novice is
  never stacked on. Alternative: timed waves as in the Trials.

## D. Design

### Room data

`src/rooms/room_catalog.gd` (`class_name RoomCatalog`), static data keyed by
stable ID, in the style of `EncounterCatalog`:

```gdscript
&"slinger_walk": {
    "display_name": "Slinger Walk",
    "kind": &"combat",                 # combat | trial | arena
    "entry": Vector2(-360, 0),
    "exit": Rect2(836, -96, 64, 192),  # omitted for arena
    "entry_heal_fraction": 0.25,
    "obstacles": [Rect2(...)],         # empty before slice 3
    "waves": [{"max_alive": 0, "spawns": [
        {"enemy_id": &"slinger", "position": Vector2(220, -120), "count": 1}]}],
}
```

`TIERS` is an ordered array of room-ID pools. `RoomCatalog.build_sequence(seed)`
returns one ID per tier using a local seeded `RandomNumberGenerator`.

| Room | Entry | Waves (positions) | Pillars (slice 3) |
|---|---|---|---|
| `gate_yard` | (-360, 0) | Drifters (60, -180), (60, 180); then (220, -60), (220, 60) | none |
| `slinger_walk` | (-360, 0) | Slinger (220, -120); then Skitter ×4 (180, 140) | 64² at (-96, -192), (-96, 128) |
| `skitter_pens` | (-360, 0) | Skitter ×4 (220, 100); then Slinger (240, -80) | 64² at (40, -32), (360, -224), (360, 160) |
| `bell_vestry` | (-360, 0) | Hexcaller (140, -20); then Brute (140, 40) | 64² at (-140, -200), (-140, 136), (260, -200), (260, 136) |
| `brute_yard` | (-360, 0) | Brute (200, -160); then Hexcaller (220, 160) | 96² at (-48, -48) |
| `trial_hall` | (0, 0) | from `EncounterCatalog` | none |
| `open_arena` | (0, 0) | renewable spawner | none |

Pillar coordinates are the top-left corner. Invariants, enforced by test: spawn
centres are at least 320 px from the entry; pillars are at least 80 px from every
spawn centre, entry, echo anchor, and exit, and 160 px from walls; rooms in one
tier grant equal XP; the combat tiers total at least 400 and under 500 XP.

### Runtime

`src/rooms/room_runner.gd` (`class_name RoomRunner extends Node`), created by
`Main` in code. `main.tscn` is not edited.

- `enter(room_id, run_seed, index)`: frees the spawner's enemies at once (not
  `queue_free`), applies geometry to the arena, then spawns wave 0 (combat), or
  fills seven (arena), or does nothing (trial; `Main` starts the director).
- `step()`, called from `_physics_process`: spawns due waves, moves combat rooms
  from `fighting` to `cleared`, and marks the trial room `cleared` when the
  director is. Emits `room_cleared(room_id, index)` once, and `exit_reached` when
  the exit is open and the hero's position is inside the exit rect.
- `allows_trial()`: true for `trial` and `arena` kinds.
- `_mcp_state()`: `room_id`, `index`, `count`, `state`, `waves_spawned`,
  `waves_total`, `alive_enemies`, `exit_open`, `run_seed`, `sequence`.

Room enemies are spawned through `EnemySpawner.spawn_authored(enemy_id, position,
seed, grace)`, so XP, names, focus, and `Enemies.get_child(0)` work as today.
They get 1.0 s spawn grace. Skitter packs use 40 px jitter. Jitter and enemy
seeds come from the runner's RNG, seeded `run_seed + index * 104729`; the
spawner's own streams are not consumed. `run_seed = 1000 + run_number * 7919`,
with `Main.run_seed_override` for tests.

`Main._enter_tree()` sets the spawner's `target_population` to 0 so nothing
spawns before the first room is chosen.

### Transition

`Main` handles `exit_reached` deferred, and ignores it while the tree is paused,
a choice is pending, or a defeat transition is pending. In order:

1. Free transient combat (bolts, darts, slashes, heal effects).
2. Enter the next room.
3. Put the hero at `entry` with zero velocity and no active dodge, then call
   `Camera2D.reset_smoothing()`.
4. `PartyCommander.arrive(echoes, entry)`: each living echo goes to
   `entry + FOLLOW_ANCHOR_OFFSETS[slot]`; clear velocity, focus, current target,
   hold, and regroup; address `All`. The leash is relative to the hero, so it
   needs no change.
5. Apply `entry_heal_fraction` to the hero and living echoes with `heal()`.
6. In the trial room, start the Trial through the existing
   `_update_encounter` path.

Telegraphs belong to enemies, which are all dead when the door opens.

### Modals, death, persistence

- The last kill of a room often opens a level-up or extension modal. The tree is
  paused, so the door cannot be used until every choice is answered.
- The door stays closed during the Trial warning and fight.
- `_start_next_run` also resets the runner (frees room enemies). `_begin_run`
  enters room 1 with the new hero number's seed. A restored pending resolution
  enters no room until Start.
- Roster rules, save points, and the save schema are unchanged.

### Fixtures and presentation

- `Main.apply_scenario` gains a trailing `room_id := &"open_arena"`. If that
  differs from the current room it enters it *before* applying the scenario's
  progression, so the arena fills at threat 1 as today. `Main.start_room_id`
  (set before `add_child`) picks the boot room.
- `scenario_launcher.gd` exports `room_id` and `clear_room` (frees the room's
  enemies and opens the door). A scenario with any override and no `room_id`
  boots in `open_arena`, so existing scenes and both matrix tables are unchanged.
- `arena.gd` draws pillars as dark squares and the exit as a door on the east
  wall: closed is a dark bar; open is green with chevrons, so state does not rely
  on colour. It builds pillar collision (layer 1) under its own `StaticBody2D`.
  All geometry comes from `RoomCatalog`, ready for tile skinning.
- The door is off-screen from the entry, so the run line says so:
  `Run 3 · Room 2/4`, then `Run 3 · Room 2/4 · Exit east ▶`, and
  `Run 3 · Beyond the Trial` in the final arena.

## E. Hooks For Later M4 Items

- **Loot:** `room_cleared(room_id, index)` with the run seed is enough to roll a
  reward. Add reward fields to the catalog when loot is designed.
- **Boss:** a new tier and kind after `trial_hall`, or replacing `open_arena`.
- **Run summary:** the runner's `index` and `sequence`, plus the existing Trial
  report.

No fields or stubs are added now.

## F. Slices

Every slice also runs `godot --headless --path . --quit-after 600`,
`git diff --check`, and all `tests/test_*.gd`.

### Slice 1: two rooms and a door

**Goal:** a normal run starts in `gate_yard`, and walking through its door leads
to `open_arena`, where the Trial still triggers at level 5.

**Files:** new `src/rooms/room_catalog.gd`, `src/rooms/room_runner.gd`,
`tests/test_rooms.gd`, `tests/scenarios/room_gate_yard_exit.tscn`
(`clear_room = true`); edit `src/main/main.gd`, `src/main/arena.gd`,
`src/enemy/enemy_spawner.gd`, `src/echo/party_commander.gd`,
`tests/scenarios/scenario_launcher.gd`, `tests/test_mender.gd` (zero the spawn
grace before the Mace check), `README.md`, `docs/game-design.md`,
`docs/architecture.md`.

**Acceptance:**

- A fresh run has 2 Drifters; 2 more arrive only after both die; then the door
  opens. Total XP is 200.
- The exit does nothing while closed, paused, or during a defeat transition.
- After the transition: seven enemies, no transient nodes, hero at (0, 0), living
  echoes at their anchors with no focus or hold.
- Death in either room opens the roster flow as before; the next run is back in
  `gate_yard`.
- Both `court_matrix.gd` tables are identical to a capture taken before the slice.

**Headless tests:** wave gating by stepping the runner; exit closed/open; full
transition with two echoes (one defeated, one holding and focused); death from
each room; same seed gives same enemy seeds; `apply_scenario` without a room
gives seven enemies.

**Playtest:**

- In `room_gate_yard_exit`, hold `D`: does `room.room_id` become `open_arena`
  within 6 s? Expected: yes, `alive_enemies` 7, camera does not pan.
- On a fresh run, is the job modal's appearance after the fourth kill followed by
  the open door once a job is picked? Expected: `room.exit_open` true.

### Slice 2: the full sequence and the Trial room

**Goal:** rooms 1–4 and the final arena, one room per tier (`slinger_walk`,
`bell_vestry`), with heals and the Trial moved into its room.

**Files:** `src/rooms/room_catalog.gd`, `src/rooms/room_runner.gd`,
`src/main/main.gd`; `tests/test_rooms.gd`, `tests/test_encounter.gd` (the
level-5 `Main` trigger case enters `trial_hall` first); new
`tests/scenarios/room_slinger_walk.tscn`, `room_bell_vestry.tscn`,
`room_trial_hall_entry.tscn`; docs.

**Acceptance:**

- `Main._update_encounter` triggers only when `allows_trial()`.
- Exit XP is 200, 290, 440; the hero enters `trial_hall` at level 5 and the
  3 s warning starts on entry, with today's waves, needs, and rewards.
- Entry heals are 25%, 25%, 100%, capped at max; defeated echoes stay gone.
- The Trial clear opens a door to `open_arena`; unlock, Anchor, report, and save
  behave as today. Death in the Trial still produces the failure report.
- The run line and Trial status show room progress
  (`Trial waits in room 4` replaces `Reach Lv 5 to face the Trial`).

**Headless tests:** walk the whole sequence by defeating enemies and stepping,
for both Trials; XP and heal values per room; no Trial in combat rooms even at
level 5; level-up pending blocks the exit; catalog invariants from section D.

**Playtest:**

- In `room_trial_hall_entry`, does the banner appear on arrival and every first
  wave enemy sit on screen? Expected: `director_state` `warning`, all visible.
- A solo novice plays rooms 1–3: does the hero reach the Trial room with at least
  half health after ordinary play? Expected: yes; report HP at each entry.
- Is the closed/open door and the "Exit east" text enough to find the exit?
  Expected: the tester finds it without instruction.

### Slice 3: room pools and pillars

**Goal:** add `skitter_pens`, `brute_yard`, the pillars, and seeded selection.

**Files:** `src/rooms/room_catalog.gd`, `src/main/arena.gd`,
`src/main/main.gd` (build the sequence from the run seed), `tests/test_rooms.gd`;
new `tests/scenarios/room_skitter_pens.tscn`, `room_brute_yard.tscn`; docs.

**Acceptance:**

- The same seed gives the same sequence, spawn positions, and enemy seeds;
  hero numbers 1–16 reach all four tier 2 and 3 rooms.
- Pillars block movement, bolts, and darts, and are removed on the next room.
- Both Trial tables are still unchanged.

**Headless tests:** determinism and coverage above; pillar clearance invariants;
collision shape count matches the room after two transitions.

**Playtest:**

- In each pillar room with two echoes, does any echo or enemy stay stuck or shoot
  a pillar for more than 3 s while the hero is moving? Expected: no.
- Are Skitters and the Brute able to reach a friendly standing behind a pillar?
  Expected: within 3 s.
- Do pillars read as solid and never hide a telegraph? Expected: yes.

### Slice 4: whole-run harness and tuning

**Goal:** a repeatable check that the sequence is survivable and ends at the
Trial as intended.

**Files:** new `tests/run_matrix.gd` (preloads `court_matrix.gd` for `PlayerBot`
and adds walking to the exit), tuning values in `src/rooms/room_catalog.gd`,
`README.md`, `docs/game-design.md` (bot table), `docs/roadmap.md`.

**Acceptance:**

- Rows: solo runs for each of the three jobs, plus one-echo and two-echo parties,
  each on two seeds. Columns: HP at each room entry, room times, Trial outcome.
- Every solo row reaches `trial_hall`; no row times out in a combat room
  (90 s each). Solo Trial failure is expected.
- A full bot run, fight time only, is under 4 minutes.

**Playtest:**

- From a new save, is room 1 comfortable alone? Expected: under 20 HP lost.
- Does a run from start to Trial take 2–5 minutes for a human?
- With a Mender echo, does the player wait for Mend before leaving a room, and is
  that tedious? Expected: at most one wait per room.

## G. Risks

- **Existing tests.** Booting in `gate_yard` instead of seven Drifters affects
  any test that assumes the arena without calling `apply_scenario`. Known:
  `test_mender` (spawn grace) and `test_encounter` (Trial trigger, slice 2).
- **Matrix coverage.** `court_matrix.gd` stays valid only while `trial_hall` has
  the open arena's geometry and the hero at (0, 0). It starts at 400 XP with
  full cooldowns, while a real run arrives at 440 with a 100% heal, so it does
  not test arrival state. Pillars in a Trial room would invalidate its tables.
- **No pathfinding.** Pillars can stall a head-on chaser or an echo's shot until
  someone moves. If slice 3 playtests show it, shrink or remove pillars rather
  than add navigation.
- **Survivability.** A solo Mender against a 600 HP Brute is slow (about 12 s of
  Mace uptime). Lower room 3 pressure through catalog data if slice 4 shows it.
- **Parallel visual branch.** `echo.gd`, `player.gd`, and `hero_actor.gd` have
  work in progress there and are deliberately not touched. `main.gd` and
  `arena.gd` may conflict; keep the Main edits grouped and the drawing small.

## H. Implementation Notes

Deviations from the plan above, recorded as the slices landed.

Slice 1:

- `tests/test_echo.gd` also changed: its focus target sat at an absolute
  position that is beyond the echo leash from the new entry point, so it is now
  placed relative to the hero.
- The open arena's first fill can exceed seven enemies (a Skitter pack counts
  as one replacement, as renewal always has). The camera and population rules
  are otherwise as written.
- `Main` moves the hero to the entry *before* entering a room, not after, so
  the arena fill keeps its distance from where the hero will stand.
- The run line reads `Open arena` after the Gate Yard until the Trial gets its
  own room. Fixtures that start in the open arena keep the plain `Run N` line.

Slice 2:

- A scenario with no `encounter_id` disarms the director only when it starts in
  the open arena. Rooms already gate the trigger with `allows_trial()`, and
  disarming a room fixture would leave its Trial Hall with a door that never
  opens. This is what starts the Trial in `room_trial_hall_entry`.
- The invariant test covers spawn distance, per-tier XP, and the total XP
  range. Pillar clearances arrive with the pillars in slice 3.
- Observation for slice 4: `court_matrix.gd`'s `PlayerBot` copies the job and
  loadout once, so a run harness must refresh both after the level-3 choice.

Slice 3:

- Chasers did stall on pillars, as section G feared, mostly because of an engine
  default: the grounded motion mode stops a body that meets a face within 15
  degrees of head-on. A headless probe (a standing hero on a ring around every
  pillar, one Skitter and one Brute from each spawn) found 48 of 640 cases
  delayed more than 3 s, worst 13 s. Room enemies and echoes now use floating
  mode with no minimum slide angle (`RoomRunner.slide_around_pillars`), which
  leaves 4 of 640: the exact head-on cases against a flat face in Slinger Walk,
  freed as soon as the hero moves. Pillars stay square. The player keeps the
  default mode, and the Trial tables are unchanged.
- `src/main/main.gd` changed only to apply that to echoes; the sequence was
  already built from the run seed.

Slice 4:

- No room data was tuned. The plain `PlayerBot` stands in every telegraph, and
  a solo Vanguard then dies to the Brute in both room 3 layouts; it must take
  two 50-damage slams' worth of time to kill 600 HP, so no spawn position or
  wave order changes that. The harness bot therefore walks out of Brute slams
  and Hexcaller circles after a 0.3 s reaction, as a player would, and every
  row passes. `--no-evade` keeps the old behaviour for comparison.
- The harness bot also walks to the door, sidesteps when a pillar stops it,
  strafes when a pillar blocks a projectile, and approaches enemies beyond the
  echo leash. It does not wait for Mend before leaving a room, so that playtest
  question is untouched.
- The bot is not a model of the 2–5 minute run: it fights for 30–47 s and walks
  straight to each door.
- Results and the open solo-Trial question are in
  `docs/game-design.md` (Run matrix).
