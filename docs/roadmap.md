# Roadmap

Milestones are ordered by risk, not by the amount of visible content.

## M0: Foundation

- Establish project conventions and a data-driven hero/build model.
- Add deterministic simulation support through seeded randomness.
- Set up automated tests for build replay and save/load behavior.
- Select a CC0 placeholder art set and document its license.

Exit condition: the project runs locally and serialized build histories can be
round-tripped without involving a scene.

## M1: Combat Proof

- Add one arena and keyboard/controller movement.
- Implement one enemy family with a readable attack.
- Implement health, damage, experience, and level-up choices.
- Add novice advancement into Vanguard or Arcanist.
- Implement one tactical AI echo.
- Record the active hero on death and restart beside that echo.
- Add basic combat and level-up UI.

Exit condition: a player can complete two consecutive runs and experience the
second run differently because the first hero returned as an echo.

## M2: Party Dependency

- Add enemies that test protection, interruption, area damage, and range.
- Add simple party commands: focus target, regroup, and stance.
- Add a third complementary job.
- Add the first encounter that strongly rewards a specific job combination.
- Improve feedback for echo intent and ability cooldowns.

Exit condition: testers deliberately build a hero for a future party need.

Status: every item above is implemented (variant enemies, party commands,
Mender, the Bell Court Trial, and echo intent/cooldown feedback). A deterministic
bot-proxy tuning pass is recorded in the M2 plan. The exit condition and final
balance still need human playtest evidence.

## M3: Roster Roguelite

- Implement replacement decisions after death.
- Add party-slot progression with a conservative initial cap.
- Add memorial storage and swapping.
- Add run-only roster preservation items.
- Extend echo histories when they surpass their recorded level.
- Version save data and handle migrations.

Exit condition: roster decisions create meaningful tradeoffs across several
runs without an obvious dominant strategy.

Status: all six systems above are implemented. The runtime supports two
slot-addressed echoes, roster resolution and memorial swapping, and player-
authored history extension. Persistent saves carry the roster, hero counter,
unlocks, clear counts, and pending resolutions. The first Trial clear unlocks
party slot 2, the third total clear unlocks memorial slot 2, and each clear
awards one run-only Echo Anchor (maximum one held). Bell Court and Slinger
Gallery now alternate by persisted hero number, with per-Trial clear counts and
next-Trial roster advice. The four-mode tuning matrix is recorded in the M3
plan. The Gallery caps its groups at six enemies, and its kiters use stat
overrides local to the Gallery. In the bot matrix every pure-melee party fails
it and every party with an Arcanist clears it; parties with a Mender also clear,
through the Sling. Human playtests must still show that roster swapping,
readability, and the lack of a dominant strategy hold up, so M3's exit
condition is not yet established.

## M4: Dungeon Slice

- Add a small sequence of authored or assembled rooms.
- Add run-only equipment, consumables, and loot tables.
- Add a boss requiring multiple roles.
- Add one coherent visual and audio pass.
- Add onboarding and a complete run summary.

Exit condition: a new player can understand, play, fail, inherit a hero, and
recognize why the next party is more capable.

Status (2026-12-15): run loot is done: the combat rooms offer three charms
and two consumables, used with `F`, and both matrices measure them
([results](game-design.md#loot-results)). See the
[loot plan](plans/m4-run-loot.md); the items still need human playtests. The room sequence is implemented: four tiers, two rooms in
each of the middle two, pillars, and a whole-run harness whose
[results](game-design.md#run-matrix) reach the Trial with every job; see the
[slice plan](plans/m4-dungeon-slice.md). Human playtests of the rooms are still
open. Two balance questions come from the bot: solo heroes can clear Trials,
and it reaches the Trial much faster than the 2–5 minutes the plan aimed at.

Pacing (2026-12-15): a human playtest found levels too cheap (an open-arena
party went from level 20 to 45 and could not die), echoes taking the early
fights, and the forced level-up screen. The [pacing plan](plans/m4-progression-pacing.md)
answers them; its first slice (a rising XP curve with a fade, echoes earning
half the XP, and a save migration), the deferred level-up indicator and `C` / `RB`
hotkey, and a crowd that grows in the open arena are in. Human playtests of the
new pace are still open.

Playtest (2026-12-28): a narrated 12-minute session with all three jobs set the
current work, listed with timestamps in the
[follow-up plan](plans/m4-playtest-2026-12-28.md). The main findings: echoes died
in telegraphed attacks they never tried to leave, the HUD showed debugging detail
all the time, the roster screen had no way out, and there were no spells or
defence to build around. Answers in this pass: echo tactics and strategies,
two-button attacks with four spell slots, Vanguard armour, field drops, a compact
HUD, undo on the character sheets, and reinforcements in the early rooms. All
their numbers are provisional until the next human playtest.

Order: the visual pass, including the title and pause menus, starts first and
runs alongside the room sequence. It replaces the placeholder shapes early so
human playtests start from a game worth playing. It runs on its own branch
and pauses when its model is out of credits, while gameplay slices continue.

Still open from M4: the boss ([plan](plans/m4-boss.md), whose decisions B1, B2, B5 and
B11 need a new look now that echoes evade) and audio
([proposal](plans/m4-audio-direction.md)). The user set both aside.

## M5: Depth

Skill trees, click casting and a controller, a walkable hub, equipment and weapon
sets, three zones with goals and new enemies. Requested by the user on 2026-12-28; see
the [plan](plans/m5-depth-pass.md) for the decisions and what an outside review changed.

Exit condition: two runs with the same job feel different because of the doors, skills
and equipment chosen, and a player can say why their party won or lost.

Status (2026-12-29): implemented, with bot results in
[Game Design](game-design.md#run-matrix). After a first look the user kept every
decision for now, and finds the game much easier with the new spells.

### After the playtest of 2026-12-30

All of it is in [#19](https://github.com/lopezjuanma96/echo-party/issues/19), split into
issues. In order:

1. Fixes: Armoury tabs (#20), the training dummy (#21), equipment drawn on the hero (#22),
   camera distance (#23).
2. The Armoury as an equipment window with a figure (#24).
3. More attributes (#25) with the class at level 5 (#26), in one go, because both reset the
   old echoes.
4. Difficulty ([#8](https://github.com/lopezjuanma96/echo-party/issues/8)), after 1 and 3,
   since both change every number.
5. Design, then build in small steps: the [class tree](design/class-tree.md) (#27) and
   [occupations](design/occupations.md) (#28). Skins per class (#29) come after.
6. Sound ([#11](https://github.com/lopezjuanma96/echo-party/issues/11)), then the boss.
7. Open decisions: spell keys ([#9](https://github.com/lopezjuanma96/echo-party/issues/9))
   and discarding a fallen hero for free
   ([#10](https://github.com/lopezjuanma96/echo-party/issues/10)).

## Later Exploration

- advanced and branching jobs;
- region and encounter generation;
- unlockable additions to loot pools;
- larger parties and formation tools;
- long-term collection goals;
- control remapping and accessibility options; and
- behavior learned from play traces, only if it offers clear value over
  inspectable tactical policies.
