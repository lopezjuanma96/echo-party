# Original art

All PNGs here are first-party Echo Party artwork under the repository's
[MIT license](../../LICENSE). The pixel layouts are drawn by hand in text
and rendered with Godot's Image API. No external images, fonts, models or
packages are inputs.

| Output | Editable source | Contents |
| --- | --- | --- |
| `court.png` | [court.gd](../../tools/art/court.gd) | 256×256 atlas of flagstones, inlays, walls, shadows, pillars, gates and exit chevrons |
| `roster_icons.png` | [roster_icons.gd](../../tools/art/roster_icons.gd) | Echo Anchor, interrupt, area, sustain and range in 16×16 cells |
| `spell_icons.png` | [spell_icons.gd](../../tools/art/spell_icons.gd) | Mend, Sanctuary, Guard, Shield Bash, Frost Ring and Meteor in 16×16 cells |
| `bolt.png` | [generate.gd](../../tools/art/generate.gd) | Wand comet, two flight frames |
| `staff_bolt.png` | [generate.gd](../../tools/art/generate.gd) | Staff prism, two flight frames |
| `sling_stone.png` | [generate.gd](../../tools/art/generate.gd) | Sling pebble, two flight frames |
| `dart.png` | [generate.gd](../../tools/art/generate.gd) | Slinger dart, two flight frames |
| `novice.png`, `echo_novice.png` | [heroes.gd](../../tools/art/heroes.gd) | Hood and scarf, active and spectral |
| `vanguard.png`, `echo_vanguard.png` | [heroes.gd](../../tools/art/heroes.gd) | Crested helm and shield, active and spectral |
| `arcanist.png`, `echo_arcanist.png` | [heroes.gd](../../tools/art/heroes.gd) | Prism and hat, active and spectral |
| `mender.png`, `echo_mender.png` | [heroes.gd](../../tools/art/heroes.gd) | Sprouting cowl, active and spectral |
| `drifter.png` | [enemies.gd](../../tools/art/enemies.gd) | Wandering bell and swinging clapper |
| `skitter.png` | [enemies.gd](../../tools/art/enemies.gd) | Scuttling orange shell |
| `slinger.png` | [enemies.gd](../../tools/art/enemies.gd) | Finned diamond |
| `brute.png` | [enemies.gd](../../tools/art/enemies.gd) | Horns, rising fists and recovery |
| `hexcaller.png` | [enemies.gd](../../tools/art/enemies.gd) | Split crown, cast and stun |
| `shieldbearer.png`, `cinderling.png`, `bellringer.png`, `chanter.png`, `burrower.png`, `twin_wisp.png` | [depth_enemies.gd](../../tools/art/depth_enemies.gd) | The six enemies of the later zones, 32×32 cells |
| `hex_totem.png`, `training_dummy.png` | [court_props.gd](../../tools/art/court_props.gd) | Destroy goal and the hub's dummy, 32×32 cells |
| `elite_marks.png` | [depth_enemies.gd](../../tools/art/depth_enemies.gd) | Elite modifier marks in 16×16 cells |
| `depth_icons.png` | [depth_icons.gd](../../tools/art/depth_icons.gd) | 52 emblems for skills, weapons, armour, goals and rewards in 16×16 cells |
| `sunken_cloister.png`, `ember_foundry.png` | [zone_tiles.gd](../../tools/art/zone_tiles.gd) | Zone atlases with the same layout as `court.png` |
| `court_props.png` | [court_props.gd](../../tools/art/court_props.gd) | Room and hub props in 64×64 cells |
| `armoury.png` | [armoury.gd](../../tools/art/armoury.gd) | Paper doll silhouettes for the hero and echoes in 64×64 cells |
| `hub_hall.png` | [hub_hall.gd](../../tools/art/hub_hall.gd) | The hub room, 640×360 |
| `storm_bolt.png`, `orb.png` | [generate.gd](../../tools/art/generate.gd) | Storm Rod bolt and slow orb, two flight frames each |

[Arena](../../src/main/arena.gd) reads regions of the court atlas in art
pixels. Keep these rectangles in sync with the origins in `Court.draw()`.
The paving repeats every eight by four tiles. The walls and battlement
shadows repeat every two tiles and rotate around the court.

The gate lift reuses the 32×96 closed gate at (96, 128). Leave eight rows
at each end for fixed stonework. The remaining 80 rows slide up over the
open portal at (128, 128) in whole art pixels. The
[entry light](../../src/main/threshold_light.gd) draws its own sea-glass
bands, motes and gold chevrons, so it needs no additional texture.

[Sheet](../../tools/art/sheet.gd) defines the shared palette, strokes exposed
edges and packs frames left to right. Each character in a row paints one pixel.
A dot skips the pixel. Layer positions are relative to the cell centre. See
[art direction](../../docs/art-direction.md) for scale and animation order.

### Actor frame map

All 32×32 strips start with idle (0–1) and movement (2–5). The final four
cells always hold the defeat effect. `Sheet.shatter()` samples the idle pixels
on a fixed grid, with tighter spacing for the Skitter and Slinger. On active
heroes only, the four cells immediately before defeat are the dodge roll.

| Sheet | Frames after movement, before roll or defeat |
| --- | --- |
| Novice, Vanguard, Arcanist, Mender and their echoes | 6–7 primary, 8–9 secondary when equipped, 10–11 Mend on Mender. Each pair shows contact then recovery. |
| Drifter, Skitter | 6–7 contact and recovery, 8 approach crouch on Skitter |
| Slinger | 6 tracking, 7 locked, 8–9 release and recoil |
| Brute, Hexcaller | 6–7 wind-up, 8 sustained recovery or stun, 9–10 release and recoil |

Keep the map in sync with [CombatSprite](../../src/actor/combat_sprite.gd)
and each enemy's `_sprite_pose()`. Hurt is an additive-looking tint on the
current frame, so taking a hit leaves a wind-up visible.

### Regeneration

Regenerate from the repository root with Godot 4.7.

```sh
godot --headless --path . --script res://tools/art/generate.gd
godot --headless --editor --path . --quit
git diff -- assets/art
```

Commit source, PNGs and Godot-generated `.png.import` files together. Use
lossless compression and leave mipmap generation off. Godot 4 selects nearest
sampling on the canvas item or through the project default. Leave generated
import metadata to the editor.
