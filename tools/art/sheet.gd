extends RefCounted
## Paint each frame in layers of text pixels. A dot leaves earlier layers intact.
## Coordinates are relative to the centre of the cell, the actor's physics origin.

const PALETTE := {
	"#": "17172d", "d": "343451", "s": "667694", "l": "adc7dc", "i": "fff4d6",
	"b": "243d89", "B": "3467d6", "u": "71b9ff",
	"g": "ad592f", "G": "f4aa37", "y": "ffe376",
	"t": "174964", "T": "188c9b", "c": "4ce2dc", "C": "c0ffef",
	"v": "4a3381", "V": "8056cd", "p": "c9a1ff",
	"r": "551d38", "R": "a12543", "f": "e64345", "F": "ff8471",
	"o": "ee641f", "O": "ffb436",
	"m": "812567", "M": "d03991", "P": "ff87cd",
}

var remap: Dictionary = {}
var offset := Vector2i.ZERO
var _cell: Image
var _strip: Image


func _init(frames: int, size: int = 32) -> void:
	_cell = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	_strip = Image.create_empty(size * frames, size, false, Image.FORMAT_RGBA8)


func paint(x: int, y: int, rows: Array) -> void:
	var origin := _cell.get_size() / 2 + Vector2i(x, y) + offset
	for row in rows.size():
		var line: String = rows[row]
		for col in line.length():
			var key := line[col]
			if key != ".":
				var ink := Color(PALETTE[remap.get(key, key)])
				_cell.set_pixelv(origin + Vector2i(col, row), ink)


func turn(quarters: int) -> void:
	for i in quarters:
		_cell.rotate_90(CLOCKWISE)


## Break the idle silhouette into small chips. Keep the first 6 cells unchanged
## so a portrait can still sample the sheet at the origin.
func shatter(light: String, mid: String, spacing := 3) -> void:
	var start := _strip.get_width() / 32 - 4
	for stage in 4:
		for y in range(2, 30, spacing):
			for x in range(2, 30, spacing):
				var pixel := _strip.get_pixel(x, y)
				if pixel.a < 1.0 or pixel == Color(PALETTE["#"]):
					continue
				var seed := (x * 17 + y * 31 + x * y * 5) % 23
				if seed < [4, 10, 15, 19][stage]:
					continue
				var dx := signi(x - 16) * (stage + 1) * (1 + seed % 2)
				var dy := -stage * (1 + seed % 3) + signi(y - 16) * stage
				var chip := Vector2i(x + dx, y + dy)
				if not Rect2i(1, 1, 28, 28).has_point(chip):
					continue
				var color := Color(PALETTE[light if seed % 3 == 0 else mid])
				_cell.set_pixelv(chip, color)
				if stage < 3:
					_cell.set_pixelv(chip + Vector2i.DOWN, pixel)
				if stage < 2:
					_cell.set_pixelv(chip + Vector2i.RIGHT, color)
		# A small shell may have very few surviving chips. Keep two bright
		# flecks on opposite paths until the last frame.
		paint(-4 - stage * 2, -2 - stage * 3, [light])
		paint(3 + stage * 2, 2 - stage, [mid])
		finish(start + stage)


func finish(frame: int, shadow_width: int = 0, baseline: int = 12) -> void:
	var size := _cell.get_size()
	var dest := Vector2i(frame * size.x, 0)
	var centre := dest + size / 2
	if shadow_width > 0:
		for row in range(-2, 2):
			var inset := 2 if row == -2 or row == 1 else 0
			var start := centre + Vector2i(-shadow_width / 2 + inset, baseline + row)
			_strip.fill_rect(Rect2i(start, Vector2i(shadow_width - 2 * inset, 1)), Color("17172d42"))
	# Four-connected outline keeps the tips of feathers and horns sharp.
	var edge := Color(PALETTE[remap.get("outline", "#")])
	for y in size.y:
		for x in size.x:
			var pixel := Vector2i(x, y)
			if _cell.get_pixelv(pixel).a == 0.0:
				continue
			assert(x > 0 and y > 0 and x < size.x - 1 and y < size.y - 1)
			for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				_strip.set_pixelv(dest + pixel + side, edge)
	_strip.blit_rect_mask(_cell, _cell, Rect2i(Vector2i.ZERO, size), dest)
	_cell.fill(Color.TRANSPARENT)


func save(id: String) -> Error:
	return _strip.save_png("res://assets/art/%s.png" % id)
