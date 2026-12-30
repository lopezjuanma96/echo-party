class_name HubWorld
extends Node2D
## The hub's room: floor, walls, and the carpet that leads to the Gate. It sits on
## the arena's floor in the same scene, so the hero walks in it exactly as in a room.
## Stations, statues and figures are `HubSpot` children placed by `HubController`.

## The walkable room. The camera is held to the viewport around it, so the whole hub
## is on screen at once.
const ROOM := Rect2(-640.0, -330.0, 1280.0, 660.0)
const VIEW := Rect2(-640.0, -360.0, 1280.0, 720.0)
const SPAWN := Vector2(400.0, 80.0)
const WALL_THICKNESS := 48.0
const WALL_LAYER := 1
const POSITIONS := {
	&"gate": Vector2(584.0, 0.0),
	&"echo_stones": Vector2(-60.0, -226.0),
	&"armoury": Vector2(-468.0, -206.0),
	&"dummy": Vector2(-250.0, 176.0),
	&"pedestal": Vector2(-452.0, 188.0),
	&"board": Vector2(430.0, -168.0),
}
const PARTY_POSITIONS: Array[Vector2] = [Vector2(-190.0, -112.0), Vector2(70.0, -112.0)]
const FALLEN_POSITION := Vector2(-60.0, -104.0)
const MEMORIAL_POSITIONS: Array[Vector2] = [Vector2(160.0, -262.0), Vector2(250.0, -262.0)]
const FRAME := Color("0c0d20")
const CourtProps := preload("res://src/main/court_props.gd")
## Centre of the gate-side lozenge in tools/art/hub_hall.gd.
const GUIDE := Vector2(440, 0)
## Where the marks that point at the Echo Stones sit: just east of them, pointing west.
const STONES_GUIDE := Vector2(72, -226)
## How far, in pixels, and how fast the stones' marks slide toward the stones.
const GUIDE_SLIDE := 8.0
const GUIDE_SPEED := 2.4
const HALL_PATH := "res://assets/art/hub_hall.png"
const FLOOR_WARM := Color("815451")
const WALL_FACE := Color("23244a")
const WALL_TOP := Color("4a4f86")
const CARPET := Color("74304e")
const CARPET_EDGE := Color(0.95, 0.74, 0.4, 0.55)

## True while the way to the Gate should be pointed out: the first visit, or the
## Gate open and nothing else left to do.
var guide_gate := false:
	set(value):
		guide_gate = value
		queue_redraw()
## True while someone waits for a place: the same marks, pointing at the Echo Stones.
var guide_stones := false:
	set(value):
		guide_stones = value
		set_process(value)
		queue_redraw()
var gate_open := true
var _hall: Texture2D
var _age := 0.0


func _ready() -> void:
	z_index = 0
	set_process(guide_stones)
	if ResourceLoader.exists(HALL_PATH):
		_hall = load(HALL_PATH) as Texture2D
	_build_walls()


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func _build_walls() -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	var sides := [
		Rect2(ROOM.position.x - WALL_THICKNESS, ROOM.position.y - WALL_THICKNESS, ROOM.size.x + WALL_THICKNESS * 2.0, WALL_THICKNESS),
		Rect2(ROOM.position.x - WALL_THICKNESS, ROOM.end.y, ROOM.size.x + WALL_THICKNESS * 2.0, WALL_THICKNESS),
		Rect2(ROOM.position.x - WALL_THICKNESS, ROOM.position.y, WALL_THICKNESS, ROOM.size.y),
		Rect2(ROOM.end.x, ROOM.position.y, WALL_THICKNESS, ROOM.size.y),
	]
	for rect: Rect2 in sides:
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = rect.get_center()
		body.add_child(collider)
	add_child(body)


func _draw() -> void:
	var arena := Rect2(-900.0, -562.0, 1800.0, 1124.0)
	# Everything outside the room is dark, whatever the window shape.
	draw_rect(Rect2(arena.position, Vector2(arena.size.x, ROOM.position.y - arena.position.y)), FRAME)
	draw_rect(Rect2(arena.position.x, ROOM.end.y, arena.size.x, arena.end.y - ROOM.end.y), FRAME)
	draw_rect(Rect2(arena.position.x, ROOM.position.y, ROOM.position.x - arena.position.x, ROOM.size.y), FRAME)
	draw_rect(Rect2(ROOM.end.x, ROOM.position.y, arena.end.x - ROOM.end.x, ROOM.size.y), FRAME)
	if _hall:
		draw_texture_rect(_hall, VIEW, false)
	else:
		draw_rect(ROOM, FLOOR_WARM)
		_draw_walls()
		var strip := Rect2(SPAWN.x - 160.0, -120.0, POSITIONS[&"gate"].x - SPAWN.x + 160.0, 240.0)
		draw_rect(strip, CARPET)
		draw_rect(strip, CARPET_EDGE, false, 3.0)
	if guide_gate:
		_draw_guide()
	if guide_stones:
		_draw_stones_guide()


func _draw_walls() -> void:
	var inner := ROOM.grow(-12.0)
	draw_rect(Rect2(ROOM.position, Vector2(ROOM.size.x, 22.0)), WALL_FACE)
	draw_rect(Rect2(ROOM.position, Vector2(ROOM.size.x, 6.0)), WALL_TOP)
	draw_rect(Rect2(ROOM.position.x, ROOM.end.y - 14.0, ROOM.size.x, 14.0), WALL_FACE)
	draw_rect(Rect2(ROOM.position, Vector2(14.0, ROOM.size.y)), WALL_FACE)
	draw_rect(Rect2(ROOM.end.x - 14.0, ROOM.position.y, 14.0, ROOM.size.y), WALL_FACE)
	draw_rect(inner, WALL_TOP, false, 2.0)


## Embroidered direction marks disappear when the gate is barred.
func _draw_guide() -> void:
	if CourtProps.draw(self, &"gate_guide", GUIDE):
		return
	for x in [GUIDE.x - 24, GUIDE.x, GUIDE.x + 24]:
		draw_polyline(PackedVector2Array([
			Vector2(x - 8, -16), Vector2(x + 8, 0), Vector2(x - 8, 16)
		]), CARPET_EDGE, 6.0)


## The Gate's chevrons turned to face west and sliding toward the stones, so the one
## mark that moves in the hub is the one that says where to go.
func _draw_stones_guide() -> void:
	var slide := -roundf(fposmod(_age * GUIDE_SPEED, 1.0) * GUIDE_SLIDE)
	draw_set_transform(STONES_GUIDE + Vector2(slide, 0.0), PI)
	if not CourtProps.draw(self, &"gate_guide"):
		for x in [-24, 0, 24]:
			draw_polyline(PackedVector2Array([
				Vector2(x - 8, -16), Vector2(x + 8, 0), Vector2(x - 8, 16)
			]), CARPET_EDGE, 6.0)
	draw_set_transform(Vector2.ZERO, 0.0)
