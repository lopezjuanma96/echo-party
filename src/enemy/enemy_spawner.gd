class_name EnemySpawner
extends Node2D


signal enemy_defeated(experience_reward: int)
## Where a killed enemy fell. Not emitted when enemies are cleared or trimmed.
signal enemy_killed(at: Vector2)

const DEFAULT_ENEMY_SCENE := preload("res://src/enemy/enemy.tscn")
const SKITTER_PACK_SIZE := 4
const SKITTER_CLUSTER_RADIUS := 40.0
const TYPE_TABLE := [
	{"max_level": 2, "weights": [[&"drifter", 100.0]]},
	{
		"max_level": 3,
		"weights": [[&"drifter", 55.0], [&"skitter", 25.0], [&"slinger", 20.0]],
	},
	{
		"max_level": 7,
		"weights": [
			[&"drifter", 40.0],
			[&"skitter", 20.0],
			[&"slinger", 15.0],
			[&"brute", 15.0],
			[&"hexcaller", 10.0],
		],
	},
	{
		"max_level": 9223372036854775807,
		"weights": [
			[&"drifter", 16.0],
			[&"skitter", 14.0],
			[&"slinger", 12.0],
			[&"brute", 10.0],
			[&"hexcaller", 8.0],
			[&"cinderling", 16.0],
			[&"shieldbearer", 8.0],
			[&"burrower", 6.0],
			[&"twin_wisp", 4.0],
			[&"bellringer", 3.0],
			[&"chanter", 3.0],
		],
	},
]

@export var enemy_scene: PackedScene = DEFAULT_ENEMY_SCENE
@export var target_population := 7
@export var respawn_delay := 1.25
@export var simulation_seed := 424242
@export var spawn_bounds := Rect2(-820.0, -470.0, 1640.0, 940.0)
@export var minimum_player_distance := 260.0
@export var preferred_enemy_distance := 140.0
@export var player_path: NodePath = NodePath("../Player")

var threat_level := 1
var random := RandomNumberGenerator.new()
var type_random := RandomNumberGenerator.new()
var _pending_respawns: Array[float] = []
var _spawn_sequence := 0
## Enemies handed over by `adopt_enemy` that have not entered the tree yet.
var _pending_adoptions := 0

@onready var player: Node2D = get_node_or_null(player_path)


func _ready() -> void:
	begin_run(0)
	fill_population()


## Forgets the last run: the same run seed meets the same enemies, whether the game
## has just been opened or has played ten runs.
func begin_run(run_seed: int) -> void:
	random.seed = simulation_seed ^ (run_seed * 0x2545F)
	type_random.seed = random.seed ^ 0x5eed
	_spawn_sequence = 0


func _process(delta: float) -> void:
	var alive_count := _get_alive_enemy_count()
	while alive_count + _pending_respawns.size() < target_population:
		_pending_respawns.append(respawn_delay)

	for index in range(_pending_respawns.size() - 1, -1, -1):
		_pending_respawns[index] -= delta
		if _pending_respawns[index] <= 0.0:
			_pending_respawns.remove_at(index)
			if _get_alive_enemy_count() < target_population:
				_spawn_enemy()


func set_population(population: int) -> void:
	target_population = maxi(population, 0)
	var living_enemies: Array[Node] = []
	for child in get_children():
		if not child.is_queued_for_deletion():
			living_enemies.append(child)
	for index in range(target_population, living_enemies.size()):
		living_enemies[index].queue_free()
	var maximum_pending := maxi(target_population - _get_alive_enemy_count(), 0)
	while _pending_respawns.size() > maximum_pending:
		_pending_respawns.pop_back()


## Spawns up to the target at once; a Skitter pack may overshoot it.
func fill_population() -> void:
	while get_child_count() < target_population:
		_spawn_enemy()


## Removes every enemy immediately, with no XP and no pending replacements.
func clear_enemies() -> void:
	for child in get_children():
		child.free()
	_pending_respawns.clear()


## One authored room enemy. It takes the caller's seed, so the spawner's own
## random streams are not consumed. `modifier` is an elite modifier ID (see
## EnemyModifiers) or empty. A linked pair (`twin_wisp`) comes as both bodies; the
## first one is returned.
func spawn_authored(
	enemy_id: StringName,
	spawn_position: Vector2,
	enemy_seed: int,
	grace: float,
	modifier: StringName = &""
) -> EnemyActor:
	return _spawn_enemy_of_type(enemy_id, spawn_position, enemy_seed, grace, modifier)


## Takes in an enemy another enemy made (a called Skitter, a split shard, a revived
## wisp): it is wired like any spawn and joins the room next frame.
func adopt_enemy(enemy: EnemyActor) -> void:
	_spawn_sequence += 1
	enemy.name = "Enemy%d" % _spawn_sequence
	enemy.stable_spawn_order = _spawn_sequence
	_wire_enemy(enemy)
	_pending_adoptions += 1
	_finish_adoption.call_deferred(enemy)


func _finish_adoption(enemy: EnemyActor) -> void:
	_pending_adoptions = maxi(_pending_adoptions - 1, 0)
	if is_instance_valid(enemy):
		add_child(enemy)


func _spawn_enemy() -> Node2D:
	var enemy_id := _choose_enemy_id()
	var pack_size := SKITTER_PACK_SIZE if enemy_id == &"skitter" else 1
	var cluster_center := choose_spawn_position()
	var first_enemy: Node2D
	for index in pack_size:
		var spawn_position := cluster_center
		if index > 0:
			var angle := type_random.randf_range(0.0, TAU)
			var distance := sqrt(type_random.randf()) * SKITTER_CLUSTER_RADIUS
			spawn_position += Vector2.RIGHT.rotated(angle) * distance
			spawn_position.x = clampf(spawn_position.x, spawn_bounds.position.x, spawn_bounds.end.x)
			spawn_position.y = clampf(spawn_position.y, spawn_bounds.position.y, spawn_bounds.end.y)
		var enemy := _spawn_enemy_of_type(enemy_id, spawn_position)
		if index == 0:
			first_enemy = enemy
	return first_enemy


func _choose_enemy_id() -> StringName:
	var weights: Array = TYPE_TABLE.back()["weights"]
	for entry: Dictionary in TYPE_TABLE:
		if threat_level <= int(entry["max_level"]):
			weights = entry["weights"]
			break
	var total_weight := 0.0
	for weighted_id: Array in weights:
		total_weight += float(weighted_id[1])
	var roll := type_random.randf_range(0.0, total_weight)
	for weighted_id: Array in weights:
		roll -= float(weighted_id[1])
		if roll <= 0.0:
			return weighted_id[0] as StringName
	return &"drifter"


## A negative seed draws from the spawner's stream; a negative grace keeps the
## enemy scene's own spawn grace.
func _spawn_enemy_of_type(
	enemy_id: StringName,
	spawn_position: Vector2,
	enemy_seed: int = -1,
	grace: float = -1.0,
	modifier: StringName = &""
) -> EnemyActor:
	var group: Array[EnemyActor]
	if enemy_id == &"drifter":
		var scene := enemy_scene.instantiate() as EnemyActor
		if scene != null:
			group.append(scene)
	else:
		group = EnemyCatalog.instantiate_group(enemy_id)
	if group.is_empty():
		return null
	for index in group.size():
		var enemy := group[index]
		_spawn_sequence += 1
		enemy.name = "Enemy%d" % _spawn_sequence
		enemy.stable_spawn_order = _spawn_sequence
		enemy.position = spawn_position + Vector2(56.0, 0.0) * float(index)
		if enemy_seed < 0:
			enemy.set_simulation_seed(random.randi())
		else:
			enemy.set_simulation_seed(enemy_seed ^ (0x77177 * index))
		if grace >= 0.0:
			enemy.spawn_grace = grace
		if not modifier.is_empty():
			enemy.apply_modifier(modifier)
		_wire_enemy(enemy)
		add_child(enemy)
	return group[0]


func _wire_enemy(enemy: EnemyActor) -> void:
	enemy.defeated.connect(_on_enemy_defeated)
	enemy.killed.connect(enemy_killed.emit)


func choose_spawn_position() -> Vector2:
	var best_position := _safest_fallback_position()
	var best_enemy_distance := -1.0
	for attempt in 24:
		var candidate := Vector2(
			random.randf_range(spawn_bounds.position.x, spawn_bounds.end.x),
			random.randf_range(spawn_bounds.position.y, spawn_bounds.end.y)
		)
		if player != null and candidate.distance_to(player.position) < minimum_player_distance:
			continue
		var enemy_distance := _distance_to_nearest_enemy(candidate)
		if enemy_distance >= preferred_enemy_distance:
			return candidate
		if enemy_distance > best_enemy_distance:
			best_position = candidate
			best_enemy_distance = enemy_distance
	return best_position


func _safest_fallback_position() -> Vector2:
	if player == null:
		return spawn_bounds.get_center()
	var corners: Array[Vector2] = [
		spawn_bounds.position,
		Vector2(spawn_bounds.end.x, spawn_bounds.position.y),
		spawn_bounds.end,
		Vector2(spawn_bounds.position.x, spawn_bounds.end.y),
	]
	var safest := corners[0]
	for corner in corners:
		if corner.distance_squared_to(player.position) > safest.distance_squared_to(player.position):
			safest = corner
	return safest


func get_alive_enemy_count() -> int:
	return _get_alive_enemy_count()


func get_pending_respawn_count() -> int:
	return _pending_respawns.size()


func _get_alive_enemy_count() -> int:
	var count := _pending_adoptions
	for child in get_children():
		if not child.is_queued_for_deletion():
			count += 1
	return count


func _distance_to_nearest_enemy(candidate: Vector2) -> float:
	var nearest := INF
	for child in get_children():
		if child is Node2D and not child.is_queued_for_deletion():
			nearest = minf(nearest, candidate.distance_to(child.position))
	return nearest


func _on_enemy_defeated(experience_reward: int) -> void:
	if _get_alive_enemy_count() - 1 + _pending_respawns.size() < target_population:
		_pending_respawns.append(respawn_delay)
	enemy_defeated.emit(experience_reward)
