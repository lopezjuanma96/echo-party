extends ColorRect
## A slice of night sky between the court's hanging lanterns.

func _draw() -> void:
	for i in 96:
		var point := Vector2((i * 197) % int(size.x), (i * i * 7 + i * 37) % int(size.y))
		draw_rect(Rect2(point, Vector2(3, 3)), Color("505879"))
	for x: int in [32, int(size.x) - 32]:
		for y in range(0, 142, 12):
			draw_rect(Rect2(x - 4, y, 8, 14), Color("505879"), false, 2.0)
		for y in [146, int(size.y) - 126]:
			draw_rect(Rect2(x - 3, y - 12, 6, 36), Color("667694"))
			for row in 9:
				var half := (5 - absi(4 - row)) * 3
				draw_rect(Rect2(x - half, y + row * 3, half * 2, 3), Color("188c9b"))
			draw_rect(Rect2(x - 3, y + 6, 6, 15), Color("c0ffef"))
			draw_rect(Rect2(x - 9, y + 12, 18, 3), Color("c0ffef"))
		for y in range(int(size.y) - 96, int(size.y), 12):
			draw_rect(Rect2(x - 4, y, 8, 14), Color("505879"), false, 2.0)
