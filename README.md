# Echo Party

Echo Party is a top-down 2D party roguelite about building the adventuring
party that future runs will inherit.

Every run begins with a novice. The active hero levels up, chooses a job,
learns skills, and eventually falls. Their recorded build can return as an
AI-controlled echo in later runs. Progress comes primarily from creating a
roster whose jobs and abilities cooperate against encounters no single hero
can solve.

The project takes inspiration from the interdependent party play of classic
MMORPGs, but uses an original setting, characters, systems, and assets.

## Status

Pre-production. The current combat prototype includes:

- a run of four rooms with walk-through doors, ending in a Trial, then an open arena;
- run-only loot: stand on a pickup to take one of three charms (interrupt, echo healing, or splash) or one of two single-use items (a party heal or an area interrupt, used with `F`), offered after the combat rooms;
- Drifter, Skitter, Slinger, Brute, and Hexcaller enemies, mixed by hero level in the arena;
- a player-controlled Novice that advances to Vanguard, Arcanist, or Mender at level 3;
- two weapons per job, one on each mouse button, and spells on `1`-`4`: Mend and Sanctuary (Mender), Guard and Shield Bash (Vanguard), Frost Ring and Meteor (Arcanist);
- echoes that step out of telegraphed attacks and darts, cast their own spells, and follow one of four strategies;
- healing and freezing drops from killed enemies, and extra enemies in the early rooms for each echo you bring;
- renewable, deterministically seeded enemies and ordered level-up choices;
- two rotating Trials, met at level 5 in the fourth room: Bell Court (interrupt/area/sustain) and Slinger Gallery (interrupt/area/range), with a Trial panel, job annotations, and after-action reports;
- up to two inspectable tactical echoes with slot-based commands, HUD rows, and shared XP;
- a persistent roster resolution screen after death, with party and memorial slots, swapping, and Echo Anchors;
- history extension: an echo that outlevels its record asks you to author its next attribute; and
- persistent numbered heroes, Trial-clear slot unlocks, and one Echo Anchor per clear.

Original pixel art follows the [art direction](docs/art-direction.md) and
[reproducible sprite pipeline](assets/art/README.md).

See [Game Design](docs/game-design.md), [Roadmap](docs/roadmap.md), and
[Architecture](docs/architecture.md) for the current plan.

## Development

Requirements:

- Godot 4.7 or a compatible Godot 4 release

Open `project.godot` in Godot or run:

```sh
godot --editor --path .
```

Run the project from the command line with:

```sh
godot --path .
```

Run the focused domain, progression, party, combat, feedback, and encounter checks with:

```sh
godot --headless --path . --script res://tests/test_arena_pressure.gd
godot --headless --path . --script res://tests/test_armour.gd
godot --headless --path . --script res://tests/test_attacks.gd
godot --headless --path . --script res://tests/test_casters.gd
godot --headless --path . --script res://tests/test_echo.gd
godot --headless --path . --script res://tests/test_echo_spells.gd
godot --headless --path . --script res://tests/test_echo_strategies.gd
godot --headless --path . --script res://tests/test_echo_tactics.gd
godot --headless --path . --script res://tests/test_encounter.gd
godot --headless --path . --script res://tests/test_enemies.gd
godot --headless --path . --script res://tests/test_extension.gd
godot --headless --path . --script res://tests/test_feedback.gd
godot --headless --path . --script res://tests/test_field_drops.gd
godot --headless --path . --script res://tests/test_hero_progression.gd
godot --headless --path . --script res://tests/test_hud.gd
godot --headless --path . --script res://tests/test_level_up.gd
godot --headless --path . --script res://tests/test_loot.gd
godot --headless --path . --script res://tests/test_mender.gd
godot --headless --path . --script res://tests/test_party.gd
godot --headless --path . --script res://tests/test_pause_menu.gd
godot --headless --path . --script res://tests/test_persistence_flow.gd
godot --headless --path . --script res://tests/test_resolution.gd
godot --headless --path . --script res://tests/test_resolution_exit.gd
godot --headless --path . --script res://tests/test_rooms.gd
godot --headless --path . --script res://tests/test_roster.gd
godot --headless --path . --script res://tests/test_save.gd
godot --headless --path . --script res://tests/test_spells.gd
godot --headless --path . --script res://tests/test_undo.gd
```

Scenario scenes under `tests/scenarios/` start a chosen party at a chosen level
for playtesting (run one with `godot --path . res://tests/scenarios/<file>`).
The `vanguard_mender_arcanist_5` scenes exercise two echoes, with and without
the Bell Court; `vanguard_mender_vanguard_5_hurt` exercises healing with two
echoes. Every `*_5_court.tscn` scene starts the Bell Court at level 5 through
its 3-second warning. `vanguard_mender_arcanist_5_focus2` sets the command
address to Echo 2 and focuses a Brute through the focus-command path, so a
tester without a mouse can read the result from `_mcp_state`. The
`resolution_*` scenes open the roster screen directly: `resolution_room` (a
free memorial slot), `resolution_full_anchor` (everything full, one Anchor),
`resolution_swap_only` (no candidate), and `resolution_two_slots` (all five rows
and an Anchor). `vanguard_mender_4_extend` grants 100 XP at start so the
hero and Mender sheets each show one choice. `vanguard_mender_arcanist_4_extend2`
starts both echoes at level 4 (records at levels 4 and 6) and grants 225 XP.
The hero and Echo 1 have two choices each, while Echo 2 is read-only.
`character_sheets.tscn` opens a four-echo UI fixture with Echoes 2 and 4
waiting to extend their histories. The live party limit remains two echoes.
`persist_new_slot` and
`persist_reload_slot` share the isolated `user://playtest_saves/pw1.json` slot;
the former resets it, while the latter loads it without scenario overrides.
`vanguard_mender_5_court_clear_slot` uses isolated slot `pw2` and clears the
Court immediately to expose the first unlock and Anchor award.
`level_up_indicator` starts a level-4 Vanguard with a Mender echo and 225 XP of pending level-ups without opening the panel, so only the indicator shows (press `C`). `room_gate_yard_exit` starts in the Gate Yard with its door already open; hold
`D` to walk through it. `room_gate_yard_loot` puts a level-3 Mender in the
cleared Gate Yard with the two charm pickups to the east, above and below the
door's line; `room_loot_offer` does the same with a level-3 Arcanist and a
Vanguard echo. `room_trial_hall_items` brings a level-5 Arcanist and a Vanguard
echo into the Trial Hall holding a Rally Flask. `room_slinger_walk` and `room_bell_vestry` start a
level-3 Vanguard in those rooms, `room_skitter_pens` and `room_brute_yard`
start one with an Arcanist and a Mender echo, and `room_trial_hall_entry` starts a level-5
Vanguard and Mender echo arriving at the Trial. Other scenarios that set up a
party start in the open arena; the `persist_*` ones boot a normal run.

`input_tour.tscn` plays the real game with injected mouse buttons and keys (attacks,
spell aiming and cancelling, echo commands, sheets, HUD), prints each check and
exits with the number that failed. It needs a display and can record itself:

```sh
godot --path . --fixed-fps 60 --write-movie /tmp/tour.avi res://tests/scenarios/input_tour.tscn -- --job=mender
```

Play whole runs, from the Gate Yard to the end of the Trial, with the run
matrix. It exits 1 if a solo job does not reach the Trial Hall or a combat room
takes over 90 seconds; `--no-evade` makes the bot stand in every telegraph. The
current results are in [Game Design](docs/game-design.md#run-matrix).

```sh
godot --headless --fixed-fps 60 --path . --script res://tests/run_matrix.gd
godot --headless --fixed-fps 60 --path . --script res://tests/run_matrix.gd -- --no-evade
godot --headless --fixed-fps 60 --path . --script res://tests/run_matrix.gd -- --loot=seeded
godot --headless --fixed-fps 60 --path . --script res://tests/run_matrix.gd -- --loot=hush_powder
```

`--loot=none` is the default and takes nothing. `--loot=seeded` walks to the
first pickup of each room and takes it; `--loot=<item id>` gives the hero that
item when Gate Yard clears. Both add columns for Trial casts landed/broken,
Trial healing, the Trial charm and how often it fired, and where an item was
used.

Run the deterministic balance matrix (Bell Court, then Slinger Gallery) with:

```sh
godot --headless --fixed-fps 60 --path . --script res://tests/court_matrix.gd
godot --headless --fixed-fps 60 --path . --script res://tests/court_matrix.gd -- --idle
godot --headless --fixed-fps 60 --path . --script res://tests/court_matrix.gd -- --leave-choices
godot --headless --fixed-fps 60 --path . --script res://tests/court_matrix.gd -- --charm=salve_knot
godot --headless --fixed-fps 60 --path . --script res://tests/court_matrix.gd -- --item=rally_flask
```

Play a party in the open arena for simulated minutes, to see how fast it levels
and whether it dies (the tool prints one row per minute):

```sh
godot --headless --fixed-fps 60 --path . --script res://tests/arena_soak.gd -- --minutes=10 --hero=mender --echoes=vanguard,arcanist
```

`--charm=<id>` and `--item=<id>` give the hero run loot in every Trial scenario
and add a `loot` column with how often the charm fired or the item was used.
The item IDs and results are in
[Game Design](docs/game-design.md#loot-results).

The nine `*_5_gallery.tscn` scenes explicitly start Slinger Gallery at level 5,
including both Vanguard/Arcanist orders, missing-range parties, solo, and two-echo
comparisons. `--echo-level=4` and `--echo-level=7` override recorded echo levels
for either table (solo is skipped).

The matrix answers every queued level-up and extension choice with the first option
(Might) so the XP earned in the fight cannot stall a row; `--leave-choices`
leaves them open and reproduces the earlier tables.

By default, a harness-only player bot uses Mend when a friendly in range is at
60% health or less, reuses the echo's target and weapon priorities, aims and
attacks off cooldown, and moves to roughly 90% of weapon range using its job's
melee, ranged, or support posture. It does not dodge or change real-player
controls. The `bot side` column identifies the hero bot; `--idle` reproduces the
original idle-player comparison. The bot is a tuning proxy, not a substitute
for human playtesting.

### Current controls

The title menu accepts mouse clicks, arrow keys and Enter or Space, or a
controller D-pad and A. Esc or B returns from Controls. **Start** becomes
**Continue** when a save file exists. Both enter the normal game flow, which
restores a pending roster decision or starts a run with your saved party.
Mid-run positions, health and level are not saved. A save from before the XP curve changed (version 1) is upgraded on load: every hero keeps its level and choices, and the old file is kept next to it as `echo_party_save.json.v1`.

- Pause or resume during combat or exploration with `Esc` or controller Start
- Move: `WASD` or arrow keys
- Dodge roll: `Space`
- Aim: mouse pointer
- Attack with the first weapon: left mouse button (hold to repeat)
- Attack with the second weapon: right mouse button (hold to repeat)
- Spells: `1` to `4`. The first opens with the job at level 3, the second at level 6; slots 3 and 4 are empty for now. Hold to see the range and area, release to cast at the cursor, tap to cast at once. Right click or `Esc` cancels while aiming. Spells around yourself cast on press
- Use the held item: `F` or controller left shoulder button (`LB`)
- Cycle command address `All → Echo 1 → Echo 2 → All`: mouse wheel
- Focus an enemy for addressed echoes: middle mouse button near that enemy
- Cycle the addressed echoes' strategy, follow → press → keep back: `E`
- Regroup addressed echoes and clear focus: `R`
- Toggle addressed hold-position/follow stance: `Q`; on `All`, hold everyone unless everyone is already holding
- Switch between the compact and full HUD: `F10` (HUD detail and size are also in the pause menu)

The command address returns to `All` after every command and when the addressed
echo falls.

- Press `C` or `RB` at any time during play to open the party's character sheets (stats, equipment, job) and pause play, with or without level-ups waiting. Close with the same button, `Esc`, Start, `B` or **Close**. They stay open after the last choice until you close them.
- Move between sheets and options with arrows or the D-pad. Click a `+` or job, press Enter or A, or use `1` / `2` / `3` on the focused sheet. Each choice takes effect immediately.
- Take back a choice made since the sheets opened: `Z`, controller `X`, or **Undo** on that sheet. Closing the sheets makes it final.
- With more than two echoes, page using the on-screen arrows, Page Up / Page Down, the D-pad across the page edge or `LB` to cycle. The hero stays pinned.
- Roster screen (modal, only while it is open): `1`-`5` pick a row, `Backspace` or `Esc` cancels a selection (`Esc` with nothing selected returns to the title), `T` returns to the title with the decision saved, `D` shows details, `X` discards the fallen hero with an Echo Anchor, `Enter` confirms a pending loss or discard (otherwise starts the run), plus a mouse button for each action

**Pause menu.** Resume returns to play. Controls opens the same guide as the
title menu. Esc or controller B backs out of the guide or a quit confirmation.
Both **Quit to title** and **Quit game** ask before abandoning the run. Neither
saves mid-run progress or unsaved echo choices. Pause is unavailable during the
Trial warning, open character sheets and roster resolution. Esc closes the
character sheets; on the roster it still cancels a selection.

The controls use named Godot input actions so they can be exposed through a
keybinding menu later.

**Rooms.** A run goes through four rooms, picked by the hero number. In each
combat room the next wave arrives only when the last is dead. Each living echo
adds a few enemies to every wave, worth no XP:

1. Gate Yard: two waves of two Drifters (leaves you at 200 XP, level 3).
2. Slinger Walk (a Slinger, then a Skitter pack) or Skitter Pens (the reverse)
   (290 XP).
3. Bell Vestry (a Hexcaller, then a Brute) or Brute Yard (the reverse) (440 XP,
   level 5).
4. Trial Hall: this run's Trial, which starts as you arrive.

Rooms 2 and 3 have solid pillars that stop movement, bolts, and darts.

Clearing a room raises the barred gate on the east wall. Look for `Exit east ▶`
on the run line and gold chevrons at the screen edge. Walk into the lit
doorway to move on. Echoes arrive with you, drop their focus and keep their
strategy. Cooldowns and health carry over, and arriving heals the
party by 25% of maximum health in rooms 2 and 3 and fully in the Trial Hall.
The Trial Hall's door leads to the open arena (`Beyond the Trial`), where the
run continues until you die.

The later enemy types behave as follows: Skitter packs chase the
party and Slingers kite at range, firing a dodgeable dart at the most wounded
friendly. Brutes telegraph an area slam that punishes anyone
standing in melee, and Hexcallers cast a locked 2-second damage circle that a
Lance hit (or 60 damage) interrupts. Contact and slams can damage the active hero or echo, and
dodge rolls avoid active-hero damage while the roll is active. On active-hero defeat, the completed build is captured and the next numbered run starts back in the first room as a full-health level-1
Novice with Knife, 0 XP, and cleared attack/dodge/input state.

**Roster resolution.** Normal play starts with one party echo slot and one
memorial slot. The first Trial clear unlocks party slot 2; the third total clear
unlocks memorial slot 2. Newly unlocked slots are available at the next
resolution, and nothing joins a run in progress. Only a fallen hero who chose a
job (level 3 or later) becomes a candidate. A hero that never advanced is not
offered and a notice says so. When there is a candidate, or the memorial holds
someone, the game pauses on the roster screen before the next run: rows for the
candidate, each party slot, and each memorial slot (`1`-`5`); pick a hero, then
a destination. Moves that lose nobody commit at once and show the result
(`Hero 1 → Memorial 1 · Hero 2 → Party 1`). A move that would lose a hero (the
candidate into an occupied party slot with a full memorial, or into an occupied
memorial slot) shows that hero's name and needs a second press on the same row
(or `Enter`). Party and memorial heroes can also be swapped or moved to empty
slots. **Start run** stays disabled until the candidate is placed or discarded.
Discarding costs one Echo Anchor (two presses of `X` or the button) and leaves
the roster untouched; with no Anchor it is disabled. Each Trial clear grants
one Anchor, up to one held. It belongs to the current run, is saved only with
an open resolution, and is dropped unspent when the next run begins. The screen
also shows whether the party's jobs cover the next Trial's needs, which job the
next hero should fill, the Anchor count, and the next unlock. Each echo spawns
near the new active hero as a level-1 Novice and automatically replays its
recorded attribute and job choices as it levels.

**Saving.** The normal save is `user://echo_party_save.json` (on Linux,
`~/.local/share/godot/app_userdata/Echo Party/echo_party_save.json`). The game
writes on death after chosen echo extensions are committed, when a resolution
is confirmed, and on each Trial clear. Hero numbers, unlocks, clear counts,
party, and memorial persist. Relaunching an open resolution restores its
candidate and Anchor count. Quitting mid-run abandons unsaved run progress;
settings and run state are not saved. Corrupt saves are copied to a `.corrupt`
backup, and saves from a newer version remain untouched and read-only. Headless
runs and ordinary scenarios use memory-only storage unless an isolated test or
playtest slot is explicitly selected.

**History extension.** Echoes keep gaining XP past the end of their record. Each
level beyond it offers Might or Vitality on that echo's sheet. Focus starts
on the hero if a choice is pending, then moves through echoes in slot order.
You can spend points on any waiting character. Each character's levels resolve
in order. The echo's world label shows `ECHO 1 · Lv 6*`
while a choice is pending. A chosen level extends the echo's record in the
roster at once and becomes durable at the next save point; the echo replays it
from level 1 next run. A defeated echo, or one whose hero falls with a choice
still open, keeps only the levels it already chose. Extension never resets an
echo's cooldowns or loadout.

Every enemy reward grants its full XP to the active hero and half of it to
every living echo (`ECHO_XP_RATE`), so echoes level behind the hero. Echoes follow slot-specific anchors and deterministically select nearby enemies
and range-appropriate weapons. A Mender echo casts Mend when a nearby friendly
is at 60% health or less, including during hold and regroup. A Vanguard echo
prefers casting enemies within 450 pixels, switches to the Lance, and shows the
`interrupt` intent. Focus overrides target selection; hold attacks without
moving; regroup clears focus and hold until the echo reaches its follow anchor.
The HUD has one block per slot for command, tactical intent, cooldowns, and
health. World labels, focus-marker digits, and status overlays distinguish each
echo. The displayed intent holds for at least 0.25 seconds so one-tick Mend and
cooldown waits stay readable. Enemy contact can defeat each echo independently;
a defeated echo stays absent for the rest of that run and stops receiving XP.

**Trial rotation.** Odd hero numbers face Bell Court; even numbers face Slinger
Gallery. Both start when you walk into the Trial Hall, at level 5. The
roster screen names the next hero's Trial before you place or swap echoes.
Gallery needs `INTERRUPT`, `AREA`, and `RANGE`, favouring Vanguard + Arcanist;
it uses Slinger/Hexcaller crossfire and Skitter pressure, with a stronger
encounter for two echoes. Clears of either Trial count toward the same slot
unlocks. Final waves and tuning tables are in the game design and M3 plan.

**The Bell Court.** A Trial panel at top centre shows, from run start, the
needs of the upcoming Trial (Bell Court: `INTERRUPT`, `AREA`, `SUSTAIN`) with a `✓` and
the covering job or a `✗`. Coverage uses every roster echo's final recorded job
in slot order plus your own job once chosen, and works in run 1 with no echo. At level 3 each job
button notes the uncovered needs it fills (`Fills Trial need: SUSTAIN ★`). Until
then the panel reads `Trial waits in room 4`. Walking into the Trial Hall
starts a 3-second banner that announces the Court. Two Brutes and a Hexcaller arrive first,
then Skitter packs at 4 and 12 seconds. Starting with two echoes adds two
Hexcallers and a Brute and gives Court enemies 25% more health; the zero- and
one-echo Court is unchanged. Clearing awards 300 XP (530 with two echoes), one
Echo Anchor (maximum one held), and any earned capacity unlock, then opens the
door to the open arena. A report panel then lists casts landed and broken,
damage taken per enemy (hero and lumped echo damage), healing done, each echo's
survival by slot and job, and a `Missing:` line for each uncovered need. If the hero falls
mid-Court, the same report appears at the start of the next run.

The Novice has only a short, quick Knife arc, so slot 2 does nothing. At level
3, Vanguard equips Sword and Lance, Arcanist equips Wand and Staff, and Mender
equips Mace and Sling. Mender weapons deal 80% of progression-derived damage.
Lance hits interrupt enemy casts, and Staff
bolts splash 60% damage onto enemies within 80 pixels of the target.
Mend immediately heals the most-wounded friendly within 240 pixels for 60, or
30 for the caster, with a 6-second cooldown. If nobody is wounded it does
nothing and spends no cooldown. A green ring and a floating `+60` also appear
on the healed ally. The weapon panel shows a cooldown bar for the selected
weapon, Mend's cooldown with no-target feedback, and the dodge roll's cooldown.

Current enemy numbers:

- Drifter: 50 HP, 10 contact damage every 0.5 seconds.
- Skitter: 45 HP, 8 contact damage every 0.6 seconds, four per pack.
- Slinger: 45 HP, 14 dart damage every 2.4 seconds after a 0.6-second windup.
- Brute: 600 HP, 50 slam damage in radius 88 after a 0.9-second windup.
- Hexcaller: 140 HP, 55 circle damage after a 2-second cast, with a 2-second
  post-cast cooldown; a Lance hit or 60 damage during the cast interrupts it.

Each enemy grants its XP once: Drifter 50, Skitter 10, Slinger 50, Brute 70, Hexcaller 80. In the open arena the seeded spawner replaces defeated enemies
after a short delay and keeps seven alive, plus one more for every 30 seconds
spent there (up to 16); its delay stops while combat
is paused. Rooms never replace enemies. The arena mixes enemy types by hero
level; a normal run arrives with all five in the mix. The first four levels cost 100 XP each
and every level from 5 costs more (leaving level 5 costs 125, level 10 costs 1,000,
level 20 costs 6,500), and kill XP fades from level 8 to nothing at level 20, so
a party can no longer level forever in the open arena. Level 2 offers Might or
Vitality, level 3 (200 total XP) offers Vanguard, Arcanist, or Mender with no
attribute choice, and level 4 onward returns to attributes. Gaining a level
keeps combat running. The gold badge beside `LEVEL UP` counts all waiting
choices. A sea-glass diamond means an echo has a choice too. Press `C` or `RB` at
any time to pause combat and open the party's character sheets; they open with
nothing pending too. The last choice leaves them open, up to date, until you
close them. Closing early leaves the rest pending. With the optional only-between-fights
rule on, they open but choices wait for a clear room. Choices carry into later rooms but a Trial will not start while one is
waiting, and a hero who dies with one unanswered loses that level (and the job,
if it was the job). Progression is temporarily unlimited, so every level after
advancement continues to add an attribute choice.

## Licensing

Project source code is available under the [MIT License](LICENSE).
Third-party assets are not automatically covered by that license. Every third-party asset
added to the repository must be recorded in
[THIRD_PARTY_ASSETS.md](assets/third_party/THIRD_PARTY_ASSETS.md) with its
source and license.
