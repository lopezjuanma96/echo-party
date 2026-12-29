class_name FrostShell
extends Node2D
## Presentation of a frozen enemy: a pale ice shell over its body and a crown of
## shards above it. The shards and the spiked outline carry the state without
## colour. It never touches `Polygon2D.color`; the owner tints through `modulate`,
## so every state colour is intact the moment the shell goes.

## Multiplies the art and the polygon fallback toward cold blue.
const TINT := Color(0.62, 0.9, 1.35)
const ICE := Color("c0ffef")
const ICE_DARK := Color("4ce2dc")
const SHELL_ALPHA := 0.42
## The last stretch of a freeze blinks, as a thaw warning.
const WARN_SECONDS := 0.6
const WARN_RATE := 10.0
const CHAMFER := 6.0
const MARGIN := 4.0

var _half := 19.0


## Adds a shell to `owner_node`, sized to its collider.
static func attach(owner_node: Node2D, near: Node) -> FrostShell:
	var shell := FrostShell.new()
	shell.name = "FrostShell"
	shell.z_index = 2
	shell._half = _half_extent(owner_node)
	near.add_sibling(shell)
	return shell


static func _half_extent(owner_node: Node) -> float:
	var collider := owner_node.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collider != null:
		if collider.shape is RectangleShape2D:
			return snappedf(maxf((collider.shape as RectangleShape2D).size.x, (collider.shape as RectangleShape2D).size.y) * 0.5, 2.0)
		if collider.shape is CircleShape2D:
			return snappedf((collider.shape as CircleShape2D).radius, 2.0)
	return 19.0


func set_remaining(seconds: float) -> void:
	var warning := seconds > 0.0 and seconds < WARN_SECONDS
	modulate.a = 0.45 if warning and int(seconds * WARN_RATE) % 2 == 0 else 1.0


func _ready() -> void:
	queue_redraw()


func _draw() -> void:
	var h := _half + MARGIN
	var c := CHAMFER
	var outline := PackedVector2Array([
		Vector2(-h + c, -h), Vector2(h - c, -h), Vector2(h, -h + c), Vector2(h, h - c),
		Vector2(h - c, h), Vector2(-h + c, h), Vector2(-h, h - c), Vector2(-h, -h + c),
		Vector2(-h + c, -h),
	])
	draw_colored_polygon(outline.slice(0, 8), Color(ICE, SHELL_ALPHA))
	draw_polyline(outline, PixelFX.INK, 6.0)
	draw_polyline(outline, ICE, 2.0)
	# Facet marks: one slanted glint and a shadow edge, as on an ice block.
	draw_line(Vector2(-h + 8.0, -h + 14.0), Vector2(-h + 14.0, -h + 8.0), Color.WHITE, 2.0)
	draw_line(Vector2(h - 6.0, h - c - 2.0), Vector2(h - c - 2.0, h - 6.0), ICE_DARK, 2.0)
	# A crown of three shards: the centre one tallest.
	for shard: Array in [[-h * 0.5, 12.0], [0.0, 20.0], [h * 0.5, 12.0]]:
		_shard(Vector2(snappedf(shard[0], 2.0), -h), float(shard[1]))


func _shard(base: Vector2, height: float) -> void:
	var points := PackedVector2Array([
		base + Vector2(-6.0, 2.0), base + Vector2(0.0, -height), base + Vector2(6.0, 2.0),
	])
	draw_colored_polygon(points, ICE)
	points.append(points[0])
	draw_polyline(points, PixelFX.INK, 4.0)
	draw_line(base + Vector2(0.0, -height + 6.0), base + Vector2(0.0, -2.0), Color.WHITE, 2.0)
