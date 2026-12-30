# Equipment And Weapon Sets

Part of [Game Design](../game-design.md). Numbers are provisional.

A hero wears a head, a body and a feet piece and one weapon set per job. Armour is
unlocked for good and chosen in the [hub](hub.md); charms and consumables still last one
run. An echo wears what its record wore, and the player can change it in the hub.
Equipment is shown in the menus and never drawn on the hero; a hero looks like its class.

## Armour stats in play

The hero and every echo wear the equipment on their record. Each stat is read through
`HeroActor.get_stat_multiplier`, so the hero and echoes share one path.

- `max_health`: a flat bonus added to the Vitality-derived maximum (never below 1 in total).
  Undoing a skill point or a level removes the bonus along with the rest of the progression
  maths, so health never drifts. Current health keeps its fraction when the maximum changes.
- `move_speed`: multiplies walking speed. Echoes move at the same multiplier. A shield hold also multiplies it (see below).
- `dodge_distance`: multiplies the hero's dodge speed. For an echo it multiplies its sidestep (evade) speed.
- `dodge_cooldown`: multiplies the dodge wait. For an echo it multiplies its sidestep wait (`dart_cooldown`). So no piece is hero-only. `EquipmentInfo.ECHO_DODGE_NOTE` says this in one line for the sheet.
- `attack_range`: scales the reach of every attack that has a range (swing reach, projectile range). `HeroActor.get_weapon_definition(id)` returns the scaled copy, or the catalog resource itself at 1.0. Everything that reads a weapon's range (AI, bar, bot) uses it.
- `damage_taken`, `spell_cooldown`, `spell_area`, `cast_range`: unchanged from the foundation.

## Nine weapon sets

`apply_job_loadout` equips the worn set for the job. Starter weapons: Sword x1.15, Lance x1.0, Wand x1.0, Staff x1.0, Mace x1.0, Sling x0.9.
Each weapon below lists cooldown (s), reach (px) and damage as a multiple of the
weapon or magic damage it scales with (see
[Prototype Attribute Rules](../game-design.md#prototype-attribute-rules)). Wand and Staff,
Storm Rod and Orb use magic damage; the rest use weapon damage.

| Set | Primary | Secondary |
|---|---|---|
| Sword and Lance (starter) | Sword | Lance |
| Sword and Shield | Sword | Shield: hold to block, press to shove |
| Greatsword | Greatsword Slash: 0.95 s, 100 px, 90 deg, x2.3 | Whirl: 2.6 s, full circle 108 px, x1.3, 0.3 s windup, no interrupt |
| Wand and Staff (starter) | Wand | Staff |
| Storm Rod | Storm Bolt: 0.3 s, range 520, x0.55, pierces | Storm Burst: 3.0 s, 108 px, 100 deg, x1.0, knocks back 120 |
| Orb and Ward | Orb: 0.7 s, range 480, slow shot (260), x1.5, hits everything it passes | Ward: 8 s cooldown, soaks the next 2 hits for up to 4 s |
| Mace and Sling (starter) | Mace | Sling |
| Bell Staff | Bell Swing: 0.65 s, 90 px, 160 deg, x1.2 | Bell Toll: 5 s, ring of 120 px, x0.7 damage, heals friends in the ring by 14 |
| Censer | Censer Swing: 0.3 s, 54 px, 80 deg, x0.65 | Censer Smoke: 7 s, thrown up to 280 px, cloud radius 90 for 5 s, enemies inside deal 40% less damage |

Rules in detail:

- Shield: while held, hits from the front are cut by 70% within a 150 degree arc. A hit with no source counts as front. The wearer moves at half speed and cannot attack with the other weapon. The hold drops one tick after the button stops. A press shoves: 1.0 s cooldown, 64 px, 100 deg, x0.4 damage, knocks back 70, interrupts a cast.
- Whirl: a 0.3 s windup (a ring closes in on the wearer), then a full-circle swing. It does not interrupt casts.
- Ward: a ring with one pip per hit left. The ward soaks a whole hit before armour or shield maths. It ends when its hits are used or after 4 s. The cooldown starts when it is raised.
- Pierce: a piercing shot hurts each enemy once, however long it overlaps.
- Toll: damages enemies in the ring and heals every friendly hero or echo in it, the wearer included, by 16 (not above their maximum).
- Smoke: the cloud weakens damage dealt by enemies standing in it, or by an enemy shot launched from inside it. Not stackable: two clouds weaken once. It is a group `smoke_clouds`.

## Echo use of sets (`EchoWeapons`)

Echoes choose attacks as before (range and interrupt logic work with any set); in addition:

- Shield: raised when a telegraph or a dart is within 0.5 s, or when a friend under 50% health is within 160 and an enemy is within 110. Held for at most 1.4 s, then a 0.9 s rest.
- Whirl: used when three or more enemies are in reach. Burst: used when an enemy is in reach of a knock-back cone.
- Ward: raised when an enemy is within 320 and it is down.
- Toll: rung when a friend within the ring is missing at least the heal amount, or enemies are inside.
- Smoke: thrown when two or more enemies are in the cloud radius or one Brute is, and no smoke is out.
- An echo whose set has nothing long (longest reach under 200 px: Bell Staff, Censer) does not kite. It stands and fights like a frontliner.

## Coverage (trial needs)

Needs come from the worn set's `provides`. `PartyNeeds.provider_id(job, equipment)` returns the job id for a starter set and the set id otherwise. Panel, job advice, roster chips and the report all read it. A party that gave up the Lance sees INTERRUPT missing, with a note saying who gave it up. `PartyNeeds.missing_line(need, members)` builds that line.

## The Knife

Every Novice carries the same Knife and nothing else. It hits often and close (0.26 s, 58
px) at x0.6 attack, about 68 damage a second against the job weapons' 42 to 81 plus their
reach, second button, spells and skills. It used to deal 112, so taking a job made the main
attack weaker. The Knife came down instead of every job weapon going up, because raising
them would have moved every fight in the game.
