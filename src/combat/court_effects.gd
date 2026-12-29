extends RefCounted
## All points local to the drawing canvas. The caller owns timing and hit geometry.

const GRID := Vector2(2, 2)
const SEA := PixelFX.SEA
const INK := PixelFX.INK
const LIGHT := PixelFX.LIGHT
const BLUE := Color("71b9ff")
const GOLD := Color("ffe376")
const LILAC := Color("c9a1ff")


static func field(c: CanvasItem, id: StringName, r: float, t: float, p: float) -> void:
	var wave := r * ease(p, 0.45)
	var beat := fmod(t, 1.0)
	match id:
		&"challenge", &"bell_breaker":
			var call := id == &"challenge"
			var front := r - wave if call else wave
			PixelFX.ring(c, front, 6, INK)
			PixelFX.ring(c, front, 2, BLUE if call else SEA)
			for i in 8:
				var axis := Vector2.from_angle(i * PI / 4)
				if call:
					# A pair of curved sound marks closes around the caster.
					_arc(c, front + 6, axis.angle(), 0.17, SEA)
				else:
					var at := axis * front
					_chip(c, at + axis.orthogonal() * 6, GOLD)
					_chip(c, at - axis.orthogonal() * 6 - axis * 8, LIGHT)
			CourtIcon.draw_spell(c, id, Vector2(0, -maxf(38, front)).snapped(GRID), 1)
		&"ember_wall":
			for i in 12:
				var axis := Vector2.from_angle(TAU * i / 12)
				var height := 10 + 2 * roundi(3 + sin(t * 9 + i * 2) * 3)
				var base := (axis * (r - 10)).snapped(GRID)
				for border in [2, 0]:
					for y in range(0, height, 2):
						var x := 0 if y < height / 2 else 2 * (i % 3 - 1)
						var half := 6 - floori(float(y) / height * 3) * 2
						var line := Rect2(base + Vector2(x - half, -y), Vector2(half * 2, 2))
						c.draw_rect(line.grow(border), INK if border else LILAC if y > 6 else SEA)
				c.draw_rect(Rect2(base - Vector2(2, 6), Vector2(4, 8)), LIGHT)
		&"blessing":
			CourtIcon.draw_spell(c, id, Vector2(0, -32 - wave * 0.6).snapped(GRID), 2)
			for side: int in [-1, 1]:
				PixelFX.cross(c, Vector2(side * 32, 16 - wave), GOLD)
		&"still_air":
			for side: int in [-1, 1]:
				for i in 3:
					var at := Vector2(side * (r * 0.6 + sin(beat * TAU) * 6), (i - 1) * 10)
					var bar := Rect2(at.snapped(GRID) - Vector2(14, 2), Vector2(28, 4))
					c.draw_rect(bar.grow(2), INK)
					c.draw_rect(bar, LIGHT if i == 1 else SEA)
			CourtIcon.draw_spell(c, id, Vector2(0, -r), 1)
		&"bell_toll":
			PixelFX.ring(c, wave, 6, INK)
			PixelFX.ring(c, wave, 2, SEA)
			PixelFX.ring(c, wave * 0.75, 2, LIGHT)
			for i in 4:
				PixelFX.cross(c, Vector2.from_angle(i * PI / 2) * wave, GOLD)
		&"censer_smoke":
			for i in 7:
				var rise := fmod(beat + i * 0.37, 1.0)
				var at := Vector2.from_angle(i * TAU / 7) * (r * 0.55)
				at += Vector2(sin(rise * TAU) * 6, 14 - 32 * rise)
				PixelFX.ring(c, 6 + rise * 6, 4, Color(LIGHT, 1 - rise), at.snapped(GRID))
				_chip(c, at + Vector2(6, 10), SEA)


static func spark(c: CanvasItem, start: Vector2, end: Vector2, phase: int) -> void:
	var normal := start.direction_to(end).orthogonal()
	var steps := maxi(2, ceili(start.distance_to(end) / 18))
	var points := PackedVector2Array([start])
	for i in range(1, steps):
		var offset := normal * (6 if (i + phase) % 2 == 0 else -6)
		points.append((start.lerp(end, float(i) / steps) + offset).snapped(GRID))
	points.append(end)
	c.draw_polyline(points, INK, 8)
	c.draw_polyline(points, SEA, 4)
	c.draw_polyline(points, LIGHT, 2)
	_chip(c, end, GOLD)


static func swing(c: CanvasItem, id: StringName, angle: float, half: float, r: float, p: float) -> void:
	match id:
		&"greatsword_whirl":
			for i in 3:
				var axis := angle + TAU * (i / 3.0 + p * 0.5)
				_arc(c, r - 4, axis, 0.87, SEA)
				_arc(c, r - 10, axis + 0.38, 0.49, LIGHT)
		&"storm_burst":
			for i in 5:
				var axis := Vector2.from_angle(angle + half * (i - 2) / 2.0)
				spark(c, axis * 24, axis * r, int(p * 6))
		&"shield":
			var front := lerpf(32, r, ease(p, 0.4))
			_arc(c, front, angle, half, SEA)
			_arc(c, front - 10, angle, half * 0.6, LIGHT)


static func shield(c: CanvasItem, angle: float, half: float) -> void:
	_arc(c, 40, angle, half, BLUE)
	_arc(c, 44, angle, half * 0.6, LIGHT)
	_chip(c, Vector2.from_angle(angle) * 44, GOLD)


static func ward(c: CanvasItem, hits: int, seconds: float) -> void:
	PixelFX.ring(c, 34, 4, INK)
	PixelFX.ring(c, 34, 2, SEA)
	for i in hits:
		var angle := -PI / 2 + (i - (hits - 1) * 0.5) * 0.52
		var at := Vector2.from_angle(angle) * 34
		_chip(c, at, GOLD if sin(seconds * 6) > 0 else LIGHT)


static func _arc(c: CanvasItem, r: float, angle: float, half: float, tint: Color) -> void:
	var steps := maxi(2, ceili(half * r))
	var points := PackedVector2Array()
	for i in steps + 1:
		var axis := Vector2.from_angle(angle + half * (2.0 * i / steps - 1))
		points.append((axis * r).snapped(GRID))
	c.draw_polyline(points, INK, 8)
	c.draw_polyline(points, tint, 4)


static func _chip(c: CanvasItem, point: Vector2, color: Color) -> void:
	var rect := Rect2(point.snapped(GRID) - GRID, GRID * 2)
	c.draw_rect(rect.grow(2), INK)
	c.draw_rect(rect, color)
