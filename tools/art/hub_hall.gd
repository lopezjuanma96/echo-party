extends "res://tools/art/court.gd"
## The camera holds the whole hall in view. Bake the woodwork, textiles and
## lamplight together, leaving every station and guide mark to the live scene.
## Coordinates start at the top left of HubWorld.VIEW, at two world pixels per texel.

const WALNUT := Color("533442")
const OAK := Color("8d5445")
const HONEY := Color("c48755")
const EDGE := Color("e2ad65")
const DAMASK := Color("74304e")
const WINE := Color("431f3b")
const SILK := Color("94415a")
const THREAD := Color("cc905b")
const SHADOW := Color("251c35")
const MASONRY := Color("594958")
const CAP := Color("97776e")


func draw() -> Error:
	_atlas = Image.create_empty(640, 360, false, Image.FORMAT_RGBA8)
	_boards()
	_runner()
	_panelling()
	# The upper alcove holds the Echo Stones and the two memorials.
	for x in [50, 120, 242, 332]:
		_banner(x, 8)
	_shelf(144, 8)
	_shelf(558, 8)
	for x in [20, 210, 358, 620]:
		_lamp(x, 33)
	for x in [22, 618]:
		_lamp(x, 266)
	_bench(58, 309)
	_bench(456, 309)
	_shelf(545, 284)
	for x in [36, 136, 438, 609]:
		_planter(x, 325)
	_writing_desk(280, 302)
	for x in [257, 385]:
		_lamp(x, 316)
	return _atlas.save_png("res://assets/art/hub_hall.png")


func _boards() -> void:
	_atlas.fill(INK)
	var seam := Color("563746")
	var shades := [Color("815451"), Color("875854"), Color("845450"), Color("7b5050")]
	_box(0, 15, 640, 330, seam)
	for row in 20:
		var y := 23 + row * 16
		var x := -((row * 47) % 89)
		for col in 9:
			var n := (row * 7 + col * 13 + (row * col) % 17) % 29
			var w := 78 + n
			var wood: Color = shades[n % 4]
			_box(x + 1, y + 1, w - 1, 15, wood)
			_box(x + 2, y + 1, w - 3, 1, wood.lightened(0.085))
			for stud: int in [x + 3, x + w - 4]:
				_box(stud, y + 5, 1, 1, seam)
				_box(stud, y + 12, 1, 1, seam)
			var knot := x + 13 + n * 2
			var grain := wood.darkened(0.09)
			_box(knot - 7, y + 8, 10 + n, 1, grain)
			_box(knot + 5, y + 10, 15, 1, wood.lightened(0.04))
			_box(x + w - 24, y + 4, 13, 1, grain)
			if n % 4 == 1:
				_box(knot, y + 8, 6, 2, grain)
				_box(knot + 2, y + 8, 3, 1, seam)
				_box(knot - 2, y + 6, 10, 1, grain)
			x += w
	# A dark apron at either end, with a narrow brass stringer.
	for y in [47, 311]:
		_box(0, y, 640, 5, WALNUT)
		_box(0, y + 1, 640, 1, HONEY)
		_box(0, y + 3, 640, 1, OAK)
		for x in range(32, 640, 64):
			_diamond(x, y + 2, 5, WALNUT)
			_diamond(x, y + 2, 3, HONEY)
			_diamond(x, y + 2, 2, OAK)


func _runner() -> void:
	# The runner broadens into a landing for the arriving keeper.
	for x in range(64, 610):
		var span := 35 + clampi(x - 415, 0, 36) - clampi(x - 558, 0, 30)
		_box(x, 180 - span, 1, span * 2 + 3, SHADOW)
		_box(x, 181 - span, 1, span * 2 - 2, WINE)
		_box(x, 185 - span, 1, span * 2 - 10, DAMASK)
		for side: int in [-1, 1]:
			var y := 180 + side * span
			_box(x, y - side * 3, 1, 1, THREAD)
			_box(x, y - side * 12, 1, 1, THREAD)
			_box(x, y - side * 14, 1, 1, SILK)
			var step := absi((x % 12) - 6) / 2
			for dy: int in [step, -step]:
				_box(x, y - side * 8 + dy, 1, 1, THREAD)
	for y in range(147, 215, 4):
		_box(57, y + 1, 8, 2, WINE)
		_box(57, y, 8, 1, THREAD)
		_box(60, y - 1, 3, 1, HONEY)
	for x in [66, 73]:
		_box(x, 146, 2, 68, WINE)
		_box(x, 148, 1, 64, THREAD)
	for x in range(96, 480, 32):
		_diamond(x, 180, 14, SILK)
		_diamond(x, 180, 13, DAMASK)
		_diamond(x, 180, 5, WINE)
		_diamond(x, 180, 3, THREAD)
		_diamond(x + 16, 180, 2, SILK)
	# Woven court seal and a second, quieter lozenge under the Gate guide.
	for x in [320, 540]:
		var size := 43 if x == 320 else 34
		_diamond(x, 181, size + 2, SHADOW if x == 320 else DAMASK)
		_diamond(x, 180, size, WINE)
		_diamond(x, 180, size - 2, THREAD)
		_diamond(x, 180, size - 3, DAMASK)
		_diamond(x, 180, size - 7, SILK)
		_diamond(x, 180, size - 9, WINE if x == 320 else DAMASK)
		for axis: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var p := Vector2i(x, 180) + axis * (size - 7)
			_diamond(p.x, p.y, 4, WINE)
			_diamond(p.x, p.y, 2, EDGE)
	_bell(320, 180, 2, THREAD)


func _bell(x: int, y: int, scale: int, thread: Color) -> void:
	var rows := [
		".....####.....", ".....#..#.....", "....######....",
		"...########...", "..###.######..", "..##.#######..",
		"..##.####.##..", "..######.###..", ".########.###.",
		".#######.####.", "#######.######", "..............",
		".....####.....", "......##......",
	]
	for i in rows.size():
		for j in rows[i].length():
			if rows[i][j] == "#":
				_box(x + (j - 7) * scale, y + (i - 7) * scale, scale, scale, thread)


func _panelling() -> void:
	# Recessed masonry above a timber dado, with short stepped shadows.
	_box(0, 0, 640, 36, SHADOW)
	for row in 3:
		for col in 21:
			var x := col * 32 - 16 * (row % 2)
			var y := row * 9
			_box(x, y, 31, 8, MASONRY)
			_box(x + 1, y, 29, 1, Color("705b64"))
	_box(0, 0, 640, 5, INK)
	_box(0, 2, 640, 1, CAP)
	for y in [27, 330]:
		_box(0, y, 640, 11, INK)
		_box(0, y + 1, 640, 7, WALNUT)
		_box(0, y + 1, 640, 1, HONEY)
		_box(0, y + 3, 640, 2, OAK)
		_box(0, y + 7, 640, 1, OAK)
		for x in range(0, 640, 32):
			_box(x, y, 4, 9, SHADOW)
			_box(x + 1, y + 1, 2, 6, CAP)
	_box(0, 341, 640, 19, INK)
	for x in [0, 627]:
		_box(x, 0, 13, 341, INK)
		for y in range(1, 339, 20):
			_box(x + 1, y, 11, 19, WALNUT)
			_box(x + 2, y, 8, 16, MASONRY)
			_box(x + 2, y, 8, 1, CAP)
			_box(x + 2, y, 1, 13, CAP)
	for x in [0, 616]:
		for y in [0, 92, 220, 315]:
			_origin = Vector2i(x, y)
			_pillar(24)
	_origin = Vector2i.ZERO
	# Darken the eaves without tinting the room's occupants.
	for y in range(37, 331):
		for x in 640:
			var edge := mini(mini(x, 639 - x), mini(y - 37, 330 - y))
			if edge < 40:
				var shade := 0.06 * (7 - edge / 6)
				_atlas.set_pixel(x, y, _atlas.get_pixel(x, y).lerp(INK, shade))


func _banner(x: int, y: int) -> void:
	var cloth := Color("20516a")
	for i in range(-14, 14):
		var h := 44 - absi(i) / 2
		_box(x + i + 2, y + 3, 1, h, SHADOW)
		_box(x + i, y, 1, h, INK)
		_box(x + i, y, 1, h - 2, cloth if absi(i) < 10 else Color("173952"))
		_box(x + i, y + h - 5, 1, 1, EDGE)
	for dx in [-13, 12]:
		_box(x + dx, y, 1, 35, HONEY)
	_box(x - 19, y, 38, 4, INK)
	_box(x - 18, y + 1, 36, 1, EDGE)
	_box(x - 18, y + 2, 36, 1, BRONZE)
	for dx in [-17, 17]:
		_diamond(x + dx, y + 2, 2, EDGE)
	for dx in [-10, 6]:
		_box(x + dx, y - 1, 4, 10, Color("183a54"))
		_box(x + dx, y, 3, 7, Color("37738a"))
	_bell(x, y + 21, 1, EDGE)
	_diamond(x, y + 33, 2, EDGE)


func _shelf(x: int, y: int) -> void:
	_box(x - 1, y + 3, 51, 44, SHADOW)
	_box(x, y, 48, 44, INK)
	_box(x + 1, y + 1, 46, 42, OAK)
	_box(x + 3, y + 3, 42, 38, SHADOW)
	_box(x + 1, y + 2, 1, 38, HONEY)
	for i in 4:
		var top := y + 1 + 13 * i
		_box(x + 1, top, 46, 3, WALNUT)
		_box(x + 1, top, 46, 1, HONEY)
		if i == 0:
			continue
		var covers := [Color("436b76"), CAP, Color("8c3952"), OAK, Color("72648a")]
		for j in 10:
			var left := x + 4 + j * 4
			var n := (x + i * 7 + j * 3 + j * i) % 13
			var h := 6 + n % 4
			if n == 0:
				continue
			_box(left, top - h, 3, h, covers[n % 5])
			_box(left, top - h + 1, 2, 1, EDGE if n % 3 else CAP)
			_box(left, top - 2, 3, 1, WALNUT)


func _bench(x: int, y: int) -> void:
	_box(x, y + 16, 64, 5, SHADOW)
	for dx in [3, 53]:
		_box(x + dx, y + 7, 7, 13, INK)
		_box(x + dx + 1, y + 7, 5, 11, OAK)
		_box(x + dx + 1, y + 13, 2, 5, HONEY)
	_box(x, y, 64, 14, INK)
	_box(x + 1, y + 1, 62, 12, WALNUT)
	for dy in [1, 6]:
		_box(x + 1, y + dy, 62, 4, OAK)
		_box(x + 2, y + dy, 60, 1, HONEY)
		for dx in [5, 56]:
			_box(x + dx, y + dy + 1, 2, 2, WALNUT)
	# A folded throw over one end.
	_box(x + 40, y - 1, 12, 17, INK)
	_box(x + 41, y, 10, 15, Color("347083"))
	_box(x + 41, y + 10, 10, 5, Color("25435e"))
	_box(x + 41, y + 12, 10, 1, EDGE)
	for dx in range(41, 51, 3):
		_box(x + dx, y + 15, 1, 2, HONEY)


func _planter(x: int, y: int) -> void:
	_box(x - 10, y - 2, 20, 4, SHADOW)
	_box(x - 7, y - 13, 14, 13, INK)
	_box(x - 6, y - 12, 12, 11, WALNUT)
	_box(x - 6, y - 12, 8, 9, BRONZE)
	_box(x - 4, y - 10, 2, 6, HONEY)
	_box(x - 9, y - 14, 18, 5, INK)
	_box(x - 8, y - 13, 16, 3, OAK)
	_box(x - 8, y - 13, 16, 1, EDGE)
	for side: int in [-1, 1]:
		for j in 3:
			var dx := x + side * (10 - j * 4)
			var dy := y - 18 - j * 4
			for i in 6:
				var px := dx - side * (i + 1) / 2
				_box(px - 3, dy + i, 7, 6, SHADOW)
				_box(px - 2, dy + i, 5, 5, Color("296064"))
				_box(px - 2, dy + i, 2, 3, Color("639876"))
			_box(dx - 2, dy, 4, 2, Color("a0b477"))


func _lamp(x: int, y: int) -> void:
	# Low, broad spill across the boards and a smaller halo on the glass.
	for j in range(maxi(0, y - 86), mini(331, y + 94)):
		for i in range(maxi(0, x - 120), mini(640, x + 120)):
			var d := Vector2((i - x) * 0.75, j - y - 4).length()
			var spill := 0.48 * pow(maxf(0, 1.0 - d / 90.0), 2)
			var halo := maxf(0, 1.0 - Vector2(i - x, j - y + 10).length() / 27.0)
			var strength := snappedf(spill + halo * halo * 0.56, 0.018)
			_atlas.set_pixel(i, j, _atlas.get_pixel(i, j).lerp(GOLD, strength))
	_box(x - 11, y + 5, 22, 5, SHADOW)
	_box(x - 9, y + 4, 18, 5, WALNUT)
	_box(x - 5, y - 6, 10, 12, INK)
	_box(x - 3, y - 5, 6, 10, BRONZE)
	_box(x - 3, y - 4, 2, 8, HONEY)
	_box(x - 8, y + 2, 16, 5, INK)
	_box(x - 7, y + 3, 14, 2, OAK)
	_box(x - 6, y + 3, 11, 1, EDGE)
	_box(x - 8, y - 18, 16, 16, INK)
	_box(x - 7, y - 17, 14, 13, BRASS)
	_box(x - 5, y - 16, 10, 11, GOLD)
	_box(x - 3, y - 15, 6, 9, IVORY)
	for dx in [-6, 4]:
		_box(x + dx, y - 17, 2, 13, BRONZE)
		_box(x + dx, y - 16, 1, 11, HONEY)
	for dy in [-19, -5]:
		_box(x - 10, y + dy, 20, 4, INK)
		_box(x - 9, y + dy + 1, 18, 2, BRONZE)
		_box(x - 8, y + dy + 1, 16, 1, EDGE)
	for i in 5:
		_box(x - 8 + i, y - 20 - i, 16 - 2 * i, 1, INK)
		_box(x - 6 + i, y - 20 - i, 12 - 2 * i, 1, OAK)
		_box(x - 6 + i, y - 20 - i, 2, 1, HONEY)
	_diamond(x, y - 25, 3, INK)
	_diamond(x, y - 25, 2, BRASS)


func _writing_desk(x: int, y: int) -> void:
	_box(x, y + 22, 80, 6, SHADOW)
	for dx in [4, 69]:
		_box(x + dx, y + 16, 7, 11, INK)
		_box(x + dx + 1, y + 17, 5, 9, OAK)
		_box(x + dx + 1, y + 23, 5, 1, EDGE)
	_box(x, y, 80, 21, INK)
	_box(x + 1, y + 1, 78, 18, WALNUT)
	for i in 3:
		_box(x + 1, y + 1 + i * 5, 78, 4, OAK)
		_box(x + 1, y + 1 + i * 5, 78, 1, HONEY)
	_box(x + 1, y + 17, 78, 1, HONEY)
	# A stack of journals and a route marked on an unrolled chart.
	for i in 3:
		var left := x + 5 + (i % 2) * 3
		var top := y + 6 - 4 * i
		_box(left, top, 15, 8, INK)
		_box(left + 1, top + 1, 13, 6, DAMASK if i == 1 else Color("255169"))
		_box(left + 2, top + 5, 12, 1, EDGE)
	_box(x + 29, y + 3, 29, 11, WALNUT)
	_box(x + 30, y + 2, 27, 11, Color("d7b880"))
	for dx in [29, 55]:
		_box(x + dx, y + 1, 3, 13, HONEY)
		_box(x + dx, y + 1, 2, 11, Color("efd099"))
	for i in 6:
		_box(x + 34 + i * 3, y + 9 - i + i % 2, 2, 1, OAK)
	_diamond(x + 51, y + 5, 2, WALNUT)
	# Inkwell and quill.
	for i in 8:
		_box(x + 67 + i, y + 7 - i, 3, 2, WALNUT)
		_box(x + 67 + i, y + 6 - i, 2, 2, LIGHT)
	_box(x + 63, y + 7, 8, 6, INK)
	_box(x + 64, y + 8, 5, 3, STONE)
	_box(x + 64, y + 7, 6, 1, HONEY)
