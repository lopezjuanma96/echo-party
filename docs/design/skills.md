# Skill Trees

Part of [Game Design](../game-design.md). Numbers are provisional.

Each job has a tree of six skills: four spells and two passives. From level 5 every
level gives one skill point on top of its attribute or job choice, so a level-5 hero
holds one, level 8 four and level 11 seven. A point buys one
rank of a skill that is open; a skill is open when it has no requirement or when the
skill it needs has the rank it asks for (a line on the tree shows the requirement and
the rank). Spells have three ranks; ranks improve the numbers, never the targeting.
Points never expire, never open a screen, and never block a door or the Trial.
Everything is spent on the character sheets (`C`) on the Skills tab: the hero's, and
each living echo's. The points of an echo's recorded levels are the player's to spend;
an echo's skills are part of its record and are replayed as it levels, in the order
bought, like its attribute and job choices. An echo below its recorded level shows the
points it will have; it uses the ranks it has replayed so far.

Undo works until the sheets close, newest first across attributes, job and skills.

On the sheets a sheet opens on Skills when spending points is all it has to do, and on
Build when an attribute waits. The footer counts the points ("2 skill points · Tab opens
Skills") and says "No choices pending" only when no point and no attribute is left. The
text on the sheets tells distances in steps (1 step = 32 px, half a floor tile, rounded to
the nearest half); the numbers below stay in pixels. The numbers below are the written
ones; attributes scale them (see
[Prototype Attribute Rules](../game-design.md#prototype-attribute-rules)).

## Vanguard
- Guard (slot 1, free at 5): rank 2 3.0 s / radius 150; rank 3 3.5 s / 170 / cooldown 9 s.
- Shield Bash (slot 2, free at 7): rank 2 damage x2.0, cooldown 6.5 s; rank 3 x2.5, 6.0 s, knockback 120.
- Challenge (slot 3, needs Guard 2): enemies inside the circle when cast must target the
  caster. Rank 1: 12 s cooldown, radius 200, 3.0 s. Rank 2: 3.5 s, radius 220. Rank 3: 4.0 s, 240, cooldown 10 s.
  It affects only the enemies inside at the cast and ends if the caster falls.
- Bell Breaker (slot 4, needs Shield Bash 2): burst around the caster, damage and
  knockback, never interrupts. Rank 1: 9 s cooldown, radius 120, damage x1.4, knockback 110.
  Rank 2 x1.7. Rank 3 x2.0 and radius 150.
- Iron Hide: takes 4% / 8% / 12% less damage.
- Battle Rhythm (needs Iron Hide 1): attack cooldown x0.94 / 0.88 / 0.82.

## Arcanist
- Frost Ring (free at 5): rank 2 1.9 s / 165; rank 3 2.3 s / 180 / cooldown 11 s.
- Meteor (free at 7): rank 2 x3.0 / radius 120; rank 3 x3.5 / 130 / cooldown 10 s.
- Ember Wall (slot 3, needs Frost Ring 2): a burning area on the ground that hurts only enemies.
  Rank 1: cooldown 14 s, range 360, radius 90, 5 s, damage x0.3 every 0.5 s. Rank 2: 6 s, x0.45. Rank 3: 7 s, x0.55.
- Chain Spark (slot 4, needs Meteor 2): hits an enemy in range, then leaps to the nearest
  enemy it has not hit within 170 px, each leap 75% of the last. Rank 1: cooldown 8 s,
  range 380, x1.1, 3 leaps. Rank 2: 4 leaps, x1.4. Rank 3: 5 leaps, x1.6.
- Brittle: frozen enemies take x1.12 / 1.24 / 1.36 damage from the hero's and echoes'
  bolts, melee and Meteor.
- Quick Study (needs Brittle 1): spell cooldowns x0.95 / 0.90 / 0.85.

## Mender
- Mend (free at 5): rank 1 50 healing; rank 2 60, range 265; rank 3 70, 290, cooldown 5.5 s.
- Sanctuary (free at 7): rank 2 6 s / 112; rank 3 7 s / 124 / cooldown 13 s.
- Blessing (slot 3, needs Mend 2): a friend deals more damage and moves faster.
  No healing. Rank 1: cooldown 16 s, range 280, +20% damage, +10% move speed, 8 s.
  Rank 2: +25%, 9 s. Rank 3: +30%, 10 s, cooldown 14 s. A stronger blessing replaces a weaker
  one, an equal one extends, a weaker one is ignored.
- Still Air (slot 4, needs Sanctuary 2): a circle that stops enemy shots entering it
  (shots made inside fly on). Rank 1: cooldown 15 s, range 300, radius 110, 4 s. Rank 2: 5 s.
  Rank 3: 6 s, radius 130.
- Warm Light: a Mend also heals the most wounded other friend in range by 20% / 35% / 50%
  of its amount.
- Swift Prayers (needs Warm Light 1): spell cooldowns x0.95 / 0.90 / 0.85.

## Hotbar
Slots 3 and 4 show a learned tree spell. Until learned the slot shows `Skill tree`
instead of a level. The level-up indicator counts unspent skill points together with
pending choices (`LEVEL UP x6 ... You 2 . E1 x2`).

## Echo casting rules for the new spells (deterministic, no randomness)
- Challenge: an enemy in the circle whose nearest friend is a squishy non-caster within 170 px; echo health >= 35%.
- Bell Breaker: two enemies in the radius, or one while the echo is under 50% health.
- Ember Wall: a pack of 3 (2 for keep_back) within 1.5x radius, at least 150 px from the
  nearest friend, wall placed between pack and friend, must be reachable.
- Chain Spark: an enemy in range with at least 2 enemies in its chain.
- Blessing: the friend in range with the most enemies within 150 px (tie: higher attack); skipped while the friend has more than 1.5 s left.
- Still Air: a line threat (a locked slinger shot, darts) reaching a friend within 1.2 s,
  where the friend is squishy or two are reached; circle centred on the line, 14 px clear of the muzzle.
