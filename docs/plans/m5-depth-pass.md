# M5 Depth Pass: Skill Trees, Hub, Equipment, Zones

Working plan, written 2026-12-28 from a voice request by the user. It is not the
source of truth for shipped rules: when a slice lands, its rules move into
`docs/game-design.md`, `docs/architecture.md` and `README.md`.

## What The User Asked For

- Skill trees with skill points, inspired by Ragnarok Online. The first two spells
  still arrive with the first levels; after that, points upgrade them and open more.
  The schema matters more than a full tree.
- Casting like Ragnarok: press the key, then click the target; right click cancels.
  Spells on or around yourself cast on the press.
- A walkable hub instead of the roster menu: choose the echoes, and equipment for
  yourself and for them. Headwear, middlewear and footwear with real effects, and
  weapon sets that change both mouse buttons. Novices all keep the same knife.
- More zones, enemies and rooms, bigger rooms, more variety between runs, rooms with
  objectives (find something among endless monsters) and secondary objectives (time).
- A cold outside review of the game against its genre's conventions.
- It should be ready to try with a controller.

They asked us to choose and test ideas rather than ask about each one. Every decision
marked **(ours)** is such a choice, open to change after a playtest.

## Decisions

**Skills**

- S1 (ours): a level gives an attribute *and*, from level 4, a skill point. Points can
  be kept. A point arrives when its level's attribute is chosen.
- S2: the job's two spells are free at levels 3 and 6 (rank 1). Points buy ranks 2 and
  3, two more spells for slots 3 and 4, and two passives per job. `SkillCatalog` is the
  tree.
- S3 (ours): an echo replays its recorded skills in order as it levels. A point its
  record never spent waits for the player, who spends it on the echo's sheet; that
  extends the record.
- S4: no healing attribute (user, earlier). Healing grows only through Mend's ranks.
- S5: heroes in an existing save keep level and choices, and get their points to spend.

**Casting**

- C1: press arms, left click casts, right click or `Esc` cancels, pressing the same key
  again cancels, another spell key switches. Around-self spells cast on the press.
- C2 (ours): a Pause setting, *Casting: Click / Quick*, keeps the earlier hold-and-release
  as Quick. Click is the default.
- C3 (ours): controller: left stick move, right stick aim, RT and LT the two attacks,
  A dodge, X / Y / B / RB spells 1 to 4, LB item, d-pad echo commands, R3 focus, Back
  character sheets, Start pause. An armed spell aims with the right stick, RT casts, LT
  cancels, exactly like the mouse buttons.

**Hub**

- H1: title, then the hub, then the run. After a death the hero wakes in the hub.
- H2: stations you walk to and use with `interact` (`E`, controller A): the Echo Stones
  (roster), the Armoury (equipment for the hero and each echo), a training dummy, and
  the Gate that starts the run.
- H3: the roster rules do not change. A fallen hero must be placed or discarded before
  the Gate opens, and a pending decision still survives closing the game.
- H4 (ours): combat works in the hub, on the dummy only, so equipment can be tried.

**Equipment**

- E1: this replaces "equipment is found, equipped, and lost within a run" and the
  non-goal "persistent equipment". Run loot (charm, consumable) stays run-only.
- E2 (ours): owning a piece unlocks it for the whole party. Pieces are sidegrades.
- E3 (ours): new pieces come from objectives, zone Trials and secondary objectives.
- E4: a weapon set names the needs it covers, so giving up the Lance gives up its
  interrupt, and the Trial panel must say so.

**Zones and rooms**

- Z1 (ours): a run crosses three zones in order, each harder: the Old Court (existing
  rooms), the Sunken Cloister, the Ember Foundry. Each has four rooms and a Trial.
- Z2 (ours): most exits have two doors. Each shows the next room's kind and reward.
- Z3: objectives: `clear`, `survive`, `find`, `destroy`, `hunt`, `defend`. Endless
  monsters press the player in every kind but `clear`.
- Z4 (ours): after the last Trial the player may go home, which places the living hero
  like a fallen one, or walk on into the endless arena.

**Enemies**

- M1: six new enemies, each asking a different question of the party, and elite
  modifiers that change how a known enemy is fought.

## Shared Names

Already in the code: `SkillCatalog`, `EquipmentCatalog`, `HeroEquipment`, `ZoneCatalog`,
save version 3, and `HeroActor.get_stat_multiplier`, `get_skill_rank`,
`get_spell_definition`. Slices use these IDs and do not rename them.

- New spells: `challenge`, `bell_breaker`, `ember_wall`, `chain_spark`, `blessing`,
  `still_air`. Passives: `iron_hide`, `battle_rhythm`, `brittle`, `quick_study`,
  `warm_light`, `swift_prayers`.
- New weapons: `shield`, `greatsword_slash`, `greatsword_whirl`, `storm_bolt`,
  `storm_burst`, `orb`, `ward`, `bell_swing`, `bell_toll`, `censer_swing`,
  `censer_smoke`.
- New enemies: `shieldbearer`, `cinderling`, `bellringer`, `chanter`, `burrower`,
  `twin_wisp`. Elite modifiers: `swift`, `armoured`, `splitting`, `warding`.
- New Trials: `drowned_choir`, `foundry_heart`.
- Objective props: `lost_clapper` (find), `hex_totem` (destroy), `old_bell` (defend).

## Slices

| Slice | Owns | Status |
| --- | --- | --- |
| 0 Foundation | domain data, save version 3, the stat pipeline | done |
| A Skills | six spells, passives, echo rules for them, the tree on the character sheet | merged, art connected |
| B Input | click casting, controller, input prompts | merged |
| C Rooms | zones, sizes, objectives, doors, bonus goals, victory | merged, rooms retuned with the real enemies, art connected |
| D Enemies | six enemies, elites, two Trials | merged, art connected |
| E Equipment | armour stats, nine weapon sets, echoes using them, needs per set | merged, art connected |
| F Hub | the hub scene, stations, Armoury screen, run flow | merged, art connected |
| V Visuals | sprites, icons, zone looks, hub look | merged and connected |
| H Hub look | a warm, furnished hub room | merged |
| R Outside review | two cold reviews, see below | |

After the merge: balance matrices for every zone, a played-through check with injected
mouse, keyboard and controller input, an independent code review, onboarding hints.

## Outside Review: What We Take

Review A played and read the game cold. Its measurements are the useful part; two of
its claims do not hold.

**Goes to a running slice**

- Dodge and spell presses made up to 0.15 s early are kept (B).
- The Trial says it is waiting for an unspent level choice (C).
- Drifters drift toward the hero; later fights mix two enemy types (C, D).
- A ranged enemy winds up only while on screen. The Hexcaller's circle gets a pattern
  of its own, not only its own colour (D).
- The title says "Play", not "Continue"; a line under it names a waiting roster decision (F).

**After the merge** (all done, except where noted)

- HUD panels stay where they are and fade when a character is under them. They jumped
  16 or 17 times in 40 seconds of arena.
- The Novice knife does 118 damage per second against 42 to 78 for job weapons, so
  taking a job weakens the main attack. Rebalance once the nine weapon sets are in,
  because it moves every matrix.
- The hub room is bare: warmer floor, a real carpet, lamps and banners, and its own art
  for the lending pedestal.
- Hit-stop, light shake with a setting, health bars on heavy enemies, a crosshair.
- Five one-time prompts, starting with the premise. Echo controls hidden without echoes.
- The echo command address stays put for a few seconds instead of returning to All.
- The arena keeps getting harder past its 16-enemy cap.

**From review B** (top-down action, reading the version before this pass)

- Its two worst findings, monsters hidden under the hero and shots that miss them there,
  were already fixed by slices A and D. So were the controller and the moving HUD.
- Taken: the Trial countdown can be paused; the job choice says how each job plays; the
  last doors say what they lead to; a charm says "take one"; the Echo Stones no longer
  claim a placed hero is waiting.
- Not taken yet: sound (first on its list as well), a first enemy that teaches the knife,
  larger text, a tether from a curse to its caster.

**For the user to decide** (kept as they are for now; issues #9, #10 and #11)

- Spells on Q and E with echo orders on 1 to 3. The user chose 1 to 4 for spells, so
  this is raised, not changed.
- Letting a fallen hero go for free. Today a discard costs an Echo Anchor, so a bad run
  with a full roster replaces a better hero. That pressure was designed in, so H3 stands
  until the user says otherwise.
- Sound. The reviewer ranks it second; the user set audio aside.

**Not taken**

- "Quit to title drops the run with no warning": it asks first.
- "Slots 3 and 4 never fill": true then, and the skill trees fill them.
- Hold-and-release as the default: the user asked for click casting. It stays as Quick.

## Merge Log

- **Projectiles hit in a fixed order.** When a shot reached two bodies in the same
  physics frame, the engine's report order chose the victim, and that order depended on
  what had run earlier in the process. `ShotContact` now picks the first body along the
  flight, then spawn order. The 38 Trial rows are the same with 4 and 5 shards; before,
  Vanguard + Arcanist on the Gallery was not.
- **Called, split and revived enemies stay inside the walls.** A wisp revived by a partner
  at the wall appeared behind it, out of reach, and the room could never clear. Found
  by a Trial row that timed out with a healthy hero.
- **The second zone killed almost everyone** once real enemies replaced the stand-ins it
  had been tuned with. Its first rooms now teach one or two new enemies each.
- **A revived or split enemy got the zone's extra health twice**, because its parent had
  already been scaled.
- **The knife was lowered instead of raising nine weapon sets**: ×0.6, so taking a job is
  now an upgrade. Sword, Bell Swing and Sling moved a little.
- **Rewards could be paid twice for linked wisps**; the pair now shares one reward.
- **The code review found six bugs, all fixed with tests**: Blessing cast in water slowed
  a hero for good; only the first Trial of a run counted; a Trial's save missed its
  zone's reward; chasers remembered earlier runs; fading monsters could still pay XP; and
  Trial coverage ignored a weapon set changed in the hub. The rule behind the first one:
  a temporary effect is a factor that is read, never a stat that is changed and put back.
- **Playing the loop with a controller found what suites could not**: the fallen hero's
  figure stole the button press meant for the Echo Stones, a tip covered the third job,
  and prompts stayed over open screens. `pad_loop.tscn` now plays that route.
