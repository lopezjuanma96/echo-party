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
var _cell: Image
var _strip: Image


func _init(frames: int, size: int = 32) -> void:
	_cell = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	_strip = Image.create_empty(size * frames, size, false, Image.FORMAT_RGBA8)


func paint(x: int, y: int, rows: Array) -> void:
	var origin := _cell.get_size() / 2 + Vector2i(x, y)
	for row in rows.size():
		var line: String = rows[row]
		for col in line.length():
			var key := line[col]
			if key != ".":
				var ink := Color(PALETTE[remap.get(key, key)])
				_cell.set_pixelv(origin + Vector2i(col, row), ink)


func finish(frame: int, shadow_width: int = 0, baseline: int = 12) -> void:
	var size := _cell.get_size()
	var offset := Vector2i(frame * size.x, 0)
	var centre := offset + size / 2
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
				_strip.set_pixelv(offset + pixel + side, edge)
	_strip.blit_rect_mask(_cell, _cell, Rect2i(Vector2i.ZERO, size), offset)
	_cell.fill(Color.TRANSPARENT)


func save(id: String) -> Error:
	return _strip.save_png("res://assets/art/%s.png" % id)
