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

Pre-production. The current version includes:

- a run of three zones (Old Court, Sunken Cloister, Ember Foundry), each with four
  rooms and a Trial, then the choice to go home or walk on into an endless arena;
- 25 rooms of different sizes with six kinds of goal (clear, survive, find, destroy,
  hunt, defend), optional timed goals, hazards, and exits that offer two doors;
- eleven enemy types, four elite modifiers and four Trials;
- four attributes, and a Novice who becomes a Vanguard, Arcanist or Mender at level 5,
  each class with a skill tree of four spells and two passives;
- a walkable hub: the Echo Stones (your party), the Armoury, a training dummy, a
  pedestal that lends you a job to try, and the Gate;
- armour and nine weapon sets that are kept between runs and also worn by echoes;
- up to two echoes that dodge, cast, use their weapon set and follow orders;
- mouse and keyboard or a controller, with prompts that follow the one in use; and
- run-only charms and consumables, field drops, saved heroes, and Echo Anchors.

There is no sound yet, and all numbers are provisional.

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

### Tests

Run every suite, or one:

```sh
tests/run_suites.sh
godot --headless --path . --script res://tests/test_rooms.gd
```

`run_suites.sh [shard] [shards] [parallel]` splits the work, so four terminals can run
`0 4` to `3 4`. It gives each suite an empty user folder and also fails on script errors,
which Godot itself exits 0 on. Set `XDG_DATA_HOME` to an empty folder when you run the
game itself for a test, so it never touches your real save.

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
and an Anchor). `vanguard_mender_6_extend` grants one level of XP at start so the
hero and Mender sheets each show one choice. `vanguard_mender_arcanist_6_extend2`
starts both echoes at level 6 (records at levels 6 and 8) and grants 650 XP.
The hero and Echo 1 have two choices each, while Echo 2 is read-only.
`character_sheets.tscn` opens a four-echo UI fixture with Echoes 2 and 4
waiting to extend their histories. The live party limit remains two echoes.
`persist_new_slot` and
`persist_reload_slot` share the isolated `user://playtest_saves/pw1.json` slot;
the former resets it, while the latter loads it without scenario overrides.
`vanguard_mender_5_court_clear_slot` uses isolated slot `pw2` and clears the
Court immediately to expose the first unlock and Anchor award.
`level_up_indicator` starts a level-6 Vanguard with a Mender echo and 650 XP of pending level-ups without opening the panel, so only the indicator shows (press `C`). `room_gate_yard_exit` starts in the Gate Yard with its door already open; hold
`D` to walk through it. `room_gate_yard_loot` puts a level-5 Mender in the
cleared Gate Yard with the two charm pickups to the east, above and below the
door's line; `room_loot_offer` does the same with a level-5 Arcanist and a
Vanguard echo. `room_trial_hall_items` brings a level-5 Arcanist and a Vanguard
echo into the Trial Hall holding a Rally Flask. `room_slinger_walk` and `room_bell_vestry` start a
level-5 Vanguard in those rooms, `room_skitter_pens` and `room_brute_yard`
start one with an Arcanist and a Mender echo, and `room_trial_hall_entry` starts a level-5
Vanguard and Mender echo arriving at the Trial. Other scenarios that set up a
party start in the open arena; the `persist_*` ones boot a normal run.

The `*_8_choir`, `*_11_foundry` and `vanguard_vanguard_8_*` scenes start the two later
Trials and one new enemy each. `hub_*` scenes open the hub in a given state, and
`skill_sheets.tscn` the skill tree. `room_gallery.tscn` saves pictures of every room
(all options are in its script; it needs a window):

```sh
ROOM_GALLERY_DIR=/tmp/rooms godot --path . res://tests/scenarios/room_gallery.tscn -- --open
```

`input_tour.tscn` plays the real game with injected mouse buttons and keys (attacks,
spell aiming and cancelling, echo commands, sheets, HUD), prints each check and
exits with the number that failed. It needs a display and can record itself:

```sh
godot --path . --fixed-fps 60 --write-movie /tmp/tour.avi res://tests/scenarios/input_tour.tscn -- --job=mender
```

`pad_loop.tscn` plays the loop a new player meets with controller events only: title,
hub, first room, job, death, placing the hero, second run. It starts from the default
save path, so give it an empty folder:

```sh
XDG_DATA_HOME=$(mktemp -d) godot --path . --fixed-fps 60 res://tests/scenarios/pad_loop.tscn
```

### Balance tools

A test bot plays whole runs through all three zones. Both matrices take a few minutes
in one process, so run them in shards:

```sh
tests/run_sharded.sh run_matrix 4 --skills --spells
tests/run_sharded.sh court_matrix 4 --skills
```

- `run_matrix`: one row per party and hero number, with rooms cleared, time, level and
  echoes lost per zone. `--skills` spends skill points, `--spells` makes the bot cast,
  `--detail` adds a line per room, `--zones=N` stops early, `--loot=seeded` or
  `--loot=<item id>` uses run loot, `--strategy=<id>` sets the echoes' strategy,
  `--no-evade` makes the bot stand in every telegraph, and `--probe` plays each room on
  its own. It exits 1 if a solo job cannot reach the first Trial or a room times out.
- `court_matrix`: every Trial scenario. `--set=<id>` gives a weapon set, `--charm=<id>`
  and `--item=<id>` run loot, `--echo-level=N` and `--hero-level=N` override levels,
  `--only=<text>` filters rows, `--idle` plays without the bot, and `--leave-choices`
  leaves level choices open.

Play a party in the open arena for simulated minutes, to see how fast it levels and
whether it dies:

```sh
godot --headless --fixed-fps 60 --path . --script res://tests/arena_soak.gd -- --minutes=10 --hero=mender --echoes=vanguard,arcanist
```

The bot is a tuning proxy, not a substitute for human playtesting: it never dodge
rolls. Results are in [Game Design](docs/game-design.md#run-matrix).

## How To Play

**Play** opens the hub. Walk to a station and press `E` (A on a controller). The Gate
starts a run. When a hero falls, or goes home after the last Trial, you are back in the
hub, where that hero can join your party as an echo. The hub shows one message at a
time and ends each with what to do next; with a fallen hero waiting, arrows point at
the Echo Stones until they have a place.

### Controls

The game shows the prompts of whichever device you used last.

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move | `WASD` or arrows | left stick |
| Aim | mouse | right stick |
| First / second weapon (hold to repeat) | left / right button | RT / LT |
| Dodge roll | `Space` | A |
| Spells 1 to 4 | `1` to `4` | X, Y, B, RB |
| Cast / cancel an armed spell | left / right button | RT / LT |
| Use the held item | `F` | LB |
| Use a station | `E` | A |
| Character sheets (also spends levels and points) | `C` | Back |
| Pause | `Esc` | Start |
| Choose which echo to order | wheel | D-pad left / right |
| Echo strategy: follow, press, keep back | `E` | D-pad up |
| Echoes hold / follow | `Q` | D-pad down |
| Regroup | `R` | L3 |
| Focus an enemy | middle button | R3 |
| Compact or full HUD | `F10` | Options |

- **Spells.** A spell key arms the spell and shows its range and area; then click to
  cast. The same key, right click or `Esc` cancels. Spells on or around yourself cast at
  once. Choose **Quick** casting in Options to hold to aim and release to cast.
- **Character sheets** pause the game. `1` to `3` or a click picks, `Tab` (Y) switches
  between Build and Skills, `Z` (X) takes back a choice made since the sheets opened.
- **Armoury.** Switch person with `Q` / `E` (LB / RB). Click a slot or use the arrows
  (D-pad) and `Enter` (A). Hover or move focus to compare pieces. Choose a piece
  to wear it or **Take off** to remove armour. Changes save immediately.
  Left returns to the selected slot. `Esc` (B) returns to the hub.
- **Echo Stones.** Pick a hero and a destination by clicking, pressing `1` to `5`, using
  arrows and `Space`, or using the D-pad and A. Row 1 appears only when a hero waits.
  A ★ marks a missing Trial need that hero could fill. If a hero would be lost, check
  the preview, then pick the destination again or press `Enter` (Start) to confirm. `X`
  offers to discard the waiting hero for one Echo Anchor. `Esc` (B) cancels or closes.
- **Options** on the title and pause menus sets HUD size and detail, the camera,
  screen shake, casting and rumble. Move up or down, then left or right to change a
  value, or click it. Changes save immediately. `Esc` or B returns to the previous menu.
- **Camera.** **Far**, the default, shows more of the room during a run; **Near** keeps
  the closer view. The exact distance follows the window size so that pixels stay even
  where they can: they do at 1920×1080 and above, and Far is slightly uneven in a small
  window such as 1280×720. The hub is always shown whole.

Full rules: [casting and controller](docs/design/controls.md),
[skills](docs/design/skills.md), [hub](docs/design/hub.md),
[equipment](docs/design/equipment.md), [zones and rooms](docs/design/rooms.md),
[enemies and Trials](docs/design/enemies.md).

### Saving

The save is `user://echo_party_save.json` (on Linux,
`~/.local/share/godot/app_userdata/Echo Party/echo_party_save.json`). It holds your
heroes, equipment, unlocks and Trial clears, and is written when a hero falls or goes
home, on roster and equipment changes, and on each Trial clear. A run in progress is not
saved: quitting abandons it, after asking. A save from an older version is upgraded and
the old file kept beside it (`.v1`, `.v2`); a corrupt one is copied to `.corrupt`, and
one from a newer version is left untouched. Headless runs and ordinary scenarios never
write to it.

## Licensing

Project source code is available under the [MIT License](LICENSE).
Third-party assets are not automatically covered by that license. Every third-party asset
added to the repository must be recorded in
[THIRD_PARTY_ASSETS.md](assets/third_party/THIRD_PARTY_ASSETS.md) with its
source and license.
