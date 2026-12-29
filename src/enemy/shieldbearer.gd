extends EnemyActor
## Tests flanking, splash and interrupts. A guard in front turns aside most direct
## hits; it turns slowly, so walk around it. Area damage ignores the guard, and an
## interrupting hit breaks it. Its bash is a short interruptible windup.

signal cast_resolved
signal cast_interrupted

const TURN_RATE := 1.2
const ALIGNED_ANGLE := 0.6
const TURNING_SPEED_SCALE := 0.3
## Hits from inside this half-angle of its front are guarded.
const GUARD_HALF_ARC := deg_to_rad(65.0)
const GUARD_PASS := 0.15
const GUARD_BREAK_DURATION := 3.0
const BASH_REACH := 52.0
const BASH_RADIUS := 52.0
const BASH_DAMAGE := 50.0
const BASH_WINDUP := 0.9
const BASH_RECOVER := 0.7
const BASH_COOLDOWN := 1.1
const STAGGER_DURATION := 1.0
const BASH_COLOR := Color("db1a21")
const GUARD_COLOR := Color("9fb0c2")

@onready var telegraph: Telegraph = $Telegraph

var state := &"chase"
var state_time_left := 0.0
var facing := Vector2.RIGHT
var guard_broken_left := 0.0
var bash_center := Vector2.ZERO
var target: Node2D


func _ready() -> void:
	super()
	telegraph.top_level = true
	facing = Vector2.from_angle(float(stable_spawn_order) * 0.9)


func _sprite_direction() -> Vector2:
	return facing


func _sprite_pose() -> int:
	if is_casting():
		return 6 if get_cast_progress() < 0.5 else 7
	return 8 if state == &"stagger" else -1


func is_casting() -> bool:
	return state == &"windup"


func get_guard_half_arc() -> float:
	return GUARD_HALF_ARC


func is_guard_up() -> bool:
	return guard_broken_left <= 0.0


## Whether a hit travelling along `direction` would be guarded right now.
func guards_against(direction: Vector2) -> bool:
	if not is_guard_up() or direction.is_zero_approx():
		return false
	return (-direction.normalized()).dot(facing) >= cos(GUARD_HALF_ARC)


func _physics_process(delta: float) -> void:
	if _advance_spawn_grace(delta):
		velocity = Vector2.ZERO
		return
	guard_broken_left = maxf(guard_broken_left - delta, 0.0)
	body.rotation = facing.angle()
	match state:
		&"windup":
			_tick_windup(delta)
		&"recover":
			_tick_timed(delta, &"cooldown", BASH_COOLDOWN)
		&"stagger":
			_tick_timed(delta, &"chase", 0.0)
		&"cooldown":
			_tick_cooldown(delta)
		_:
			_tick_chase(delta)
	move_and_slide()
	queue_redraw()


func _tick_timed(delta: float, next_state: StringName, next_time: float) -> void:
	velocity = Vector2.ZERO
	state_time_left = maxf(state_time_left - delta, 0.0)
	if state_time_left <= 0.0:
		state = next_state
		state_time_left = next_time


func _tick_cooldown(delta: float) -> void:
	state_time_left = maxf(state_time_left - delta, 0.0)
	_advance(delta)
	if state_time_left <= 0.0:
		state = &"chase"


func _tick_chase(delta: float) -> void:
	_advance(delta)
	if (
		is_instance_valid(target)
		and _aligned()
		and target.global_position.distance_to(_bash_point()) <= BASH_RADIUS + 6.0
	):
		_start_windup()


func _aligned() -> bool:
	var to_target := target.global_position - global_position
	return absf(facing.angle_to(to_target)) <= ALIGNED_ANGLE


func _bash_point() -> Vector2:
	return global_position + facing * BASH_REACH


## Turns toward the nearest friendly at a fixed rate and walks only once lined up.
func _advance(delta: float) -> void:
	target = EnemyTargeting.nearest_friendly(self)
	velocity = Vector2.ZERO
	if not is_instance_valid(target):
		return
	var to_target := target.global_position - global_position
	if to_target.is_zero_approx():
		return
	var turn := clampf(facing.angle_to(to_target), -TURN_RATE * delta, TURN_RATE * delta)
	facing = facing.rotated(turn).normalized()
	var speed_scale := 1.0 if _aligned() else TURNING_SPEED_SCALE
	velocity = EnemyChase.velocity(self, target, move_speed * speed_scale)


func _start_windup() -> void:
	state = &"windup"
	state_time_left = BASH_WINDUP
	velocity = Vector2.ZERO
	bash_center = _bash_point()
	telegraph.global_position = bash_center
	telegraph.show_area(BASH_RADIUS, BASH_COLOR, true, Color("7a0c14"), Color("ff8471"))


func _tick_windup(delta: float) -> void:
	velocity = Vector2.ZERO
	state_time_left = maxf(state_time_left - delta, 0.0)
	telegraph.set_progress(get_cast_progress(), state_time_left <= 0.1)
	if state_time_left > 0.0:
		return
	for actor in EnemyTargeting.friendlies_in_circle(self, bash_center, BASH_RADIUS):
		_deal_damage(actor, BASH_DAMAGE)
	telegraph.clear()
	state = &"recover"
	state_time_left = BASH_RECOVER
	cast_resolved.emit()


func get_cast_progress() -> float:
	if state != &"windup":
		return 0.0
	return 1.0 - state_time_left / BASH_WINDUP


func get_threat() -> Dictionary:
	if state != &"windup" or spawn_grace > 0.0:
		return {}
	return {
		"kind": &"circle",
		"id": get_instance_id(),
		"center": bash_center,
		"radius": BASH_RADIUS,
		"time_left": state_time_left + get_freeze_left(),
		"damage": BASH_DAMAGE,
		"interruptible": true,
		"source_position": global_position,
	}


func _hit_scale(_amount: float, interrupts: bool, hit_direction: Vector2) -> float:
	var blocked := guards_against(hit_direction)
	if interrupts and is_guard_up():
		_break_guard()
	elif blocked:
		EnemyPopup.show_on(self, "BLOCKED", EnemyPopup.BLOCK_COLOR)
	return GUARD_PASS if blocked else 1.0


## An interrupting hit lowers the guard for a while, cancels a bash in progress and
## staggers the bearer for a moment.
func _break_guard() -> void:
	guard_broken_left = GUARD_BREAK_DURATION
	EnemyPopup.show_on(self, "GUARD BROKEN", EnemyPopup.BREAK_COLOR)
	if state == &"windup":
		telegraph.clear()
		cast_interrupted.emit()
	state = &"stagger"
	state_time_left = STAGGER_DURATION
	velocity = Vector2.ZERO


func _draw() -> void:
	var reach := get_body_radius() + 8.0
	var heading := facing.angle()
	if is_guard_up():
		var points := PackedVector2Array()
		for step in 9:
			var angle := heading - GUARD_HALF_ARC + 2.0 * GUARD_HALF_ARC * float(step) / 8.0
			points.append((Vector2.from_angle(angle) * reach).snapped(Vector2(2, 2)))
		draw_polyline(points, PixelFX.INK, 10.0)
		draw_polyline(points, GUARD_COLOR, 6.0)
	else:
		# A broken guard: two stubs and a gap, with a bar for the time until it is back.
		for sign_value: float in [-1.0, 1.0]:
			var points := PackedVector2Array()
			for step in 3:
				var angle := heading + sign_value * (GUARD_HALF_ARC * (0.55 + 0.45 * float(step) / 2.0))
				points.append((Vector2.from_angle(angle) * reach).snapped(Vector2(2, 2)))
			draw_polyline(points, PixelFX.INK, 8.0)
			draw_polyline(points, Color(GUARD_COLOR, 0.5), 4.0)
		var share := guard_broken_left / GUARD_BREAK_DURATION
		draw_rect(Rect2(Vector2(-14.0, reach + 8.0), Vector2(28.0, 6.0)), PixelFX.INK)
		draw_rect(Rect2(Vector2(-12.0, reach + 10.0), Vector2(snappedf(24.0 * share, 2.0), 2.0)), GUARD_COLOR)
	if state == &"windup":
		CastMarks.draw(self, get_cast_progress(), Color("ff87cd"))


func _mcp_state() -> Dictionary:
	return _state_dict(state, state_time_left, {
		"facing_x": facing.x,
		"facing_y": facing.y,
		"guard_up": is_guard_up(),
		"guard_broken_left": guard_broken_left,
		"cast_progress": get_cast_progress(),
		"target": String(target.name) if is_instance_valid(target) else "",
	})
