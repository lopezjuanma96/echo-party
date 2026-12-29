class_name EnemyActor
extends CharacterBody2D


signal defeated(experience_reward: int)
## Emitted right after `defeated`, with where the enemy fell. Field drops listen.
signal killed(at: Vector2)
signal dealt_damage(enemy_id: StringName, target: Node, applied: float)


@export var enemy_id := &"drifter"
@export var enemy_name := "Drifter"
@export var move_speed := 90.0
@export var contact_damage := 10.0
@export var contact_interval := 0.5
@export var min_direction_time := 0.7
@export var max_direction_time := 2.0
@export var max_health := 50.0
@export var experience_reward := 50
@export var spawn_grace := 0.0

@onready var contact_area: Area2D = $ContactArea
@onready var body: Polygon2D = $Body

var move_direction := Vector2.ZERO
var direction_time_left := 0.0
var contact_time_left := 0.0
var contact_target: Node = null
var random := RandomNumberGenerator.new()
var simulation_seed := 1
var stable_spawn_order := 0
var health := max_health
var is_defeated := false
var sprite: CombatSprite
var _base_body_color := Color.WHITE
var _spawn_grace_elapsed := 0.0
## Seconds of freeze left. While above zero the enemy neither moves nor attacks nor
## advances any timer; see `apply_freeze`.
var _freeze_left := 0.0
var _frost: FrostShell


func _ready() -> void:
	health = max_health
	_base_body_color = body.color
	sprite = CombatSprite.attach(body, String(enemy_id))
	defeated.connect(sprite.shatter.unbind(1))
	if enemy_id in [&"drifter", &"skitter"]:
		dealt_damage.connect(_show_contact)
	random.seed = simulation_seed
	_choose_direction()
	if _freeze_left > 0.0:
		_show_frost()


func _process(_delta: float) -> void:
	# Colour states set `body.color`; the frost tint lives in `modulate`, so a thaw
	# only has to clear it and every state colour is still where it was.
	sprite.modulate = Color(body.modulate, body.color.a)
	sprite.animate(velocity, _sprite_direction(), _sprite_pose())


func _show_contact(id: StringName, target: Node, _applied: float) -> void:
	sprite.strike(id, global_position.direction_to((target as Node2D).global_position))


func _sprite_direction() -> Vector2:
	return velocity.normalized()


func _sprite_pose() -> int:
	return -1


func set_simulation_seed(value: int) -> void:
	simulation_seed = value
	random.seed = simulation_seed


func _physics_process(delta: float) -> void:
	if _advance_spawn_grace(delta):
		velocity = Vector2.ZERO
		return
	direction_time_left -= delta
	if direction_time_left <= 0.0:
		_choose_direction()

	velocity = move_direction * move_speed
	move_and_slide()

	if get_slide_collision_count() > 0:
		move_direction = move_direction.bounce(get_slide_collision(0).get_normal()).normalized()
		direction_time_left = random.randf_range(min_direction_time, max_direction_time)

	_damage_contact(delta)


## The shared gate at the top of every `_physics_process`: true means this step
## is spent (spawning in, or frozen) and the subclass must do nothing else. Spawn
## grace is not behaviour, so it keeps running under a freeze.
func _advance_spawn_grace(delta: float) -> bool:
	var frozen := _advance_freeze(delta)
	if spawn_grace > 0.0:
		_spawn_grace_elapsed += delta
		spawn_grace = maxf(spawn_grace - delta, 0.0)
		var pulse := 0.5 + 0.5 * sin(_spawn_grace_elapsed * 18.0)
		body.color = Color(_base_body_color, lerpf(0.35, 1.0, pulse))
		if spawn_grace <= 0.0:
			body.color = _base_body_color
		return true
	if frozen:
		velocity = Vector2.ZERO
		return true
	return false


## Freezes this enemy for `seconds`. A longer freeze replaces a shorter one and a
## shorter one never cuts a longer one. It still takes damage, an interrupting
## hit still breaks a cast, and darts already in flight keep flying.
func apply_freeze(seconds: float) -> void:
	if is_defeated or seconds <= 0.0:
		return
	_freeze_left = maxf(_freeze_left, seconds)
	if is_node_ready():
		_show_frost()


func is_frozen() -> bool:
	return _freeze_left > 0.0


func get_freeze_left() -> float:
	return _freeze_left


## Returns whether the enemy is frozen for this step. The step that runs the
## freeze out is still a frozen one.
func _advance_freeze(delta: float) -> bool:
	if _freeze_left <= 0.0:
		return false
	_freeze_left = maxf(_freeze_left - delta, 0.0)
	if _frost != null:
		_frost.set_remaining(_freeze_left)
	if _freeze_left <= 0.0:
		_hide_frost()
	return true


func _show_frost() -> void:
	if _frost == null:
		_frost = FrostShell.attach(self, body)
	_frost.set_remaining(_freeze_left)
	body.modulate = FrostShell.TINT
	sprite.frozen = true


func _hide_frost() -> void:
	body.modulate = Color.WHITE
	sprite.frozen = false
	if _frost != null:
		_frost.queue_free()
		_frost = null


func _choose_direction() -> void:
	move_direction = Vector2.RIGHT.rotated(random.randf_range(0.0, TAU))
	direction_time_left = random.randf_range(min_direction_time, max_direction_time)


func _damage_contact(delta: float) -> void:
	var next_target := _choose_contact_target()
	if next_target == null and next_target != contact_target:
		contact_time_left = 0.0
	contact_target = next_target
	if not is_instance_valid(contact_target):
		contact_target = null
		return

	contact_time_left -= delta
	if contact_time_left <= 0.0:
		_deal_damage(contact_target, contact_damage)
		contact_time_left = contact_interval


func _choose_contact_target() -> Node2D:
	var best: Node2D
	var best_distance_squared := INF
	for body_node in contact_area.get_overlapping_bodies():
		var candidate := body_node as Node2D
		if candidate == null or not candidate.has_method(&"take_damage"):
			continue
		var distance_squared := global_position.distance_squared_to(candidate.global_position)
		if (
			distance_squared < best_distance_squared
			or (
				is_equal_approx(distance_squared, best_distance_squared)
				and (best == null or candidate.name.naturalnocasecmp_to(best.name) < 0)
			)
		):
			best = candidate
			best_distance_squared = distance_squared
	return best


func _deal_damage(target: Node, amount: float) -> void:
	var health_before := float(target.get("health"))
	target.take_damage(amount)
	var applied := health_before - float(target.get("health"))
	dealt_damage.emit(enemy_id, target, applied)


func take_damage(amount: float, interrupts: bool = false) -> void:
	if is_defeated or spawn_grace > 0.0:
		return
	health = maxf(health - amount, 0.0)
	HitEffect.spawn(self, false)
	if health <= 0.0:
		is_defeated = true
		defeated.emit(experience_reward)
		killed.emit(global_position)
		queue_free()
		return
	_on_damaged(amount, interrupts)


func _on_damaged(_amount: float, _interrupts: bool) -> void:
	sprite.flash()
	body.color = Color("78e6a3")
	var hit_tween := create_tween()
	hit_tween.tween_property(body, "color", _base_body_color, 0.12)


func is_casting() -> bool:
	return false


## What this enemy is about to hit, as plain data for echo tactics; empty when it
## threatens nothing. Circles: {kind: &"circle", id, center, radius, time_left,
## damage}. Lines (darts, locked aim): {kind: &"line", id, origin, direction,
## length, speed, delay, radius, damage}. `time_left` and `delay` count seconds
## until the hit resolves or the dart starts moving. Geometry matches the real hit
## test of the subclass, not its drawing.
func get_threat() -> Dictionary:
	return {}


func _mcp_state() -> Dictionary:
	return {
		"enemy_id": String(enemy_id),
		"pos_x": global_position.x,
		"pos_y": global_position.y,
		"health": health,
		"max_health": max_health,
		"state": "spawn_grace" if spawn_grace > 0.0 else ("defeated" if is_defeated else "wander"),
		"cast_progress": 0.0,
		"move_speed": move_speed,
		"contact_damage": contact_damage,
		"contact_interval": contact_interval,
		"stable_spawn_order": stable_spawn_order,
		"is_frozen": is_frozen(),
	}
