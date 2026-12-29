# Enemies, Elites And Later Trials

Part of [Game Design](../game-design.md). Numbers are provisional.

The first five enemies and the first two Trials are described in Game Design. This
covers the shared rules added since, the six newer enemies, the elite modifiers and the
Trials of zones two and three.

## Chasing, point-blank melee, view and drift (applies to old enemies too)

- **Chasers stop at body contact.** Drifters, Skitters, Brutes and every new chaser
  stop with their body 16 px inside the target's (their contact area still overlaps it,
  so they keep hitting), take a stable place around the target (a golden-angle slot from
  their spawn order) and are pushed apart from other enemies they overlap. No clock, no
  random draws. Code: `EnemyChase`.
- **A melee swing always hits an enemy whose body overlaps the attacker's** (centre
  distance up to 18 px plus the enemy's radius, within the weapon's range), whatever the
  angle. Beyond that the arc rule is unchanged.
- **Ranged enemies attack only inside the view.** Slingers and Hexcallers (and the
  Bellringer) start a windup, cast or ring only while they are within 600 × 320 px of the
  active hero (`EnemyTargeting.VIEW_HALF_EXTENT`, simulation space, not the camera).
  Outside it they keep closing in at full speed. A shot already wound up still fires.
- **Drifters drift.** Each time a Drifter picks a direction it leans 60% toward the
  nearest friendly and 40% toward a random direction (same two random draws as before).
  It still deals only contact damage and stays the easiest enemy.
- **Interruptible casts are drawn by shape.** Their ground circle has a dashed rim and a
  diagonal hatch over the fill, and the caster wears a white break ring and cast bar. A
  solid ring with a plain fill (Brute slam, Cinderling burst, Burrower eruption) is never
  interruptible. The Hexcaller's circle keeps its magenta colour and lozenges as well.

## New enemies

Every one has its own silhouette and a spawn grace,
freezes (no movement, no attack, no timer), reports `get_threat()` for echo evasion where
it has a timed ground threat, and every telegraph lasts at least 0.6 s.

| Enemy | Question it asks | Shape | HP | XP |
| --- | --- | --- | --- | --- |
| Shieldbearer `shieldbearer` | flank, splash or interrupt | dark steel shield with a light guard arc | 480 | 70 |
| Cinderling `cinderling` | area, kill it early, or use it | small 12-point star | 45 | 12 |
| Bellringer `bellringer` | reach, interrupt | bronze bell | 130 | 70 |
| Chanter `chanter` | target priority | violet cross | 110 | 80 |
| Burrower `burrower` | keep moving | flat brown mound; a cracked moving mound when down | 160 | 75 |
| Twin Wisp `twin_wisp` | target priority, together | lilac crescent, mirrored pair | 100 each | 45 each |

- **Shieldbearer.** Speed 88. A guard covers a 130° arc in front (65° each side). A direct
  hit (melee, a bolt) from inside it takes 15%; from the side or back, or any damage with
  no line (splash, Meteor, Splinter, burst, spell damage), takes 100%. An interrupting hit
  from any side breaks the guard for 3.0 s and staggers it for 1.0 s (popup "GUARD
  BROKEN", the arc shows two stubs and a bar). It turns at 1.2 rad/s and walks at 30%
  speed until lined up. Bash: when its target is inside a circle of radius 52 centred 52
  px ahead it locks that circle and winds up for 0.9 s (interruptible, dashed and hatched
  red circle, white ring, bar), then deals 50 to every friendly inside; recover 0.7 s,
  cooldown 1.1 s. An interrupt during the windup cancels the bash and counts as a broken
  cast. Cause label "Shieldbearer bash".
- **Cinderling.** Speed 190. Within 60 px of a friendly it lights a 0.9 s fuse, creeping at
  40% speed, over a solid radius-96 circle that follows it. The burst deals 45 to friendlies
  and 60 to every other enemy in the circle (it can kill other Cinderlings and break a
  Hexcaller's cast). Killed during the fuse it never bursts. A burst is not a kill: no XP,
  no drop. Cause label "Cinderling burst".
- **Bellringer.** Speed 95. Keeps 380 px from the nearest friendly (flees below 250 at
  1.2 times speed, approaches above 380 or when out of view). First ring 1.0 s after
  grace, then every 3.0 s: a 1.6 s interruptible ring (a bell-gold dashed, hatched circle
  of radius 56). On completion it calls 3 Skitters 64 px around it with 0.8 s grace; they
  pay 0 XP. It stops ringing while 8 of its Skitters live. Broken by an interrupt or 55
  cumulative damage during the ring; it is then stunned 1.5 s and the cooldown restarts.
- **Chanter.** Speed 85, no attack. Every 0.4 s it links up to 4 nearest other enemies
  (not Chanters) within 300 px, ties to the older. A linked enemy takes 40% of every hit
  while the Chanter lives and is not frozen. A line with beads runs to each ward and each
  ward wears a violet diamond. It stands just behind its flock on the side away from the
  party and flees friendlies closer than 200 px.
- **Burrower.** Surface speed 95. It walks at the nearest friendly for 1.4 s, dives for
  0.5 s, then travels underground at 230 px/s toward that friendly (up to 3.2 s) as a
  moving mound of cracked earth with a dust trail. Within 34 px it locks a radius-78
  circle on the target's position and erupts 0.9 s later for 55 to every friendly inside,
  then is exposed and hittable for 1.6 s before walking again. Underground it cannot be
  hit, targeted, focused or reached by area effects, and an eruption never follows a
  target that left the circle. Cause label "Burrower eruption".
- **Twin Wisp.** Spawning `twin_wisp` yields both bodies, 56 px apart, linked by a dotted
  tether. Speed 130, contact 16 every 0.6 s. When one dies the other mourns for 4.0 s
  (a shrinking ring, speed 1.25 times, runs from friendlies within 320 px) and then
  revives it beside itself at 50% health. Kill the mourner first and nothing returns. A
  revived wisp pays 0 XP, so a pair is worth exactly two kills. Cause "Twin Wisp sting".

## Elite modifiers

One per enemy, applied from data: `modifier: &"swift"` on a Trial spawn entry, or
`spawner.spawn_authored(id, position, seed, grace, modifier)`. Each shows its name
("Swift Brute") and a gold marker shape: chevrons (swift), four corner brackets
(armoured), two overlapping circles (splitting), a ring of beads that goes dark while
down (warding).

| Modifier | Health | XP | Effect |
| --- | --- | --- | --- |
| swift | ×1.5 | ×2 | speed ×1.5 |
| armoured | ×1.8 | ×2 | every hit does 60%; interrupts still work |
| splitting | ×1.5 | ×2 | dies into 2 shards of the base enemy at 30% health, 0.6 s grace, 0 XP |
| warding | ×1.5 | ×2 | ignores a hit (and its interrupt), again 3.0 s after (frozen time does not count) |

## Trials

Both follow zones 2 and 3 and are tuned against the bot for the levels below. Echoes
7 and 9 in both. With two echoes at the start, enemy health is ×1.25 and the extra waves
listed are added. The first zone's Trial alternates between Bell Court and Slinger Gallery by hero number.

**Drowned Choir** (`drowned_choir`, needs interrupt, sustain, range, trigger level 8,
seed 11311, hero 8 to 9). Overrides: Shieldbearer speed 105 and 560 HP, Burrower speed
115, Bellringer speed 110.

| Time | Spawns |
| --- | --- |
| 0 s | Shieldbearers (-230,-150) (260,-170); Chanter (0,-290); Bellringers (-500,230) (480,240) |
| 4 s | Burrowers (430,210) (-400,-240) |
| 8 s | Shieldbearer (0,270); Chanter (-520,-250); Bellringer (500,-250) |
| 14 s | Burrowers (-450,0) (450,-60); Shieldbearer (-300,-260) |

Two echoes add a Chanter at 0 s (520,-240) and a Shieldbearer at 10 s (-330,200).

**Foundry Heart** (`foundry_heart`, needs area, interrupt, sustain, trigger level 11, seed
13729, hero 11 to 12). Overrides: Cinderling speed 225 and 60 HP, Brute 750 HP, Twin
Wisp speed 160.

| Time | Spawns |
| --- | --- |
| 0 s | Brutes (-200,-170) (330,-150); Hexcaller (450,170); 6 Cinderlings (-440,230) |
| 5 s | Twin Wisp pair (420,-240); 6 Cinderlings (460,240) |
| 13 s (at most 5 alive) | Hexcaller (-480,-240); 7 Cinderlings (-420,220) |
| 20 s (at most 4 alive) | **Armoured Brute** (0,-300), the final elite; 6 Cinderlings (300,240) |

Two echoes add a Twin Wisp pair at 4 s (-330,-240).
