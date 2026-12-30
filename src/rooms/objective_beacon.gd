class_name ObjectiveBeacon
extends Node2D
## Arrows at the edge of the screen toward what the party is looking for, when it
## is off screen: the objective's hint targets, and the open doors that are not on
## the east wall (the east door has the arena's own pointer). It keeps clear of the
## HUD column on the left.

const EDGE_INSET := Vector2(470.0, 70.0)
const RIGHT_INSET := 110.0
const LABEL_WIDTH := 220.0
const GOLD := Color("ffe376")
const GREEN := Color("5bd98a")
const INK := Color("17172d")

var runner: RoomRunner


func _process(_delta: float) -> void:
	queue_redraw()


## Laid out and drawn in screen pixels, so the arrows and their words keep their
## size and place at any camera distance.
func _draw() -> void:
	if runner == null or runner.room_id.is_empty():
		return
	var to_screen := get_canvas_transform()
	var view := get_viewport_rect()
	draw_set_transform_matrix(to_screen.affine_inverse())
	var area := Rect2(view.position + EDGE_INSET, view.size - EDGE_INSET - Vector2(RIGHT_INSET, EDGE_INSET.y))
	for target: Dictionary in runner.objective.hint_targets:
		_arrow(view, area, to_screen * (target["position"] as Vector2), GOLD, target["label"])
	if runner.is_exit_open() and runner.index >= 0:
		for index in runner.doors.size():
			var door := runner.doors[index]
			var rect: Rect2 = to_screen * (door["rect"] as Rect2)
			# A door on screen has its own label.
			if RoomCatalog.get_exit_side(runner.room_id) != RoomCatalog.SIDE_EAST and not view.grow(-12.0).intersects(rect):
				_arrow(view, area, rect.get_center(), GREEN, String(door["label"]).replace("\n", " · "), index)


## `row` lifts a second door's label off the first when both arrows share a spot.
func _arrow(view: Rect2, area: Rect2, target: Vector2, color: Color, label: String, row := 0) -> void:
	if view.grow(-40.0).has_point(target):
		return
	var point := target.clamp(area.position, area.end)
	if point.is_equal_approx(target):
		return
	var direction := (target - point).normalized()
	var side := direction.orthogonal()
	var points := PackedVector2Array([
		point + direction * 22.0, point - direction * 12.0 + side * 16.0, point - direction * 12.0 - side * 16.0,
	])
	draw_colored_polygon(points, color)
	draw_polyline(PackedVector2Array(Array(points) + [points[0]]), INK, 3.0)
	var font := ThemeDB.fallback_font
	var text_at := point - direction * 30.0 + Vector2(-LABEL_WIDTH / 2.0, (-8.0 - 18.0 * row) if direction.y > 0.0 else (22.0 + 18.0 * row))
	draw_string_outline(font, text_at, label, HORIZONTAL_ALIGNMENT_CENTER, LABEL_WIDTH, 14, 4, INK)
	draw_string(font, text_at, label, HORIZONTAL_ALIGNMENT_CENTER, LABEL_WIDTH, 14, color)
