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

1. Walk the [hub](design/hub.md): place a fallen hero, choose the echoes, change
   equipment, try things on the dummy.
2. Leave by the Gate as a level-one Novice with those echoes.
3. Cross three zones of four rooms and a Trial, choosing doors by what the next room is
   and what it pays.
4. Gain levels: attributes, a job at level 5, and skill points from there.
5. Pick up charms and consumables for this run, and unlock equipment for good.
6. Die, or win the third Trial and go home. Either way the hero becomes a candidate echo.
7. Wake in the hub.

## Rooms

A run crosses the Old Court, the Sunken Cloister and the Ember Foundry, each four rooms and
a Trial. The full rules are in [Zones, Rooms And Objectives](design/rooms.md): room shapes,
the six objectives, water and vents, doors and rewards, bonus goals, and what happens after
the third Trial. What stays true in every room:

- Enemies have 1 second of spawn grace. The door opens when the objective is done, and the
  player chooses when to walk through it. An unspent level choice does not stop it.
- In rooms that ask to clear waves, each living echo brings one reinforcement group per
  wave, worth no XP, so a room pays the same to every party.
- A transition clears shots and effects, echo focus and regroup, and resets the command
  address to `All`. Strategies and cooldowns carry over. A defeated echo stays defeated.
- Health carries over. Walking in heals a share of maximum health: 50% in a later zone's
  first room, 25% in the others, 100% in a Trial Hall.
- Room choices, enemy seeds, rewards and bonus goals come from the persisted hero number
  (`1000 + number × 7919`), so relaunching mid-run repeats them.
- Pillars and large blocks stop actors, bolts and darts. There are no line-of-sight checks
  or pathfinding; room enemies and echoes slide along a face instead of stopping.

### Run matrix

`tests/run_matrix.gd` plays whole runs with a deterministic bot: four parties, two hero
numbers each. The bot walks out of slams and circles but never dodges, reads darts or uses
charms, so a person should do better. It takes its row's class, and for every attribute
pick Might as a Vanguard and Intellect as an Arcanist or Mender. Both tables were run with
`--skills --spells`.

Before the four attributes and the class at level 5 (recorded 2026-12-29, Might for every
pick):

| Party (hero + echoes) | No. | Old Court | Sunken Cloister | Ember Foundry |
| --- | --- | --- | --- | --- |
| Vanguard | 1 | cleared | died in the Trial | |
| Vanguard | 2 | cleared, 13% HP | died in room 2 | |
| Arcanist | 1 | cleared | died in room 2 | |
| Arcanist | 2 | cleared | died in room 1 | |
| Vanguard + Mender | 1 | cleared | cleared | home |
| Vanguard + Mender | 2 | cleared | cleared | home |
| Mender + Vanguard + Arcanist | 1 | cleared | cleared | home |
| Mender + Vanguard + Arcanist | 2 | cleared | cleared | home |

After (recorded 2026-12-30, echo records at level 6, which costs the XP level 5 did):

| Party (hero + echoes) | No. | Old Court | Sunken Cloister | Ember Foundry |
| --- | --- | --- | --- | --- |
| Vanguard | 1 | cleared | died in the Trial | |
| Vanguard | 2 | died in the Trial | | |
| Arcanist | 1 | cleared | died in room 2 | |
| Arcanist | 2 | cleared | died in room 1 | |
| Vanguard + Mender | 1 | cleared | cleared | home |
| Vanguard + Mender | 2 | cleared | cleared | home |
| Mender + Vanguard + Arcanist | 1 | cleared | died in the Trial | |
| Mender + Vanguard + Arcanist | 2 | cleared | cleared | home |

Two rows got worse, so the intended shape (alone the first zone is winnable, two reach the
second or third, a covering party gets home) holds less firmly than before. The trio rows
are on an edge: with a Mender hero that picks Might instead, row 1 gets home and row 2
dies in the Cloister. Nothing was tuned in answer; balance comes with
[#8](https://github.com/lopezjuanma96/echo-party/issues/8). Open question for a playtest:
the two solo Arcanist rows fall at once in zone two, which may be the bot standing still or
may be a real wall.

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

A room's door says what clearing the next room pays (see [doors](design/rooms.md)). A Charm
door offers two charms, a Consumable door both consumables; take one. The first room always
pays the charm pair.

- Each run rotates the charm pool and the consumable pool by the run seed and the room's
  place, and draws no random numbers, so a hero number always offers the same items.
  Nothing drops if the hero is dying.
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
beyond the record offer an attribute. An echo cannot change equipment,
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
hero: the hero has a job early in the second room, while an echo gets its own
only after the third and meets the Trial at about level 5. The echo's AI and its replayed build are untouched; only the pace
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
limited to spawned slots. An echo picked by hand stays addressed for 4 s after the
last order to it, so two orders in a row need one pick; then, or when that echo
falls, the address returns to `All`. Middle-click an enemy to focus the addressed echoes; the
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

A run ends in the [hub](design/hub.md), by death or by going home. The roster screen is the
Echo Stones station there. Its rules, unchanged by the hub:

- **Who qualifies.** Only a hero who chose a job (level 5 or later) becomes the
  candidate. A hero that never advanced has no role, is not offered, and a
  one-line notice says so.
- **When the screen opens.** At the Echo Stones, whenever the player wants. The Gate stays
  shut while a candidate waits. Scenarios and tests that start without the hub still open
  it straight after a run.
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

A move that loses a hero, and a discard, wait for a second confirming press:
`Enter` or Start, the Confirm button, or the same destination again. A red
warning names who will be lost for good, and a line above it says what the party
would cover and still miss. Moves that lose nobody commit at once, say what the
party covers now, and can be undone by moving the heroes again. When both zones
are full, the screen warns about replacement on opening and again when the
waiting hero is picked.

**Echo Anchor.** A run-only preservation item (`anchor`) spent on the roster
screen to discard the fallen hero. Each Trial clear grants one, up to a maximum
of one held. It is saved only as part of an open resolution's `pending` entry;
an unspent Anchor is dropped when the next run begins. Later loot tables may
replace the clear-award source without changing the item rules.

The five rows show `Hero N · Job · Lv L` and any nonstarter weapon set.
The next Trial's needs are marked ✓ or ✗ for the current party. Each row shows
what the hero's worn set provides. Boxed capitals mark Trial needs and a ★ marks
a missing need. Waiting and memorial heroes count only once they join the party.
The next roster unlock appears while there is one.

Pick rows with `1`–`5`, a click, arrows and `Space`, or the D-pad and A. At the
Echo Stones, row 1 (WAITING) disappears when nobody waits. Party rows still
start at 2. `Esc` or B cancels first, then closes the station when idle.

The line under the title gives the death: `Hero 10 fell as an Arcanist. Killed by Slinger
dart.` The cause is the enemy whose damage last landed on the hero (Slinger dart,
Hexcaller field, Brute slam, Skitter bite); it is left out when none is known and
is not kept in the save. The candidate row explains a level gap: a hero who reached
level 12 with the level-12 choice unspent is recorded at level 11, shown as
`Reached 12 · recorded 11 · 1 choice unspent`. The recording rule is unchanged
(only levels with a chosen attribute or job count). A screen restored from a save
cannot show that note.

**Discard.** Beside `Discard Hero 7 [X]`, the screen shows the cost and the
number of Echo Anchors held. With none, the button is disabled and the note
adds `Clear a Trial to earn one`. Press X to preview the discard and X again
or Confirm to spend the Anchor.

**Input guard.** The screen ignores clicks and keys until every combat input
(both attacks, the four spells, dodge, item, focus) is released and 0.4 s have
passed since it opened. Rapid attack clicks at the moment of death therefore
cannot select or move a roster row.

**Return to title.** `T` or the `Return to title` button leaves the decision open.
Outside the hub, `Esc` also returns to the title when there is nothing to cancel. Every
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

Armour and weapon sets are unlocked for good and chosen in the hub (see
[Equipment](design/equipment.md)). Every piece is a trade, not a plain upgrade, so a bigger
collection means more choices and not a stronger start. Charms and consumables are found and
lost within a run.

### Prototype Attribute Rules

Four attributes, with stable IDs `might`, `intellect`, `vitality` and `quickness`.
Heroes begin at level 1 with 0 XP, 100 max health, 25 weapon and magic damage, and the
`novice` job. Every level grants exactly one ordered build choice: an attribute,
except level 5, which offers `vanguard`, `arcanist`, or `mender`. So three picks come
before the class. Progression is temporarily unlimited in this prototype. All numbers
are provisional and live in `HeroStats`.

| Attribute | Each point | Used by |
| --- | --- | --- |
| Might | +4 weapon and strike damage | Vanguard, Mender |
| Intellect | +4 magic damage, spell effects +5% | Arcanist, Mender |
| Vitality | +20 max health, Guard and Challenge +5% | all |
| Quickness | attacks and spells 10% faster | all |

- Each weapon and spell names the attribute it scales with. Sword, Lance, Shield,
  Greatsword, Whirl, Mace, Sling, Bell Swing, Censer, Shield Bash and Bell Breaker use
  Might damage. Wand, Staff, Storm Bolt, Storm Burst, Orb, Meteor, Chain Spark and
  Ember Wall use magic damage. The Knife uses the higher of the two. Bell Toll uses
  Might for its damage and Intellect for its healing. Ward and Censer Smoke use neither.
- **Spell effects** are `0.8 + 0.05 × points`, so four points give the number a spell
  is written with. Intellect multiplies the healing of Mend and Sanctuary, the bonus of
  Blessing, and the duration of Frost Ring and Still Air. Vitality multiplies the
  duration of Guard and Challenge.
- **Quickness** divides every attack and spell cooldown by `1 + 0.1 × points`, on top
  of passives and gear.
- No attribute only heals. A card names the classes that use it, each class card says
  how many of the picks made so far it would use, and after the class an attribute it
  has no use for is marked "Not used by a Vanguard".
- Vitality raises current health by the same amount rather than fully healing. Derived
  stats and job state are replayed from the same ordered `choices` array.

**Armour** is a job trait, so it covers a hero and an echo alike: a Vanguard takes
20% less damage from every source. Other jobs have none. The character sheet
states it on one line with the job's spells and the level any locked one opens.

**Experience.** The first levels are cheap, so the class arrives early in a run, and
from level 8 leaving level `L` costs `100 + 25 × (L − 4)²`.

| Level | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 12 | 15 | 20 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| XP to the next level | 40 | 45 | 60 | 65 | 190 | 250 | 400 | 500 | 725 | 1,000 | 1,700 | 3,125 | 6,500 |
| Total XP on reaching it | 0 | 40 | 85 | 145 | 210 | 400 | 650 | 1,050 | 1,550 | 2,275 | 4,600 | 11,025 | 32,900 |

Kill XP also fades for a recipient that out-levels the content: full up to level
8, then falling in a straight line to nothing at level 20, for each hero or
echo by its own level (never below 1 while the fade is above zero). The Full HUD
shows the multiplier next to the XP (`XP 30 / 500 · ×0.83`). Rewards that are
not kills are not faded. The curve keeps a party in the open arena from climbing
without end. Echoes earn half of each reward (see Current Echo Runtime), the hero
all of it.

**Saves from before the class at level 5** (versions 1 to 3) cannot be replayed under
these levels. Loading one releases its echoes, the memorial and any waiting hero, keeps
the hero counter, unlocks, Trial and zone clears and all equipment, and the hub says so
once. See [Persistence](architecture.md#persistence).

### Level-Ups

A level gives an attribute or, at level 5, the job. From level 5 it also gives a skill
point, which arrives when that level's choice is made and is spent on the sheet's Skills page (`Tab` or
`Y`). Points can be kept. See [Skills](design/skills.md).

**Changes an established rule.** Level-ups, the job choice and echo extension
used to open a forced modal the moment XP crossed a threshold. At the user's
request (playtest, 2026-12-15: levels came so fast the screen kept interrupting
play) they are now deferred:

- XP raises the level at once, but the choice waits. Nothing opens by itself and
  nothing pauses; derived stats and the job change when the choice is made.
- A **level-up indicator** appears at the bottom centre while any choice waits,
  with pulsing gold chevrons, a count of all waiting levels and the shortcut
  `[C / Back]`. A second line splits the count between the hero and each
  pending echo by slot. A sea-glass diamond marks a pending echo extension.
- The `level_up` action (`C`, or Back on a controller)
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
  At hero level 5 the three jobs replace the attribute buttons. A sheet with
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

`hud_detail` (F10) and **HUD detail** in Options switch between Compact
(default) and Full. Compact keeps HP numbers, job portraits, level, XP
progress, echo commands, room and exit state and a loot reminder when
relevant. At or below 30% health the hero also shows HP in the world.
Full adds the run number, exact XP and fade, echo intent, targets, distances,
individual cooldowns, Trial providers and reports. Pause also shows the run
number. Panels never move: one that covers
an actor turns see-through until it is clear. With no echo in the party the order controls
are hidden.

Both modes show two attack slots (`LMB`, `RMB`) with independent cooldowns and
mark interrupting attacks with the interrupt icon from the roster screen, a gold
bolt after the weapon name. The four spell slots (`1` to `4`) distinguish empty
(the job has no spell there), locked (a padlock: the job has one and the level
is too low), unbought (only a dim branch icon and its key: a skill point opens
it), ready, cooling and targeting (the key is held and aiming). The
hero reports them through `HeroActor.get_hotbar_entries()`: always four entries
of `{id, name, icon, cooldown_fraction, seconds_left, state, unlock_level}`.

**HUD size** in Options offers Auto (default), Small (82%), Normal (100%), Large
(114%) and Extra large (140%). Auto uses the inverse square root of the actual
canvas stretch clamped to 80–112%. No HUD text is under 13 px at Auto or Normal.
At Extra large the Trial panel and banner narrow, and in Full they move under the
weapon panel when the top band is too narrow; the notice, the Trial report and the
Full readout wrap their text instead of growing. In Compact the centre of the court
stays clear at every size. A saved size is stored by name, so older files still load.
These preferences affect the in-run HUD and pickup cards. World scale, sheets and roster stay
unchanged. Both settings persist in `user://settings.cfg` separately from
progress. Headless runs use memory by default.

### Pause

The `pause` action (Esc or controller Start) opens the menu during live play
and resumes from its main page. Combat, movement and timers stop while the
menu is open. Resume has initial focus. Controls shows the title menu guide.
Esc, Start or controller B returns from Controls, Options or a quit confirmation.
Quit to title and Quit game each warn that unsaved progress will be lost
and focus Back until the player chooses to leave.

While the character sheets (see Level-Ups) or roster resolution is open, the
pause menu cannot open: `Esc` or controller Start/`B` closes the panel, and `Esc`
still cancels a roster selection. The three-second Trial countdown can be
paused like any other moment.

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

Weapon IDs are stable and saved. Novices equip only `knife`, a short,
quick melee arc; their right click therefore does nothing. Vanguards equip
`sword`, a medium and wider melee arc, and `lance`, a long and narrow melee
thrust. Arcanists equip `wand`, a shorter and quicker projectile, and `staff`,
a longer and slower projectile. Menders equip `mace`, a wide melee arc, and
`sling`, a medium-range projectile. Advancing changes the loadout immediately.
Weapons multiply the damage of the attribute they name (see
[Prototype Attribute Rules](#prototype-attribute-rules)) by their `damage_multiplier`. These are the starter sets; see [Equipment](design/equipment.md) for the
other six and for the numbers.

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
decides whether it is known yet. Attributes then scale its damage, healing, duration
and cooldown (see [Prototype Attribute Rules](#prototype-attribute-rules)); the numbers
below are the written ones. Nothing is saved: the spells follow from job
and level, so undoing a job choice removes them. The level used is the live level
(a level whose attribute is still waiting counts). Slots 3 and 4 hold spells learned in the
job's [skill tree](design/skills.md); the numbers below are rank 1.

| Job | Level 5, slot 1 | Level 7, slot 2 |
|---|---|---|
| Mender | `mend` | `sanctuary` |
| Vanguard | `guard` | `shield_bash` |
| Arcanist | `frost_ring` | `meteor` |

| Spell | Targeting | Cooldown | Range | Area | Effect |
|---|---|---|---|---|---|
| `mend` | friend | 6 s | 240 | none | heals 50, or 25 on the caster |
| `sanctuary` | ground | 14 s | 320 | 100 | a circle for 5 s that heals friendlies inside 7 per second |
| `guard` | around_self | 10 s | none | 130 | 2.5 s: friendlies in the circle take 60% less damage |
| `shield_bash` | enemy | 7 s | 90 | none | 1.5 times weapon damage, interrupts, knocks back 90 px; freezes nothing |
| `frost_ring` | around_self | 12 s | none | 150 | freezes enemies inside for 1.5 s (a frozen cast pauses, it does not break) |
| `meteor` | ground | 11 s | 480 | 110 | after a 0.9 s telegraph, 2.5 times magic damage to every enemy inside; never hurts friendlies |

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
until it is let go. This is Quick casting; the default is now
[click casting](design/controls.md). `self` and `around_self` spells cast on press and keep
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
Mace/Sling and has Mend and Sanctuary. Two more spells and two passives per job are bought
in its [skill tree](design/skills.md). There is no mana.

Each job lists capability tags that Trials check: Vanguard provides
`interrupt` and `area`, Arcanist provides `area` and `range`, and Mender
provides `sustain`. Novice provides none.

Names and spells are placeholders. The jobs test whether recorded and newly
controlled heroes form meaningfully different parties.

### Camera distance

Runs are seen from farther off than the hub, so a party of three has room around it.
Options offers **Camera: Far** (default) or **Near**. Both are presentation only: ranges,
enemy behaviour and seeds are the same, and ranged enemies still start an attack only
within 600 × 320 px of the hero, whatever the camera shows. Provisional, for the player
to judge (issue #23).

### How hits feel

Presentation only; no rule or timer reads any of it.

- A hit of 30 or more, or an interrupting one, holds the target's sprite for 0.08 s and jolts
  it. The simulation never stops.
- The camera shakes for 0.2 s when the hero is hurt (more for a fifth of maximum health or
  over), a little for a hit of 60 or more, and when a heavy enemy dies. Options turns it off.
- Enemies with 250 or more health, elites and hunted targets show a health bar once hurt.
- With a mouse the pointer is a crosshair in play and an arrow in menus.

### First-time tips

One short line the first time each of these matters: what echoes are, the controls, the first
level-up, the first breakable cast, the first pair of doors, the first run with echoes, the
first skill point. They never pause the game. `settings.cfg` remembers which were seen.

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
minutes. Once the crowd is full, every further 30 s adds 12% to enemy health and
10% to their damage instead, on top of the last zone's scaling, so no party can
stand there forever.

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

The Trial results recorded in this document (HP, times and echo levels) were measured
before the four attributes and the class at level 5 and have not been measured again.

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
at (0, 0).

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
- **Job choice.** At level 5 each job button lists the uncovered needs it fills,
  e.g. `Fills Trial need: SUSTAIN ★`. Every option that fills a need gets the ★.
- **Trial report.** For 10 seconds after a clear or at the start of the next
  run after failure, F10 gives access to Full's report. A previous run is
  labelled explicitly. The report lists casts landed and broken, damage taken per
  enemy (hero and echo totals), healing done, each echo's survival by slot and
  job, and a `Missing: SUSTAIN → Mender provides SUSTAIN` line for each
  uncovered need.

## Open Design Questions

- Should spells move to `Q` and `E`, next to the moving hand, with echo orders on
  `1` to `3`? The user chose `1` to `4` for spells, so it is raised, not changed.
- Should letting a fallen hero go be free? A discard costs an Echo Anchor, so with a
  full roster and no Anchor a bad run has to replace a better hero.
- Do repeated extension modals (up to three per level when both echoes are past
  their records) cause fatigue? If so, move extension choices to the roster
  screen; the domain call is the same.
- What party size remains readable without turning the player into a raid
  manager?
- How much procedural generation helps replayability without weakening
  authored role checks?

## Explicit Non-Goals For The First Milestone

Persistent equipment used to be on this list; the user asked for it on 2026-12-28.

- imitation learning or reinforcement learning;
- a large procedural world;
- more than two echoes at a time;
- advanced job tiers;
- online multiplayer; and
- final art, audio, story, or balance.
