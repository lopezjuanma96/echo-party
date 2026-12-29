# M4 Skill Trees: Handoff

Written 2026-12-28 for whoever starts the skill trees. It records what exists and
what the user has decided. It is **not a design**: no tree, node or number below
is approved. Shipped rules live in `docs/game-design.md`.

## What The User Has Decided

- Skill trees are the next piece of work. Their shape has not been discussed.
- No attribute for healing. One was built and removed at the user's request. "Focus"
  means marking an enemy for the echoes and nothing else.
- Each job has two attacks, one per mouse button, for example small and big, or guard
  and attack. No weapon switching in combat.
- Keys `1` to `4` are spells. Mend is the Mender's from the moment it takes the job,
  on `1`. Spells may target one friend, one enemy, an area, the area around the caster,
  or the caster.
- Echoes must use what they learn, and use it well. The user cares about echo
  strategy and spell AI as much as the player's own buttons, the mage's most of all.

Set aside for now, so do not fold them in: the central room with an equipment
screen, the boss, and audio.

## What Exists

| Piece | Where | Note |
| --- | --- | --- |
| Ordered level choices | `src/domain/hero_progression.gd` | One choice per level from 2; level 3 is the job, the rest are `might` or `vitality`. Every stat is replayed from this list. |
| Job kits | `src/domain/job_catalog.gd` | `spells` per job, `SPELL_UNLOCK_LEVELS` 3 / 6 / 9 / 12, armour, posture, Trial tags. |
| Spell data | `src/combat/spells/*.tres`, `spell_definition.gd`, `spell_catalog.gd` | Six spells. All numbers live in the `.tres` files. |
| Spell rules | `src/combat/spell_casting.gd` | `resolve` decides what a cast hits; `apply` does it. |
| Echo casting | `src/echo/echo_spells.gd` | One hand-written rule per spell. |
| Echo movement | `src/echo/echo_tactics.gd` | Evading, spacing, strategies. |
| Choosing | `src/main/character_sheet.gd`, `character_sheets.gd`, `main.gd` `_apply_pending_choice` | Sheets open on `C`, with undo until they close. |
| Icons and effects | `CourtIcon.draw_spell`, `src/combat/spell_visual.gd`, `spell_preview.gd` | An unknown spell ID has no emblem or effect. |

Slots 3 and 4 open at levels 9 and 12 and are empty for every job. They are the
obvious place for tree spells. Nothing makes healing or any spell stronger with
level; Meteor and Shield Bash scale with attack damage, so only Might helps them.

## Constraints That Will Bite

1. **The save rejects new choice kinds.** `HeroProgression.from_dict` accepts exactly
   two keys per choice, `level` plus `job_id` (level 3) or `attribute_id`. A skill
   choice needs a new key there, `CURRENT_VERSION` raised to 3 in both
   `save_document.gd` and `save_migrations.gd`, a migration step, and a
   `tests/fixtures/save_v3.json`. Existing heroes must keep their level and choices.
   The user has a real save with heroes around level 10: never test against it (run
   with `XDG_DATA_HOME=$(mktemp -d)`).
2. **Echoes replay the list.** `EchoActor` applies its record's choices level by level
   and, past the end, asks the player to extend it (`apply_extension_choice`, attributes
   only). Skills must replay the same way, and extension must offer them.
3. **Known spells are not saved today.** `HeroActor.get_spell_slots` derives them from
   job and level. If a tree decides spells, that function is the one to change; the
   HUD, the hotbar, the player's keys and echo AI all read through it. The sheet's
   `get_kit_line` and `Main`'s setup of `spell_level` also assume level alone.
4. **Undo pops the last choice** (`undo_last_choice`, then `revert_progression_stats`).
   A skill choice must undo cleanly, including a spell on cooldown or being aimed.
5. **A new spell needs an echo rule**, or echoes that learn it never cast it. The rule
   must be deterministic: no clock, no unseeded randomness, stable tie-breaks.
6. **Keys on the sheet.** `1` / `2` / `3` pick the options there and cast spells in play.
   More than three options needs another way to choose.
7. **Trial needs** come from `provides` on the job, not from skills. A skill that adds
   an interrupt or a heal does not count toward a Trial unless that changes.

## Questions To Settle With The User First

1. Does a skill replace the attribute choice at some levels, or come on top of it?
2. Is it one tree per job, or are some nodes shared? Is there anything before level 3?
3. Do nodes add spells (slots 3 and 4), change existing ones, or both?
4. When an echo extends its history, does the player pick its skills as well?
5. Can a hero ever take back a skill chosen in an earlier visit? Attributes cannot.

A suggested first slice, once those are answered: one job, a handful of nodes that
change the two spells it already has, plus the save step. That exercises the save,
replay, undo and echo path before anyone draws a tree screen or new spells.

## Checks

- All `tests/test_*.gd`. A script can exit 0 after a runtime error, so also search the
  output for `SCRIPT ERROR`.
- `tests/run_matrix.gd` and `tests/court_matrix.gd`, with and without `--idle` and
  `--spells`, compared with the tables in `docs/game-design.md`. Always pass
  `--fixed-fps 60`; without it they run in real time. Echoes are already very
  safe in these results, so watch for skills that make them safer.
- `tests/scenarios/input_tour.tscn` for real button and key input per job.
