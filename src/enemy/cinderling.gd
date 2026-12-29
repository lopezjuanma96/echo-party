extends EnemyActor
## Tests area damage and early kills. It runs in, lights a fuse and bursts in a
## circle that hurts friendlies and every other enemy in it: kill it before it
## arrives, or let it reach the enemies instead.

const CHASE_SPEED_SCALE := 1.0
const FUSE_SPEED_SCALE := 0.4
const IGNITE_RANGE := 60.0
const FUSE_DURATION := 0.9
const BURST_RADIUS := 96.0
const BURST_DAMAGE := 45.0
const BURST_ENEMY_DAMAGE := 60.0
const BURST_COLOR := Color("e8541a")
const EMBER := Color("ff9a3c")

@onready var telegraph: Telegraph = $Telegraph

var state := &"chase"
var state_time_left := 0.0
var target: Node2D


func _ready() -> void:
	super()
	telegraph.top_level = false


func _sprite_pose() -> int:
	return 8 if state == &"fuse" else -1


func _physics_process(delta: float) -> void:
	if _advance_spawn_grace(delta):
		velocity = Vector2.ZERO
		return
	target = EnemyTargeting.nearest_friendly(self)
	velocity = Vector2.ZERO
	if state == &"fuse":
		_tick_fuse(delta)
	else:
		_tick_chase()
	move_and_slide()


func _tick_chase() -> void:
	if not is_instance_valid(target):
		return
	velocity = EnemyChase.velocity(self, target, move_speed * CHASE_SPEED_SCALE)
	if global_position.distance_to(target.global_position) <= IGNITE_RANGE:
		_light_fuse()


func _light_fuse() -> void:
	state = &"fuse"
	state_time_left = FUSE_DURATION
	telegraph.show_area(BURST_RADIUS, BURST_COLOR)
	queue_redraw()


func _tick_fuse(delta: float) -> void:
	state_time_left = maxf(state_time_left - delta, 0.0)
	telegraph.set_progress(1.0 - state_time_left / FUSE_DURATION, state_time_left <= 0.1)
	body.color = _base_body_color.lerp(EMBER, 0.5 + 0.5 * sin((FUSE_DURATION - state_time_left) * 28.0))
	if is_instance_valid(target):
		velocity = EnemyChase.velocity(self, target, move_speed * FUSE_SPEED_SCALE)
	queue_redraw()
	if state_time_left <= 0.0:
		_burst()


func _burst() -> void:
	for actor in EnemyTargeting.friendlies_in_circle(self, global_position, BURST_RADIUS):
		_deal_damage(actor, BURST_DAMAGE)
	for enemy_node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := enemy_node as EnemyActor
		if (
			enemy == null
			or enemy == self
			or enemy.is_defeated
			or enemy.is_queued_for_deletion()
			or global_position.distance_to(enemy.global_position) > BURST_RADIUS
		):
			continue
		enemy.take_damage(BURST_ENEMY_DAMAGE)
	HitEffect.spawn(self, true, BURST_RADIUS)
	telegraph.clear()
	# It spent itself: no kill, no XP, no drop, but the body still shatters.
	is_defeated = true
	sprite.shatter()
	queue_free()


func get_threat() -> Dictionary:
	if state != &"fuse" or spawn_grace > 0.0:
		return {}
	return {
		"kind": &"circle",
		"id": get_instance_id(),
		"center": global_position,
		"radius": BURST_RADIUS,
		"time_left": state_time_left + get_freeze_left(),
		"damage": BURST_DAMAGE,
		"interruptible": false,
		"source_position": global_position,
	}


func _mcp_state() -> Dictionary:
	return _state_dict(state, state_time_left, {
		"target": String(target.name) if is_instance_valid(target) else "",
		"burst_radius": BURST_RADIUS,
	})
