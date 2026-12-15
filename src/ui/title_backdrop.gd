extends Node2D
## A 320×180 miniature of the Bell Court. The skyline is static, with the
## existing two-frame idle poses on top so the court only needs drawing once.

const INK := Color("101126")
const NIGHT := Color("191937")
const SLATE := Color("333361")
const RIM := Color("6676a6")
const BRASS := Color("f4aa37")
const GOLD := Color("ffe376")
const LIGHT := Color("fff4d6")
const MINT := Color("c0ffef")


func _ready() -> void:
	_keeper("echo_vanguard", Vector2(186, 115), 1.75)
	_keeper("echo_arcanist", Vector2(263, 114), 1.75)
	_keeper("novice", Vector2(222, 121), 2.25)


func _keeper(id: String, center: Vector2, magnification: float) -> void:
	var path := "res://assets/art/%s.png" % id
	if not ResourceLoader.exists(path):
		return
	var actor := Sprite2D.new()
	actor.texture = load(path)
	actor.hframes = actor.texture.get_width() / 32
	actor.position = center
	actor.scale = Vector2.ONE * magnification
	actor.flip_h = center.x > 222
	add_child(actor)
	var idle := actor.create_tween().set_loops()
	idle.tween_property(actor, "frame", 1, 0.0).set_delay(0.5)
	idle.tween_property(actor, "frame", 0, 0.0).set_delay(0.5)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 180), NIGHT)
	for i in 5:
		var sky: Color = [Color("242552"), Color("343679"), Color("455198"),
				Color("597bb1"), Color("76acc4")][i]
		draw_rect(Rect2(115, 14 + 17 * i, 205, 102), sky)
	for i in 68:
		var x := 125 + (i * 71) % 188
		var y := (i * i * 7 + i * 3) % 75
		draw_rect(Rect2(x, y, 1, 1), RIM if i % 3 else MINT)
	for point: Vector2 in [Vector2(170, 28), Vector2(255, 14), Vector2(267, 53), Vector2(152, 60)]:
		_star(point, MINT)
	_moon()
	_skyline()
	_court()
	_arch()
	_bell()
	for point: Vector2 in [Vector2(163, 98), Vector2(201, 83), Vector2(241, 116),
			Vector2(275, 87), Vector2(282, 137), Vector2(156, 145), Vector2(247, 158)]:
		_star(point, GOLD)


func _star(point: Vector2, color: Color) -> void:
	draw_rect(Rect2(point - Vector2(0, 2), Vector2(1, 5)), color)
	draw_rect(Rect2(point - Vector2(1, 0), Vector2(3, 1)), color)


func _moon() -> void:
	for radius in [44, 39, 35]:
		var color := MINT if radius == 35 else Color(MINT, 0.12)
		for row in range(-radius, radius):
			var half := roundi(sqrt(radius * radius - pow(row + 0.5, 2)))
			draw_rect(Rect2(222 - half, 56 + row, half * 2, 1), color)
	for cloud: Vector2 in [Vector2(161, 45), Vector2(236, 61), Vector2(180, 74)]:
		draw_rect(Rect2(cloud, Vector2(43, 2)), Color("8ed5d9"))
		draw_rect(Rect2(cloud + Vector2(15, -2), Vector2(14, 2)), Color("8ed5d9"))
		draw_rect(Rect2(cloud + Vector2(-12, 3), Vector2(31, 1)), MINT)


func _skyline() -> void:
	for i in 32:
		var x := 125 + i * 6
		var h := (i * 17) % 15
		draw_rect(Rect2(x, 88 - h, 7, 42 + h), Color("526799"))
		if i % 3 == 1:
			draw_rect(Rect2(x + 2, 80 - h, 2, 9), Color("526799"))
	# Rooftops and the broken aqueduct behind the procession.
	for tower: Vector2i in [Vector2i(161, 58), Vector2i(184, 71), Vector2i(253, 73),
			Vector2i(274, 57), Vector2i(288, 80)]:
		var x := tower.x
		var y := tower.y
		draw_rect(Rect2(x - 6, y, 12, 125 - y), SLATE)
		draw_rect(Rect2(x - 7, y, 14, 2), NIGHT)
		draw_rect(Rect2(x, y - 19, 1, 18), SLATE)
		for step in 8:
			draw_rect(Rect2(x - step, y - 16 + step * 2, step * 2 + 1, 2), SLATE)
		for dx in [-3, 2]:
			draw_rect(Rect2(x + dx, y + 5, 2, 5), GOLD)
			draw_rect(Rect2(x + dx, y + 14, 2, 3), RIM)
	for i in 11:
		var x := 141 + 16 * i
		var y := 91 + (i % 4) * 2
		draw_rect(Rect2(x, y, 16, 4), SLATE)
		draw_rect(Rect2(x, y, 5, 36), SLATE)
		draw_rect(Rect2(x, y + 4, 8, 3), SLATE)
		draw_rect(Rect2(x + 13, y + 4, 3, 3), SLATE)


func _court() -> void:
	draw_rect(Rect2(110, 124, 210, 56), INK)
	for row in 6:
		var y := 124 + row * 9
		for column in 9:
			var x := 107 + column * 26 + row % 2 * 13
			var shade := SLATE if row < 3 else NIGHT
			draw_rect(Rect2(x, y, 25, 8), shade)
			draw_rect(Rect2(x, y, 25, 1), RIM if row < 3 else SLATE)
			draw_rect(Rect2(x + (column * 7 + row) % 13, y + 2, 7, 1), Color(RIM, 0.42))
	for i in 28:
		var x := 126 + (i * 71) % 194
		var h := 3 + (i * 13) % 10
		draw_rect(Rect2(x, 180 - h, 12, h), INK)
		draw_rect(Rect2(x + 2, 178 - h, 3, 3), NIGHT)


func _arch() -> void:
	# Broken masonry frames the playable party and leaves ink behind the type.
	draw_rect(Rect2(0, 0, 135, 180), INK)
	draw_rect(Rect2(0, 0, 129, 180), NIGHT)
	for row in 15:
		var edge := 137 + absi(7 - row) * 2
		for x in [edge - 17, 301]:
			draw_rect(Rect2(x, row * 12, 19, 12), INK)
			draw_rect(Rect2(x + 1, row * 12, 17, 11), NIGHT)
			draw_rect(Rect2(x + (15 if x < 200 else 1), row * 12, 3, 11), SLATE)
			draw_rect(Rect2(x + 4, row * 12, 8, 1), SLATE)
	for i in 10:
		draw_rect(Rect2(136, i * 3, 47 - i * 4, 3), INK)
		draw_rect(Rect2(270 + i * 3, i * 3, 50, 3), INK)
	for x in [130, 294]:
		for y in [32, 111]:
			draw_rect(Rect2(x, y, 26, 5), INK)
			draw_rect(Rect2(x, y, 26, 1), RIM)
			draw_rect(Rect2(x + 2, y + 1, 22, 2), SLATE)
	for i in 14:
		var x := 8 + (i * 53) % 115
		var y := 5 + (i * 37) % 170
		draw_rect(Rect2(x, y, 1, 1), RIM)


func _bell() -> void:
	for i in 5:
		draw_rect(Rect2(282, 2 + i * 4, 4, 5), Color("ad592f"), false, 1.0)
	draw_rect(Rect2(281, 21, 6, 5), BRASS)
	draw_rect(Rect2(281, 44, 6, 5), BRASS)
	for row in 19:
		var half := 9 + maxi(0, row - 12) - maxi(0, 4 - row)
		draw_rect(Rect2(283 - half, 25 + row, half * 2 + 2, 1), INK)
		draw_rect(Rect2(284 - half, 25 + row, half * 2, 1), Color("ad592f"))
		draw_rect(Rect2(284 - half, 25 + row, half, 1), BRASS)
		draw_rect(Rect2(285 - half, 25 + row, 2, 1), GOLD)
	draw_rect(Rect2(274, 30, 20, 1), GOLD)
	draw_rect(Rect2(268, 42, 32, 3), INK)
	draw_rect(Rect2(269, 42, 30, 2), BRASS)
	draw_rect(Rect2(269, 42, 12, 1), GOLD)
	for i in 5:
		draw_rect(Rect2(286 + absi(2 - i), 35 + i * 2, 2, 2), INK)
