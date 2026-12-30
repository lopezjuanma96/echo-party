# Architecture

## Principles

- Keep game rules independent from presentation where practical.
- Represent content as Godot resources rather than hard-coded scene logic.
- Keep build histories deterministic, ordered, and easy to inspect.
- Treat save compatibility as a feature before public playtests begin.
- Build only the abstractions required by the next milestone.

## Proposed Boundaries

### Domain

Plain scripts and resources for attributes, jobs, skills, level choices, build
histories, party rosters, and run results. These rules should be testable
without rendering a combat scene.

`HeroRecord` owns a stable runtime ID, display name, and a deep-copied strict
JSON-safe progression document. It validates by replaying `HeroProgression` and
can create an extended copy without mutating the original record. `Roster` is
the pure party, memorial, and candidate model; its slot-ordered moves implement
roster resolution without scene or file access. `RosterResolution` supplies the
default candidate destination used by `Main.resolve_default()` in tests and
tooling: first empty party slot, then first empty memorial slot, then party
slot 1. `RosterCapacity` maps persisted unlock
IDs to party and memorial capacities and reports newly earned unlocks.
`JobCatalog` resolves stable job IDs to display names, spell IDs, tactical
postures, and capability tags (`provides`). `PartyNeeds` is the pure coverage
logic over those tags: given job IDs and need tags it returns the covered needs
with their covering job and the uncovered ones, and builds the Trial annotation
and report text fragments. It holds no nodes or state.

### Simulation

Combat state, targeting, movement requests, cooldowns, effects, experience,
and tactical policies. Random decisions receive a seeded random source so bugs
and balance scenarios can be reproduced.

The current arena's `EnemySpawner` owns target-population replacement, safe
spawn selection, per-enemy seeds, and the level-gated variant table. Variant
choice draws from a separate seeded type stream, so the position stream does
not change when types are added. `Main` sets the spawner's `threat_level` from
the active hero's level and consumes its one-shot XP signal, but does not own
enemy lifecycle or random placement. The one thing it adds is the open arena's
growth: `ArenaPressure` (pure) turns arena time into extra population, and
`Main._update_arena_pressure` raises the spawner's target by that much while no
Trial is warning or active.

`ZoneCatalog` holds the three zones: scaling, room slots, Trials, and the first
clear's equipment. `RunPlan` is a set of pure functions of (run seed, position): the
zone and slot of a position, the doors an exit offers, and their rewards. Positions 0
to 14 are the run and 15 is the open arena. `rooms_old_court.gd`, `rooms_cloister.gd`
and `rooms_foundry.gd` hold room data (`size`, `exit_side`, `entry`, `obstacles`,
`waves`, `objective`, `stream`, `hazards`, `xp`, `par`); `RoomCatalog` normalises it and
is the only lookup. `get_obstacles(room_id)` is the single source of pillar geometry:
the arena node builds one layer-1 `StaticBody2D` from it on every room change, exposes
the rects as `pillar_rects`, and draws the art inside them below ground telegraphs.
Everything that needs the floor reads `ArenaScript.room_rect`.
`Main` creates a child `RoomRunner` to manage the current room. It empties the
spawner, hands the arena node its geometry, and then either spawns authored
waves or fills the open arena.
Each step it spawns due waves, marks a cleared combat room (or the Trial room
once the director is cleared), and emits `exit_reached` while the hero stands
in an open door. `allows_trial()` is true only for the `trial` kind and, for
fixtures, the `arena` kind, and `Main` asks the director to trigger only then.
Room enemies go through `EnemySpawner.spawn_authored`, so naming, XP, and focus
work as in the arena, but their seeds come from the runner's generator
(`run_seed + index × 104729`) and the spawner's streams are not consumed.
`RoomRunner.slide_around_pillars` puts room enemies and echoes in Godot's
floating motion mode with no minimum slide angle; the default mode stops a body
that meets a face within 15 degrees of head-on. `EnemySpawner.begin_run(run_seed)` restarts its
streams and spawn order with every run, so a run plays the same whether the game was
just opened or not. The
spawner's target population is zero outside the open arena; `Main` zeroes it
before the spawner enters the tree.

`ObjectiveRunner` runs a room's goal and its endless stream. Stream monsters carry
`STREAMED_META`, and only they count toward its cap. `BonusGoal`, `RoomHazards`,
`RoomRewards` and `ObjectiveBeacon` (the pointing arrows) are its neighbours, and
`ObjectivePriority` tells echoes what matters in a room. Props live in
`src/rooms/props/`; the old bell joins `friendly_actors` without being a
`HeroActor`, so code over that group must cast rather than type its loop.
`ZoneScaling` multiplies enemy health through `node_added`, before `_ready`, and
damage in `HeroActor.take_damage`; it skips enemies whose health a parent already
fixed (revived, split). Plans, doors, goals and rolls each use a generator seeded from
the run seed and position, never the global one.

`Main` owns the transition. It handles `exit_reached` deferred, ignores it
while paused, while a choice is open, or during a defeat transition, then
frees transient combat nodes, places the hero at the entry, enters the next
room, calls `PartyCommander.arrive`, applies the room's entry heal, and runs
the Trial trigger so the warning starts on arrival. A death resets the runner, and
`_begin_run` enters the first room with the new hero number's seed. A restored
pending resolution enters no room until Start. Nothing about rooms is saved.

Run loot keeps data, rules, and presentation apart. `ItemDefinition` resources
under `src/loot/items/` hold each item's stable ID and numbers, resolved by
`ItemCatalog`. `LootTable.offer(seed, position, reward, bonus)` rotates each pool by the
run seed and draws no random numbers, so it moves no room, enemy, or Trial roll. `RunLoadout` (domain) is the pure two-slot state. `HeroActor` owns one,
applies charm effects in its attack paths, and reports them with `charm_fired`:
`charm_hit_interrupts` runs before each direct hit's damage and
`charm_after_attack` once per attack with the enemies hit directly. `Bolt`
carries its firing hero so ranged hits reach the same rules. Salve targets are
the other `friendly_actors`, chosen by health fraction then node name. Echoes run
that code with an empty loadout. `HeroActor.use_item` applies a consumable,
spends it only if it had an effect, and reports `item_used` or `item_refused`.
`Player` alone calls it, from the `use_item` action defined in `project.godot`,
under the same combat-input suppression as attacks. `Main` alone gives the hero loot: it creates a
`LootPickup` per offered item when `room_cleared` fires for a combat room,
frees them on room change, death, new run, and scenario setup, and shows the
held charm and item. A pickup only measures distance and time, so it needs no physics
body and freezes with the tree. `PartyNeeds` knows nothing of loot: `Main`
only appends the held charm's name to an uncovered chip whose need matches its
`assists_need`, and leaves out the echo-only Salve Knot when no echo lives. `SaveDocument` never sees loot, and
`_mcp_state()["loot"]` exposes the slots and pickups.

Enemy variants extend `EnemyActor`. `EnemyCatalog` maps stable enemy IDs to
scenes. `EnemyTargeting` provides deterministic friendly-target queries over
the `friendly_actors` group, breaking ties by node name. Enemies report damage
dealt through `dealt_damage(enemy_id, target, applied)` for later encounter
reporting. Hero attacks pass an `interrupts` flag with damage, and staff
splash is applied by the bolt. `EnemyActor.is_casting()` lets targeting code ask
whether an enemy is interruptible without knowing its type; the Hexcaller
overrides it. The Slinger's dart is a separate `EnemyShot` that only hurts
friendlies and walls, reporting hits back through the Slinger's
`dealt_damage`; enemy fire never reuses `Bolt`.

`EncounterCatalog` holds static encounter data keyed by stable ID (needs,
trigger level, warning time, wave timeline, seed). `EncounterDirector` runs one
encounter through `IDLE → WARNING → ACTIVE → CLEARED` and is a sibling of
`Enemies`, not a child. Before adding each enemy to the tree, it applies that
encounter's `enemy_overrides[enemy_id]` in a fixed allow-list order, accepting
only finite nonnegative numbers for exported float properties (`move_speed`,
`max_health`, `flee_distance`, `keep_distance`, `shot_damage`; health must be
positive), then multiplies maximum health for a large party. Unknown keys and
invalid values are ignored without RNG draws; overrides reset between runs and
never mutate scene resources or the open-arena spawner.

Ownership is split deliberately:

- the director owns the enemies it spawns, as its own children, with
  `stable_spawn_order` starting at 1_000_001, so the spawner's child-count
  population is untouched;
- the spawner owns open-arena population, and the director only pauses it
  (`set_population(0)`) for the encounter and restores the prior target after;
- optional per-wave `max_alive` gates defer a due group until occupancy falls
  to that limit; Gallery uses two survivors before four reinforcements, while
  Bell Court keeps its existing timed waves;
- the director draws pack jitter and enemy seeds from its own seeded
  `RandomNumberGenerator`, reseeded at each start;
- its counters come from signals and state, not from the HUD: casts from the
  Hexcaller's `cast_resolved` and `cast_interrupted`, damage per enemy ID from
  `dealt_damage` (hero or echo by target type), and healing from per-actor
  `total_healing_done` deltas; and
- it re-emits `enemy_defeated` so `Main` routes court XP through the same
  handler as arena kills, and emits `report_ready(report)` with a plain-data
  report when an encounter is cleared or failed. Echo identities are captured
  in slot order at encounter start so reports retain every echo's job and
  survival after its node is freed. `reset_for_new_run()` fails a running
  encounter, frees its enemies, restores spawning, and re-arms.

`Main` asks the director to trigger, supplies the party's job IDs in slot order,
and renders the Trial panel, banner, job-card annotations, and report from
director state and `report_ready`. `ZoneCatalog.trial_for(zone, n)` picks each
zone's Trial; in the Old Court it selects
`bell_court` for odd persisted hero numbers and `slinger_gallery` for even ones.
`Main` applies this after loading progress and after incrementing the hero number
on death, before opening or restoring resolution, so the roster's Next Trial and
coverage describe the next run. The panel behind resolution excludes the fallen
hero's job. Failed reports retain the old encounter ID. Both Trials trigger in
the Trial room at the active hero's level 5 once choices are answered; echo
levels do not trigger them. An explicit scenario `encounter_id` overrides
rotation; an empty one shows the rotated Trial for planning and, in an
open-arena fixture, disarms automatic triggering. Clear counts
remain keyed by Trial ID, with their sum driving capacity unlocks.

Scenario scenes under `tests/scenarios/` are deterministic playtest fixtures.
They set up jobs, levels, starting health, enemy population, debug enemy
spawns, starting echo levels, and bonus XP that opens the level-up and
extension choices at once, and they register a scenario-only frame-capture action.
`room_id` picks the starting room and `clear_room` empties it and opens its
door; `charm_id` and `item_id` give the hero loot; a fixture that overrides
anything without naming a room starts in the open arena.
They use memory-only storage unless `save_slot` selects
`user://playtest_saves/<slot>.json`; `reset_save` removes that slot before
`Main` loads it. They are not part of the shipped game flow.

`SpellCatalog` resolves stable spell IDs to `SpellDefinition` resources (cooldown,
targeting, range, radius, effect). `SpellCasting` holds the rules: `resolve` is a
pure look at what a cast would hit, shared by the player's aim preview, the echo's
check and the real cast, and `apply` does the effect. Known spells derive from job
and level, so the save holds none. `SpellPreview` and `SpellVisual` only draw. For
echoes, `EchoSpells` decides when to cast and `EchoTactics` where to stand; both are
stateless rules over what enemies expose through `get_threat()`. `HeroActor` is the smallest shared combat
contract for active heroes and echoes: health, progression-derived stats,
stable weapon loadouts, attack and spell cooldowns, aiming,
and melee/projectile execution. Player code adds direct input, movement, and
dodge behavior. Echo code adds the deterministic tactical policy
(slot-specific follow anchors, leash-bounded target selection with stable
spawn-order ties, range-aware weapon choice, approach/retreat, and exposed
intent). It reuses the same attack semantics rather than implementing parallel
weapon behavior. Each echo owns fresh runtime `HeroProgression`, receives the
share of each kill's XP given by `ExperienceRules` (the hero gets all of it,
each living echo `ECHO_XP_RATE` of it, both faded by their own level), and applies
the corresponding ordered choice from its `HeroRecord` when it reaches that
level. The record remains immutable. XP is never capped: levels covered by the
record replay its choices, and levels past it become pending extension levels
(`get_pending_extension_levels`, `extension_pending`) that only
`apply_extension_choice` resolves, attributes only and in order.
`extension_record()` returns `HeroRecord.extended_with` over the levels
actually chosen (unchosen levels are not recorded) or null. Level-ups refresh
stats but rebuild the loadout only for a replayed job choice, so extension
never resets cooldowns.

Echo command state is run-local and independent of the record: focus overrides
nearest-target selection while valid, hold suppresses tactical movement without
suppressing attacks, and regroup clears both until the echo reaches its follow
anchor. `PartyCommander` owns slot addressing and filtering. The wheel cycles
`All → Echo 1 → Echo 2 → All`, limited to spawned slots; a picked echo stays addressed
for `RETURN_SECONDS` after an order, and its defeat returns the address to `All`. `Main` translates named input actions
into these commands and presents their state; presentation does not alter build
history.

### Skills, Weapons And Equipment

`SkillCatalog` is the tree and the source of ranks. Spell `.tres` files hold rank 1, and
every reader takes the ranked copy from `HeroActor.get_spell_definition(id)`.
`SkillEffects` answers passive lookups. Taunts are node meta on the enemy, read in
`EnemyTargeting`, so no enemy file knows the spell. An echo's record is its plan:
spending goes through `HeroRecord.with_skill`, then the live echo replays it.

`EquipmentCatalog` holds pieces and sets, `HeroEquipment` what one hero wears. Every
stat goes through `HeroActor.get_stat_multiplier`, which the hero and echoes share, and
`get_weapon_definition(id)` gives the scaled weapon. `WeaponDefinition.AttackKind` names
how a weapon acts; `WeaponActions.perform` dispatches the kinds that are neither melee
nor projectile, and `WeaponState` holds stance, windup and ward. `ShotContact` decides
which body a shot hits first along its flight, then by spawn order, because the
physics engine's report order is not stable. Trial needs come from weapon sets, so
`PartyNeeds` takes set IDs as well as jobs.

### Enemies

`EnemyActor.take_damage(amount, interrupts, hit_direction)` has subclass hooks:
`_hit_scale` (guard), `is_untargetable`, `_on_death` and `is_warding`.
`EnemyModifiers` applies elite modifiers and `EliteMarker` draws them. Every enemy picks
a target through `EnemyTargeting.nearest_friendly` or `weakest_friendly` and finds area
victims through `friendlies_in_circle`. A host (the spawner, the director) implements
`adopt_enemy`, and enemies hand over what they call, split into or revive with
`EnemyActor.spawn_adopted`, so a room cannot clear between a death and its shards. A
burrowed enemy leaves the `enemies` group for `hidden_enemies`, which makes it
untargetable everywhere; echoes read its threat through `EchoFoes.hidden_threats`.
`EchoFoes` and `EchoWeapons` are, like the other echo rules, pure functions of the world.

### Input

`InputBindings` is the one table of default bindings. It runs from the
`InputObserver` autoload and adds what an action lacks per device, so nothing is in
`project.godot`. `InputPrompt` knows the device in use and writes every prompt; a screen
that draws one compares `InputPrompt.revision`. `PlayerAim` turns the mouse or the stick
into an aim, `ClickCasting` owns the armed spell and its buffer. Triggers are polled with
`Input.is_action_just_pressed`: an analog axis matches `event.is_action_pressed` on
every motion event past its dead zone.

### Hub

`HubEntry.start` is the title's way in and creates `Main` with `hub_enabled = true`.
The default stays the direct start, so tests, scenarios and matrices never walk out of
a hub. `HubController`, a child of `Main`, owns the world, stations and screens;
`HubRules`, `RunSummary` and `EquipmentText` are pure. A run ends only through
`Main.end_run(outcome)`. The training dummy is an `EnemyActor` whose `take_damage` never
kills. A lent job is applied to the player only and `Main.progression` is untouched.
The hub saves nothing of its own beyond equipment.

### Presentation

`CombatFeedback` (shake), `EnemyHealthBar`, `AimCursor`, `FirstHints`, `CourtProps`
and `ZoneArt` only read state.

`CameraDistance`, a child of the player's `Camera2D`, is the only writer of its zoom and
limits. `RoomRunner` gives it the room (`frame_room`), `HubController` holds it to the
hub's picture at 1.0 (`hold`, `release`) under its fade, and `RunHud` passes it the
"Camera" preference. It follows the window size. `zoom_for` and `limits_for` are pure.
World labels ask it for their scale from the canvas transform, so none of them holds a
copy of the zoom. No rule reads the camera: enemy view limits stay in simulation space
(`EnemyTargeting.VIEW_HALF_EXTENT`). `CombatSprite.hold()` freezes a sprite for a hit, never
the simulation. Every push goes through `EnemyActor.shove()`; an `immovable` enemy rocks
on its feet instead of moving.

Godot scenes for actors, animation, effects, camera, UI, and audio. Scenes read
simulation state and submit player intent; they should not own permanent hero
data.

`Main` coordinates the defeat transition, slot-stable multi-echo spawning, full
XP routing from enemy rewards, per-slot HUD rows, and persistence orchestration.
Its `echoes` array retains slot positions with null holes after defeat; the
read-only `echo` accessor preserves the first-slot contract for existing
callers. `RosterCapacity` derives normal capacity from the document's persisted
unlock IDs; a clear updates capacity for the next resolution without spawning
anything into the current run.

Choice flow: `_pending_choice_subjects()` orders the open choices (hero, then
each living echo by slot, each with its next unchosen level) and
`_pending_choice_count()` counts every unchosen level. XP never opens anything:
`Main` refreshes a `LevelUpIndicator` (count, echo marker and shortcut or lock) and the
player opens the character sheets with the `level_up` action, whether or not a choice waits, read by a `LevelUpHotkey`
child that keeps working while the tree is paused (it also closes the sheets with
`Esc`, Start or `B`). `open_level_up()` / `close_level_up()` / `toggle_level_up()`
gate on `LevelUpPolicy.can_open_sheets` (pure: only the pause menu, roster screen,
defeat transition or already being open block it). Spending is a separate gate,
`LevelUpPolicy.can_choose` / `Main.can_spend_level_up()` (pending choice plus the optional
"no enemies alive" rule, off by default, `Main.level_up_requires_clear`); when it
is false the sheets still open but their buttons are disabled.
`_present_sheets()` pauses the tree and presents the
live party through `CharacterSheets`. Each `CharacterSheet` is a snapshot and
requests an option by slot and displayed level. `_apply_pending_choice` validates
that pair against the queue, applies one choice and refreshes the sheets in place (they stay
open, up to date, when the queue empties). Calls with only an option use the queue
head and never open the panel (the matrices use this path). The exit door and the pause menu ignore pending choices and
only an open panel blocks them; the Trial trigger still requires none pending. An echo choice goes through `_apply_echo_extension`, which
calls `EchoActor.apply_extension_choice`, then `Roster.replace_record` with the
new record and refreshes `EchoActor.hero_record`; the roster changes in memory
at once and is written at the next save point. A defeated echo or a defeated
hero drops any open choices. `_mcp_state()` reports `pending_choice_subjects`;
each echo's state adds `pending_extension_levels` and `record_level`.

Run flow: `_on_player_defeated` defers `_start_next_run()`, which offers the
fallen record to `Roster` (only job-holding heroes qualify), clears combat,
resets the director, frees the party, and advances the persistent hero counter.
The death save includes chosen extensions and sets `pending` with the candidate
and current Anchors when a resolution opens. If there is no candidate and the
memorial is empty it saves, shows a notice, and calls `_begin_run()` at once.
Otherwise it presents `ResolutionScreen` and pauses the tree. The screen emits
`resolved(anchors_left)` from Start; `Main` clears and saves `pending`, then
`_begin_run()` unpauses, drops unspent Anchors, resets the hero, and spawns
`roster.party` in slot order. `resolve_default()` is the headless shortcut.

`ResolutionScreen` (`src/main/resolution_screen.gd/.tscn`, process mode always)
is UI only. It calls `move` or `discard_candidate` on a copy of the `Roster`
and evaluates that party with `PartyNeeds`. A move without a loss then runs on
the live roster at once; a loss or discard runs there after confirmation. The screen never touches actors, files, or `Main`.
Rows are the candidate, party slots, and memorial slots, capped at five. Its
public methods (`select_row`, `confirm`, `discard`, `cancel`, `start`, `get_text`)
drive the same paths as the mouse and the modal-only keys, and `_mcp_state()`
exposes it under `Main._mcp_state()["resolution"]`. `Main` supplies unlock IDs
and the total Trial-clear count for its capacity hint.

Each echo has a slot-labelled world label, status overlay, and focus-marker
digit. The overlays and HUD only read echo state (`get_display_intent`,
`get_intent_summary`, cooldown fractions). The 0.25 s display dwell lives in
`EchoActor` so tests and tooling see the same intent as the player; the raw
`current_intent` stays unchanged for simulation and tests.

### Persistence

`SaveDocument` is the strict schema-v4 model for the hero counter, unlocks,
Trial clear counts, owned and worn equipment, slot-ordered roster and memorial
records, and an optional pending resolution with its Anchor count. `SaveMigrations` applies the
dictionary-only version chain and rejects missing or newer versions. Version 3 added
skills and equipment. Version 4 moved the class to level 5 with a new XP curve, so a
record made before it cannot be replayed: the 3-to-4 step empties the roster, the
memorial and the pending hero and keeps everything else (hero counter, unlocks, Trial
and zone clears, owned and worn equipment). The earlier steps therefore rewrite no
records. `SaveStore` keeps the old file beside the save as `<path>.v<old version>`
and writes the migrated one at once; if that copy cannot be made, the save is left
untouched and the session is read-only. It reports `released` when heroes were let go,
and the hub says so once.
`SaveStore` owns injected-path file I/O, deterministic JSON, atomic replacement,
corrupt-file backups, and read-only handling for newer saves. An empty path is
memory-only. Run state, settings, and Anchors outside a pending resolution are
not persisted.

`Main` holds the live `document: SaveDocument` and `roster_store: SaveStore`.
`save_path` defaults to `user://echo_party_save.json`; before `_ready()` loads,
a headless run using that default changes it to the empty memory-only path. The
load status (`new`, `ok`, `migrated`, `corrupt`, `too_new`) selects the document,
with HUD notices for corrupt and newer saves. Save failures also produce a
notice and never block play. A loaded `pending` entry opens the roster screen
before the first run; otherwise the saved party spawns immediately.

The write points are death after extension commits and `pending` assignment,
resolution confirmation with `pending` cleared, and a cleared Trial report. The
last increments `trial_clears` under its stable encounter ID, appends only newly
earned `RosterCapacity` unlocks, grants at most one run Anchor, shows the reward
toast, and saves. `_mcp_state()` exposes plain-typed save path/status/read-only
state, unlock strings, clear counts, the next hero number, and `pending_saved`.
Tests use memory-only Main instances or `user://test_saves/` paths and remove
their files; scenarios use only their explicit playtest slots.

`HeroProgression` owns the XP curve (`xp_to_next`, `xp_to_reach`,
`level_for_experience`), and level is always derived from stored experience, so a
curve change is a save migration. `ExperienceRules` is pure: it fades kill XP
by the recipient's level and applies the echo rate, and `Main` calls it when an
enemy is defeated. Scenarios and tests that need an exact level use
`Main.debug_grant_experience`.

## Build History Shape

The exact implementation can evolve, but a hero record needs these concepts:

```text
HeroRecord
  id
  display_name
  appearance_seed
  tactical_profile
  choices[]

LevelChoice
  level
  attribute_changes[]
  learned_skill_id?
  job_change_id?
```

Stable content IDs are essential. Save data should reference `skill_id` and
`job_id`, never scene paths or translated display names.

The current prototype stores one strict choice per level: attribute entries use
`attribute_id`, while the level-5 advancement entry uses `job_id`. `HeroStats` derives
every number from those attribute picks, and each weapon and spell definition names
the attribute it scales with. Weapon
definitions are Resources keyed by stable weapon IDs; display names are only
resolved by presentation code.

## Tactical AI

Start with scored actions or a small utility system shared by player and echo
abilities:

1. Gather valid actions and targets.
2. Reject actions whose range, resource, or cooldown requirements fail.
3. Score the remaining choices from job role and tactical profile.
4. Choose the highest score with deterministic tie-breaking.
5. Expose the chosen intent to the UI before execution where possible.

This makes behavior debuggable and allows designers to tune priorities without
retraining a model.

## Layout

```text
assets/             Original and properly licensed third-party assets
docs/               Design decisions and roadmap
src/domain/         Heroes, jobs, skills, equipment, zones, roster: pure rules
src/actor/          What heroes and echoes share; sprites and hit feel
src/player/ src/input/   Direct control, casting, devices and prompts
src/echo/           Tactics, orders and echo status
src/combat/ src/enemy/ src/encounter/   Weapons, spells, enemies, Trials
src/rooms/ src/loot/     Run plan, room data, goals, props, run loot
src/hub/            The room between runs
src/main/ src/ui/   Orchestration, arena drawing, sheets, HUD, menus
src/persistence/    Save document, migrations and store
tests/ tools/       Suites, scenarios, balance tools; art generators
```

Only directories with actual content should be added to Git.
