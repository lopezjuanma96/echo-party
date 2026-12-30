extends Node2D


const ARENA_SIZE := Vector2(1800.0, 1100.0)
const WALL_THICKNESS := 24.0
const LABEL_FONT_SIZE := 22
const LABEL_INK := Color("12151a")
const LABEL_PAPER := Color("f7f7f4")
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
const ZoneArt := preload("res://src/main/zone_art.gd")
const LIFT_TIME := 0.24
const JAMB := 8.0
const BACKDROP_INK := Color("0c0d20")
const BACKDROP_STONE := Color("23244a")
## How far past the walls the backdrop goes: more than a view can ever show.
const BACKDROP_REACH := 1536.0
const BACKDROP_BAND := 40.0
const BACKDROP_RIM := 8.0
const BACKDROP_LIGHT := 0.16
const MASS_ROOF := 0.42
const MASS_RIM := 7.0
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

## The current room's floor. Everything that used `ARENA_SIZE` reads this.
static var room_rect := Rect2(-ARENA_SIZE / 2.0, ARENA_SIZE)

## The first door, or empty for a room with none.
var exit_rect := Rect2()
var exit_open := false
var door_rects: Array[Rect2] = []
var door_labels: Array[String] = []
var _exit_side := &"east"
var _zone_id := &""
## The current room's pillar rects, straight from RoomCatalog.
var pillar_rects: Array[Rect2] = []
## Slow water, painted as part of the floor so walls and doors stay on top of it.
var water_rects: Array[Rect2] = []
var _pillar_body: StaticBody2D
var _court: Texture2D
var _floor_tint := Color.WHITE
var _pointer: Sprite2D
var _grille: Sprite2D
var _arrival := ThresholdLight.new()
var _lift_left := 0.0


func _ready() -> void:
	add_to_group(CameraDistance.REDRAW_GROUP)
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
	var doors_center := _doors_center()
	_pointer.visible = _exit_side == &"east" and right.x < doors_center.x
	var grow := CameraDistance.readable(self)
	var slide := snappedf(20.0 * _lift_left / LIFT_TIME, 2.0)
	_pointer.scale = ART_SCALE * grow
	_pointer.position = Vector2(roundf(right.x) - (40.0 + slide) * grow, doors_center.y)


func _lift_gate() -> void:
	# Slide the grille behind the lintel. Both stone ends of the open portal
	# stay fixed, and the light shows through from the first frame.
	var height := GATE.size.y - 2.0 * JAMB
	var remaining := floorf(height * 0.9 * smoothstep(0.0, LIFT_TIME, _lift_left))
	_grille.visible = remaining > 0.0
	var start := GATE.position + Vector2(0, JAMB + height - remaining)
	_grille.region_rect = Rect2(start, Vector2(GATE.size.x, remaining))
	_grille.position = exit_rect.position + Vector2(0, JAMB * ART_SCALE.y)
	_grille.visible = _grille.visible and _exit_side == &"east"


func light_entry(entry: Vector2) -> void:
	_arrival.play(entry)


## Takes the current room's geometry from RoomCatalog; an empty ID has none.
func apply_room(room_id: StringName, zone_id: StringName = &"") -> void:
	_arrival.stop()
	_zone_id = zone_id
	room_rect = RoomCatalog.get_bounds(room_id) if not room_id.is_empty() else Rect2(-ARENA_SIZE / 2.0, ARENA_SIZE)
	_exit_side = RoomCatalog.get_exit_side(room_id)
	water_rects.clear()
	for hazard: Dictionary in RoomCatalog.get_hazards(room_id):
		if hazard["kind"] == &"water":
			water_rects.append_array(hazard["rects"])
	var zone_floor := ZoneCatalog.get_floor(zone_id) if ZoneCatalog.has_zone(zone_id) else Color.WHITE
	_floor_tint = FLOOR_TINT.get(room_id, zone_floor)
	if zone_id != &"old_court" and ZoneCatalog.has_zone(zone_id):
		_floor_tint = zone_floor
	if _court != null:
		_court = ZoneArt.atlas(zone_id)
		_grille.texture = _court
		_pointer.texture = _court
		# The new zones' atlases carry their own colour.
		if zone_id != &"old_court" and ZoneCatalog.has_zone(zone_id):
			_floor_tint = Color.WHITE
	set_doors([RoomCatalog.get_exit(room_id)] if RoomCatalog.get_exit(room_id).has_area() else [], [])
	set_exit_open(false)
	_resize_walls()
	_build_pillars(RoomCatalog.get_obstacles(room_id))


## The doors of the current exit and what each one says; the first is `exit_rect`.
func set_doors(rects: Array, labels: Array) -> void:
	door_rects.assign(rects)
	door_labels.assign(labels)
	exit_rect = door_rects[0] if not door_rects.is_empty() else Rect2()
	queue_redraw()


func _doors_center() -> Vector2:
	if door_rects.is_empty():
		return Vector2.ZERO
	var total := Vector2.ZERO
	for rect in door_rects:
		total += rect.get_center()
	return total / door_rects.size()


## The four wall bodies follow the room, just outside its floor.
func _resize_walls() -> void:
	var walls := get_node_or_null("Walls")
	if walls == null:
		return
	var long_side := RectangleShape2D.new()
	long_side.size = Vector2(room_rect.size.x + 2.0 * WALL_THICKNESS, WALL_THICKNESS)
	var tall_side := RectangleShape2D.new()
	tall_side.size = Vector2(WALL_THICKNESS, room_rect.size.y + 2.0 * WALL_THICKNESS)
	var half := WALL_THICKNESS / 2.0
	var placements := {
		"Top": [long_side, Vector2(0.0, room_rect.position.y - half)],
		"Bottom": [long_side, Vector2(0.0, room_rect.end.y + half)],
		"Left": [tall_side, Vector2(room_rect.position.x - half, 0.0)],
		"Right": [tall_side, Vector2(room_rect.end.x + half, 0.0)],
	}
	for wall_name: String in placements:
		var wall := walls.get_node_or_null(wall_name) as CollisionShape2D
		if wall != null:
			wall.shape = placements[wall_name][0]
			wall.position = placements[wall_name][1]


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
	var lifting := open and not exit_open and exit_rect.has_area() and _exit_side == &"east"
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
	var arena_rect := room_rect
	_draw_backdrop(arena_rect)
	if _court == null:
		_draw_grid(arena_rect)
		return

	# Arena precedes the actors and their ground telegraphs in scene order.
	_draw_floor(arena_rect)
	for pool in water_rects:
		ZoneArt.water(self, pool, water_rects)
	_draw_walls(arena_rect)
	for rect in pillar_rects:
		draw_rect(Rect2(rect.position + Vector2(2, 6), rect.size), Color("10112655"))
		if rect.size.x > RoomCatalog.BLOCK_SIZE.x or rect.size.y > RoomCatalog.BLOCK_SIZE.y:
			_draw_mass(rect)
			continue
		var cap := BLOCK if rect.size == RoomCatalog.BLOCK_SIZE else PILLAR
		draw_texture_rect_region(_court, rect, cap)
	for rect in door_rects:
		_draw_door(rect)
	_draw_door_labels()


## A solid part of the building: the floor's own paving, darkened as a roof, inside
## the block's stone rim, so the pixels keep their size however large the mass is.
func _draw_mass(rect: Rect2) -> void:
	_tile(rect, PAVING, Color(_floor_tint * MASS_ROOF, 1.0))
	draw_set_transform(rect.position, 0.0, ART_SCALE)
	RenderingServer.canvas_item_add_nine_patch(
		get_canvas_item(), Rect2(Vector2.ZERO, rect.size / ART_SCALE), BLOCK, _court.get_rid(),
		Vector2.ONE * MASS_RIM, Vector2.ONE * MASS_RIM,
		RenderingServer.NINE_PATCH_TILE_FIT, RenderingServer.NINE_PATCH_TILE_FIT, false
	)
	draw_set_transform(Vector2.ZERO)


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

	for pool in water_rects:
		ZoneArt.water(self, pool, water_rects)
	draw_rect(arena_rect, BORDER_COLOR, false, BORDER_WIDTH)
	for rect in pillar_rects:
		draw_rect(rect, PILLAR_COLOR)
		draw_rect(rect.grow(-PILLAR_EDGE_WIDTH * 0.5), PILLAR_EDGE_COLOR, false, PILLAR_EDGE_WIDTH)
	_draw_pattern(arena_rect)
	_draw_exit()
	_draw_door_labels()


## What a far camera sees past the walls: the castle's paving lost in shadow, behind
## a band of pure ink so it never reads as floor to walk on.
func _draw_backdrop(bounds: Rect2) -> void:
	var around := bounds.grow(BACKDROP_REACH)
	draw_rect(around, BACKDROP_INK)
	if _court != null:
		var shade := Color(_floor_tint * BACKDROP_LIGHT, 1.0)
		var near := bounds.grow(BACKDROP_BAND)
		for side: Rect2 in [
			Rect2(around.position, Vector2(around.size.x, near.position.y - around.position.y)),
			Rect2(around.position.x, near.end.y, around.size.x, around.end.y - near.end.y),
			Rect2(around.position.x, near.position.y, near.position.x - around.position.x, near.size.y),
			Rect2(near.end.x, near.position.y, around.end.x - near.end.x, near.size.y),
		]:
			_tile(side, PAVING, shade)
	draw_rect(bounds.grow(BACKDROP_RIM / 2.0), BACKDROP_STONE, false, BACKDROP_RIM)


## The door art stands upright on the east wall; on the others it is turned.
func _draw_door(rect: Rect2) -> void:
	var region := PORTAL if exit_open else GATE
	if _exit_side == &"east":
		draw_texture_rect_region(_court, rect, region)
		return
	var length := maxf(rect.size.x, rect.size.y)
	draw_set_transform(rect.get_center(), PI / 2.0 if _exit_side == &"north" else -PI / 2.0)
	draw_texture_rect_region(_court, Rect2(-rect.size.y / 2.0, -length / 2.0, rect.size.y, length), region)
	draw_set_transform(Vector2.ZERO)


## Closed doors are solid bars; open ones are lit doorways with chevrons that point
## out, so the state does not rely on colour.
func _draw_exit() -> void:
	var outward := {&"east": Vector2.RIGHT, &"north": Vector2.UP, &"south": Vector2.DOWN}[_exit_side] as Vector2
	for rect in door_rects:
		if not exit_open:
			var bar := rect
			if _exit_side == &"east":
				bar = Rect2(Vector2(rect.end.x - DOOR_WIDTH, rect.position.y), Vector2(DOOR_WIDTH, rect.size.y))
			elif _exit_side == &"north":
				bar = Rect2(rect.position, Vector2(rect.size.x, DOOR_WIDTH))
			else:
				bar = Rect2(Vector2(rect.position.x, rect.end.y - DOOR_WIDTH), Vector2(rect.size.x, DOOR_WIDTH))
			draw_rect(bar, DOOR_CLOSED_COLOR)
			draw_rect(bar, DOOR_MARK_COLOR, false, 4.0)
			continue
		draw_rect(rect, DOOR_OPEN_COLOR)
		draw_rect(rect, DOOR_MARK_COLOR, false, 4.0)
		var center := rect.get_center()
		var across := outward.orthogonal()
		for offset: float in [-52.0, 0.0, 52.0]:
			var tip := center + across * offset
			draw_polyline(
				PackedVector2Array([
					tip - outward * 10.0 + across * -16.0,
					tip + outward * 10.0,
					tip - outward * 10.0 + across * 16.0,
				]),
				DOOR_MARK_COLOR,
				6.0,
				true
			)


## Each door names the room behind it: its kind, then its reward.
func _draw_door_labels() -> void:
	var font := ThemeDB.fallback_font
	for index in mini(door_rects.size(), door_labels.size()):
		var lines := door_labels[index].split("\n")
		var rect := door_rects[index]
		var width := 0.0
		for line in lines:
			width = maxf(width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x)
		var panel := Vector2(width + 20.0, 8.0 + lines.size() * (LABEL_FONT_SIZE + 6.0))
		var at: Vector2
		match _exit_side:
			&"north":
				at = Vector2(rect.get_center().x - panel.x / 2.0, rect.end.y + 16.0)
			&"south":
				at = Vector2(rect.get_center().x - panel.x / 2.0, rect.position.y - 16.0 - panel.y)
			_:
				at = Vector2(rect.position.x - 16.0 - panel.x, rect.get_center().y - panel.y / 2.0)
		var fade := 1.0 if exit_open else 0.6
		# The panel keeps its screen size and grows away from the door it names.
		var anchor := at + panel * ({&"north": Vector2(0.5, 0.0), &"south": Vector2(0.5, 1.0)}.get(_exit_side, Vector2(1.0, 0.5)) as Vector2)
		CameraDistance.draw_at(self, anchor)
		at -= anchor
		draw_rect(Rect2(at, panel), Color(LABEL_INK, 0.85 * fade))
		draw_rect(Rect2(at, panel), Color(DOOR_OPEN_COLOR if exit_open else DOOR_CLOSED_COLOR, fade), false, 3.0)
		for line_index in lines.size():
			draw_string(
				font, at + Vector2(10.0, 4.0 + (line_index + 1) * (LABEL_FONT_SIZE + 6.0) - 8.0),
				lines[line_index], HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, Color(LABEL_PAPER, fade)
			)
		draw_set_transform(Vector2.ZERO)


## The zone's own mark on the floor: ripples in the Cloister, a grate in the Foundry.
func _draw_pattern(bounds: Rect2) -> void:
	if not ZoneCatalog.has_zone(_zone_id):
		return
	var ink := Color(ZoneCatalog.get_accent(_zone_id), 0.2)
	var step := 192.0
	match ZoneCatalog.get_pattern(_zone_id):
		&"ripples":
			var row := 0
			var y := bounds.position.y + step / 2.0
			while y < bounds.end.y - 32.0:
				var x := bounds.position.x + step / 2.0 + (step / 2.0 if row % 2 == 1 else 0.0)
				while x < bounds.end.x - 32.0:
					draw_arc(Vector2(x, y), 30.0, 0.3, PI - 0.3, 10, ink, 3.0)
					draw_arc(Vector2(x, y), 18.0, 0.5, PI - 0.5, 8, ink, 2.0)
					x += step
				y += step / 2.0
				row += 1
		&"grate":
			var y := bounds.position.y + 64.0
			while y < bounds.end.y - 32.0:
				var x := bounds.position.x + 64.0
				while x < bounds.end.x - 32.0:
					for slit in 3:
						draw_line(Vector2(x - 18.0, y + slit * 8.0 - 8.0), Vector2(x + 18.0, y + slit * 8.0 - 8.0), ink, 3.0)
					x += step * 0.67
				y += step * 0.67
