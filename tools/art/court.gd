extends RefCounted
## Bell Court atlas. Coordinates here are art pixels, two world pixels each.

const INK := Color("101126")
const NIGHT := Color("191937")
const SLATE := Color("333361")
const STONE := Color("4a547f")
const RIM := Color("788bb5")
const LIGHT := Color("adc7dc")
const BRONZE := Color("925337")
const BRASS := Color("f4aa37")
const GOLD := Color("ffe376")
const IVORY := Color("fff4d6")

var _atlas := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
var _origin := Vector2i.ZERO


func draw() -> Error:
	_build()
	return _atlas.save_png("res://assets/art/court.png")


func _build() -> void:
	_paving()
	_origin = Vector2i(0, 128)
	_wall()
	_origin = Vector2i(16, 128)
	_pillar(32)
	_origin = Vector2i(48, 128)
	_pillar(48)
	_origin = Vector2i(16, 176)
	_shadow()
	_origin = Vector2i(96, 128)
	_gate(false)
	_origin = Vector2i(128, 128)
	_gate(true)
	_origin = Vector2i(160, 128)
	_seal()
	_origin = Vector2i(0, 240)
	_band()
	_origin = Vector2i(128, 224)
	_chevrons()


func _box(x: int, y: int, w: int, h: int, color: Color) -> void:
	_atlas.fill_rect(Rect2i(_origin + Vector2i(x, y), Vector2i(w, h)), color)


func _diamond(cx: int, cy: int, radius: int, color: Color) -> void:
	for y in range(-radius, radius):
		var half := radius - (y if y >= 0 else -y - 1)
		_box(cx - half, cy + y, half * 2, 1, color)


func _paving() -> void:
	# Stagger the joints and wrap the cut stones onto the opposite edge.
	var seam := Color("566583")
	var lip := Color("7284a3")
	var shades := [Color("657696"), Color("687b9c"), Color("637594"), Color("617393")]
	var courses := [[64, 32, 64, 32, 32, 32], [32, 32, 32, 64, 32, 64],
			[32, 64, 32, 32, 64, 32], [64, 32, 32, 32, 32, 64]]
	_box(0, 0, 256, 128, seam)
	for row in 4:
		var x := -16 * (row % 2)
		var y := row * 32
		for col in 6:
			var w: int = courses[row][col]
			var index := row * 6 + col
			for left: int in [x, x + 256]:
				if left >= 256:
					continue
				var shade: Color = shades[(index * 7 + col / 2) % 4]
				_box(left + 1, y + 1, w - 1, 31, shade)
				_box(left + 2, y + 1, w - 3, 1, lip)
				_box(left + 1, y + 2, 1, 12 + index % 7, lip)
				_box(left + w - 1, y + 31, 1, 1, seam)
				var chip := left + 3 + (index * 13) % (w - 10)
				_box(chip, y + 1, 4, 1, shade)
				_box(chip + 1, y + 2, 2, 1, lip)
				if index % 3 == 1:
					_box(chip, y + 26, 4, 1, lip)
					_box(chip - 2, y + 28, 2, 1, lip)
				if index in [2, 7, 15, 22]:
					for i in 5:
						var dx: int = [0, 2, 3, 2, 4][i]
						_box(left + 1 + i * 2, y + 13 + dx, 2, 2, seam)
						_box(left + 1 + i * 2, y + 15 + dx, 2, 1, lip)
			x += w


func _wall() -> void:
	# A course of coping stones above the foot of the wall and its shadow.
	_box(0, 0, 16, 64, Color(INK, 0.16))
	_box(0, 0, 12, 64, Color(INK, 0.28))
	_box(0, 0, 9, 64, INK)
	for i in 4:
		var y := i * 16
		_box(0, y + 1, 8, 15, NIGHT)
		_box(0, y + 1, 5, 14, SLATE if i != 2 else STONE)
		_box(0, y + 1, 6, 1, RIM)
		_box(4, y + 2, 1, 11, STONE)
		_box(6, y + 3, 1, 12, SLATE)
		_box(1, y + 3 + i, 2, 1, STONE)
	_box(0, 25, 12, 14, INK)
	_box(0, 26, 10, 12, SLATE)
	_box(0, 26, 10, 2, RIM)
	_box(0, 28, 8, 7, STONE)
	_diamond(4, 32, 4, NIGHT)
	_diamond(4, 32, 2, LIGHT)


func _shadow() -> void:
	# Stepped silhouettes of battlements on the paving beside the wall.
	var shade := Color(INK, 0.18)
	_box(0, 0, 18, 64, shade)
	for step in 6:
		_box(18 + step * 5, 21 + step * 2, 5, 22, shade)
	_box(18, 17, 5, 4, shade)
	_box(18, 43, 5, 4, shade)


func _pillar(size: int) -> void:
	# The cap, fluted shaft and plinth all fit inside the solid square.
	var cap := size - 11
	var mid := size / 2
	_box(0, 0, size, size, INK)
	_box(1, cap, size - 2, 9, SLATE)
	_box(1, size - 5, size - 2, 2, STONE)
	_box(2, size - 5, size - 4, 1, RIM)
	_box(2, cap, size - 4, 6, NIGHT)
	for x in range(3, size - 3, 4):
		_box(x, cap, 2, 5, SLATE)
		_box(x, cap + 2, 1, 3, STONE)
	_box(1, 1, size - 2, cap, STONE)
	_box(1, cap - 2, size - 2, 3, SLATE)
	_box(1, 1, size - 2, 2, LIGHT)
	_box(1, 3, 2, cap - 5, RIM)
	_box(2, cap - 3, size - 4, 1, RIM)
	_box(4, 4, size - 8, cap - 9, NIGHT)
	_box(5, 5, size - 10, cap - 11, SLATE)
	_box(5, 5, size - 10, 1, INK)
	for x: int in [2, size - 4]:
		for y: int in [2, cap - 5]:
			_box(x, y, 2, 2, LIGHT)
	var cy := cap / 2
	var r := 5 if size == 32 else 11
	_diamond(mid, cy, r, RIM)
	_diamond(mid, cy - 1, r - 1, NIGHT)
	_diamond(mid, cy - 1, r - 3, STONE)
	if size == 48:
		_diamond(mid, cy - 1, 5, SLATE)
		_diamond(mid, cy - 1, 2, LIGHT)
	_box(mid - 3, cap - 3, 6, 6, INK)
	_box(mid - 2, cap - 3, 4, 5, STONE)
	_box(mid - 2, cap - 3, 4, 1, LIGHT)


func _gate(open: bool) -> void:
	if open:
		# Bands of light cross the recessed threshold.
		_box(0, 0, 32, 96, Color("204353"))
		_box(2, 1, 30, 94, Color("287c80"))
		_box(5, 2, 27, 92, Color("4ce2bc"))
		_box(9, 3, 23, 90, Color("93f8cf"))
		_box(23, 4, 9, 88, IVORY)
		for y in range(8, 96, 8):
			_box(2, y, 12 + y % 3 * 3, 1, Color("49c7ad"))
		for y in [14, 38, 62]:
			_origin += Vector2i(4, y)
			_chevrons()
			_origin -= Vector2i(4, y)
	else:
		_box(0, 0, 32, 96, INK)
		for y in range(0, 96, 8):
			_box(1, y + 1, 30, 7, SLATE)
			_box(1, y + 1, 30, 1, STONE)
		# Portcullis with two iron rails and a central keyhole.
		for y in range(4, 96, 8):
			_box(5, y - 2, 27, 5, INK)
			_box(8, y - 1, 24, 2, STONE)
			_box(7, y, 25, 1, RIM)
			_box(3, y - 1, 3, 3, INK)
		for x in [12, 25]:
			_box(x - 1, 0, 7, 96, INK)
			_box(x, 1, 4, 94, SLATE)
			_box(x, 1, 1, 94, RIM)
			for y in range(4, 96, 8):
				_box(x + 1, y - 1, 2, 2, LIGHT)
		_diamond(19, 48, 13, INK)
		_diamond(19, 48, 11, BRONZE)
		_diamond(19, 47, 9, BRASS)
		_box(16, 43, 6, 5, INK)
		_box(17, 48, 4, 4, INK)
	for y in [0, 88]:
		_box(0, y, 32, 8, INK)
		_box(1, y + 1, 31, 5, SLATE)
		_box(1, y + 1, 31, 1, LIGHT)
		_box(3, y + 2, 27, 2, STONE)
		for x in [4, 26]:
			_box(x, y + 2, 2, 2, GOLD if open else RIM)


func _chevrons() -> void:
	for x in [1, 10]:
		for y in range(-9, 9):
			var dx := 8 - (y if y >= 0 else -y - 1)
			_box(x + dx, y + 10, 6, 1, INK)
			if dx > 0:
				_box(x + dx + 1, y + 10, 3, 1, GOLD)


func _seal() -> void:
	# Inlaid bell, broken along the same fault as the title bell.
	_diamond(48, 48, 48, INK)
	_diamond(48, 48, 46, LIGHT)
	_diamond(48, 48, 45, Color.TRANSPARENT)
	_diamond(48, 48, 41, INK)
	_diamond(48, 48, 40, Color.TRANSPARENT)
	for p: Vector2i in [Vector2i(48, 10), Vector2i(48, 86), Vector2i(10, 48), Vector2i(86, 48)]:
		_diamond(p.x, p.y, 5, INK)
		_diamond(p.x, p.y, 2, LIGHT)
	_box(44, 23, 8, 8, INK)
	_box(46, 25, 4, 4, Color.TRANSPARENT)
	_diamond(48, 66, 6, INK)
	for y in 32:
		var half := 14 - maxi(0, 6 - y) + maxi(0, y - 24)
		_box(48 - half, y + 30, half * 2, 1, INK)
	_box(26, 60, 44, 4, INK)
	_box(30, 58, 36, 2, Color.TRANSPARENT)
	_box(36, 36, 24, 2, Color.TRANSPARENT)
	_box(39, 40, 3, 12, Color.TRANSPARENT)
	for i in 9:
		_box(51 + absi(4 - i), 47 + 2 * i, 3, 2, Color.TRANSPARENT)


func _band() -> void:
	for y in [2, 12]:
		_box(0, y, 128, 2, INK)
		_box(0, y + 2, 128, 1, LIGHT)
	for x in [32, 96]:
		_diamond(x, 8, 8, INK)
		_diamond(x, 8, 5, Color.TRANSPARENT)
		_diamond(x, 8, 3, INK)
		for dx in [10, 45]:
			_box((x + dx) % 128, 7, 9, 2, INK)
