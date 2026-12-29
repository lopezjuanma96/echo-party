extends EnemyActor
## Tests mobility. It walks up, dives, and travels unseen as a moving mound of
## earth, then locks a circle under its target and erupts. Whoever stands still
## in the circle is hit; it is untargetable while down, and a Frost Bell, which
## freezes it, forces it up. Echoes do not chase it while it is down.

const SURFACE_DURATION := 1.4
const DIVE_DURATION := 0.5
const TRAVEL_SPEED := 230.0
const TRAVEL_LIMIT := 3.2
const ARRIVE_DISTANCE := 34.0
const ERUPT_WINDUP := 0.9
const ERUPT_RADIUS := 78.0
const ERUPT_DAMAGE := 55.0
const EXPOSED_DURATION := 1.6
const EDGE_MARGIN := 40.0
const ERUPT_COLOR := Color("b3261e")
const HIDDEN_GROUP := &"hidden_enemies"
const ArenaScript := preload("res://src/main/arena.gd")

@onready var telegraph: Telegraph = $Telegraph

var state := &"surface"
var state_time_left := SURFACE_DURATION
var target: Node2D
var erupt_center := Vector2.ZERO
var _travel_time := 0.0
var _mark: GroundMark


func _ready() -> void:
	super()
	telegraph.top_level = true
	_mark = GroundMark.attach(self)


func _sprite_pose() -> int:
	if state == &"exposed" and state_time_left > EXPOSED_DURATION - 0.15:
		return 10
	return 8 if state == &"dive" else -1


func is_untargetable() -> bool:
	return state == &"burrowed" or state == &"erupt"


func is_burrowed() -> bool:
	return is_untargetable()


func _physics_process(delta: float) -> void:
	if _advance_spawn_grace(delta):
		velocity = Vector2.ZERO
		return
	state_time_left = maxf(state_time_left - delta, 0.0)
	velocity = Vector2.ZERO
	match state:
		&"dive":
			_tick_dive()
		&"burrowed":
			_tick_burrowed(delta)
		&"erupt":
			_tick_erupt()
		&"exposed":
			_tick_exposed()
		_:
			_tick_surface()
	move_and_slide()


func _tick_surface() -> void:
	target = EnemyTargeting.nearest_friendly(self)
	if is_instance_valid(target):
		velocity = EnemyChase.velocity(self, target, move_speed)
	if state_time_left <= 0.0 and is_instance_valid(target):
		state = &"dive"
		state_time_left = DIVE_DURATION


func _tick_dive() -> void:
	body.scale = Vector2.ONE * maxf(state_time_left / DIVE_DURATION, 0.15)
	if state_time_left > 0.0:
		return
	_go_under()


func _go_under() -> void:
	state = &"burrowed"
	_travel_time = 0.0
	target = EnemyTargeting.nearest_friendly(self)
	remove_from_group(&"enemies")
	add_to_group(HIDDEN_GROUP)
	collision_layer = 0
	_set_visible_body(false)
	_mark.show_mark()


func _tick_burrowed(delta: float) -> void:
	_travel_time += delta
	if not is_instance_valid(target) or bool(target.get("is_defeated")):
		target = EnemyTargeting.nearest_friendly(self)
	if not is_instance_valid(target):
		_surface(EXPOSED_DURATION)
		return
	var to_target := target.global_position - global_position
	if to_target.length() <= ARRIVE_DISTANCE or _travel_time >= TRAVEL_LIMIT:
		_start_erupt(target.global_position if to_target.length() <= ARRIVE_DISTANCE * 2.0 else global_position)
		return
	global_position = (global_position + to_target.normalized() * TRAVEL_SPEED * delta)
	global_position = global_position.clamp(
		ArenaScript.room_rect.position + Vector2.ONE * EDGE_MARGIN, ArenaScript.room_rect.end - Vector2.ONE * EDGE_MARGIN
	)


func _start_erupt(center: Vector2) -> void:
	state = &"erupt"
	state_time_left = ERUPT_WINDUP
	erupt_center = center
	_mark.locked = true
	telegraph.global_position = center
	telegraph.show_area(ERUPT_RADIUS, ERUPT_COLOR)


func _tick_erupt() -> void:
	telegraph.set_progress(1.0 - state_time_left / ERUPT_WINDUP, state_time_left <= 0.1)
	if state_time_left > 0.0:
		return
	for actor in EnemyTargeting.friendlies_in_circle(self, erupt_center, ERUPT_RADIUS):
		_deal_damage(actor, ERUPT_DAMAGE)
	global_position = erupt_center
	_surface(EXPOSED_DURATION)


func _tick_exposed() -> void:
	if state_time_left <= 0.0:
		state = &"surface"
		state_time_left = SURFACE_DURATION


## Comes up where it is, visible and hittable, for `seconds`.
func _surface(seconds: float) -> void:
	telegraph.clear()
	_mark.hide_mark()
	_mark.locked = false
	remove_from_group(HIDDEN_GROUP)
	if not is_in_group(&"enemies"):
		add_to_group(&"enemies")
	collision_layer = 4
	body.scale = Vector2.ONE
	_set_visible_body(true)
	state = &"exposed"
	state_time_left = seconds


func _set_visible_body(shown: bool) -> void:
	var has_art := sprite.texture != null
	sprite.visible = shown and has_art
	body.visible = shown and not has_art


## A freeze pulls it out of the ground, frozen where it surfaces.
func apply_freeze(seconds: float) -> void:
	if is_untargetable():
		_surface(EXPOSED_DURATION)
	super(seconds)


func get_threat() -> Dictionary:
	if state == &"erupt":
		return _erupt_threat(erupt_center, state_time_left + get_freeze_left())
	if state == &"burrowed":
		# Still tracking: the circle follows the mound, with the full windup to spare.
		return _erupt_threat(global_position, ERUPT_WINDUP)
	return {}


func _erupt_threat(center: Vector2, time_left: float) -> Dictionary:
	return {
		"kind": &"circle",
		"id": get_instance_id(),
		"center": center,
		"radius": ERUPT_RADIUS,
		"time_left": time_left,
		"damage": ERUPT_DAMAGE,
		"interruptible": false,
		"source_position": global_position,
	}


func _mcp_state() -> Dictionary:
	return _state_dict(state, state_time_left, {
		"burrowed": is_untargetable(),
		"erupt_x": erupt_center.x,
		"erupt_y": erupt_center.y,
		"target": String(target.name) if is_instance_valid(target) else "",
	})
