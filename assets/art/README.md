# Original art

All PNGs here are first-party Echo Party artwork under the repository's
[MIT license](../../LICENSE). The pixel layouts are drawn by hand in text
and rendered with Godot's Image API. No external images, fonts, models or
packages are inputs.

| Output | Editable source | Contents |
| --- | --- | --- |
| `court.png` | [court.gd](../../tools/art/court.gd) | 256×256 atlas of flagstones, inlays, walls, shadows, pillars, gates and exit chevrons |
| `roster_icons.png` | [roster_icons.gd](../../tools/art/roster_icons.gd) | Echo Anchor, interrupt, area, sustain and range in 16×16 cells |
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

[Arena](../../src/main/arena.gd) reads regions of the court atlas in art
pixels. Keep these rectangles in sync with the origins in `Court.draw()`.
The paving repeats every eight by four tiles. The walls and battlement
shadows repeat every two tiles and rotate around the court.

[Sheet](../../tools/art/sheet.gd) defines the shared palette, strokes exposed
edges and packs frames left to right. Each character in a row paints one pixel.
A dot skips the pixel. Layer positions are relative to the cell centre. See
[art direction](../../docs/art-direction.md) for scale and animation order.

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
