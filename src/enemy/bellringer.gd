extends EnemyActor
## Tests reach and interrupts. It keeps its distance and rings a bell, an
## interruptible cast, to call Skitters. Break the ring or run it down; called
## Skitters give no XP, so letting it ring is never a way to farm.

signal cast_resolved
signal cast_interrupted

const RING_DURATION := 1.6
const RING_COOLDOWN := 3.0
const FIRST_RING_DELAY := 1.0
const RING_RADIUS := 56.0
const BREAK_DAMAGE := 55.0
const STUN_DURATION := 1.5
const CALL_COUNT := 3
const CALL_SPREAD := 64.0
const CALL_GRACE := 0.8
const MAX_CALLED := 8
const FLEE_DISTANCE := 250.0
const KEEP_DISTANCE := 380.0
const FLEE_SPEED_SCALE := 1.2
const RING_COLOR := Color("d9b24a")
const RING_EDGE := Color("7d5a14")
const RING_ACCENT := Color("ffe39a")
const SKITTER_SCENE := preload("res://src/enemy/skitter.tscn")

@onready var telegraph: Telegraph = $Telegraph

@export var flee_distance := FLEE_DISTANCE
@export var keep_distance := KEEP_DISTANCE

var state := &"kite"
var state_time_left := 0.0
var ring_cooldown_left := FIRST_RING_DELAY
var ring_damage_taken := 0.0
var target: Node2D
var _called: Array[EnemyActor] = []


func _ready() -> void:
	super()
	telegraph.top_level = false


func _sprite_pose() -> int:
	if is_casting():
		return 6 if get_cast_progress() < 0.5 else 7
	return 8 if state == &"stunned" else -1


func is_casting() -> bool:
	return state == &"ring"


func get_called_count() -> int:
	_prune_called()
	return _called.size()


func _physics_process(delta: float) -> void:
	if _advance_spawn_grace(delta):
		velocity = Vector2.ZERO
		return
	ring_cooldown_left = maxf(ring_cooldown_left - delta, 0.0)
	match state:
		&"ring":
			_tick_ring(delta)
		&"stunned":
			_tick_stunned(delta)
		_:
			_tick_kite()
	move_and_slide()


func _tick_kite() -> void:
	target = EnemyTargeting.nearest_friendly(self)
	state_time_left = ring_cooldown_left
	velocity = Vector2.ZERO
	if not is_instance_valid(target):
		return
	var in_view := EnemyTargeting.in_hero_view(self)
	if ring_cooldown_left <= 0.0 and in_view and get_called_count() < MAX_CALLED:
		_start_ring()
		return
	var to_target := target.global_position - global_position
	if to_target.is_zero_approx():
		return
	var distance := to_target.length()
	if not in_view or distance > keep_distance:
		velocity = to_target.normalized() * move_speed
	elif distance < flee_distance:
		velocity = -to_target.normalized() * move_speed * FLEE_SPEED_SCALE


func _start_ring() -> void:
	state = &"ring"
	state_time_left = RING_DURATION
	ring_damage_taken = 0.0
	velocity = Vector2.ZERO
	telegraph.show_area(RING_RADIUS, RING_COLOR, true, RING_EDGE, RING_ACCENT)
	queue_redraw()


func _tick_ring(delta: float) -> void:
	velocity = Vector2.ZERO
	state_time_left = maxf(state_time_left - delta, 0.0)
	telegraph.set_progress(get_cast_progress())
	queue_redraw()
	if state_time_left > 0.0:
		return
	_call_skitters()
	_end_ring()
	cast_resolved.emit()


func _call_skitters() -> void:
	var first_angle := random.randf_range(0.0, TAU)
	for index in CALL_COUNT:
		var skitter := SKITTER_SCENE.instantiate() as EnemyActor
		skitter.experience_reward = 0
		skitter.spawn_grace = CALL_GRACE
		skitter.set_simulation_seed(random.randi())
		var angle := first_angle + TAU * float(index) / float(CALL_COUNT)
		if spawn_adopted(skitter, position + Vector2.from_angle(angle) * CALL_SPREAD):
			_called.append(skitter)


func _prune_called() -> void:
	for index in range(_called.size() - 1, -1, -1):
		var called := _called[index]
		if not is_instance_valid(called) or called.is_defeated or called.is_queued_for_deletion():
			_called.remove_at(index)


func _end_ring() -> void:
	telegraph.clear()
	ring_damage_taken = 0.0
	ring_cooldown_left = RING_COOLDOWN
	state = &"kite"
	state_time_left = 0.0
	queue_redraw()


func _tick_stunned(delta: float) -> void:
	velocity = Vector2.ZERO
	state_time_left = maxf(state_time_left - delta, 0.0)
	if state_time_left <= 0.0:
		state = &"kite"


func _on_damaged(amount: float, interrupts: bool) -> void:
	super(amount, interrupts)
	if state != &"ring":
		return
	ring_damage_taken += amount
	if interrupts or ring_damage_taken >= BREAK_DAMAGE:
		_interrupt()


func _interrupt() -> void:
	telegraph.clear()
	ring_damage_taken = 0.0
	ring_cooldown_left = RING_COOLDOWN
	state = &"stunned"
	state_time_left = STUN_DURATION
	velocity = Vector2.ZERO
	EnemyPopup.show_on(self, "INTERRUPTED", EnemyPopup.BREAK_COLOR)
	cast_interrupted.emit()
	queue_redraw()


func get_cast_progress() -> float:
	if state != &"ring":
		return 0.0
	return 1.0 - state_time_left / RING_DURATION


func _draw() -> void:
	if state == &"ring":
		CastMarks.draw(self, get_cast_progress(), RING_COLOR)


func _mcp_state() -> Dictionary:
	return _state_dict(state, state_time_left, {
		"cast_progress": get_cast_progress(),
		"called": get_called_count(),
		"target": String(target.name) if is_instance_valid(target) else "",
		"flee_distance": flee_distance,
		"keep_distance": keep_distance,
	})
