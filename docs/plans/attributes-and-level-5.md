# Attributes And The Class At Level 5

Plan for [#25](https://github.com/lopezjuanma96/echo-party/issues/25) and
[#26](https://github.com/lopezjuanma96/echo-party/issues/26), researched on 2026-12-30.
All numbers are provisional until played.

## Decisions on top of the proposal

These come from the review and win over the text below.

1. **Four attributes:** Might, Intellect, Vitality, Quickness, with the numbers below.
2. **No blind picks.** Three attributes are chosen before the class. Every attribute card
   names the classes that use it, and each class card says how many of the picks made so far
   it uses. After the class, an attribute it has no use for is marked "Not used by a Vanguard".
3. **Class at level 5**, skill points from level 5, spells and pedestal at 5, 7, 9 and 11.
4. **Level change and save migration land in one commit.** Otherwise an old record makes the
   whole save unreadable and costs the player equipment and zones.
5. **Balance comes after,** with [#8](https://github.com/lopezjuanma96/echo-party/issues/8) and
   the new camera. This plan aims for no more total power than before, not for the final balance.

## The proposal

**Proposal:** four attributes (Might, Intellect, Vitality, Quickness), class at level 5, and an XP curve that matches today's from level 8 onward.

**How to read the labels**
- **Code** means I read it in the repo. I also ran a small XP tally on a scratchpad copy. I did not run the suites or the run matrix, and I did not edit the repo.
- **Online** means I read it on the web. Some items come only from search summaries and are marked "(summary)".
- **Guess** means my own judgement or arithmetic that is not playtested.

## 1. What the code does now (code)

- `attack = 25 + 5×Might` and `health = 100 + 20×Vitality`. All spell damage is attack × a multiplier. Healing is flat: Mend 60, Sanctuary 8/s, Toll 16.
- **Depends on `ADVANCEMENT_LEVEL`:**
  - `hero_progression.gd`: both `apply_*_choice` functions and `from_dict`
  - `echo.gd`: `get_pending_extension_levels`
  - `main.gd`: `_apply_pending_choice` and `_build_scenario_progression`
  - `character_sheet.gd`
  - tests `run_matrix`, `armour`, `equipment`, `extension`, `foundation`, `skills`, `roster`, `save`, `echo_skill_spells`
- **Level 3, 4 and 6 rules:**
  - `FIRST_SKILL_POINT_LEVEL = 4`, `FLAT_LEVELS = 4`
  - `JobCatalog.SPELL_UNLOCK_LEVELS = [3,6,9,12]`
  - `SkillCatalog` `innate_level` 3 and 6
  - `HubRules.LEND_LEVELS = [3,6,9,12]`
  - Trials trigger at 5, 8 and 11
  - `run_matrix` has `ECHO_RECORD_LEVEL = 5` and `PROBE_COURT_LEVELS`
- **Attribute IDs:** `HeroProgression`, `character_sheet.gd` (`BONUSES`, icons), `court_icon.gd`, the scenario builder in `main.gd`, many tests.
- **XP:**
  - Each room has an `"xp"` key in `rooms_old_court.gd`, `rooms_cloister.gd` and `rooms_foundry.gd`. Zone totals are 510, 460 and 580.
  - Trials pay per enemy: Bell Court 300, Gallery 580, Choir 950, Foundry Heart 760, plus extras for a large party.
  - Echoes earn half. An Echo XP reward gives 120.
- **Side finding:** Warm Light spills a share of the whole Mend amount (`_heal`), not of the surplus as `skills.md` says.

## 2. Other games

| Game | Attributes and what they do | Two effects | Traps or removals |
|---|---|---|---|
| [Ragnarok](https://irowiki.org/wiki/Stats) | 6: STR, AGI, VIT, INT, DEX, LUK | Most. VIT gives HP and defence; DEX affects cast time and attack speed | Rising point costs punish spreading (guess) |
| [WoW](https://warcraft.wiki.gg/wiki/Attributes) | 4 primary: Strength, Agility, Intellect, Stamina | Agility: attack power and some dodge | [Spirit removed](https://warcraft.wiki.gg/wiki/Spirit). [Hit and Expertise retired](https://worldofwarcraft.blizzard.com/en-us/news/14322443/dev-watercooler-stat-updates-for-warlords-of-draenor) as not "very interesting gameplay" |
| [Lineage 2](https://l2elo.com/en/database/character-stats) | 6: STR, DEX, CON, INT, WIT, MEN; LUC and CHA added 2016 | Nearly all. INT is magic damage, WIT is cast speed | None found |
| [MapleStory](https://gist.github.com/pearagit/8491085b823d05db1dd859dc6e2ef5e9) | STR, DEX, INT, LUK, plus HP/MP points | INT also raises MP gained per level | "HP washing": a hidden, paid INT detour. [Classic World dropped it](https://meowdb.com/msclassic/es/guides/hp-mp-gain-explained) (summary) |
| FFXIV | STR, DEX, VIT, INT, MND | Little | [Accuracy, Parry and Piety left the main stats](https://www.gameskinny.com/culture/ffxiv-changes-to-jobs-in-the-stormblood-expansion/) (summary). Free points were later removed (memory, unconfirmed) |
| Diablo II to IV | II: 4. [IV](https://www.icy-veins.com/d4/guides/sorcerer-leveling-guide/): Str, Int, Will, Dex | IV: each does two or three things | II's [Energy is a dump stat](https://breezewiki.discard.no/diablo/wiki/Energy) (summary). III [assigns attributes automatically](https://en.wikipedia.org/wiki/Diablo_III) and [dropped three](https://www.pcgamer.com/diablo-3-gets-major-changes-no-one-will-remember-if-the-game-is-late-only-if-its-great); manual choice was called largely irrelevant (summary) |
| [Halls of Torment](https://celxiusgaming.com/halls-of-torment/stats/) | Many flat stats, offered as random traits | Some | Block and Defense are easy to confuse |
| [Ravenswatch](https://ravenswatch.wiki.gg/wiki/Damage) | Damage (+1% all damage per point), Vitality and others | Not established | Public detail was thin |

**Lessons (guess):** use one damage stat per school. Avoid dump stats, hidden payoffs, thresholds and healer-only stats.

## 3. Attributes (guess)

| ID | Card line | Formula |
|---|---|---|
| `might` | +4 weapon and strike damage | Might power = 25 + 4M |
| `intellect` | +4 magic damage, spell effects +5% | Magic power = 25 + 4I; F(I) = 0.8 + 0.05I |
| `vitality` | +20 HP, Guard and Challenge +5% | HP = 100 + 20V; F(V) |
| `quickness` | Attacks and spells 10% faster | cooldown = base ÷ (1 + 0.1Q) |

F is 1.0 at 4 points, which reproduces today's durations. Quickness stacks multiplicatively with passives and gear.

**Fairness:** Might serves Vanguard and Mender, Intellect serves Arcanist and Mender, Vitality and Quickness serve all three.

| Weapon or spell | Attribute |
|---|---|
| Sword, Lance, Shield, Greatsword, Whirl, Mace, Sling, Bell Swing, Censer | Might |
| Wand, Staff, Storm Bolt, Storm Burst, Orb | Intellect |
| Knife | Higher of Might and Intellect |
| Toll | Might for damage, Intellect for healing |
| Ward, Smoke | None (Quickness shortens cooldown) |
| Shield Bash, Bell Breaker | Might |
| Meteor, Chain Spark, Ember Wall | Intellect damage |
| Mend, Sanctuary, Blessing | Intellect: amount × F(I) |
| Frost Ring, Still Air | Intellect: duration × F(I) |
| Guard, Challenge | Vitality: duration × F(V) |

Intellect therefore raises 8 of the 12 spells. Lower the healing bases: Mend 50/60/70 by rank (now 60/72/85), Sanctuary 7/s, Toll 14.

**Rejected as a fifth:** Agility (more kiting makes the game easier), Luck or crit (randomness), Will (duration only, too weak to feel).

### Today against proposed

Both systems give 3, 6 and 9 attribute picks at levels 5, 8 and 11. "Damage" means Might or Intellect.

**Attack DPS as a multiple of level 1, with max HP**

| Build | L5 | L8 | L11 |
|---|---|---|---|
| Today, all Might | 1.60× / 100 | 2.20× / 100 | 2.80× / 100 |
| New, all damage | 1.48× / 100 | 1.96× / 100 | 2.44× / 100 |
| New, best (2:1 damage to Quickness) | 1.45× / 100 | 1.97× / 100 | 2.55× / 100 |
| Today, half Might, half Vitality | 1.40× / 120 | 1.60× / 160 | 2.00× / 180 |
| New, half damage, half Vitality | 1.32× / 120 | 1.48× / 160 | 1.80× / 180 |
| New, damage, Vitality and Quickness evenly | 1.28× / 120 | 1.58× / 140 | 1.92× / 160 |
| All Vitality, both | 1.00× / 160 | 1.00× / 220 | 1.00× / 280 |

For scale, level-1 DPS is Sword 68, Wand 66, Mace 50. Vanguard effective HP is HP ÷ 0.8, as now.

**Spell values at L5 / L8 / L11**

| Value | Today, all Might | New, all Might or Int | New, even three-way |
|---|---|---|---|
| Meteor hit | locked / 138 / 175 | locked / 123 / 153 | locked / 83 / 93 |
| Shield Bash hit | locked / 83 / 105 | locked / 74 / 92 | locked / 50 / 56 |
| Mend per cast | 60 / 60 / 60 | 48 / 55 / 63 | 43 / 45 / 48 |
| Mend HP per second | 10 / 10 / 10 | 7.9 / 9.2 / 10.4 | 7.8 / 9.0 / 10.3 |

One exception to "no power rise": a Mender at Intellect 6, Quickness 3 heals 11.9/s at level 11 (+19%), but with 100 HP.

## 4. Class at level 5

**XP per level:** 40, 45, 60, 65 for levels 1→5, then 190, 250, 400. From level 8 the current formula stays.

| Level | 2 | 3 | 4 | **5** | 6 | 7 | 8 | 9 |
|---|---|---|---|---|---|---|---|---|
| Total XP, new | 40 | 85 | 145 | **210** | 400 | 650 | 1050 | 1550 |
| Total XP, today | 100 | 200 | 300 | 400 | 525 | 725 | 1050 | 1550 |

- **Hero (code XP, guessed timing):** three picks in Gate Yard, class early in room 2.
- **Echo:** class during room 3 (it has 220 XP by the end), about when it gets one today.
- **First Trial:** the hero arrives at level 6 instead of 5, so one extra pick. The best damage is 1.64× against 1.60× today.
- **Run end:** still about level 11.
- **Levels 2–4:** attributes only. The Novice uses the Knife.
- **Skill points:** start at 5, so points = chosen level − 4. That is 1/4/7 at levels 5/8/11, against 2/5/8 today, a deliberate cut.
- **Spell unlocks and pedestal:** `[5,7,9,11]`. Innate levels become 5 and 7.
- **Trials:** keep 5, 8 and 11.

**Saves (version 4):**
- Empty `roster` and `memorial`, and set `pending` to null.
- Keep the hero counter, slot unlocks, trial and zone clears, and owned and worn equipment.
- `SaveStore` already keeps a `.v3` backup (code).
- Save immediately after migrating and show one hub line: "Levelling changed: your echoes were released. Gear and zones are kept."

## 5. Order of work

1. **Test helper, no behaviour change.** Add one "build at level L with job J" helper and move the hand-written level loops in the tests listed in section 1 onto it.
2. **Stat plumbing, no behaviour change.** Change `hero_actor.gd`, `player.gd` and `echo.gd` to pass a stat set instead of `(health, attack)`. Add the scaling attribute to `weapon_definition.gd`, `spell_definition.gd` and the `.tres` files. Update `spell_casting`, `meteor_strike`, `ember_wall_zone` and `weapon_actions`.
3. **Attributes.**
   - Domain: `hero_progression.gd`. Order the IDs might, vitality, intellect, quickness so option indexes 0 and 1 keep their meaning.
   - Numbers: spell `.tres` files, `skill_catalog.gd` ranks, cooldown cache keys.
   - Echo logic: the Toll threshold in `echo_weapons.gd`, the Blessing target in `echo_spells.gd`.
   - UI: `character_sheet.gd`, `court_icon.gd`, `skill_text.gd`, `equipment_text.gd`.
   - Tests: `hero_progression`, `undo`, `extension`, `equipment`, `spells`, `weapons`, `mender`, `echo*`, `skills`, `level_up`.
4. **One commit: level and save.**
   - `hero_progression.gd`, `job_catalog.gd`, `skill_catalog.gd`, `hub_rules.gd`
   - `save_document.gd`, `save_migrations.gd`, the load notice
   - tests `save`, `persistence_flow`, `roster`, `resolution`, `encounter`, `hub`, `skill_sheets`
5. **Tools and docs.**
   - `run_matrix` (raise the echo record level), `court_matrix`, `arena_soak`, `weapon_dps`, `skill_plans`
   - the `*_4_*` scenarios and the scenario builder (one attribute recipe per job)
   - `game-design.md`, `skills.md`, `equipment.md`, `hub.md`, `rooms.md`, `architecture.md`, `README.md`
   - then run the matrix with issue 8

## Three risks

1. **Losing the whole save.** `from_dict` rejects an old level-3 job record, and one bad record makes the whole save "corrupt", which resets equipment and zones to defaults. The level change and the migration must land together.
2. **Dead or wasted picks.** Might is useless to an Arcanist and Intellect to a Vanguard, including picks made before the class. Tag such cards "not used by your job", and show on each class card how many of your three picks it uses.
3. **Balance and layout.** Solo Arcanist already dies in zone two in the documented matrix, and these numbers cut damage further. Four attribute rows also won't fit the 568 px sheet at the current 62 px spacing, so the layout needs rework.
