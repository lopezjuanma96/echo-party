# M4 Dungeon Slice Plan, Part 3: The Toll Warden

Working design for the third M4 item, "a boss requiring multiple roles". It
follows [Part 1](m4-dungeon-slice.md) and [Part 2](m4-run-loot.md). It is not the
source of truth for shipped rules: when a slice lands, its decisions move into
`docs/game-design.md`, `docs/architecture.md`, `README.md`, and
`docs/roadmap.md` in the same change.

Out of scope: onboarding and the run summary (hooks in section H), a second boss,
boss loot, unlocks, and audio. No Trial, room, item, or job number changes.

## A. Where The Boss Sits

| # | Room | Change |
| --- | --- | --- |
| 1-3 | Combat rooms | none |
| 4 | `trial_hall` | its door now leads to the boss |
| 5 | `warden_tower` (new, kind `boss`) | the Toll Warden; no exit |

The run ends in one of two ways: the hero dies, or the Warden dies. The open
arena leaves normal runs and stays for fixtures, tests, and the Trial matrix.

On a new save the first hero can clear the Trial but cannot beat the Warden.
The Trial clear unlocks party slot 2, so run 2 has one echo and run 3 has two.
Run 3 is the first run with a comfortable win.

## B. Facts Verified In The Code

- The rotation puts the hero at the boss door at different levels: 440 XP plus
  Bell Court (300) is level 8; plus Slinger Gallery (580) it is level 11. With
  two echoes, 970 XP (level 10) or 1070 XP (level 11).
- Heroes and echoes collide only with walls, so a large boss body never blocks
  them. Melee reach is measured from centre to centre.
- A hit sets 0.35 s of invulnerability, and `Player.take_damage` ignores damage
  during a dodge roll.
- The Hexcaller breaks on an interrupting hit or 60 damage in one cast.
- An echo with an interrupting weapon already prefers a casting enemy within
  450 px and switches to the Lance inside 132 px.
- An echo picks the first weapon whose range reaches the target. So an Arcanist
  echo uses the Staff only beyond 430 px, and a Mender echo uses the Mace inside
  70 px.
- The Clapper Charm and Hush Powder act on any enemy whose `is_casting()` is
  true.
- `SaveDocument.from_dict` rejects a `trial_clears` key that
  `EncounterCatalog` does not know.
- A Trial clear already grants an Echo Anchor (at most one).
- The open arena renews enemies forever; it is the only unbounded source of XP.

## C. Decisions

All are provisional until the user confirms them.

**Run shape and persistence**

- **Decision B1 (provisional): the boss is a fifth tier after the Trial and
  replaces the open arena in normal runs.** The climax should end the run, not
  precede an endless one. A run then tops out near level 11, which also bounds
  echo history extension. Alternative: the boss door leads on to `open_arena`
  and death stays the only end (revises R6 less).
- **Decision B2 (provisional): beating the Warden is a victory, and the living
  hero goes through the same roster resolution as a fallen one.** Same
  qualification, placement rules, losses, and Anchor discard; only the title and
  summary differ. The Trial of the same run has already granted the Anchor, so
  refusing a victor needs no new rule. Alternative: a victor may be discarded for
  free, or is stored in a separate hall that costs no slot.
- **Decision B3 (provisional): no save change and no migration.** The victor's
  record and `pending` already fit schema v1, and nothing yet reads a boss-clear
  count. A restored pending screen loses the victory title. Alternative: schema
  v2 with `boss_clears: {boss_id: count}`, migrated from v1 by adding an empty
  dictionary. Do not store boss IDs in `trial_clears`: older builds would treat
  the save as corrupt, and boss clears would count toward Trial unlocks.
- **Decision B4 (provisional): the Warden and its adds grant no XP, loot, unlock,
  or Anchor.** No level-up modal interrupts the climax, and the recorded level
  does not depend on how many adds were summoned. Alternative: XP with the
  choices resolved before the victory screen.

**Entering the fight**

- **Decision B5 (provisional): defeated echoes return at full health when the
  hero enters the boss room, and the whole party is healed to full.** The boss
  should test the party the player built, not Trial attrition; an echo lost 40
  seconds earlier would otherwise make the run unwinnable. This changes the rule
  "a defeated echo is absent for the remainder of that run". Alternative: they
  stay defeated.
- **Decision B6 (provisional): one boss for every hero number.** One well-tuned
  fight before a second. Alternative: rotate two bosses as the Trials do.

**The fight**

- **Decision B7 (provisional): solo and duplicate-job parties fail through
  mechanics that only another role answers, not through retuning earlier
  content.** Trials stay as they are. Alternative: tighten Trial numbers as well.
- **Decision B8 (provisional): three jobs clear reliably; two jobs that miss one
  need clear thinly at best.** No two jobs cover all four needs, and player skill
  and loot should matter a little. Alternative: a hard gate that requires all
  three jobs.
- **Decision B9 (provisional): Warden health scales with echoes present: ×1,
  ×1.5, ×2.** One number that holds fight length roughly level. Alternative: no
  scaling, or scaling by hero level.
- **Decision B10 (provisional): only an interrupting hit breaks the Knell, and
  each Knell that lands makes the next one stronger.** Damage cannot brute-force
  it and stacked healing cannot outlast it. Alternative: a high damage threshold
  as well.
- **Decision B11 (provisional): the Knell and the Hum cannot be dodged.** They
  are the party checks; a perfect dodge would let one hero skip them. The Slam is
  still dodged or walked out of. Alternative: dodgeable like everything else.
- **Decision B12 (provisional): while airborne the Warden can only be hit by
  projectiles, and the Mender's Sling counts.** This matches the Gallery, where
  Sling answers range in practice. Alternative: only Arcanist weapons, which
  needs a weapon tag and settles the open Sling question for this fight only.

**Your two open questions**

- Solo Trial clears are unchanged. A solo hero now has a place where they
  clearly fail: no job covers more than two of the Warden's four needs, and
  each missing need either escalates damage or blocks progress.
- Run length: a full-party fight is meant to add 50-90 s to the 30-47 s the bot
  spends fighting today. Nothing earlier is retuned here.

## D. The Fight

### Shape

The Warden stands at (220, 0); the hero enters at (-360, 0). It waits 3 s of
spawn grace (banner and needs), then fights. It walks slowly toward the nearest
friendly and does one of Slam or Knell at a time. The Hum runs on its own timer.

| Phase | Health | What it adds | Need checked |
| --- | --- | --- | --- |
| 1, Toll | 100-70% | Slam, Knell, Hum | interrupt, sustain |
| 2, Chorus | 70-35% | a choir of Chimes that wards the Warden | area |
| 3, Ascension | 35-0% | alternates airborne and grounded | range |

Damage cannot carry past a threshold: health stops at it, any cast or windup is
cancelled, and the Warden is untouchable for 1.5 s while the next phase starts.
Living Chimes vanish when phase 3 starts and when the Warden dies.

### Mechanics (starting numbers)

| Mechanic | Numbers | Tell (what must be readable) | Answer |
| --- | --- | --- | --- |
| **Slam** | when a friendly is within 90 px: 1.0 s windup, radius 130, 35 damage, 0.8 s recovery, 3 s cooldown | red filling circle centred on the Warden, four teeth (the Brute's language, larger) | walk or dodge out; healing for echoes |
| **Knell** | 2.2 s cast, first at 4 s, 4 s after each cast ends; 30 damage to every friendly, +25 per Knell already landed. Breaking it staggers the Warden for 1 s | white break ring and cast bar (interruptible) plus red concentric rings growing from the Warden; shows how many have landed | Lance, Hush Powder, Clapper Charm |
| **Hum** | every 4 s: 8 / 10 / 12 damage by phase, +1 per living Chime, to every friendly | 0.8 s red ring closing on each friendly | healing, or finish first |
| **Choir** | on entering phase 2: five Chimes, 150 HP, in a 44 px cluster at (60, 240); 15 s after the last one dies another choir appears at the mirrored point | tethers from every living Chime to the Warden and a ward on the Warden | Sword or Mace arc, Staff splash, Splinter Bead |
| **Ascension** | the Warden rises and stays up until projectiles deal 12% of its max health; then it is grounded for 8 s and rises again. While up: no Slam or Knell, Hum every 2.5 s and 2 stronger each pulse of that flight | a shadow separates from the body, a meter shows how far it is from falling | Wand, Staff, Sling |

Rules:

- **Ward.** A warded Warden takes no damage, but its Knell can still be
  interrupted.
- **Chimes** stand still and do not attack. Their threat is the ward and the
  louder Hum.
- **Airborne.** Melee swings pass under it (no damage, no charm). Projectiles
  and staff splash hit normally.
- **Unavoidable damage** (Knell, Hum) ignores dodge and hit invulnerability and
  does not grant invulnerability, so it never cancels another hit and is never
  cancelled.
- The first landing of Phase 3 sets the Knell timer to 1 s, so every grounded
  window holds at least one Knell.
- Health is set once, when spawn grace ends, from the echoes present.
- Base health is 4000 (6000 with one echo, 8000 with two). Echo-count scaling
  replaces the Trials' two-echo wave rule.

### Why each single job fails

| Solo | Interrupt | Area | Range | Sustain | What kills it |
| --- | --- | --- | --- | --- | --- |
| Vanguard | yes | yes | no | no | cannot ground it in phase 3 |
| Arcanist | no | yes | yes | no | Knells stack |
| Mender | no | weak | Sling | yes | Knells outgrow Mend |

A Clapper Charm recharges in 8 s against a Knell cycle of about 6 s, so it breaks
every other Knell at best. It buys time without replacing a Vanguard.

### Intended outcomes

| Party | Expectation |
| --- | --- |
| Vanguard + Mender + Arcanist, any of them as hero | clears, at most one echo lost |
| Vanguard + Vanguard + Mender | clears thinly |
| Vanguard + Mender | clears thinly or fails (slow to ground it) |
| Vanguard + Arcanist, Vanguard + Arcanist + Arcanist | fails or clears thinly |
| Arcanist + Mender, Mender + Arcanist + Arcanist | fails (no interrupt) |
| Any solo, any duplicate pair, three of one job | fails |

### Echo AI changes

The current AI already breaks the Knell, keeps the Arcanist at range, and mends.
It needs three small rules, all driven by new `EnemyActor` queries that return
today's behaviour for every existing enemy:

| Query (default) | Used by | Rule |
| --- | --- | --- |
| `accepts_melee()` (true) | `HeroActor._swing_melee`, `EchoActor` | swings skip an airborne Warden; an echo with no projectile ignores it; an echo with one selects it (Mender: Sling inside 70 px) |
| `is_warded()` (false) | `EchoActor.choose_target` | skip a warded enemy unless it is casting and the echo can interrupt |
| `wants_splash()` (false) | `EchoActor.choose_weapon_for_target` | true for Chimes: an echo with a splash weapon in range uses it |

Manual focus still wins. Echoes do not learn to leave the Slam.

## E. Data, Determinism, And Code

- `src/enemy/boss_definition.gd` (`BossDefinition extends Resource`): `id`,
  `display_name`, `needs`, and every number in section D as a typed export.
- `src/enemy/bosses/toll_warden.tres` and `src/enemy/boss_catalog.gd` (preload by
  stable ID, like `ItemCatalog`). Stable IDs: boss `toll_warden`, add `chime`,
  room `warden_tower`.
- `src/enemy/toll_warden.gd` and `.tscn`, `src/enemy/chime.gd` and `.tscn`: new
  `EnemyActor`s with placeholder polygons, registered in `EnemyCatalog`. Their
  tells are drawn in the boss script; `telegraph.gd` is not changed.
- `RoomCatalog`: `KIND_BOSS`, the room (entry `COMBAT_ENTRY`, no exit, no
  pillars, one wave with the Warden, 100% entry heal), and a fifth entry in
  `TIERS`. Appending a one-room tier leaves the earlier seeded choices and loot
  offers unchanged.
- `RoomRunner`: runs a boss room like a combat room, but it is cleared when the
  boss emits `defeated`, and remaining adds are freed then. The boss asks for
  adds with `summon_requested(enemy_id, positions)`; the runner spawns them
  through `EnemySpawner.spawn_authored`.
- `HeroActor.take_unavoidable_damage(amount)` for the Knell and Hum.
- `Main`: on `room_cleared` for a boss room, start a 3 s victory beat (paused
  time does not count; the hero cannot be hurt; transient combat is freed; pause
  and new choices are blocked), then run the shared run-end path used by death
  with a victory title and summary. Whichever of hero death and boss death
  resolves first wins the run.
- **Randomness:** the Warden draws none. Timers, positions, and targets (nearest
  friendly, ties by node name) are fixed. Add seeds come from the room runner's
  stream.

### Fixtures

`tests/scenarios/` gains `*_boss.tscn` scenes with `room_id = &"warden_tower"`,
using real levels 8 and 11, plus `boss_health_fraction` on the scenario launcher
to start in phase 2 (0.69) or 3 (0.34). The fraction is applied when health is
set at the end of grace, and it starts the matching phase.

## F. Measurement

- `court_matrix.gd`: unchanged. Its two tables must stay byte-identical after
  every slice; the new echo queries are inert for existing enemies.
- New `tests/boss_matrix.gd`: preloads `run_matrix.gd`'s `RunBot` (which walks
  out of telegraphs; extend it to the Warden's Slam) and runs every `*_boss`
  scenario. Parties: three solo jobs, three duplicate pairs, the three mixed
  pairs, three-of-a-kind, and the mixed trios, each at hero levels 8 and 11.
  Columns: outcome, time, phase reached, Knells landed/broken, hero and echo HP.
  Flags `--charm=`, `--item=`, `--no-evade` as in the other matrices.
- It exits 1 if any solo or one-job party clears (with or without loot), if
  Vanguard + Mender + Arcanist fails with any of them as hero, or if a fight
  passes 150 s. Mixed pairs and two-plus-one trios are reported, not asserted.
- `run_matrix.gd`: add a Warden column and continue past the Trial door. A
  victory also advances `run_number`, so record the boss clear before testing for
  a death. Expected: solo rows die in the Warden room; V+M+A rows clear it.

The bot proves gates and rough numbers only. Readability and fun need people.

## G. Presentation Needs (For The Visual Designer)

What must be shown, not how:

- **Warden:** clearly the largest actor, about 2.5 times a Brute (roughly 144 px
  tall), readable as one original character. It needs idle, walk, slam windup,
  Knell cast, staggered, airborne, and death states. Its silhouette must differ
  from every enemy shape, and its hit area must be plain.
- **Chime:** a small, obviously breakable object, not mistakable for a Skitter,
  a pickup, or a pillar.
- **Phase tells:** the change itself (1.5 s, untouchable), the ward (and which
  Chimes hold it), airborne versus grounded without relying on colour, and the
  falling meter.
- **Telegraphs:** Slam (circle on the Warden), Knell (concentric, arena-wide,
  interruptible, cannot be dodged, stack count), Hum (closing ring on each
  friendly, cannot be dodged). Red or orange for damage, white for
  interruptible, nothing green or cyan from the boss. All at least 0.6 s, all
  readable with three friendlies on top of each other.
- **Boss health bar:** screen-level, with name, phase thresholds, current phase,
  cast and stagger state. It must not cover the arena centre or the echo rows.
- **Needs:** INTERRUPT, AREA, RANGE, SUSTAIN with covered or missing in text,
  visible on entry.
- **Arena:** a room that reads as the final one, open (no pillars), with the two
  choir points visually unremarkable until used.
- **Victory:** a 3 s beat that reads as a win, distinct from the fall.

## H. Hooks

- **Run summary:** the run-end path takes an outcome (`died` or `victory`), and
  the Warden exposes phase, fight time, and Knells landed and broken. Nothing
  more is stored.
- **Onboarding:** the boss needs come from `BossDefinition.needs`, so a later
  screen can show them before the job choice.

## I. Slices

Every slice runs `godot --headless --path . --quit-after 600`,
`git diff --check`, every `tests/test_*.gd`, and both `court_matrix.gd` tables
(unchanged). No slice touches `assets/`, `tools/art/`, `src/ui/`,
`src/actor/combat_sprite.gd`, existing actor `.tscn` visuals, or effect scripts.

### Slice 1: a fight that exists and ends

**Goal:** after the Trial, walk into the boss room, fight a Warden with health
and Slam only, and end the run by dying or winning.

**Files:** new `src/enemy/boss_definition.gd`, `boss_catalog.gd`,
`bosses/toll_warden.tres`, `toll_warden.gd`, `toll_warden.tscn`,
`tests/test_boss.gd`, `tests/scenarios/mender_vanguard_arcanist_8_boss.tscn`,
`room_warden_door.tscn`; edit `src/enemy/enemy_catalog.gd`,
`src/rooms/room_catalog.gd`, `room_runner.gd`, `src/main/main.gd`,
`tests/test_rooms.gd`, `tests/scenarios/scenario_launcher.gd`,
`tests/run_matrix.gd` (skip or record the fifth room), docs.

**Acceptance:**

- The sequence has five rooms; the Trial door leads to `warden_tower`; earlier
  choices and loot for hero numbers 1-16 are unchanged.
- On entry: full heal, defeated echoes back (B5), 3 s of grace, health set from
  the echo count (4000 / 6000 / 8000).
- Killing the Warden grants no XP, frees transient combat, and after 3 s opens
  roster resolution with a victory title; the placed record replays the hero's
  chosen levels and Start begins room 1 with the next hero number.
- Dying to it behaves as any death. The save schema is unchanged.
- The boss health and phase are in `_mcp_state()` and on a placeholder bar.

**Headless tests:** tier and seed stability; transition from a cleared Trial with
one living and one defeated echo, including a pending extension on revival; Slam
timing and radius; health scaling at 0, 1, 2 echoes; victory, then resolution,
then next run; same-frame hero and boss death; save round trip with a pending
victor; resolution with full slots using the Anchor.

**Playtest:** Does the walk from the Trial into the boss feel like one climax?
Is the win clear before the roster screen appears? Is placing a winner over an
existing echo understandable?

### Slice 2: the Knell and the Hum

**Goal:** interrupt and sustain matter.

**Files:** `toll_warden.gd`, `boss_definition.gd`, `toll_warden.tres`,
`src/actor/hero_actor.gd` (`take_unavoidable_damage`), `src/main/main.gd`
(banner and needs chips in the boss room), `tests/test_boss.gd`, new solo, pair,
and trio `*_boss` scenarios, new `tests/boss_matrix.gd`, docs.

**Acceptance:**

- Lance, Hush Powder, and a ready Clapper break the Knell; any amount of other
  damage does not.
- Knells that land deal 30, 55, 80 and reach every friendly through dodge and
  invulnerability; broken ones do not raise the next.
- The Hum tells for 0.8 s and hits every living friendly.
- A Vanguard echo breaks a Knell with no command when within 450 px.
- `boss_matrix.gd`: solo Arcanist and Mender fail; V+M+A clears.

**Headless tests:** each interrupt source; damage-only attempts; escalation and
persistence of the count; unavoidable damage during dodge and invulnerability;
identical timelines on two runs.

**Playtest:** Can a tester say why the Knell hurt more the second time? Do they
understand it cannot be dodged, and that the Lance is what stops it? Does the
Hum feel like a clock or like noise?

### Slice 3: Chorus and Ascension

**Goal:** area and range matter, and all three phases exist.

**Files:** new `src/enemy/chime.gd`, `chime.tscn`; edit `toll_warden.gd`,
`enemy.gd` (three queries), `enemy_catalog.gd`, `src/echo/echo.gd`,
`src/actor/hero_actor.gd` (melee skip), `room_runner.gd` (summons),
`scenario_launcher.gd` (`boss_health_fraction`), `tests/test_boss.gd`,
phase 2 and 3 scenarios, docs.

**Acceptance:**

- Thresholds cannot be skipped by one large hit.
- While Chimes live the Warden takes no damage but can be interrupted.
- An Arcanist echo uses the Staff on a choir; a Vanguard echo leaves a warded,
  idle Warden for the Chimes.
- While airborne, no melee hit lands; a Mender echo switches to the Sling; a
  melee-only echo follows or attacks something else.
- A party with no projectile dies within 30 s of the first flight; a party with
  an Arcanist grounds it in under 6 s of clear shooting.

**Headless tests:** phase clamps; ward with and without interrupt; summon timing
and positions; airborne melee, bolt, splash, and charm cases; each echo query,
and unchanged targeting against existing enemies.

**Playtest:** Is it obvious why the Warden took no damage? Does a melee player
know what to do while it is up, or only feel locked out? Are five Chimes, three
friendlies, and the Hum rings still readable together?

### Slice 4: gates and tuning

**Goal:** the intended-outcomes table holds with and without loot.

**Files:** `toll_warden.tres`, `tests/boss_matrix.gd`, `tests/run_matrix.gd`,
docs (results table, `README.md` run flow, roadmap status).

**Acceptance:** `boss_matrix.gd` passes its assertions with no loot and with
each charm and item; a full-party fight lasts 45-90 s at levels 8 and 11; every
`run_matrix.gd` V+M+A row wins and every solo row dies in room 5; both Trial
tables are unchanged.

**Playtest:** From a new save, does the first boss loss tell the player what to
build next? Is the run-3 win earned? Does a dodging human beat a gate the bot
says is closed? Is the fight too long to retry?

## J. Risks

- **Level spread.** Gallery runs reach the boss three levels above Bell Court
  runs on one echo (about 25% more damage). If one health table cannot hold both,
  scale health by hero level as well.
- **Stacked Arcanists.** Three of them may outrun the Knells, and two with a
  Clapper may break enough. Raise health or the escalation before touching the
  charm.
- **Vanguard echo reach.** If it is retreating from nothing, chasing Chimes, or
  held when a cast starts, the Knell lands and the player sees a broken party.
  The 2.2 s cast may need to grow.
- **Healing stall.** Menders can survive phases 1-2 longer than expected; only
  the escalation ends it.
- **Human skill.** Unavoidable damage carries the solo gate. If playtesters hate
  B11, solo skill will reopen the question.
- **Bot coverage.** The bot does not sidestep well or choose targets cleverly, so
  mixed pairs are the least trustworthy rows.
- **Existing expectations.** Tests and docs that assume the Trial door leads to
  the open arena, or a four-room run line, change in slice 1.
- **Loop change.** Removing the open arena from runs ends endless extension. If
  that was wanted, choose the B1 alternative before slice 1.
