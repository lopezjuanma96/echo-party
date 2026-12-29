extends "res://tools/art/court.gd"

const ZoneArt := preload("res://src/main/zone_art.gd")
var _iron := false
var _rim: Color
var _floor: Color


func generate(zone: StringName) -> Error:
	var style: Dictionary = ZoneArt.STYLES[zone]
	_iron = zone == &"ember_foundry"
	_rim = style.rim
	_floor = style.floor
	_build()
	var shades := {
		NIGHT.to_rgba32(): Color("2c1f35" if _iron else "152c44"),
		SLATE.to_rgba32(): Color("483448" if _iron else "25445c"),
		STONE.to_rgba32(): Color("795258" if _iron else "376178"),
		RIM.to_rgba32(): Color("aa7970" if _iron else "6195a3"),
		LIGHT.to_rgba32(): _rim,
	}
	for y in range(128, 256):
		for x in 256:
			var key := _atlas.get_pixel(x, y).to_rgba32()
			if shades.has(key):
				_atlas.set_pixel(x, y, shades[key])
	return _atlas.save_png("res://assets/art/%s.png" % style.atlas)


func _paving() -> void:
	var seam := _floor.darkened(0.13)
	var lip := _floor.lightened(0.08)
	_box(0, 0, 256, 128, seam)
	for row in 4:
		for col in 4:
			var x := col * 64
			var y := row * 32
			var shade := _floor.darkened(0.015 * ((col + row * 3) % 4))
			_box(x + 1, y + 1, 63, 31, shade)
			_box(x + 2, y + 1, 60, 1, lip)
			if _iron:
				for bolt in [3, 59]:
					_box(x + bolt, y + 4, 2, 2, seam)
					_box(x + bolt, y + 4, 2, 1, lip)
				if (row + col * 3) % 4 == 1:
					for i in 3:
						_box(x + 26, y + 14 + i * 3, 12, 1, seam)
			else:
				var joint := x + 16 + 32 * (row % 2)
				_box(joint, y + 1, 1, 31, seam)
				_box(joint + 1, y + 2, 1, 18, lip)
				for i in 4:
					_box(joint - 4 + i * 2, y + 31 - i % 2, 3, 2, seam)
				if (row + col) % 3 == 0:
					_box(x + 18, y + 21, 7, 1, lip)
					_box(x + 28, y + 23, 4, 1, lip)


func _wall() -> void:
	super()
	for y in [8, 48]:
		_box(1, y, 7, 10, NIGHT)
		_inset(4, y + 5)


func _pillar(size: int) -> void:
	super(size)
	var x := size / 2
	var y := (size - 11) / 2
	_box(x - 7, y - 5, 14, 9, NIGHT)
	_inset(x, y)
	if not _iron:
		for i in 4:
			_box(3 + i * 2, 3, 2, 3 + i * 5 % 8, Color("267370"))


func _gate(open: bool) -> void:
	super(open)
	for y in [4, 92]:
		_inset(15, y)


func _inset(x: int, y: int) -> void:
	if _iron:
		for i in [-2, 0, 2]:
			_box(x + i, y - 3, 2, 6, INK)
			_box(x + i, y - 2, 1, 4, Color("ee641f"))
			_box(x + i, y - 2, 1, 1, GOLD)
	else:
		for i in 3:
			_box(x - i - 1, y - 3 + i * 2, 2 + i * 2, 2, _rim)
		_box(x - 2, y + 3, 4, 1, RIM)
