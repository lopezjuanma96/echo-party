class_name OldBell
extends CharacterBody2D
## The `defend` objective's prop. It stands among the friendly actors, so enemies
## that chase "the nearest friend" go for it, and it takes hits through the same
## `take_damage` as a hero. It cannot be walked into or healed; a bell that falls
## is rung again by the room (see `ObjectiveRunner`).

const CourtProps := preload("res://src/main/court_props.gd")

signal defeated

const RADIUS := 34.0
const BAR_SIZE := Vector2(72.0, 8.0)
const BAR_OFFSET := Vector2(-36.0, -64.0)
const BRONZE := Color("b87a2e")
const BRONZE_EDGE := Color("17172d")

var max_health := 500.0
var health := 500.0
var is_defeated := false
var tolling := false


func _ready() -> void:
	name = "OldBell"
	add_to_group(CameraDistance.REDRAW_GROUP)
	z_index = 1


func setup(new_max_health: float) -> void:
	max_health = new_max_health
	health = new_max_health
	is_defeated = false
	queue_redraw()


func take_damage(amount: float, _from := Vector2.INF) -> void:
	if is_defeated or amount <= 0.0:
		return
	health = maxf(health - amount * ZoneScaling.damage, 0.0)
	queue_redraw()
	if health <= 0.0:
		is_defeated = true
		defeated.emit()


func restore(fraction: float) -> void:
	health = max_health * fraction
	is_defeated = false
	queue_redraw()


func heal(amount: float) -> float:
	var before := health
	health = minf(health + amount, max_health)
	queue_redraw()
	return health - before


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.35 if is_defeated else 0.0)
	var has_art := CourtProps.draw(self, &"old_bell")
	draw_set_transform(Vector2.ZERO)
	if not has_art:
		_draw_shape()
	if tolling and not is_defeated:
		for ring: float in [46.0, 62.0]:
			draw_arc(Vector2.ZERO, ring, -0.9, 0.9, 12, Color("5bd98a"), 3.0)
			draw_arc(Vector2.ZERO, ring, PI - 0.9, PI + 0.9, 12, Color("5bd98a"), 3.0)
	var fraction := clampf(health / max_health, 0.0, 1.0)
	CameraDistance.draw_at(self, Vector2(0.0, BAR_OFFSET.y + BAR_SIZE.y))
	var corner := Vector2(BAR_OFFSET.x, -BAR_SIZE.y)
	draw_rect(Rect2(corner, BAR_SIZE), BRONZE_EDGE)
	draw_rect(Rect2(corner + Vector2.ONE, (BAR_SIZE - Vector2(2, 2)) * Vector2(fraction, 1.0)), Color("4ce2dc"))
	draw_set_transform(Vector2.ZERO)


## A bell without the art: a dome on a rim, with a clapper.
func _draw_shape() -> void:
	var dome := PackedVector2Array([
		Vector2(-30, 14), Vector2(-26, -8), Vector2(-14, -26), Vector2(0, -32),
		Vector2(14, -26), Vector2(26, -8), Vector2(30, 14),
	])
	draw_colored_polygon(dome, Color(BRONZE, 0.35) if is_defeated else BRONZE)
	draw_polyline(PackedVector2Array(Array(dome) + [dome[0]]), BRONZE_EDGE, 4.0)
	draw_rect(Rect2(-34, 14, 68, 8), BRONZE_EDGE)
	draw_circle(Vector2(0, 28), 6.0, BRONZE_EDGE)


func _mcp_state() -> Dictionary:
	return {
		"pos_x": global_position.x, "pos_y": global_position.y,
		"health": health, "max_health": max_health, "fallen": is_defeated,
	}
