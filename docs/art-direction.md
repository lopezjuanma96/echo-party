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
filtering. One art pixel covers 2×2 world pixels and, where the window allows, a whole
number of screen pixels. [CameraDistance](../src/main/camera_distance.gd) picks the run's zoom for the
window: **Far** takes the even step nearest two thirds between 0.6 and 0.8 (2 screen
pixels per art pixel at 1080p, 3 at 1440p, 4 at 2160p) or two thirds itself when there is
none, as at 720p, **Near** the one nearest 1.0.
A room smaller than the view sits in its middle, with the castle's paving dimmed almost
to ink beyond the walls. The hub stays at 1.0, since its picture is one screen.

Text, numbers, health bars and small marks in the world keep the screen size they had at
zoom 1.0: scale them about their anchor with `CameraDistance.pin` or `draw_at`, and size
the space kept free around an actor by the camera zoom. Shapes that show a real distance
(telegraphs, spell areas, take circles, ranges) are never rescaled. One 32×32 tile fills a 64×64 arena square. Use transparent 32×32 actor cells with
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

### Spells

Keep friendly areas below actors. Tint the floor at 6% opacity and hold the
outer edge at the supplied radius. Echoes use the same marks as the hero.
Use the six [16 px emblems](../tools/art/spell_icons.gd) at 1× or 2×.

| Spell | Emblem and motion |
| --- | --- |
| Mend | A cross. Keep the original expanding green pulse and its eight crosses. |
| Sanctuary | A sprout over water. Two sprouts mark the pool, with rising crosses and one ripple per second. |
| Guard | A broad blue shield with a brass boss. Flanking shields and a studded rim travel with the caster. |
| Shield Bash | A shield edge striking a spark. Paired chevrons rush away from the impact. |
| Frost Ring | A forked crystal. A wave carries the same three pale shards as a frozen enemy's crown. |
| Meteor | An amethyst stone with three tails. Fragments spiral inward as it falls, then two shock waves travel outward. |

For held casts, use sea-glass dots for reach and a gold edge for placement.
Bracket friendly targets in sea glass with a cross below. Gold enemy brackets
sit outside the white interrupt ring. Invalid targets and areas turn steel
grey and show an X. Check the [gallery](../tests/scenarios/spell_gallery.tscn)
at 20 fps for 70 frames to see the casts, previews and overlapping Trial fields.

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
  gold focus border visible, except on cards where gold already means worn or
  chosen (the Armoury and the Lending Pedestal): there focus is an ivory ring
  with a gap outside the control, like the skill tree's, and gold stays for
  worn and chosen. Use `show_percentage = false` on thin HUD bars.
- The [roster card](../src/main/resolution_card.gd) reserves the left side for
  a number, zone and idle sprite. Gold marks the candidate, sea glass marks
  party slots and amethyst marks the memorial. Pair the loss cross with the
  hero's name and the exact key for the second press. Use `Covered` and
  `Missing` with a check or cross and job text alongside the
  [Trial icons](../tools/art/roster_icons.gd). Keep labels usable without art.

## Armoury

Keep the figure, piece list and comparison in fixed positions inside a centred
1216 × 644 panel. Use the idle portrait on each tab and the [paper doll](../tools/art/armoury.gd)
at 6×, with brass trim for the next hero and sea glass for echoes. Stack head,
body and feet on the silhouette. Put weapons to its left and leave its other
side free. Use a dark emblem for an empty slot and a full-colour 4× emblem
for a worn piece. Equipment stays in the menu.

Gold identifies the selected slot and worn piece. The ivory focus ring follows
the piece being compared. Keep the two pieces side by side, their effects under
their names and the wearer's totals aligned below. Pair green with ▲ and red
with ▼. Leave room under weapon stats for Trial coverage changes.

## In-run HUD

Keep the same ink panels, steel edges, gold hero accents and sea-glass echo
portraits. Compact is the default. At 1280 × 720, the party, actions and
planning strip together should take about 9% of the court with two echoes.
Use [RunHud](../src/ui/run_hud.gd) for placement. Scale these panels and
pickup cards with the HUD size setting. Leave the camera and modal screens alone.

- Put the portrait, job, level, current/maximum HP, red health track and thin
  XP line above the party. Keep the hero on top in a pile. At 30% HP or less
  repeat the number and a short red track beside the hero.
- In the wheel strip, use dark type on ivory for the next recipient. Repeat
  the selected number in a square on its row and in the world. All lights both
  living numbers. White circles still mean an interruptible cast. Pair the
  strategy word with dots for Follow, forward chevrons for Press, backward
  chevrons for Keep back or bars for Hold. Keep focus and intent separate.
- Give each attack a small [CourtIcon](../src/main/court_icon.gd) and an
  independent readiness track. Mark a weapon that breaks casts with the interrupt
  icon from `assets/art/roster_icons.png`, after its name, and leave the right
  edge of the slot for the shield and ward marks.
  Draw spell emblems inside square slots with a small key, a dark radial sweep
  and seconds while cooling, or a gold targeting edge. Empty slots have an
  outline, locked slots have a padlock and an unbought tree slot has only a dim
  branch icon and its key, with no words. Keep the F square in place when
  spent and strike it through. Use a diamond for a held charm.
- Reserve space for the party, action panel and Trial before placing notices,
  level prompt, world badges, tracks and pickup cards. Try the opposite end
  of the same edge if an actor or a field is under a panel. Never fade HP.
- Full adds exact XP, run information, providers, timed Trial reports, echo
  intent text, range, target lines and cooldowns. Keep the same recipient,
  attack, spell and item positions within their panels.

## Pause menu

Let Main open an always-processing HUD panel during live play only. Dim the
court, show the run number and focus **Resume**. Follow it with **Controls**,
**Options**, **Quit to title** and **Quit game**. Confirm both exits with a
warning about losing unsaved run progress and keep initial focus on **Back**.

Share Controls and Options with the title menu (**Play**, **Controls**,
**Options**, **Quit**). Back returns focus to the button that opened the page.
Give each half of Controls one set of column headings. In Options, group HUD
size, HUD detail, camera and screen shake under **Display**, casting and rumble under
**Controls**. Mark the focused row with a gold chevron and each current value
with a check. Explain the focused setting below the rows. Apply and save each
change immediately, keeping the paused HUD visible behind the page.

The level-up panel and roster resolution each keep exclusive focus. While the
panel is open Esc, Start and `B` close it (nothing is chosen) instead of pausing;
during roster resolution pause requests are ignored, including Esc while
cancelling a selection. Main should consume menu input and unpause only when
closing a pause it owns and no other modal is pending. Restore an unpaused tree
before changing scenes.

## Character sheets

Centre up to three 376 × 568 sheets at 1280 × 720 with 16 px between them.
Keep the player on the left in gold. Use sea glass and the original slot
number for each living echo. On opening, put pending echoes first in slot
order. Hold those positions until close so repeated clicks stay on one actor.
Page only the echoes, two at a time.

Read down each column from the pending badge and live portrait to XP, weapons,
run loot or recorded build, HP and base attack. The player's empty slots say
Empty. An echo shows the job and level it is replaying alongside its live
stats. Light the focused border and put the numeric shortcuts beside its
actions. The four attributes are rows in one area, each with its icon, what a point
gives and which classes use it; at level 5 the three class cards take that area,
keeping the Trial stars and saying how many of the picks so far each would use.

Sheets are 376 × 568. Nothing on them is smaller than 14 px, skill nodes included, so a
node is 106 × 94 and the longest name (Battle Rhythm) fits on one line. Under the XP bar a
**Covers** row shows what the weapons in hand answer, one small chip for each need with its
icon from `roster_icons.png` and its word (Interrupt, Area), so two needs never read as one;
the words alone remain if the icon sheet is missing. The sheet opens on its Skills page when
points are all it has to spend, and on Build when an attribute waits; a page the player
picks in a visit is never changed for them. The footer under the columns says what the
focused sheet still asks: the attribute first, else "2 skill points · Tab opens Skills"
(`(Y)` on a pad; on Skills just "2 skill points to spend"), and "No choices pending" only
when both are zero. The Skills page tells every distance in steps and explains the unit
once, quietly, under the description ("1 step = half a floor tile").

Reserve the lower part of a future **expanded character view** for a scrolling
spell list above a fixed hotkey bar. Selecting one sheet could open that view
and return to the same page and focus. Three spell lists would compete for
height with seven attributes and make controller scrolling ambiguous. Keep
the party view for comparison and spending points. Show spell controls once
there are spells to assign.

## Level-up indicator

Keep the [level-up cue](../src/main/level_up_indicator.gd) at bottom centre,
above the run notice when one is present. Shift it aside for the hero,
other actors, active ground fields and rising loot callouts. A double gold
chevron sparkles on a gain, then pulses once a second. Only the chevrons change brightness so the count and key stay
legible. Show the count for each owner below the key.

Count all pending levels on one gold badge. Add a sea-glass diamond when
an echo can extend its record. A steel padlock and “clear the room first”
replace the chevrons and shortcut when the optional rule blocks spending.
The lock stays still. Both Controls pages list **C / RB · Character sheets**.

## Loot presentation needs

Run loot ships with plain placeholders, drawn from the shared theme and simple
shapes, for the visual pass to replace. The rules
([Run Loot](game-design.md#run-loot)) do not depend on any of them.

| What | Where |
| --- | --- |
| Floor marker: an inked gold diamond for a charm, a square for an item | `LootPickup._draw()` in [loot_pickup.gd](../src/loot/loot_pickup.gd) |
| Pickup panel with name, kind, replacement and take meter. Expand the effect only on the nearest card within 180 px. Keep the unit and number together and move cards clear of the HUD | `LootPickup._build_panel()` |
| Floating charm name where a charm fired, one at a time | [loot_callout.gd](../src/loot/loot_callout.gd) |
| Salve Knot heal and Splinter burst, which reuse the Mend `+N` effect and the Staff splash sparks and could use their own | `HeroActor._salve_echo()` and `_splinter()` |
| `Missing · <charm> helps` on a Trial chip | `Main._loot_assist_suffix()` |
| Charm diamond, name and recharge | [ActionBar](../src/ui/action_bar.gd) and Full diagnostics |
| Fixed F slot with Empty, held name or spent state | `ActionBar._draw_loot()` and `Main._update_loot_hud()` |
| `<item name>!`, `No one needs healing`, or `Nothing to interrupt` at the hero, replacing any charm callout | `Main._on_item_used()` and `_on_item_refused()` |
| Rally Flask `+N` on each healed actor, reusing the Mend effect. Hush Powder has no area effect of its own: only the callout and each caster's `INTERRUPTED` | `HeroActor._drink_rally_flask()` and `_throw_hush_powder()` |
| `F / LB · Use held item` row on the shared Controls page | `court_menu.gd` `_build_guide()` |
| `Loot on floor` in the run line | `Main._room_line_suffix()` |

A pickup must read as loot, never as an enemy or a telegraph: no red or orange
damage cue and no white ring. Kind must not rely on colour alone. Pickups sit
above the floor and below every actor.

## Field drops

Drops are two 2×2-pixel sprites with an ink contour, a stepped floor shadow and
a pale ring that pulses with a four-step bob: a sea-glass heart with a brass
core (no orange: that is incoming fire), and a cobalt bell, drawn in code with no text. Keep them off the brass
diamond and square of charms and items. A frozen enemy wears a pale ice shell
with a crown of three shards; the shard crown, not the tint, is what marks it.
