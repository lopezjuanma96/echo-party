extends RefCounted
## All atlases use Arena's court regions, including the sliding grille.

const STYLES := {
	&"old_court": {"atlas": "court", "floor": Color("657696"), "rim": Color("adc7dc")},
	&"sunken_cloister": {"atlas": "sunken_cloister", "floor": Color("486c80"), "rim": Color("91c7cd")},
	&"ember_foundry": {"atlas": "ember_foundry", "floor": Color("665867"), "rim": Color("c29c89")},
}


static func atlas(zone: StringName) -> Texture2D:
	var style: Dictionary = STYLES.get(zone, STYLES[&"old_court"])
	var path := "res://assets/art/%s.png" % style.atlas
	if ResourceLoader.exists(path):
		return load(path)
	return atlas(&"old_court") if zone != &"old_court" else null


## `pools` are the room's other pools: no shoreline is drawn where two meet.
static func water(c: CanvasItem, rect: Rect2, pools: Array[Rect2] = []) -> void:
	c.draw_rect(rect, Color("16467899"))
	for side: int in 4:
		_shore(c, rect, side, pools)
	for row in floori(rect.size.y / 48):
		for col in floori(rect.size.x / 88):
			var x := 18 + 88 * col + (row * 29 + col * 11) % 46
			var y := 14 + 48 * row + (col * 17 + row * 9) % 22
			var at := (rect.position + Vector2(x, y)).snapped(Vector2(2, 2))
			for side: int in [-1, 1]:
				c.draw_rect(Rect2(at + Vector2(side * 12 - 6, -2), Vector2(12, 2)), Color("87bbdc"))
				c.draw_rect(Rect2(at + Vector2(side * 6 - 6, 6), Vector2(12, 2)), Color("6398bb"))
			c.draw_rect(Rect2(at - Vector2(6, 0), Vector2(12, 2)), Color("87bbdc"))


static func _shore(c: CanvasItem, rect: Rect2, side: int, pools: Array[Rect2]) -> void:
	var across := side < 2
	var line := [rect.position.y, rect.end.y - 2, rect.position.x, rect.end.x - 2][side] as float
	var probe := line + (-2.0 if side % 2 == 0 else 4.0)
	var at := rect.position.x if across else rect.position.y
	var end := rect.end.x if across else rect.end.y
	var step := 10.0
	while at < end:
		var length := minf(step, end - at)
		var middle := at + length / 2
		var outside := Vector2(middle, probe) if across else Vector2(probe, middle)
		if not pools.any(func(pool: Rect2) -> bool: return pool.has_point(outside)):
			c.draw_rect(Rect2(at, line, length, 2) if across else Rect2(line, at, 2, length), Color("87bbdc"))
		at += step


## Negative progress means cold iron. The warning edge stays at the exact radius.
static func vent(c: CanvasItem, at: Vector2, r: float, progress := -1.0, flare := 0.0) -> void:
	var hot := progress >= 0 or flare > 0
	var coal := Color("ffb436") if hot else Color("cf613a")
	PixelFX.ring(c, 18, 36, PixelFX.INK, at)
	PixelFX.ring(c, 32, 4, Color("98828a"), at)
	for i in range(-2, 3):
		var w := 52 - i * i * 4
		var start := at + Vector2(-w / 2, i * 10 - 2)
		c.draw_rect(Rect2(start, Vector2(w, 6)), Color("8e3436"))
		c.draw_rect(Rect2(start, Vector2(w, 2)), coal)
	for x in [-12, 8]:
		c.draw_rect(Rect2(at + Vector2(x, -26), Vector2(6, 54)), Color("544458"))
	if not hot:
		return
	var fill := r if flare > 0 else r * progress
	PixelFX.ring(c, fill / 2, fill, Color(Color("ee641f"), 0.22 + flare * 0.36), at)
	PixelFX.ring(c, r - 3, 6, Color("551d38"), at)
	PixelFX.ring(c, r - 2, 4, Color("ff8471"), at)
	for i in 8:
		var axis := Vector2.from_angle(PI * i / 4)
		for j in 4:
			var pos := at + (axis * (r - 8 - 4 * j)).snapped(Vector2(2, 2))
			var side := Vector2.ONE * (5 - j)
			c.draw_rect(Rect2(pos - side, 2 * side), coal)
