class_name RoomHazards
extends Node2D
## The current room's ground hazards. Both treat the party and its enemies alike.
## Water (the Sunken Cloister) slows every walker standing in it. Vents (the Ember
## Foundry) ring orange for a moment and then flare, hurting whoever is inside.
## Echoes read `get_threats()` and leave a vent ring the way they leave a slam.
## Everything is a function of the room and the time in it: no random numbers.

const ZoneArt := preload("res://src/main/zone_art.gd")
const GROUP := &"room_hazards"
const WATER_SPEED := 0.55
const VENT_WARNING := 1.4
const VENT_FLARE := 0.35
const VENT_FIRST_DELAY := 4.0
const VENT_DAMAGE := 24.0
const META_BASE := &"water_base_speed"
const META_SCALED := &"water_scaled_speed"

var water_rects: Array[Rect2] = []
var vent_points: Array[Vector2] = []
var vent_radius := 110.0
var vent_period := 7.0
var vent_next: Array[float] = []
var vent_flare: Array[float] = []
var elapsed := 0.0
## Times each vent has flared this room, for tests and the state dump.
var flares := 0
var _slowed: Array[Node2D] = []


func _init() -> void:
	name = "RoomHazards"
	z_index = 0


func _ready() -> void:
	add_to_group(GROUP)


## Replaces the hazards with a room's. Anything slowed by the last room is let go.
func setup(hazards: Array) -> void:
	release_all()
	water_rects.clear()
	vent_points.clear()
	vent_next.clear()
	vent_flare.clear()
	elapsed = 0.0
	flares = 0
	for hazard: Dictionary in hazards:
		match hazard["kind"]:
			&"water":
				water_rects.append_array(hazard["rects"])
			&"vents":
				vent_radius = hazard.get("radius", 110.0)
				vent_period = hazard.get("period", 7.0)
				vent_points.append_array(hazard["points"])
	for index in vent_points.size():
		vent_next.append(VENT_FIRST_DELAY + vent_period * float(index) / float(vent_points.size()))
		vent_flare.append(0.0)
	queue_redraw()


func is_in_water(point: Vector2) -> bool:
	for rect in water_rects:
		if rect.has_point(point):
			return true
	return false


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if get_tree().paused:
		return
	elapsed += delta
	if not water_rects.is_empty():
		_slow_walkers()
	if not vent_points.is_empty():
		_tick_vents(delta)
	if not vent_points.is_empty():
		queue_redraw()


func _walkers() -> Array[Node2D]:
	var walkers: Array[Node2D] = []
	for group: StringName in [&"friendly_actors", &"enemies"]:
		for node in get_tree().get_nodes_in_group(group):
			var actor := node as Node2D
			if actor == null or actor.is_queued_for_deletion() or actor is OldBell or actor is HexTotem:
				continue
			if actor.get("move_speed") != null:
				walkers.append(actor)
	return walkers


## Scales `move_speed` while a walker stands in water and gives it back after. If
## something else changes the speed meanwhile, the new value becomes the base.
func _slow_walkers() -> void:
	var inside: Array[Node2D] = []
	for actor in _walkers():
		var wet := is_in_water(actor.global_position)
		var speed := float(actor.get("move_speed"))
		var slowed := actor.has_meta(META_BASE)
		if slowed and not is_equal_approx(speed, float(actor.get_meta(META_SCALED))):
			actor.set_meta(META_BASE, speed)
			slowed = false
			actor.remove_meta(META_BASE)
		if wet and not actor.has_meta(META_BASE):
			actor.set_meta(META_BASE, speed)
			actor.set_meta(META_SCALED, speed * WATER_SPEED)
			actor.set("move_speed", speed * WATER_SPEED)
		elif not wet and actor.has_meta(META_BASE):
			_release(actor)
		if wet:
			inside.append(actor)
	for actor in _slowed:
		if is_instance_valid(actor) and not inside.has(actor) and actor.has_meta(META_BASE):
			_release(actor)
	_slowed = inside


func _release(actor: Node2D) -> void:
	actor.set("move_speed", float(actor.get_meta(META_BASE)))
	actor.remove_meta(META_BASE)
	actor.remove_meta(META_SCALED)


func release_all() -> void:
	for actor in _slowed:
		if is_instance_valid(actor) and actor.has_meta(META_BASE):
			_release(actor)
	_slowed.clear()


func _exit_tree() -> void:
	release_all()


func _tick_vents(delta: float) -> void:
	for index in vent_points.size():
		vent_flare[index] = maxf(vent_flare[index] - delta, 0.0)
		vent_next[index] -= delta
		if vent_next[index] > 0.0:
			continue
		vent_next[index] += vent_period
		vent_flare[index] = VENT_FLARE
		flares += 1
		_flare(vent_points[index])


func _flare(point: Vector2) -> void:
	for group: StringName in [&"friendly_actors", &"enemies"]:
		for node in get_tree().get_nodes_in_group(group):
			var actor := node as Node2D
			if (
				actor == null
				or actor.is_queued_for_deletion()
				or actor is HexTotem
				or bool(actor.get("is_defeated"))
				or actor.global_position.distance_to(point) > vent_radius
			):
				continue
			actor.take_damage(VENT_DAMAGE)


## Circles for `EchoTactics`: one per vent that is about to flare.
func get_threats() -> Array[Dictionary]:
	var threats: Array[Dictionary] = []
	for index in vent_points.size():
		if vent_next[index] > VENT_WARNING or vent_next[index] <= 0.0:
			continue
		threats.append({
			"kind": &"circle",
			"id": get_instance_id() + index + 1,
			"center": vent_points[index],
			"radius": vent_radius,
			"time_left": vent_next[index],
			"damage": VENT_DAMAGE,
			"interruptible": false,
			"source_position": vent_points[index],
		})
	return threats


## The vents. The Arena paints the water, under its walls and doors.
func _draw() -> void:
	for index in vent_points.size():
		var progress := -1.0
		if vent_next[index] <= VENT_WARNING:
			progress = 1.0 - vent_next[index] / VENT_WARNING
		ZoneArt.vent(self, vent_points[index], vent_radius, progress, vent_flare[index] / VENT_FLARE)
