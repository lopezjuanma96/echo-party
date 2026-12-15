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
const PILLAR_COLOR := Color("3a3f48")
const PILLAR_EDGE_COLOR := Color("12151a")
const PILLAR_EDGE_WIDTH := 4.0
## The walls' layer, so pillars stop actors, bolts, and darts the same way.
const PILLAR_COLLISION_LAYER := 1

const ThresholdLight := preload("res://src/main/threshold_light.gd")
const LIFT_TIME := 0.24
const JAMB := 8.0
const COURT_PATH := "res://assets/art/court.png"
const ART_SCALE := Vector2(2, 2)
const PAVING := Rect2(0, 0, 256, 128)
const SHADOW := Rect2(16, 176, 48, 64)
const WALL := Rect2(0, 128, 16, 64)
const PILLAR := Rect2(16, 128, 32, 32)
const BLOCK := Rect2(48, 128, 48, 48)
const GATE := Rect2(96, 128, 32, 96)
const PORTAL := Rect2(128, 128, 32, 96)
const BELL := Rect2(160, 128, 96, 96)
const BAND := Rect2(0, 240, 128, 16)
const POINTER := Rect2(128, 224, 24, 20)
const FLOOR_TINT := {
	&"gate_yard": Color("f6f5f9"),
	&"slinger_walk": Color("d9f2ff"),
	&"skitter_pens": Color("def3e6"),
	&"bell_vestry": Color("f5e6ff"),
	&"brute_yard": Color("ffe8df"),
	RoomCatalog.TRIAL_ROOM_ID: Color("dedfff"),
	RoomCatalog.ARENA_ROOM_ID: Color("eef5ff"),
}

var exit_rect := Rect2()
var exit_open := false
## The current room's pillar rects, straight from RoomCatalog.
var pillar_rects: Array[Rect2] = []
var _pillar_body: StaticBody2D
var _court: Texture2D
var _floor_tint := Color.WHITE
var _pointer: Sprite2D
var _grille: Sprite2D
var _arrival := ThresholdLight.new()
var _lift_left := 0.0


func _ready() -> void:
	set_process(false)
	add_child(_arrival)
	_arrival.stop()
	if ResourceLoader.exists(COURT_PATH):
		_court = load(COURT_PATH) as Texture2D
	if _court == null:
		return
	_grille = Sprite2D.new()
	_grille.texture = _court
	_grille.centered = false
	_grille.region_enabled = true
	_grille.scale = ART_SCALE
	_grille.visible = false
	add_child(_grille)
	_pointer = Sprite2D.new()
	_pointer.texture = _court
	_pointer.region_enabled = true
	_pointer.region_rect = POINTER
	_pointer.scale = ART_SCALE
	_pointer.visible = false
	add_child(_pointer)
	set_process(exit_open)


func _process(delta: float) -> void:
	if _lift_left > 0.0:
		_lift_left = maxf(0.0, _lift_left - delta)
		_lift_gate()
	# The east threshold is always within the camera's vertical range.
	var right := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect().end
	_pointer.visible = right.x < exit_rect.get_center().x
	var slide := snappedf(20.0 * _lift_left / LIFT_TIME, 2.0)
	_pointer.position = Vector2(roundf(right.x) - 40.0 - slide, exit_rect.get_center().y)


func _lift_gate() -> void:
	# Slide the grille behind the lintel. Both stone ends of the open portal
	# stay fixed, and the light shows through from the first frame.
	var height := GATE.size.y - 2.0 * JAMB
	var remaining := floorf(height * 0.9 * smoothstep(0.0, LIFT_TIME, _lift_left))
	_grille.visible = remaining > 0.0
	var start := GATE.position + Vector2(0, JAMB + height - remaining)
	_grille.region_rect = Rect2(start, Vector2(GATE.size.x, remaining))
	_grille.position = exit_rect.position + Vector2(0, JAMB * ART_SCALE.y)


func light_entry(entry: Vector2) -> void:
	_arrival.play(entry)


## Takes the current room's geometry from RoomCatalog; an empty ID has none.
func apply_room(room_id: StringName) -> void:
	_arrival.stop()
	exit_rect = RoomCatalog.get_exit(room_id)
	_floor_tint = FLOOR_TINT.get(room_id, Color.WHITE)
	set_exit_open(false)
	_build_pillars(RoomCatalog.get_obstacles(room_id))


## Replaces the pillar body at once, so no stale shape outlives its room.
func _build_pillars(rects: Array[Rect2]) -> void:
	pillar_rects = rects
	if _pillar_body != null:
		_pillar_body.free()
		_pillar_body = null
	if pillar_rects.is_empty():
		return
	_pillar_body = StaticBody2D.new()
	_pillar_body.name = "Pillars"
	_pillar_body.collision_layer = PILLAR_COLLISION_LAYER
	_pillar_body.collision_mask = 0
	for rect in pillar_rects:
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = rect.get_center()
		_pillar_body.add_child(collider)
	add_child(_pillar_body)


func set_exit_open(open: bool) -> void:
	var lifting := open and not exit_open and exit_rect.has_area()
	exit_open = open
	if _pointer != null:
		if lifting:
			_lift_left = LIFT_TIME
			_lift_gate()
		elif not open:
			_lift_left = 0.0
			_grille.visible = false
		_pointer.visible = false
		set_process(open and exit_rect.has_area())
	queue_redraw()


func _draw() -> void:
	var arena_rect := Rect2(-ARENA_SIZE / 2.0, ARENA_SIZE)
	if _court == null:
		_draw_grid(arena_rect)
		return

	# Arena precedes the actors and their ground telegraphs in scene order.
	_draw_floor(arena_rect)
	_draw_walls(arena_rect)
	for rect in pillar_rects:
		draw_rect(Rect2(rect.position + Vector2(2, 6), rect.size), Color("10112655"))
		var cap := BLOCK if rect.size == RoomCatalog.BLOCK_SIZE else PILLAR
		draw_texture_rect_region(_court, rect, cap)
	if exit_rect.has_area():
		draw_texture_rect_region(_court, exit_rect, PORTAL if exit_open else GATE)


## Clip the last row and column to the room instead of stretching the pixels.
func _tile(area: Rect2, region: Rect2, tint := Color.WHITE) -> void:
	var span := region.size * ART_SCALE
	for row in ceili(area.size.y / span.y):
		for col in ceili(area.size.x / span.x):
			var start := area.position + Vector2(col, row) * span
			var size := span.min(area.end - start)
			var source := Rect2(region.position, size / ART_SCALE)
			draw_texture_rect_region(_court, Rect2(start, size), source, tint)


func _draw_floor(bounds: Rect2) -> void:
	_tile(bounds, PAVING, _floor_tint)
	var inlay := Color(_floor_tint, 0.16)
	var band_height := BAND.size.y * ART_SCALE.y
	for y: float in [-256.0, 256.0]:
		var margin := bounds.end.y - absf(y)
		var top := bounds.position.y if y < 0 else y
		draw_rect(Rect2(bounds.position.x, top, bounds.size.x, margin), Color("19193724"))
		_tile(Rect2(bounds.position.x, y - band_height / 2, bounds.size.x, band_height), BAND, inlay)
	var seal_size := BELL.size * ART_SCALE
	draw_texture_rect_region(_court, Rect2(-seal_size / 2, seal_size), BELL, inlay)


func _draw_walls(bounds: Rect2) -> void:
	var corners := [bounds.position, Vector2(bounds.end.x, bounds.position.y),
			bounds.end, Vector2(bounds.position.x, bounds.end.y)]
	for side in 4:
		draw_set_transform(corners[side], side * PI / 2)
		var length := bounds.size.y if side % 2 == 0 else bounds.size.x
		for strip: Rect2 in [SHADOW, WALL]:
			_tile(Rect2(0, 0, strip.size.x * ART_SCALE.x, length), strip)
	draw_set_transform(Vector2.ZERO)


func _draw_grid(arena_rect: Rect2) -> void:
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
	for rect in pillar_rects:
		draw_rect(rect, PILLAR_COLOR)
		draw_rect(rect.grow(-PILLAR_EDGE_WIDTH * 0.5), PILLAR_EDGE_COLOR, false, PILLAR_EDGE_WIDTH)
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
