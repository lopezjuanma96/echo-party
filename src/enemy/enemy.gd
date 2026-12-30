class_name EnemyActor
extends CharacterBody2D


signal defeated(experience_reward: int)
## Damage that landed, after guards and wards.
signal hurt(amount: float)
## Emitted right after `defeated`, with where the enemy fell. Field drops listen.
signal killed(at: Vector2)
signal dealt_damage(enemy_id: StringName, target: Node, applied: float)


## The share of a hit a linked enemy takes while its Chanter lives.
const WARD_SCALE := 0.4

const HEAVY_HEALTH := 250.0
## A hit this big stops the target's sprite for a moment.
const HOLD_DAMAGE := 30.0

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
## The elite modifier on this enemy (see EnemyModifiers), or empty.
@export var elite_id := &""
## How strongly a wanderer leans toward the nearest friendly when it picks a
## direction: 0 is the old random walk, 1 a straight chase.
@export var drift_weight := 0.0
## True for something fixed to the ground: a push rocks it and never moves it.
@export var immovable := false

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
## Elite state: the share of each hit that gets through, and the warding timer
## (seconds until the next hit is ignored again; zero means the ward is up).
var damage_taken_scale := 1.0
var ward_left := 0.0
## A Chanter whose link shields this enemy, or null.
var warded_by: EnemyActor
var _body_radius := -1.0
## Share of maximum health a new enemy starts with (a revived wisp).
var start_health_fraction := 1.0
## True when whoever made this enemy already set its maximum health, so a
## director's party scaling must not apply to it again.
var health_fixed_by_parent := false


func _ready() -> void:
	health = max_health * start_health_fraction
	_base_body_color = body.color
	sprite = CombatSprite.attach(body, String(enemy_id))
	defeated.connect(sprite.shatter.unbind(1))
	if is_heavy():
		EnemyHealthBar.attach(self)
	if enemy_id in [&"drifter", &"skitter", &"twin_wisp"]:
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
	var near := EnemyTargeting.nearest_friendly(self)
	if near != null and EnemyChase.in_contact(self, near):
		velocity = Vector2.ZERO
	elif near != null:
		velocity += EnemyChase.separation(self) * move_speed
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
	if not frozen:
		ward_left = maxf(ward_left - delta, 0.0)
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


## A drifter wanders but leans toward the nearest friendly, so the first enemy
## of a run does come for you. The random draws stay the same two per choice.
func _choose_direction() -> void:
	move_direction = Vector2.RIGHT.rotated(random.randf_range(0.0, TAU))
	direction_time_left = random.randf_range(min_direction_time, max_direction_time)
	var near := EnemyTargeting.nearest_friendly(self) if is_inside_tree() else null
	if near != null and drift_weight > 0.0:
		var toward := (near.global_position - global_position).normalized()
		move_direction = (move_direction * (1.0 - drift_weight) + toward * drift_weight).normalized()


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
	target.take_damage(amount * SmokeCloud.damage_scale_at(global_position), global_position)
	var applied := health_before - float(target.get("health"))
	dealt_damage.emit(enemy_id, target, applied)


## Every push from a spell or a weapon comes through here, so one rule says who moves.
func shove(motion: Vector2) -> void:
	if immovable:
		sprite.rock(motion)
	else:
		move_and_collide(motion)


## `hit_direction` is the way the attack travels (attacker toward this enemy) for a
## direct hit, and zero for area damage and anything without a line, which a
## Shieldbearer's guard cannot turn aside.
func take_damage(amount: float, interrupts: bool = false, hit_direction: Vector2 = Vector2.ZERO) -> void:
	if is_defeated or spawn_grace > 0.0 or is_untargetable():
		return
	if elite_id == &"warding" and ward_left <= 0.0:
		ward_left = EnemyModifiers.WARD_RECHARGE
		sprite.flash()
		EnemyPopup.show_on(self, "WARDED", EnemyPopup.WARD_COLOR)
		return
	amount *= _hit_scale(amount, interrupts, hit_direction) * damage_taken_scale * _ward_scale()
	health = maxf(health - amount, 0.0)
	hurt.emit(amount)
	HitEffect.spawn(self, false)
	if health <= 0.0:
		is_defeated = true
		defeated.emit(experience_reward)
		killed.emit(global_position)
		_on_death()
		queue_free()
		return
	_on_damaged(amount, interrupts)


## The share of a hit that lands before modifiers. A subclass with a guard
## overrides this; it may also react to the hit (a broken guard).
func _hit_scale(_amount: float, _interrupts: bool, _hit_direction: Vector2) -> float:
	return 1.0


## Burrowed enemies cannot be hit at all.
func is_untargetable() -> bool:
	return false


func _ward_scale() -> float:
	if is_instance_valid(warded_by) and warded_by.is_warding():
		return WARD_SCALE
	return 1.0


## True while this enemy shields others: only the Chanter does.
func is_warding() -> bool:
	return false


## Runs once, after the kill is announced and before the node is freed: splitting,
## revival and anything else that outlives the body.
func _on_death() -> void:
	if elite_id == &"splitting":
		EnemyModifiers.split(self)


## Tough enough that a player wants to see how much is left.
func is_heavy() -> bool:
	return max_health >= HEAVY_HEALTH or not elite_id.is_empty()


func _on_damaged(amount: float, interrupts: bool) -> void:
	sprite.flash()
	if interrupts or amount >= HOLD_DAMAGE:
		sprite.hold()
	body.color = Color("78e6a3")
	var hit_tween := create_tween()
	hit_tween.tween_property(body, "color", _base_body_color, 0.12)


func is_casting() -> bool:
	return false


## `get_body_radius` for any node: zero when it is not an enemy.
static func radius_of(node: Node) -> float:
	var enemy := node as EnemyActor
	return enemy.get_body_radius() if enemy != null else 0.0


## The radius of the body's collider, for contact distances. Cached.
func get_body_radius() -> float:
	if _body_radius < 0.0:
		_body_radius = 18.0
		var collider := get_node_or_null("CollisionShape2D") as CollisionShape2D
		if collider != null and collider.shape is CircleShape2D:
			_body_radius = (collider.shape as CircleShape2D).radius
		elif collider != null and collider.shape is RectangleShape2D:
			_body_radius = maxf((collider.shape as RectangleShape2D).size.x, (collider.shape as RectangleShape2D).size.y) * 0.5
	return _body_radius


## "Swift Brute" for an elite, the plain name otherwise.
func get_display_name() -> String:
	if elite_id.is_empty():
		return enemy_name
	return "%s %s" % [EnemyModifiers.get_display_name(elite_id), enemy_name]


## Applies an elite modifier. Call it before the enemy enters the tree, so its
## health is read as full.
func apply_modifier(modifier_id: StringName) -> bool:
	return EnemyModifiers.apply(self, modifier_id)


## Hands a new enemy (a called Skitter, a split shard, a revived wisp) to whatever
## spawned this one, which wires it like any other and adds it to the room. A wall in
## the way stops it on this side: one placed beyond it could never be reached, and
## the room would never clear.
func spawn_adopted(child: EnemyActor, at: Vector2) -> bool:
	var host := get_parent()
	if child == null:
		return false
	if host == null or not host.has_method(&"adopt_enemy"):
		child.free()
		return false
	var wall := KinematicCollision2D.new()
	if is_inside_tree() and test_move(global_transform, at - position, wall):
		at = position + wall.get_travel()
	child.position = at
	host.call(&"adopt_enemy", child)
	return true


## What this enemy is about to hit, as plain data for echo tactics; empty when it
## threatens nothing. Circles: {kind: &"circle", id, center, radius, time_left,
## damage}. Lines (darts, locked aim): {kind: &"line", id, origin, direction,
## length, speed, delay, radius, damage}. `time_left` and `delay` count seconds
## until the hit resolves or the dart starts moving. Geometry matches the real hit
## test of the subclass, not its drawing.
func get_threat() -> Dictionary:
	return {}


## The keys every enemy reports, with its state name and countdown; `extra` adds
## the rest. New enemies build their `_mcp_state` from this.
func _state_dict(state_name: StringName, time_left: float, extra: Dictionary = {}) -> Dictionary:
	var result := {
		"enemy_id": String(enemy_id),
		"pos_x": global_position.x,
		"pos_y": global_position.y,
		"health": health,
		"max_health": max_health,
		"state": "spawn_grace" if spawn_grace > 0.0 else ("defeated" if is_defeated else String(state_name)),
		"state_time_left": spawn_grace if spawn_grace > 0.0 else time_left,
		"stable_spawn_order": stable_spawn_order,
		"is_frozen": is_frozen(),
		"is_casting": is_casting(),
		"elite": String(elite_id),
		"warded": is_instance_valid(warded_by) and warded_by.is_warding(),
	}
	result.merge(extra, true)
	return result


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
