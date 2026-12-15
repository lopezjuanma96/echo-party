extends Node2D
## A brief trail from the west across the new room's entry. Arena draws it
## beneath the party and fields. No input, collision or transition callback.

const DURATION := 0.28
const MINT := Color("c0ffef")
const SEA := Color("4ce2dc")
const GOLD := Color("ffe376")

var _age := 0.0


func play(entry: Vector2) -> void:
	position = entry
	_age = 0.0
	modulate.a = 1.0
	show()
	set_process(true)
	queue_redraw()


func stop() -> void:
	hide()
	set_process(false)


func _process(delta: float) -> void:
	_age += delta
	if _age >= DURATION:
		stop()
		return
	modulate.a = 1.0 - smoothstep(0.04, DURATION, _age)
	queue_redraw()


func _draw() -> void:
	var travel := snappedf(96.0 * _age / DURATION, 2.0)
	# Echo the gate's vertical slit of light, closing behind the party.
	var half := snappedf(80.0 * (1.0 - _age / DURATION), 2.0)
	var seam := -206.0 + travel
	draw_rect(Rect2(seam - 8, -half - 6, 16, half * 2 + 12), Color(SEA, 0.56))
	draw_rect(Rect2(seam - 2, -half, 6, half * 2), MINT)
	for row in range(-10, 10):
		var y := row * 8
		if absf(y + 4.0) > half:
			continue
		var length := 264.0 - absf(y + 4.0) * 2.0 + travel
		var start := Vector2(seam, y)
		draw_rect(Rect2(start, Vector2(length, 8)), Color(SEA, 0.20))
		draw_rect(Rect2(start, Vector2(length - 64.0, 8)), Color(MINT, 0.21))
		if row % 3 == 0:
			draw_rect(Rect2(start, Vector2(length - 88.0, 2)), Color(MINT, 0.68))
	# Twin gold chevrons and scattered motes follow the direction of travel.
	for step in range(-7, 7):
		var dx := 14 - absi(step * 2 + 1)
		for x in [20, 36]:
			draw_rect(Rect2(seam + x + dx, step * 2, 6, 2), GOLD)
	for i in 15:
		var x := seam + (i * 74) % 274 + travel * (i % 2)
		var y := (i * 46) % 156 - 78
		var color := GOLD if i % 3 == 0 else MINT
		draw_rect(Rect2(x, y, 4, 4), color)
		if i % 3 == 0:
			draw_rect(Rect2(x - 2, y, 8, 4), color)
			draw_rect(Rect2(x, y - 2, 4, 8), color)
