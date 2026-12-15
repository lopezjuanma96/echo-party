# M4 Dungeon Slice Plan, Part 2: Run Loot

Working design for the second M4 item, "run-only equipment, consumables, and
loot tables". It follows [Part 1](m4-dungeon-slice.md) and lives in its own file
to keep both readable. It is not the source of truth for shipped rules: when a
slice lands, its decisions move into `docs/game-design.md`,
`docs/architecture.md`, `README.md`, and `docs/roadmap.md` in the same change.

Out of scope: the multi-role boss, onboarding, and the run summary (hooks in
section G).

## A. Shape Of The Feature

The active hero has two run slots, both empty at the start of every run:

- **Charm** (equipment): a passive that gives a weak version of a party role.
- **Item** (consumable): one single-use effect, on a new key.

Clearing a combat room leaves pickups on the floor. The player may take one, or
walk out and leave them.

| Cleared room | Offer (take at most one) |
| --- | --- |
| 1, Gate Yard | two charms |
| 2, either room | one consumable |
| 3, either room | the third charm, or the other consumable |
| Trial Hall, open arena | nothing new (the Trial keeps its Anchor and unlocks) |

Room 1 is cleared after the job choice, so the first charm is picked knowing the
job. Room 3 is the last pick before the Trial, so it can answer a missing need.

## B. Items

All numbers are starting values in the `.tres` files, to be tuned in slice 4.

| Stable ID | Name | Kind | Effect | Who wants it |
| --- | --- | --- | --- | --- |
| `clapper_charm` | Clapper Charm | charm | A basic hit on a casting enemy interrupts it, then the charm recharges for 8 s. Not spent by a weapon that already interrupts. | Mender, Arcanist, Novice. Useless with the Lance. |
| `salve_knot` | Salve Knot | charm | A basic hit heals the most wounded living echo within 240 px by 6, at most every 2 s. Never heals the hero. | A damage hero in a party with no Mender. Useless solo. |
| `splinter_bead` | Splinter Bead | charm | Once per attack, the nearest enemy hit also deals 50% of that hit to other enemies within 72 px. No effect on weapons that already splash. | Mender, or an Arcanist who stays on the Wand. |
| `rally_flask` | Rally Flask | consumable | Restores 40% of max health to the hero and to each living echo within 240 px. | Any party, mostly inside a Trial. |
| `hush_powder` | Hush Powder | consumable | Interrupts every casting enemy within 320 px. | A party with no interrupt, or a second Hexcaller. |

Why these: each one is a smaller copy of a job's contribution. The Clapper
covers about every other cast of one Hexcaller (its cycle is 4 s), where a Lance
covers all of them. The Salve Knot gives about 3 HP per second, where Mend gives
about 10. No item raises health or damage, and no item adds, removes, or changes
a weapon or ability.

## C. Decisions

All are provisional until the user confirms them.

- **Decision L1 (provisional): two slots, one charm and one consumable; no
  weapons drop.** Loadouts stay job-exclusive and echo weapon choice is
  untouched. Alternative: weapon variants that replace a slot of the loadout.
- **Decision L2 (provisional): loot appears on room clear, one pick per combat
  room, as in section A.** Rewards follow play without random drop noise.
  Alternative: enemy drops, or chests placed in rooms.
- **Decision L3 (provisional): stand on a pickup for 0.75 s to take it; taking
  into a full slot destroys the old item.** No inventory screen and no interact
  key, and walking past cannot swap by accident. Alternative: an interact key.
- **Decision L4 (provisional): a consumable is used with a new `use_item`
  action, default `F`.** When to spend it is the decision it offers.
  Alternative: it triggers by itself at low health.
- **Decision L5 (provisional): loot belongs to the active hero only and is never
  written to a `HeroRecord`.** Echo builds stay exactly as authored.
  Alternative: the hero may hand a charm to an echo for the run.
- **Decision L6 (provisional): items never count as covering a Trial need and
  never change the job-choice star.** The roster stays the answer to a Trial.
  The panel only says that the charm helps. Alternative: count it as covered.
- **Decision L7 (provisional): the Echo Anchor stays the Trial clear award and
  is in no loot table.** Roster pressure should not hinge on a roll.
  Alternative: add a rare Anchor to the room 3 offer, still capped at one.
- **Decision L8 (provisional): each run shuffles the charm and consumable pools
  once from the run seed; offers follow that order.** Offers never depend on
  what was picked and never repeat the held charm. Alternative: a weighted roll
  per room.
- **Decision L9 (provisional): no save change.** Loot ends with the run.
  Alternative: none worth a migration.
- **Decision L10 (provisional): the Clapper Charm ships first.** It is the
  clearest role change for one rule and matters in room 3 and in both Trials.
  Alternative: the Rally Flask, which is simpler but is only more health.

## D. Design

### Data

- `src/loot/item_definition.gd` (`class_name ItemDefinition extends Resource`):
  `id`, `display_name`, `kind` (`CHARM` or `CONSUMABLE`), `summary` (one line),
  `assists_need` (`&""` or a Trial need), `cooldown`, `radius`, `amount`,
  `fraction`. One `.tres` per item in `src/loot/items/`.
- `src/loot/item_catalog.gd`: preloads by stable ID, like `WeaponCatalog`.
- `src/loot/loot_table.gd`: the ordered pools, the per-tier offer shape, the two
  pickup positions, and `offer(run_seed, tier) -> Array[StringName]`.
- `src/domain/run_loadout.gd` (`RunLoadout`): `charm_id` and `item_id`, with
  `take(id)`, `spend_item()`, and `clear()`. Pure and testable without a scene.

Item IDs are stable content IDs, like weapon IDs.

### Rolls

`offer` creates its own `RandomNumberGenerator` seeded
`run_seed + LOOT_SEED_STRIDE` (15485863), shuffles the charm pool and then the
consumable pool with `randi_range` (never `Array.shuffle`, which uses the global
generator), and reads the tier's slots from that order. It consumes nothing from
the room, enemy, or Trial streams. The same hero number therefore gives the same
offers, including after a mid-run relaunch. Adding an item to a pool changes
what a given seed offers, which is acceptable.

A later unlock would pass the persisted unlock IDs into `offer` to filter the
pools. No unlock is added now, and no item is ever granted at run start.

### Pickups

`src/loot/loot_pickup.gd` (`Node2D`, group `loot`), one per offered item,
created by `Main` when `room_cleared` fires for a combat room and no defeat
transition is pending.

- Positions: (520, -200) and (520, 200), off the line from the entry to the
  door. Test invariant: at least 80 px from every pillar and from the exit in
  every combat room.
- The take meter fills while the living hero is within 36 px and resets on
  leaving. It is distance-based (no physics body) and freezes while paused.
- A pickup that appears under the hero arms only after the hero steps off.
- Taking one frees every pickup of that offer.
- All pickups are freed at once on room change, death, new run, and scenario
  setup. The door opens whether or not anything was taken.

### Effects

Effects live in `HeroActor` combat logic, and only the active hero is ever given
an item. Echoes therefore run the same code with an empty charm.

- Both basic attack paths report a direct hit to the attacker. Melee already
  runs in `HeroActor`; `bolt.gd` gains an optional attacker reference, checked
  with `is_instance_valid`. The hook decides the `interrupts` flag before
  `take_damage` and applies on-hit effects after it. Splash hits do not trigger
  charms, and enemies in spawn grace do not spend them.
- Charm cooldowns tick in `tick_combat` and carry across rooms like weapon
  cooldowns. They reset with a new run.
- Healing from a charm or flask goes through `heal()` and adds to the hero's
  `total_healing_done`, so the Trial report counts it.
- A consumable that would do nothing (nobody wounded, nobody casting in range)
  is not spent and says so, as Mend does. Hush Powder deals 1 damage with
  `interrupts`, so enemy code does not change.
- Targets are chosen by lowest health fraction, then node name. No effect uses
  randomness, so a fixed input sequence replays the same way.

### Echoes

Echoes get no loot, pick up nothing, and record nothing. No item changes a
weapon or a build, so there is no case of an echo needing a dropped weapon.
When the hero dies, both slots are emptied; the captured `HeroRecord` is the
same as without loot. Replay is unaffected: an echo still derives everything
from its ordered choices. Items can only change what happens in the current
fight (health and enemy casts), which the player's own actions already do.

### Persistence

No schema change and no migration. `RunLoadout` is run state, like XP or
cooldowns, and `SaveDocument` does not see it. `pending` keeps
`{candidate, anchors}` because the Anchor's source and rules are unchanged (L7).
Closing mid-run abandons the loot with the run.

## E. What The UI Must Show

For the visual designer. This says what and where; art, layout, and style are
theirs. Gameplay slices ship plain placeholders (a drawn shape and text on the
pickup, one plain HUD label created from `main.gd`) that can be replaced without
touching rules. `_mcp_state()["loot"]` exposes everything below.

| Where | What |
| --- | --- |
| On each pickup, before it is taken | Name, kind (charm or item), one-line effect, take progress, and `Replaces <name>` when the slot is full. Kind must not rely on colour. |
| Pickup in the world | Readable as loot, never as an enemy or a telegraph: no red or orange damage cue and no white ring. |
| Run line | That loot is on the floor, next to `Exit east ▶`, because pickups can be off-screen. |
| Active hero HUD, near weapons and ability | Charm name with ready or recharge time; held item name with its key; both empty states. |
| At the hero or target | That the charm fired (Clapper, Salve, Splinter) and that a consumable was used or refused. |
| Trial panel | For an uncovered need the charm assists: still marked missing, plus the charm's name (for example `✗ INTERRUPT`, `Missing · Clapper helps`). |
| Controls guide and pause menu guide | `F` uses the held item. |

Not needed: an inventory screen, echo item slots, or anything on the roster
screen.

## F. Balance And Testing

### Harness

- `tests/court_matrix.gd -- --charm=<id>` equips the hero in every Trial
  scenario. This is the sharpest measure: it starts both Trials at level 5 and
  compares directly with the intended-outcome tables.
- `tests/run_matrix.gd -- --loot=none|seeded|<id>`. `none` is the default and
  must reproduce today's table. `seeded` walks to the first offered pickup of
  each room and takes it, so the real path runs. `<id>` grants that item when
  room 1 clears, to compare one item across every party and seed.
- New run matrix columns: Trial casts landed and broken, healing done, and item
  uses.
- Bot rules: with a ready Clapper it prefers a casting enemy (the echo policy
  does that only for interrupting weapons); it uses Hush Powder 0.3 s into a
  cast in range and the Rally Flask when anyone is at 40% health or less.

Guardrail, reported rather than failed automatically: no single item turns a
Trial row from failed into cleared with more than half health left. Solo heroes
already clear some Trials with an evading bot, so compare against the same row
without loot, not against zero. Combat rooms end at full health in the current
matrix, so expect little signal there.

### Headless tests (`tests/test_loot.gd`)

- Offers: same seed and tier give the same IDs even with the global generator
  seeded differently; room 1 and room 3 charms never overlap; every ID resolves.
- Pickups: dwell, reset on leaving, frozen while paused, spawned-under-hero
  arming, taking one frees the offer, replacement, cleanup on room change and
  death, door unaffected.
- Effects: each rule in section B, including the cases that must not trigger.
- Boundaries: echoes never hold an item; the captured record and the saved
  document are identical with and without loot; a new run starts empty.

## G. Hooks For Later M4 Items

- **Boss:** a new tier adds its own offer shape in `LootTable`.
- **Run summary:** `RunLoadout` holds what the hero carried at death.

No fields or stubs are added for either.

## H. Slices

Every slice also runs `godot --headless --path . --quit-after 600`,
`git diff --check`, and all `tests/test_*.gd`. Slices do not touch `src/ui/`,
`assets/`, `tools/art/`, or actor sprites.

### Slice 1: one charm drops and matters

**Goal:** clearing Gate Yard leaves a Clapper Charm; taking it lets any hero
break a cast with one hit.

**Files:** new `src/loot/item_definition.gd`, `item_catalog.gd`,
`loot_table.gd`, `loot_pickup.gd`, `items/clapper_charm.tres`,
`src/domain/run_loadout.gd`, `tests/test_loot.gd`,
`tests/scenarios/room_gate_yard_loot.tscn`; edit
`src/actor/hero_actor.gd` (combat logic only), `src/combat/bolt.gd`,
`src/main/main.gd`, `tests/scenarios/scenario_launcher.gd` (a `charm_id`
export); docs.

**Acceptance:**

- One pickup appears when Gate Yard clears, and not in any other room.
- It is taken only after 0.75 s of standing on it; leaving through the door
  without it works as today.
- With it, one Sling hit breaks a Hexcaller cast, the next cast within 8 s is
  unaffected, and a hit on a non-casting enemy does not spend it.
- Death empties the slot; the echo of that hero has no charm.
- `court_matrix.gd` and `run_matrix.gd` without loot flags are unchanged.

**Headless tests:** the pickup, Clapper, and boundary cases from section F,
with melee and projectile paths.

**Playtest:**

- In `room_gate_yard_loot`, does the tester find the pickup, read what it does,
  and take it without instruction?
- Walking from the last kill to the door, is anything ever taken by accident?
  Expected: no.
- In a room 3 fight with the charm, can the tester tell that the charm, not
  their damage, broke the cast?

### Slice 2: three charms and a choice

**Goal:** add `salve_knot` and `splinter_bead`, the seeded two-charm offer in
room 1, the third charm in room 3, and the Trial panel assist text.

**Files:** new `items/salve_knot.tres`, `items/splinter_bead.tres`,
`tests/scenarios/room_loot_offer.tscn`; edit `src/loot/loot_table.gd`,
`item_catalog.gd`, `src/actor/hero_actor.gd`, `src/main/main.gd`,
`tests/test_loot.gd`, `scenario_launcher.gd`; docs.

**Acceptance:**

- Room 1 offers two different charms and taking one removes both; room 3 offers
  the third, and taking it replaces the held one.
- Salve Knot heals only echoes and only on a hit; Splinter Bead fires once per
  attack and never adds to Staff splash.
- Chips and job stars are the same as without loot, apart from the assist text.

**Headless tests:** offers and effects from section F; panel text for an
assisted, a covered, and an unaffected need.

**Playtest:**

- Offered two charms, does the tester pick for a reason tied to the party or
  the coming Trial? Ask them to say it.
- With an echo and the Salve Knot, is the healing noticed?
- Does anyone ever want to keep the first charm over the third? Expected:
  sometimes. If never, one charm is too strong or too weak.

### Slice 3: consumables

**Goal:** the item slot, `use_item` on `F`, both consumables, and the room 2 and
room 3 offers.

**Files:** new `items/rally_flask.tres`, `items/hush_powder.tres`,
`tests/scenarios/room_trial_hall_items.tscn`; edit `src/loot/loot_table.gd`,
`item_catalog.gd`, `src/actor/hero_actor.gd`, `src/player/player.gd` (input and
suppression only), `src/main/main.gd` (binding), `tests/test_loot.gd`,
`scenario_launcher.gd`; `README.md`, `docs/game-design.md` (controls). The
controls guide in `src/ui/` goes to the visual designer.

**Acceptance:**

- `F` spends the held item only when it has an effect; it does nothing while
  paused or while combat input is suppressed after a modal.
- The item carries through rooms into the Trial and the arena until used.
- Room 3 offers a charm and a consumable, and only one can be taken.

**Headless tests:** use, refusal, range limits, healing totals, replacement, and
reset on death.

**Playtest:**

- Does the tester use the item during the Trial, or die or finish still holding
  it?
- Is the room 3 charm-or-item choice a real hesitation?
- Is `F` comfortable while moving and aiming?

### Slice 4: measure and tune

**Goal:** the harness flags from section F and tuned item values.

**Files:** `tests/court_matrix.gd`, `tests/run_matrix.gd`, `src/loot/items/*.tres`,
`docs/game-design.md` (results), `docs/roadmap.md`.

**Acceptance:**

- `--loot=none` output matches the table recorded in `docs/game-design.md`.
- Per-item results for both Trials are recorded, with every guardrail breach
  listed and either tuned away or written down as accepted.
- A human run of two consecutive heroes shows different loot choices.

**Headless tests:** the two matrices run to completion with each flag.

**Playtest:**

- Does any item feel mandatory, or always skipped?
- With a charm that assists a need, does the tester still want the roster hero
  who covers it? Expected: yes.

## I. Risks

- **The Clapper may feel weak.** 60 damage during a cast already breaks it, so
  any hero interrupts with about three hits. The charm turns that into one hit.
  If slice 1 playtests cannot feel the difference, reconsider L10 or the charm's
  rule before adding more charms.
- **Items eroding roles.** The Clapper and Flask make solo Trial clears easier,
  and solo clears are already an open balance question. The levers are the
  `.tres` cooldown and fraction; L10 can be revisited.
- **Weak signal.** Rooms end at full health for the bot, so Salve Knot and Rally
  Flask only show in Trials. Human play must judge them.
- **Small pool.** With three charms, players see everything in one or two runs.
  That is enough to test the choice, not to keep it fresh.
- **Fixed first run.** Hero 1 always gets the same offers. This helps testing
  and onboarding but looks non-random.
- **Missed pickups.** Loot can be off-screen at the last kill. The run line must
  say it is there.
- **Shared files.** `main.gd`, `hero_actor.gd`, and the HUD are also the visual
  designer's ground. Keep edits grouped and merge one slice at a time.
- **Controller.** `use_item` has no gamepad binding, like other combat actions
  today.

## Deviations

### Slice 1

- The charm's fire cue is a floating `Clapper Charm!` under the target (section
  E allows the hero or the target).
- The weapon panel shows only the charm line. The item line and its key arrive
  with consumables in slice 3, so no empty slot advertises a missing feature.
- The charm line makes the weapon panel taller, so the Trial report moved down
  12 px (`HUD/TrialReport` in `main.tscn`).
- `src/player/player.gd` is unchanged; `_mcp_state()["loot"]` comes from `Main`.
- Not stated by the plan: the Clapper is spent even when the hit's damage would
  have broken or killed the caster anyway, and if one swing reaches two casting
  enemies, the first in spawn order takes it.

### Slice 2

- Items gained a `short_name` for the chip text (`Clapper helps`).
- Pickup panels open toward the room's centre line. Above its marker, the upper
  panel was hidden under the HUD when seen from the middle of the room.
- One callout shows at a time, so Splinter Bead does not stack its name on
  every swing.
- Not stated by the plan: Splinter damage does not interrupt, even from the
  Lance. It also reaches enemies the same swing already hit. "Salve helps"
  shows for a solo hero too, although the knot heals only echoes.
- With the planned seed stride, heroes 1 and 2 are both offered Clapper and
  Splinter in room 1 and Salve Knot in room 3 (heroes 3 and 4 the same charms).
  Offers are even over many heroes. Slice 4 expects two consecutive heroes to
  see different choices; that needs another stride or wording.

### Slice 3

- `use_item` also has a gamepad button, the left shoulder (`JOY_BUTTON` 9),
  which no project or built-in action uses (`Y` is Godot's `ui_select`). This
  replaces the controller note in section I. Both events are in `project.godot`,
  so `main.gd`'s default binding table is unchanged.
- The Controls guide row (`F / LB`) shipped here instead of waiting for the
  visual designer. The page now exactly fills its height.
- The item line made the weapon panel taller again, so the Trial report moved
  down another 20 px.
- Consumables have no `assists_need`: the Trial panel names charms only.
- Consumables are shuffled after the charms, so charm offers are as in slice 2.
  Heroes 1 and 2 are offered different consumables first (Rally, then Hush).
- Not stated by the plan: an empty slot ignores the key, the key does nothing
  during a dodge roll (like Mend), an item callout replaces a charm callout, and
  Hush Powder's 1 damage can finish off a caster.

### Slice 4

- Offers no longer shuffle (the Rolls section and L8). Each pool is rotated by
  the run seed, with no random stream at all. Any shuffle, whatever its seed,
  offers consecutive heroes the same room 1 pair about one time in three. Heroes
  1 and 2 now differ (Clapper and Salve, then Splinter and Clapper). The price
  is a visible six-hero cycle.
- "Salve helps" is hidden while the party has no living echo.
- `court_matrix.gd` also takes `--item=<id>`, so consumables are measured from
  the start of a Trial, and both flags add a `loot` column.
- `--loot=<id>` grants the item when room 1 clears, so the bot can spend a
  consumable in rooms 2 and 3. The `item used` column says where.
- The new run matrix columns appear only with loot, so that `--loot=none` stays
  as before. A row stuck in a cleared room for 30 s now fails.
- No item number changed. The [results](../game-design.md#loot-results) have no
  guardrail breach and no item without an effect in any row.
