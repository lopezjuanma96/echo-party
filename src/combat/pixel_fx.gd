class_name PixelFX
extends RefCounted
## Two-world-pixel scan lines keep expanding rings on the same grid as the actors.

const INK := Color("17172d")
const SEA := Color("4ce2dc")
const LIGHT := Color("c0ffef")


static func ring(
	canvas: CanvasItem, radius: float, width: float, color: Color, center := Vector2.ZERO
) -> void:
	var outer := snappedf(radius + width * 0.5, 2.0)
	var inner := maxf(0.0, outer - width)
	var spans := PackedVector2Array()
	for y in range(-int(outer) + 1, int(outer), 2):
		var edge := snappedf(sqrt(outer * outer - y * y), 2.0)
		var gap := snappedf(sqrt(maxf(0.0, inner * inner - y * y)), 2.0)
		spans.append(center + Vector2(-edge, y))
		if gap > 0.0:
			spans.append(center + Vector2(-gap, y))
			spans.append(center + Vector2(gap, y))
		spans.append(center + Vector2(edge, y))
	if not spans.is_empty():
		canvas.draw_multiline(spans, color, 2.0)


static func cross(canvas: CanvasItem, point: Vector2, color: Color, alpha := 1.0) -> void:
	var center := point.snapped(Vector2(2, 2))
	canvas.draw_rect(Rect2(center - Vector2(4, 8), Vector2(8, 16)), Color(INK, alpha))
	canvas.draw_rect(Rect2(center - Vector2(8, 4), Vector2(16, 8)), Color(INK, alpha))
	canvas.draw_rect(Rect2(center - Vector2(2, 6), Vector2(4, 12)), Color(color, alpha))
	canvas.draw_rect(Rect2(center - Vector2(6, 2), Vector2(12, 4)), Color(color, alpha))
