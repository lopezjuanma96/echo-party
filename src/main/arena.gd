extends Node2D


const ARENA_SIZE := Vector2(1800.0, 1100.0)
const TILE_SIZE := 64.0
const FLOOR_COLOR := Color("f7f7f4")
const GRID_COLOR := Color("deded9")
const BORDER_COLOR := Color("12151a")
const BORDER_WIDTH := 24.0
const DOOR_WIDTH := 36.0
const DOOR_CLOSED_COLOR := Color("3a3f48")
const DOOR_OPEN_COLOR := Color("5bd98a")
const DOOR_MARK_COLOR := Color("12151a")

var exit_rect := Rect2()
var exit_open := false


## Takes the current room's geometry from RoomCatalog; an empty ID has none.
func apply_room(room_id: StringName) -> void:
	exit_rect = RoomCatalog.get_exit(room_id)
	exit_open = false
	queue_redraw()


func set_exit_open(open: bool) -> void:
	exit_open = open
	queue_redraw()


func _draw() -> void:
	var arena_rect := Rect2(-ARENA_SIZE / 2.0, ARENA_SIZE)
	draw_rect(arena_rect, FLOOR_COLOR)

	var x := arena_rect.position.x + TILE_SIZE
	while x < arena_rect.end.x:
		draw_line(Vector2(x, arena_rect.position.y), Vector2(x, arena_rect.end.y), GRID_COLOR)
		x += TILE_SIZE

	var y := arena_rect.position.y + TILE_SIZE
	while y < arena_rect.end.y:
		draw_line(Vector2(arena_rect.position.x, y), Vector2(arena_rect.end.x, y), GRID_COLOR)
		y += TILE_SIZE

	draw_rect(arena_rect, BORDER_COLOR, false, BORDER_WIDTH)
	_draw_exit()


## Closed is a solid bar; open is a lit doorway with chevrons, so the state does
## not rely on colour.
func _draw_exit() -> void:
	if not exit_rect.has_area():
		return
	if not exit_open:
		var bar := Rect2(
			Vector2(exit_rect.end.x - DOOR_WIDTH, exit_rect.position.y),
			Vector2(DOOR_WIDTH, exit_rect.size.y)
		)
		draw_rect(bar, DOOR_CLOSED_COLOR)
		draw_rect(bar, DOOR_MARK_COLOR, false, 4.0)
		return
	draw_rect(exit_rect, DOOR_OPEN_COLOR)
	draw_rect(exit_rect, DOOR_MARK_COLOR, false, 4.0)
	var center := exit_rect.get_center()
	for offset: float in [-52.0, 0.0, 52.0]:
		draw_polyline(
			PackedVector2Array([
				center + Vector2(-10.0, offset - 16.0),
				center + Vector2(10.0, offset),
				center + Vector2(-10.0, offset + 16.0),
			]),
			DOOR_MARK_COLOR,
			6.0,
			true
		)
