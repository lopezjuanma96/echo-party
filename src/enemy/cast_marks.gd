class_name CastMarks
extends RefCounted
## What every interruptible cast shows on its caster: a white break ring and a
## cast bar. Together with the dashed, hatched ground circle (see Telegraph) this
## is the pattern language for "this can be interrupted".

const RING_RADIUS := 34.0
const BAR_SIZE := Vector2(44.0, 4.0)
const BAR_OFFSET := Vector2(-22.0, -46.0)


static func draw(canvas: CanvasItem, progress: float, bar_color: Color, offset := Vector2.ZERO) -> void:
	PixelFX.ring(canvas, RING_RADIUS, 8.0, PixelFX.INK)
	PixelFX.ring(canvas, RING_RADIUS, 4.0, Color.WHITE)
	var bar := Rect2(BAR_OFFSET + offset, BAR_SIZE)
	canvas.draw_rect(bar.grow(2.0), PixelFX.INK)
	var fill := snappedf(BAR_SIZE.x * clampf(progress, 0.0, 1.0), 2.0)
	canvas.draw_rect(Rect2(bar.position, Vector2(fill, BAR_SIZE.y)), bar_color)
