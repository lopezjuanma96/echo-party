# M4 Progression Pacing Plan

Working design for three problems found in a human playtest on 2026-12-15:
levels came too fast and never stopped, an echo made the hero's first levels
pointless, and the forced level-up screen kept interrupting play. It is not the
source of truth for shipped rules: when a slice lands, its decisions move into
`docs/game-design.md`, `docs/architecture.md`, `README.md` and
`docs/roadmap.md` in the same change.

Decisions marked **changes an established rule** override something already in
`docs/game-design.md` at the user's request.

## A. What The Playtest Said

1. **Levels are too cheap.** Every level costs a flat 100 XP. In the Slinger
   Gallery's open arena all the heroes went from level 20 to 45 and kept leveling
   from small monsters. The hero "literally could not die" and had to quit to the
   menu.
2. **An echo takes the fight away.** With one echo, the first few levels were
   spent doing nothing because the echo kills so quickly. The AI should not be
   made dumber (user-made AIs are a far-roadmap feature). Its power, its XP, or
   the XP the party shares should come down instead, "to be tweaked later", so
   spells, magic and items can be tested.
3. **The level-up screen is constant.** It opens as a forced modal on every
   level. MMOs use a hotkey or a temporary icon. It could even be harder: with a
   setting, levels could only be spent when no monsters are left.

## B. Measured State Before Any Change

Both matrices on `feature/m4-first-look` at 524f811 (headless, 60 fps). They are
bot tables, not playtests, and are the same ones recorded in
`docs/game-design.md` (the run matrix's Trial column and every Court and Gallery
row reproduced exactly), so the "before" is already in that document and is not
repeated here. What they show for this plan: the run matrix's echoes replay a
level-5 record in the real order, so they reach it by the end of room 3 and meet
the Trial at full strength. In `court_matrix.gd` echoes start at their recorded
level, so XP rules cannot touch it.

A new tool, `tests/arena_soak.gd`, plays a party in the open arena with the run
matrix's bot (hero level 6, echo records at level 5, choices alternate Might and
Vitality, no loot) and prints a row per simulated minute:

| Party | Min 1 | Min 2 | Min 3 | Min 6 | HP at min 6 | Kills/min |
| --- | --- | --- | --- | --- | --- | --- |
| Vanguard + Mender | level 34 | 61 | 88 | **185** | 1622 | 79–100 |
| Mender + Vanguard + Arcanist | level 42 | 79 | 118 | **238** | 2328 | 94–129 |

About 3,000 XP a minute at a flat 100 per level is 30–40 levels a minute, and
the hero ends the session with 1,600–2,300 health. That is the playtest's "20 to
45", faster. (The Mender echo of the first row died in the first minute; the
second party kept both echoes.)

Level-ups and echo extensions are modal-driven today: `Main._on_enemy_defeated`
grants XP, then `_show_next_choice_if_needed()` opens the choice panel and pauses
the tree, one prompt per level, hero first and then each living echo.
`HeroProgression.XP_PER_LEVEL` is `100`, level is `1 + experience / 100`, and
`HeroProgression.from_dict` rejects any record whose stored level disagrees with
that.

## C. Decisions

All are provisional until the user confirms them. The numbers are named
constants so slice 3 can retune them from the soak.

### Experience

- **P1: the curve rises from level 5 on.** Levels 1–4 still cost 100 each, so the
  room XP table in `docs/game-design.md` (200 after Gate Yard, 290, 440) and the
  level-5 Trial gate are untouched. From level 5, the cost to reach level
  `L + 1` is `100 + 25 × (L − 4)²`:

  | Level | 5 | 6 | 7 | 8 | 9 | 10 | 12 | 15 | 20 |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | XP to next | 125 | 200 | 325 | 500 | 725 | 1,000 | 1,700 | 3,125 | 6,500 |
  | Total XP on reaching it | 400 | 525 | 725 | 1,050 | 1,550 | 2,275 | 4,600 | 11,025 | 32,900 |

  Not exponential: a polynomial keeps each level readable (a level is always a
  few more kills than the last) while the step into level 21 costs 65 times a first level.
  A Trial clear now leaves the hero at level 7, not 8. **Changes an established
  rule** (`Every 100 total XP grants a level`, "Prototype Attribute Rules").
- **P2: kill XP fades for a recipient that out-levels the content.** Each
  recipient (the hero, and each echo for itself) gets `base × fade(level)`, where
  `fade` is 1.0 up to level 8 and falls in a straight line to 0 at level 20
  (`FADE_START = 8`, `FADE_END = 20`). A reward that is above zero never rounds
  below 1. Level 20 is therefore a hard stop for kill XP; the practical cap
  is lower, because the last levels cost thousands of XP at a few percent. The
  fade starts after every level the rooms and Trials give (rooms end at level 5,
  a Trial at 7), so those totals do not change. One global fade is preferred over
  a level per enemy: the enemy would need to travel through three signals, and
  the arena's own variety does the "out-levelled trash" job once the mix is
  harder. A per-enemy tier stays possible later.
- **P3: echoes earn half the XP (recommendation).** Every living echo earns
  `ECHO_XP_RATE = 0.5` of the reward (after its own fade); the hero earns all of
  it. The three options in the playtest note:
  - *Split the XP* is rejected. The hero's XP carries the Trial gate (level 5 at
    440 XP in a room run); halving it for one echo and a third for two would stop
    the Trial from ever starting in a party run.
  - *Reduce echo power* is rejected. An echo is its record replayed
    (design pillar 3). A damage penalty on top would make the same build mean two
    things, change every tuned Trial row, and need explaining to players.
  - *Earn less XP* is the lever that keeps the record exact. The echo still
    replays each recorded choice at its level; it just reaches them later. An AI
    that is not touched keeps its quality and can be swapped for user-made ones.

  How it keeps the living hero relevant: the hero reaches level 3 after Gate
  Yard and has a job and its weapons, while an echo has 100 XP (level 2, a
  Novice's Knife) through rooms 2 and 3 and gets its job only when the party has
  400 XP, the end of room 3. Rooms 1–3 are then the hero's, and the echo catches
  up at the Trial. A Trial clear (300–530 XP) gives an echo 150–265 more, so the
  echo is level 3–4 at the Trial instead of 5, short of its record's last choices
  but with its job; its role is the same. If Trial rows regress too far, the
  constant is the first thing to raise (0.75 puts the echo's job in room 2)
  before touching any Trial number. It also halves extension modals, an open
  question in `docs/game-design.md`. **Changes an established rule** ("Each enemy
  reward grants its full XP once to the active hero and every living echo").
- **P4: the open arena grows until something breaks.** A level cap alone does not
  guarantee death, and a hero that can't die can't end a run. After the Trial the
  arena's target population rises by 1 every 30 s of arena time (paused time does
  not count), from 7 to at most 16 (`ArenaPressure.RAMP_SECONDS = 30`,
  `ArenaPressure.MAX_POPULATION = 16`). No new enemy, no new random draw: it only changes
  the existing spawner's `target_population`. Slice 3 measures whether the capped
  party dies, and the numbers move until it does within about 10 minutes.

### Level-up flow (changes an established rule)

`docs/game-design.md` says level-up, job advancement and history extension retain
exclusive input. At the user's request that is replaced by P5–P8.

- **P5: a level-up never opens anything by itself.** XP still raises the level at
  once and the hero's stats do not change until the choice is made, exactly as
  today; only the screen is deferred. The pending choices stay in a queue that
  survives rooms, the Trial warning and the pause menu.
- **P6: the queue is the existing order, and one panel drains it.** The hero's
  next unchosen level comes first, then each living echo's next one in slot order
  (job advancement at level 3 is simply the hero's level-3 entry; echoes are
  extension attributes only). Opening the panel shows the first entry through the
  existing choice panel and pauses the tree. After each choice the next entry is
  shown. The panel closes when the queue is empty, or when the player closes it
  with the same key, `Esc` or controller `B` (`Esc` and `B` are `pause` today and
  `ui_cancel`); closing keeps everything pending and resumes play. The panel is
  closed while paused by the pause menu. Details that follow from the queue
  existing for longer:
  - **The door no longer waits.** Today a pending choice stops the exit door
    working; with a deferred queue that would trap a player who is ignoring the
    icon. Leaving is always allowed; a pending choice does not pass between
    runs.
  - **The Trial still waits.** It still needs level 5 with no choice pending: the
    job decides the party's coverage, and starting a fight at a choice screen is
    what this change removes. The indicator says why, and the Trial panel keeps
    its line.
  - **Death keeps only what was chosen.** The existing rule (`chosen_only`)
    drops unchosen levels from the record, so a hero who dies with the job still
    pending is not a candidate (no job, no role). This was rare when the modal
    forced answers, and is the cost of deferring; the indicator is a pulse and a
    count for exactly that reason. The same applies to an echo that falls.
- **P7: a plain indicator, skinned by Astra later.** A small panel (bottom
  centre, above the run notice) appears when the queue is non-empty and shows
  `LEVEL UP ×3 · [C / RB]`; it pulses between 100% and 55% opacity at 1 Hz, and
  it is hidden when the queue is empty. While the panel is open it hides. When
  the require-clear rule (P9) forbids opening, the text reads `LEVEL UP ×3 ·
  clear the room first`. It is created in `main.tscn` with the existing theme; the
  art notes go in `docs/art-direction.md`. Nothing else in the HUD moves, and the
  XP label gains the fade (`· ×0.5`) when the multiplier is below 1.
- **P8: the hotkey is `level_up`: `C` (character) and the controller's right
  shoulder, `RB`.** Keyboard: nothing else in `project.godot` or
  `DEFAULT_KEY_BINDINGS` uses `C` (`WASD`, arrows, `Space`, `E`, `F`, `Q`, `R`,
  `1`, `2`, `Esc`). Controller: `LB` is `use_item`, Start is `pause`, `Y` is
  Godot's `ui_select`, so `RB` (`JOY_BUTTON_RIGHT_SHOULDER`) is free. The same key
  closes the panel. `1` / `2` / `3` and the buttons choose, as today. It is a
  named action, so a keybinding menu can rebind it later.
- **P9: "only when no enemies remain" is a rule, off by default.**
  `LevelUpPolicy.REQUIRE_CLEAR_DEFAULT := false` is the single switch;
  `Main.level_up_requires_clear` starts from it, and scenarios or tests flip the
  property. There is no options menu or settings file yet (settings are not
  persisted, `docs/architecture.md`), so there is nowhere user-facing to put it.
  When one exists the flag moves to a persisted settings document next to the
  save, as a "Level-ups only between fights" difficulty toggle, and the constant
  becomes its default. With it on, the panel opens only while no enemy is alive
  (an enemy in spawn grace counts as alive); in the open arena that means the
  moments between a full clear and a respawn, which is the intended pressure.
  Echo extensions follow the same rule.

### Saves

- **P10: the save schema moves to version 2, and a record keeps its level.**
  A saved `progression` stores `level`, `experience` and `choices`, and level is
  validated against experience. Under P1 an old record with 700 XP at level 8
  would be rejected, or worse accepted at level 6 with its extra choices thrown
  away. Version 2 fixes it in the migration chain (`SaveMigrations` is built
  for this and has had no step until now): for every record in the roster,
  memorial and pending candidate, the step keeps `level` and `choices` and
  rewrites `experience` to the new curve's total for that level plus any
  progress into the level, kept below the new level's cost. Levels 1–5 are the
  same under both curves, so only records above level 5 change. A record
  whose stored level disagreed with the old curve is left alone and fails the
  same strict validation as before. The migrated file is rewritten at the next
  save point like any migrated save, and a version-1 file the game cannot
  upgrade is still reported as invalid, never lost. Echoes replay a record's
  `choices`, not its XP, so no echo build changes. Slice 1 tests it against
  `tests/fixtures/save_v1.json` and against synthetic level-8 and level-12
  records.

### Tooling

- **P11: scenarios and matrices ask for a panel, they do not rely on one.**
  Matrices already answer the modal with option 1 every frame; they will
  answer the queue instead (`_pending_choice_subjects()` is not empty), so their
  tables do not change. Tests that read `choice_modal.visible` open it
  explicitly (`Main.open_level_up()`), and the two `*_extend` scenarios call it
  after their bonus XP so a tester still lands on the prompt. Scenario bonus XP
  (`bonus_experience`) is raw: no echo rate, no fade.
- **P12: documentation changes with each slice.** `README.md` controls and
  progression text, `docs/game-design.md` ("Prototype Attribute Rules", "Echo
  Rules", "Rooms", "Pause", run matrix), `docs/architecture.md` (choice flow,
  persistence), `docs/roadmap.md`, and `docs/art-direction.md` ("Level-up
  indicator needs").

## D. Design

### Domain (`src/domain/`)

- `HeroProgression` owns the curve: `xp_to_next(level)`, `xp_to_reach(level)`,
  `level_for_experience(xp)`, `FLAT_LEVELS = 4`, `CURVE_STEP = 25`. `level`,
  `get_experience_into_level`, `chosen_only` and `from_dict` use them;
  `XP_PER_LEVEL` is removed so every caller is found by the compiler. Loops
  stop at the level for the XP, which is fine at the levels P2 allows.
- `ExperienceRules` (new, pure): `FADE_START`, `FADE_END`, `ECHO_XP_RATE`,
  `reward_for(base, level, is_echo) -> int` and `fade(level) -> float`.
- `LevelUpPolicy` (new, pure): `REQUIRE_CLEAR_DEFAULT`,
  `can_open(pending: int, require_clear: bool, enemies_alive: int) -> bool`
  (superseded; see the character-sheets deviation under slice 2).
- `ArenaPressure` (new, pure): `population(base, arena_seconds) -> int`.

### Main (`src/main/main.gd`)

- `_on_enemy_defeated` grants through `ExperienceRules`, refreshes the HUD and the
  indicator, and no longer opens the panel.
- `open_level_up()`, `close_level_up()`, `toggle_level_up()`, `can_open_level_up()`
  and `_pending_choice_count()` (all levels, not just each subject's next).
  `_apply_pending_choice` keeps drawing the next prompt while the panel is open and
  closes it when the queue empties.
- `_pause_blocked()` stops looking at pending choices (only an open panel
  blocks); `_on_room_exit_reached` stops checking them.
- A child `LevelUpHotkey` node (process mode always) reads the `level_up` action,
  and `Esc` while the panel is open, so they work while the tree is paused.
- `_mcp_state()` adds `level_up_pending`, `level_up_openable`,
  `level_up_indicator_visible`, `level_up_indicator_text` and
  `level_up_requires_clear`.
- Arena pressure: while the room kind is `arena` and the Trial director is not
  using the spawner, `Main._process` adds the delta to a counter and sets the
  spawner population from `ArenaPressure`. The counter resets with each run.

### Presentation

`src/main/level_up_indicator.gd` (a `PanelContainer` with a label and the pulse)
and the `HUD/LevelUp` node. It reads Main; it holds no rules.

## E. Balance And Testing

- **Matrices.** Both are rerun after every slice and the before/after tables go
  in the commit message and this file. Slice 1 found: rooms 1–3 are unchanged for the hero
  and every Trial row that cleared still clears, with less health left
  for parties with echoes (they arrive at level 3 or 4 under P3). XP earned
  inside a Trial still levels the party, so `court_matrix.gd` moved too
  (one row, Mender + Arcanist + Arcanist at the Bell Court, now fails).
- **Soak.** `tests/arena_soak.gd` gets the same two parties; slice 1 records the
  new levels per minute, slice 3 the minute the hero dies.
- **Tests.** New and changed: curve values and inverses, a derived level for
  every XP boundary, fade values, echo rate, `chosen_only`; migration of a
  v1 fixture and synthetic records; the indicator count, text and visibility;
  `open_level_up` / toggle / close behavior; pause and door no longer blocked;
  Trial still waits; the require-clear rule; echoes' choices going through the
  queue; the old modal tests updated to call `open_level_up()`.

## F. Slices

Every slice also runs `godot --headless --editor --path . --quit`, every
`tests/test_*.gd`, `godot --headless --path . --quit-after 600` and
`git diff --check`, with `XDG_DATA_HOME` pointed at a temp directory so the real
save is never touched.

### Slice 1: the curve, the fade, the echo rate, the migration

**Goal:** levels cost more, fade and stop, echoes lag, and old saves keep every
record's level and choices.

**Files:** `src/domain/hero_progression.gd`, `src/domain/experience_rules.gd`,
`src/persistence/save_migrations.gd`, `src/persistence/save_document.gd`
(version), `src/main/main.gd` (XP routing and label), `tests/` (progression,
echo, extension, persistence, save), scenario launcher (raw bonus XP);
`tests/fixtures/save_v1.json` stays as the v1 sample; docs.

**Acceptance:** levels 1–5 cost as before; the arena soak levels in the hundreds
become tens and stop; room XP totals are unchanged and no Trial row that cleared
now fails by more than a margin (see the note under "Matrices"); a v1 file with
records above level 5 loads at the same levels and choices.

**Result (2026-12-15).** Arena soak, hero level 6 to start, no arena pressure yet:

| Party | Min 1 | Min 2 | Min 4 | Min 13 | Min 28 | Outcome |
| --- | --- | --- | --- | --- | --- | --- |
| Vanguard + Mender (the echo died in minute 1) | level 10 | 12 | | | | hero died at 175 s, level 12 |
| Mender + Vanguard + Arcanist (both echoes fell by minute 8) | 11 | 12 | 14 | 16 | 18 | hero alone survives 30 min at level 18 |

Level 6 to 11 in the first minute is still quick, but the curve flattens and stops
near level 18. The second row survives as a solo level-18 hero, which is why slice 3
exists. Matrices: `court_matrix.gd` reproduces except that Mender + Arcanist + Arcanist
(Bell Court) now fails at 12.1 s and the other rows differ by a few HP or seconds;
`run_matrix.gd` rooms 1–3 are the same within a second and every Trial that
cleared still clears, with the hero leaving some with 42–75 HP instead of 92–100
(tables in `docs/game-design.md`).

### Slice 2: deferred level-ups, hotkey, indicator, require-clear

**Goal:** P5–P9.

**Files:** `project.godot` (`level_up`), `src/main/` (`main.gd`, `main.tscn`,
`level_up_indicator.gd`, `level_up_hotkey.gd`), `src/domain/level_up_policy.gd`,
the scenario launcher, tests that read the modal; `README.md`, `docs/game-design.md`,
`docs/architecture.md`, `docs/art-direction.md`.

**Acceptance:** nothing opens on its own; the indicator, key and `RB` open the
panel; pending choices survive a room change; the require-clear flag blocks
opening while an enemy lives; the matrices still answer every choice.

**Deviations (slice 2).** The panel can also be closed with controller Start and
`B` (Godot only adds `B` to `ui_cancel` when a pad is attached at startup, so `B`
is matched directly). `Main.debug_grant_experience` stays silent; the scenario
launcher opens the panel after its bonus XP unless `open_level_up_panel` is off
(`tests/scenarios/level_up_indicator.tscn`). The indicator text is gold, not the
theme's default light grey, so it reads at the pulse's low point. The Controls
page row is left for the visual designer (the page has no spare height). Matrix
tables are within a few hundredths of a second of slice 1: the old modal paused the
bot for one frame, the queue does not.

**Deviation (character sheets open any time, 2026-12-15).** The panel became
party character sheets (stats, equipment, job), and at the user's request the
"only while a choice waits" rule above no longer applies. `C` / `RB` opens the
sheets whenever play is live (still not behind the pause menu, the roster screen
or the defeat transition); the indicator still shows only while something waits.
Spending is a separate gate: `LevelUpPolicy.can_open_sheets(...)` and
`LevelUpPolicy.can_choose(pending, require_clear, enemies_alive)` replace
`can_open`, `Main.can_spend_level_up()` joins `can_open_level_up()`, and with the
require-clear rule on and an enemy alive the sheets open but their buttons are
disabled ("clear the room first"). The last choice no longer closes the sheets;
they refresh in place and stay open, up to date, until closed. `_mcp_state()`
splits `level_up_openable` into `sheets_openable` and `level_up_spendable`. The
matrices answer through the panel-less queue path, so they are unaffected.

### Slice 3: arena pressure and numbers

**Goal:** P4, and a retune from the soak, so a capped party dies in the open arena
within about 10 minutes and the first arena minutes do not skip levels.

**Files:** `src/domain/arena_pressure.gd`, `src/main/main.gd`, `tests/test_arena_pressure.gd`, docs.

**Result (2026-12-15).** The ramp of one enemy per 30 s up to 16 needed no
retune. Soak, hero level 6 to start, bot hero, choices alternate Might and Vitality:

| Party | Level at min 1 / 2 / 6 | Crowd at the end | Outcome |
| --- | --- | --- | --- |
| Mender + Vanguard + Arcanist (both echoes alive for the first minutes, gone by minute 6) | 11 / 12 / 14 | 16 from minute 8 | hero dies at 615 s, level 15 (it survived 30 min at level 18 without pressure) |
| Vanguard + Mender (the echo falls in minute 1) | 10 / – | 8 | hero dies at 91 s, level 11 (175 s before) |
| Arcanist solo | 10 / – | 8 | hero dies at 90 s, level 11 |

The first row is the one the playtest cared about: a party at the cap that could
not die now ends within about ten minutes. The other two show the bot's weakness
(a lone hero loses to seven enemies), which pressure only brings forward.

## G. Risks

- **A hero can die with a choice still pending**, losing the job or a level. The
  pulse is the only guard; a death-screen line saying so is a possible follow-up.
- **Echoes arrive at the Trial below their record.** The run-matrix Trial
  results will change; the first lever is `ECHO_XP_RATE`.
- **Level 20 is a hard stop** for kill XP. Rooms, Trials and later bosses could
  award XP that is not faded; the fade is applied to kill rewards only.
- **Arena pressure is a blunt tool**, and population is not difficulty. If the
  capped party still cannot die, the next lever is enemy health or damage by
  arena time, which needs its own plan.
- **Shared files.** `main.gd` and `main.tscn` are also the visual designer's
  ground. The indicator is one new node and the rest is logic.
- **`Esc` / `B` close the panel**, but `Esc` is `pause` elsewhere; the key is
  consumed by the panel first while it is open.
