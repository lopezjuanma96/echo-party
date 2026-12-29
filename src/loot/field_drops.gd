class_name FieldDrops
extends Node2D
## The drops lying in the current room: rolls them when an enemy is killed, ages
## and pulls them, and applies one when the hero walks over it. Owns its own
## random stream (see `FieldDropTable`). Echoes never collect.


## Emitted once a drop took effect, where the hero stood, with how many actors
## were healed or enemies frozen.
signal collected(definition: FieldDropDefinition, at: Vector2, affected: int)

const HEAL_TARGET_EFFECT := preload("res://src/combat/heal_target_effect.gd")
const HEAL_COLOR := Color("4ce2dc")

var hero: HeroActor
var random := RandomNumberGenerator.new()
## Draws taken from `random` since the last `begin_room`, for tests and the state dump.
var draws := 0
var _drops: Array[FieldDrop] = []


func _init() -> void:
	name = "FieldDrops"


## A new room (or run): the floor empties and the stream restarts.
func begin_room(run_seed: int, room_index: int) -> void:
	clear()
	random.seed = FieldDropTable.seed_for(run_seed, room_index)
	draws = 0


func clear() -> void:
	for drop in _drops:
		if is_instance_valid(drop):
			drop.hide()
			drop.queue_free()
	_drops.clear()


## One kill: rolls, and puts the drop on the floor if there is room for it.
## Returns the drop, or null.
func on_kill(at: Vector2) -> FieldDrop:
	var rolled := _roll()
	if rolled.is_empty() or _drops.size() >= FieldDropTable.MAX_ON_FLOOR:
		return null
	return spawn(rolled, at)


func spawn(drop_id: StringName, at: Vector2) -> FieldDrop:
	var definition := FieldDropCatalog.get_drop(drop_id)
	if definition == null or _drops.size() >= FieldDropTable.MAX_ON_FLOOR:
		return null
	var drop := FieldDrop.new()
	drop.name = "%s%d" % [String(drop_id).to_pascal_case(), get_child_count() + 1]
	drop.setup(definition)
	drop.position = to_local(at) if is_inside_tree() else at
	add_child(drop)
	_drops.append(drop)
	return drop


func get_drops() -> Array[FieldDrop]:
	return _drops.filter(func(drop: FieldDrop) -> bool: return is_instance_valid(drop))


func _roll() -> StringName:
	var rolled := FieldDropTable.roll(random)
	draws += FieldDropTable.draws_for(rolled)
	return rolled


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if get_tree().paused or not is_instance_valid(hero):
		return
	for drop in _drops.duplicate():
		if not is_instance_valid(drop):
			_drops.erase(drop)
			continue
		if drop.age_by(delta):
			_remove(drop)
			continue
		if hero.is_defeated or not _would_help(drop.definition):
			continue
		var reach := hero.global_position.distance_to(drop.global_position)
		if reach <= FieldDropTable.COLLECT_RADIUS:
			_collect(drop)
		elif reach <= FieldDropTable.MAGNET_RADIUS:
			drop.global_position = drop.global_position.move_toward(
				hero.global_position, FieldDropTable.MAGNET_SPEED * delta
			)


func _remove(drop: FieldDrop) -> void:
	_drops.erase(drop)
	drop.hide()
	drop.queue_free()


## A drop with nothing to do waits on the floor instead of being wasted.
func _would_help(definition: FieldDropDefinition) -> bool:
	if definition.heal_fraction > 0.0:
		for actor in _living_friendlies():
			if actor.health < actor.max_health:
				return true
		return false
	return not _living_enemies().is_empty()


func _collect(drop: FieldDrop) -> void:
	var definition := drop.definition
	var affected := 0
	if definition.heal_fraction > 0.0:
		for actor in _living_friendlies():
			var applied := actor.heal(actor.max_health * definition.heal_fraction)
			if applied <= 0.0:
				continue
			affected += 1
			var effect := HEAL_TARGET_EFFECT.new()
			add_child(effect)
			effect.add_to_group(HeroActor.TRANSIENT_COMBAT_GROUP)
			effect.configure(actor, applied, HEAL_COLOR)
	if definition.freeze_seconds > 0.0:
		for enemy in _living_enemies():
			enemy.apply_freeze(definition.freeze_seconds)
			affected += 1
	_remove(drop)
	collected.emit(definition, hero.global_position, affected)


func _living_friendlies() -> Array[HeroActor]:
	var actors: Array[HeroActor] = []
	for node in get_tree().get_nodes_in_group(&"friendly_actors"):
		var actor := node as HeroActor
		if actor != null and not actor.is_defeated and not actor.is_queued_for_deletion():
			actors.append(actor)
	return actors


func _living_enemies() -> Array[EnemyActor]:
	var enemies: Array[EnemyActor] = []
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyActor
		if enemy != null and not enemy.is_defeated and not enemy.is_queued_for_deletion():
			enemies.append(enemy)
	return enemies


func _mcp_state() -> Dictionary:
	var states: Array[Dictionary] = []
	for drop in get_drops():
		states.append({
			"drop_id": String(drop.definition.id),
			"pos_x": drop.global_position.x,
			"pos_y": drop.global_position.y,
			"time_left": drop.time_left,
			"blinking": drop.is_blinking(),
		})
	return {"drops": states, "draws": draws}
