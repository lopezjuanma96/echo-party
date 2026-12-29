class_name EnemyModifiers
extends RefCounted
## Elite modifiers: data an encounter attaches to any enemy. One modifier per
## enemy; each adds health and XP, changes how the enemy is fought, and draws a
## marker shape (see EliteMarker) with its name above it.

## A warding enemy ignores one hit, then again this many seconds after it.
const WARD_RECHARGE := 3.0
const SHARD_COUNT := 2
const SHARD_GRACE := 0.6
const SHARD_SCALE := 0.75
const MODIFIERS := {
	&"swift": {"name": "Swift", "health": 1.5, "xp": 2.0, "speed": 1.5},
	&"armoured": {"name": "Armoured", "health": 1.8, "xp": 2.0, "damage_taken": 0.6},
	&"splitting": {"name": "Splitting", "health": 1.5, "xp": 2.0, "shard_health": 0.3},
	&"warding": {"name": "Warding", "health": 1.5, "xp": 2.0},
}


static func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in MODIFIERS:
		result.append(id)
	return result


static func has_modifier(modifier_id: StringName) -> bool:
	return MODIFIERS.has(modifier_id)


static func get_display_name(modifier_id: StringName) -> String:
	return String(MODIFIERS.get(modifier_id, {}).get("name", ""))


## Applies a modifier to an enemy that has none. Call it before the enemy enters
## the tree; after, its current health scales with the maximum.
static func apply(enemy: EnemyActor, modifier_id: StringName) -> bool:
	var data: Dictionary = MODIFIERS.get(modifier_id, {})
	if data.is_empty() or enemy == null or not enemy.elite_id.is_empty():
		return false
	var health_scale := float(data.get("health", 1.0))
	enemy.elite_id = modifier_id
	enemy.max_health *= health_scale
	if enemy.is_node_ready():
		enemy.health *= health_scale
	enemy.experience_reward = roundi(float(enemy.experience_reward) * float(data.get("xp", 1.0)))
	enemy.move_speed *= float(data.get("speed", 1.0))
	enemy.damage_taken_scale *= float(data.get("damage_taken", 1.0))
	EliteMarker.attach(enemy)
	return true


## A dying splitting enemy leaves two small copies of itself, with no XP.
static func split(enemy: EnemyActor) -> void:
	var data: Dictionary = MODIFIERS.get(&"splitting", {})
	var base_health := enemy.max_health / float(data.get("health", 1.0))
	var shard_health := base_health * float(data.get("shard_health", 0.3))
	for index in SHARD_COUNT:
		var shard := EnemyCatalog.instantiate(enemy.enemy_id)
		if shard == null:
			return
		shard.max_health = shard_health
		shard.health_fixed_by_parent = true
		shard.experience_reward = 0
		shard.spawn_grace = SHARD_GRACE
		shard.scale = Vector2.ONE * SHARD_SCALE
		shard.set_simulation_seed(enemy.random.randi())
		var angle := float(enemy.stable_spawn_order) * 1.7 + PI * float(index)
		enemy.spawn_adopted(shard, enemy.position + Vector2.from_angle(angle) * 40.0)
