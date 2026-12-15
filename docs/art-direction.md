# Art direction

## The Bell Court

A little procession of lantern keepers crosses a court of broken bells. Give
every hero a pair of bright eyes under a deep hood or visor and a gold clasp.
Repeat the bell's flared skirt on coats and hats. The things hunting them have
a single hot eye behind a cracked shell. These are visual motifs only.

Draw hard-edged pixel clusters, with one light plane above, a broad midtone
and a cool shadow below. Keep the face clear even at the smallest size. Use a
one-pixel ink contour on exposed edges, a darker local colour for seams, and
a short stepped contact shadow under grounded figures. Avoid gradients and
outlining every interior highlight. Let the floor stay quieter than the cast.

## Scale and staging

Keep the existing 1280×720 viewport, `canvas_items` stretch and nearest-neighbour
filtering. At design resolution one art pixel covers 2×2 world pixels. One
32×32 tile fills a 64×64 arena square. Use transparent 32×32 actor cells with
the pivot at (16, 16). Draw the hero's boots down to row 27, leaving room for
the shadow above the health track at world y +30. Centre each enemy on its
own collider. Padding, trim and shadows never set combat dimensions.

| Actor | Physics footprint in world pixels | Read at a glance |
| --- | --- | --- |
| Novice | 36×48 | Round blue hood, long loose gold scarf and small boots |
| Vanguard | 36×48 | Swept crest, barred helm, broad armoured shoulders and large shield |
| Arcanist | 36×48 | Bent cone, wide brim, flared violet robe and prism |
| Mender | 36×48 | Twin leaf tips, ivory cowl, green mantle with a cross |
| Drifter | 38×38 | Square red bell shell with a hanging clapper |
| Skitter | diameter 22 | Orange triangular carapace on splayed legs |
| Slinger | diameter 26 | Dark teal diamond with side fins and a hot central aperture |
| Brute | diameter 58 | Heavy octagonal red shell, horns and two block fists |
| Hexcaller | diameter 44 | Floating magenta hexagon, split crown and detached hands |

The active hero alone keeps warm gold trim and planted boots. Echoes inherit
the **live** job's headgear and equipment, including the Novice phase of a
replay. Replace their warm accents with luminous sea glass, use a deep teal
contour, and dissolve the boots into drifting wisps. Keep the numbered world
labels, focus digits and status tracks visible over the floor and spell fields.
The identity of the player must survive two echoes wearing the same helm.

## Sprite palette

| Use | Dark to light |
| --- | --- |
| Ink, shadow, steel, ivory | `#17172D` `#343451` `#667694` `#ADC7DC` `#FFF4D6` |
| Cobalt | `#243D89` `#3467D6` `#71B9FF` |
| Brass | `#AD592F` `#F4AA37` `#FFE376` |
| Sea glass | `#174964` `#188C9B` `#4CE2DC` `#C0FFEF` |
| Amethyst | `#4A3381` `#8056CD` `#C9A1FF` |
| Lacquer | `#551D38` `#A12543` `#E64345` `#FF8471` |
| Ember | `#EE641F` `#FFB436` |
| Orchid | `#812567` `#D03991` `#FF87CD` |

Keep red and orange for incoming fire, green and cyan for friendly effects,
and pure white rings for interruptible casts. A Wand fires a round cyan comet.
A Staff fires a larger amethyst prism with a cyan edge and a burst out to
the splash radius on enemy hits. A Sling lobs a little brass pebble with a
cool trail. A hostile dart has a narrow, pointed ember head. Preserve the
Hexcaller's established magenta ground field and white break ring, the
Brute's final dark crimson rim and the Slinger's red line and endpoint.
Keep the [intent glyphs and colours](game-design.md#echo-intent-feedback)
independent of clothing. Never replace the shape cue with a colour change.

## Motion

Use horizontal strips. Actor frames 0–1 form `idle` at 2 fps, 2–5 form `move`
at 10 fps with opposite strides and two passing poses. Lift the head or shell
by one pixel, keeping the shadow planted. Mirror left and right on horizontal
movement or aim. The aim marker still gives the exact angle. Projectiles use two
`flight` frames at 12 fps in 12×12 cells about (6, 6), pointing right before
travel rotation.

Show contact on the existing attack or release, then recover in place. The
two poses together last 0.15 s. Keep the attack facing through both poses,
even while backing away. Sweep the blade or mace down, drive the Lance
straight out, raise the prism for Wand and Staff, and let the Sling loop fall
slack. Mend raises both hands. Only a rolling player tucks the boots and turns
through four quarters, in step with the dodge timer.

Lift the Brute's fists and the Hexcaller's hands in two stages. Close the
Slinger's fins when its sights lock. Drop the fists at the slam and blink the
caster's eye on a completed cast. An interrupted caster goes straight to stun.
The Skitter crouches on approach and lunges on contact. The Drifter swings
its clapper on contact. Neither contact enemy has a timed wind-up.

Flash only the struck sprite for 0.12 s so warnings and intent remain legible.
On defeat, break the silhouette into four frames of rising chips over 0.20 s.
The chips play independently of actor removal. Keep the fallen player's chips
at their last screen position across the camera reset or roster pause.

Use the [first-party art pipeline](../assets/art/README.md) for all sheets.
Keep the original polygons available when art cannot load.

## Court masonry

Use cool, low-contrast flagstones with staggered joints and a cracked bell
inlaid at the centre. Tint the paving by stable room ID. Keep the broken
silhouette of the castle in the shadows along the walls. Each pillar fits its
square collider, including the bright cap and fluted base. Draw the court
before ground fields so a slam crossing a pillar keeps its full outline.

On clear, lift the iron grille and keyhole behind the east gate's lintel over
0.24 s. Show sea-glass light at once and slide the gold chevrons toward the
screen edge when the threshold is offscreen. The exit works from the first
frame. On crossing, let a shaft of light close behind the party at the new
entry over 0.28 s. Keep it below actors, fields and the HUD. The grid, blocks,
bar or lit exit and arrival light still work without the atlas.

## Combat effects

Keep field edges fixed at the damage radius while an inner disc grows. Four
inward teeth mark a slam and six lozenges mark a locked Hexcaller field.
The Slinger's sights close when tracking stops. Draw fields below actors,
with focus corners outside the white break ring and numbered by echo slot.
A short sea-glass crescent marks a swing and a straight point marks a Lance
thrust. Use crosses for Mend, plus a rising amount on the recipient. Sparks
radiate from successful hits in the attacker's colours.

## Title screen

Frame the moonlit court in broken masonry and hang a cracked bell above the
procession. The Novice leads two sea-glass echoes. The scene draws the sky,
architecture and lettering directly, so the menu still works without sprite
sheets. Use a gold edge and inward chevrons to mark keyboard or pad focus.

## Shared UI theme

Assign [echo_party_theme.tres](../assets/ui/echo_party_theme.tres) to the
root Control of a screen or HUD section. Child controls inherit the theme.
Keep it local so a new screen can adopt it without changing other HUD layouts.
The title and roster scenes show both static and scripted controls.

```gdscript
theme = preload("res://assets/ui/echo_party_theme.tres")
$Title.theme_type_variation = &"DisplayHeading"
$Hint.theme_type_variation = &"Caption"
```

- Use the built-in Godot font for body text, symbols and mixed case. Use
  `Heading` for gold section titles and `GuideKey` with `GuideText` for inputs.
  [Court Caps](../src/ui/court_caps.gd) builds the bitmap font in memory from
  the title lettering. Reserve `DisplayHeading` for A–Z, digits and spaces.
  Use 24 or 36 px to keep the nine-pixel capitals on whole pixels.
- `Panel`, `PanelContainer`, `Button`, `ProgressBar` and standard tooltips
  inherit square edges and the Bell Court palette. Set button size and focus
  order in the scene. Use `MenuButtonLarge` for the title menu and
  `DangerButton` with `LossNotice` for irreversible confirmations. Keep the
  gold focus border visible. Use `show_percentage = false` on thin HUD bars.
- The [roster card](../src/main/resolution_card.gd) reserves the left side for
  a number, zone and idle sprite. Gold marks the candidate, sea glass marks
  party slots and amethyst marks the memorial. Pair the loss cross with the
  hero's name and the exact key for the second press. Use `Covered` and
  `Missing` with a check or cross and job text alongside the
  [Trial icons](../tools/art/roster_icons.gd). Keep labels usable without art.

## Pause menu

Let Main open an always-processing HUD panel during live play only. Dim the
court, focus **Resume**, then offer **Controls**, **Quit to title** and
**Quit game** in the title menu style. Going back from Controls restores the
paused menu. Confirm both exits with a warning about losing unsaved run
progress and keep initial focus on **Back**.

The level-up panel and roster resolution each keep exclusive focus. While the
panel is open Esc, Start and `B` close it (nothing is chosen) instead of pausing;
during roster resolution pause requests are ignored, including Esc while
cancelling a selection. Main should consume menu input and unpause only when
closing a pause it owns and no other modal is pending. Restore an unpaused tree
before changing scenes.

## Character sheets

Centre up to three 376 × 544 sheets at 1280 × 720 with 16 px between them.
Keep the player on the left in gold. Use sea glass and the original slot
number for each living echo. On opening, put pending echoes first in slot
order. Hold those positions until close so repeated clicks stay on one actor.
Page only the echoes, two at a time.

Read down each column from the pending badge and live portrait to XP, weapons,
run loot or recorded build, HP and base attack. The player's empty slots say
Empty. An echo shows the job and level it is replaying alongside its live
stats. Light the focused border and put the numeric shortcuts beside its
actions. At level 3 the three job buttons use the attribute area, keeping
the Trial stars. The two tall attribute rows can compact to seven short rows.

Reserve the lower part of a future **expanded character view** for a scrolling
spell list above a fixed hotkey bar. Selecting one sheet could open that view
and return to the same page and focus. Three spell lists would compete for
height with seven attributes and make controller scrolling ambiguous. Keep
the party view for comparison and spending points. Show spell controls once
there are spells to assign.

## Level-up indicator needs

Level-ups no longer open a screen by themselves (see
[Level-Ups](game-design.md#level-ups)). The placeholder is a gold line in a
`HudPanel` at the bottom centre (`HUD/LevelUp` in `main.tscn`, script
[level_up_indicator.gd](../src/main/level_up_indicator.gd)): `LEVEL UP ×3 · [C / RB]`, pulsing
between full and 55% opacity once a second. What it should become:

- An icon first (a rising chevron, star or burst in the hero's gold) with the
  count as a badge, readable at a glance in the corner of the eye while fighting.
  The text and key can shrink or move to a tooltip, but the key must stay findable.
- It appears with a short pop (scale or sparkle) when a level is gained, then a
  slow pulse; it must never use red, orange or white (damage and interrupt cues).
- A second look for the blocked state: `clear the room first`, with the optional
  rule on, should read as locked (dimmer, no pulse) rather than as a call to act.
- Echo levels count in the same number. A different pip or colour for "an echo's
  level is waiting" would help, since they extend a saved build.
- Placement: it must not cover the run notice, loot callouts or the hero's feet,
  and should survive the 24 px HUD fade that dims panels near actors.
- The Controls and pause guides need a `C / RB · Level-up choices` row. The Controls
  page exactly fills its height now, so this needs a layout change in
  `court_menu.gd`.

## Loot presentation needs

Run loot ships with plain placeholders, drawn from the shared theme and simple
shapes, for the visual pass to replace. The rules
([Run Loot](game-design.md#run-loot)) do not depend on any of them.

| What | Where |
| --- | --- |
| Floor marker: an inked gold diamond for a charm, a square for an item | `LootPickup._draw()` in [loot_pickup.gd](../src/loot/loot_pickup.gd) |
| Pickup panel: name, `CHARM` kind, one-line effect, `Replaces <name>`, take meter. It opens toward the room's centre line (below the upper pickup) so the HUD does not cover it | `LootPickup._build_panel()` |
| Floating charm name where a charm fired, one at a time | [loot_callout.gd](../src/loot/loot_callout.gd) |
| Salve Knot heal and Splinter burst, which reuse the Mend `+N` effect and the Staff splash sparks and could use their own | `HeroActor._salve_echo()` and `_splinter()` |
| `Missing · <charm> helps` on a Trial chip | `Main._loot_assist_suffix()` |
| `Charm — …` line under Dodge and Mend in the weapon panel | `Main._setup_loot()` and `_update_loot_hud()` in [main.gd](../src/main/main.gd) |
| `[F] <item>` or `Item — none` line under the charm line. With it the panel reaches y=140, so the Trial report starts at y=148 | the same two functions, and `HUD/TrialReport` in `main.tscn` |
| `<item name>!`, `No one needs healing`, or `Nothing to interrupt` at the hero, replacing any charm callout | `Main._on_item_used()` and `_on_item_refused()` |
| Rally Flask `+N` on each healed actor, reusing the Mend effect. Hush Powder has no area effect of its own: only the callout and each caster's `INTERRUPTED` | `HeroActor._drink_rally_flask()` and `_throw_hush_powder()` |
| `F / LB · Use held item` row on the Controls page, which now exactly fills its height, so another row needs a layout change | `court_menu.gd` `_build_guide()` |
| `Loot on floor` in the run line | `Main._room_line_suffix()` |

A pickup must read as loot, never as an enemy or a telegraph: no red or orange
damage cue and no white ring. Kind must not rely on colour alone. Pickups sit
above the floor and below every actor.
