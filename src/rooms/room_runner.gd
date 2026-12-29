class_name RoomRunner
extends Node
## Runs the current room: spawns its waves (or fills the open arena), opens the
## exit when it is clear, and reports the active hero standing in the open door.
## Main creates it in code and owns the transition between rooms.


signal room_cleared(room_id: StringName, index: int)
## Emitted on every step while the hero stands in the open exit.
signal exit_reached

const STATE_IDLE := &"idle"
const STATE_FIGHTING := &"fighting"
const STATE_CLEARED := &"cleared"
const ENEMY_SPAWN_GRACE := 1.0
const PACK_JITTER_RADIUS := 40.0
## Keeps each room's random stream apart within one run.
const ROOM_SEED_STRIDE := 104729

var spawner: EnemySpawner
var arena: Node2D
var hero: HeroActor
var director: EncounterDirector
## Population the open arena keeps alive; every other room spawns its own.
var arena_population := 0
## Echoes that walked into this room. Each one brings that wave's next
## `per_echo` reinforcements, so an early room is not over before the hero acts.
var echo_count := 0

var room_id := &""
## Position in the run: a tier index, `sequence.size()` past the last tier, or
## -1 for a fixture that starts in the open arena.
var index := -1
var run_seed := 0
var sequence: Array[StringName] = []
var state := STATE_IDLE
var waves_spawned := 0
var random := RandomNumberGenerator.new()


## The caller places the hero first: the arena fill spawns away from them.
func enter(new_room_id: StringName, new_run_seed: int, new_index: int) -> void:
	_empty_room()
	room_id = new_room_id
	run_seed = new_run_seed
	index = new_index
	sequence = RoomCatalog.build_sequence(run_seed)
	random.seed = run_seed + index * ROOM_SEED_STRIDE
	state = STATE_FIGHTING
	arena.apply_room(room_id)
	match RoomCatalog.get_kind(room_id):
		RoomCatalog.KIND_COMBAT:
			_spawn_due_waves()
		RoomCatalog.KIND_ARENA:
			spawner.set_population(arena_population)
			spawner.fill_population()


## Between runs: no enemies, no room, no door.
func reset() -> void:
	_empty_room()
	room_id = &""
	index = -1
	sequence = []
	state = STATE_IDLE
	arena.apply_room(&"")


func _physics_process(_delta: float) -> void:
	step()


func step() -> void:
	if room_id.is_empty():
		return
	if state == STATE_FIGHTING:
		match RoomCatalog.get_kind(room_id):
			RoomCatalog.KIND_COMBAT:
				_spawn_due_waves()
				if waves_spawned >= RoomCatalog.get_waves(room_id).size() and get_alive_enemy_count() == 0:
					_mark_cleared()
			RoomCatalog.KIND_TRIAL:
				if director.state == EncounterDirector.STATE_CLEARED:
					_mark_cleared()
	if is_hero_at_exit():
		exit_reached.emit()


func is_exit_open() -> bool:
	return state == STATE_CLEARED and RoomCatalog.get_exit(room_id).has_area()


func is_hero_at_exit() -> bool:
	return (
		is_exit_open()
		and not hero.is_defeated
		and RoomCatalog.get_exit(room_id).has_point(hero.position)
	)


func get_next_room_id() -> StringName:
	var next := index + 1
	return sequence[next] if next >= 0 and next < sequence.size() else RoomCatalog.ARENA_ROOM_ID


## The Trial may only start in the Trial room, or in an open-arena fixture.
func allows_trial() -> bool:
	var kind := RoomCatalog.get_kind(room_id)
	return kind == RoomCatalog.KIND_TRIAL or kind == RoomCatalog.KIND_ARENA


func get_alive_enemy_count() -> int:
	if RoomCatalog.get_kind(room_id) == RoomCatalog.KIND_TRIAL:
		return director.get_alive_enemy_count()
	return spawner.get_alive_enemy_count()


## Fixture hook: removes a combat room's enemies and opens its door.
func debug_clear_room() -> bool:
	if RoomCatalog.get_kind(room_id) != RoomCatalog.KIND_COMBAT:
		return false
	spawner.clear_enemies()
	waves_spawned = RoomCatalog.get_waves(room_id).size()
	step()
	return true


func _empty_room() -> void:
	spawner.clear_enemies()
	spawner.set_population(0)
	waves_spawned = 0


func _spawn_due_waves() -> void:
	var waves := RoomCatalog.get_waves(room_id)
	while waves_spawned < waves.size():
		var wave: Dictionary = waves[waves_spawned]
		if get_alive_enemy_count() > int(wave.get("max_alive", 0)):
			break
		_spawn_wave(wave)
		waves_spawned += 1


func _spawn_wave(wave: Dictionary) -> void:
	for spawn: Dictionary in wave["spawns"]:
		_spawn_group(spawn)
	for reinforcements: Array in (wave.get("per_echo", []) as Array).slice(0, echo_count):
		for spawn: Dictionary in reinforcements:
			for enemy in _spawn_group(spawn):
				# The rooms' XP totals must not depend on the party.
				enemy.experience_reward = 0


func _spawn_group(spawn: Dictionary) -> Array[EnemyActor]:
	var group: Array[EnemyActor] = []
	for member in int(spawn.get("count", 1)):
		var spawn_position: Vector2 = spawn["position"]
		if member > 0:
			var angle := random.randf_range(0.0, TAU)
			var distance := sqrt(random.randf()) * PACK_JITTER_RADIUS
			spawn_position += Vector2.RIGHT.rotated(angle) * distance
		var enemy := spawner.spawn_authored(
			spawn["enemy_id"], spawn_position, random.randi(), ENEMY_SPAWN_GRACE
		)
		slide_around_pillars(enemy)
		group.append(enemy)
	return group


## Godot's default motion mode stops a body that meets a face within 15 degrees
## of head-on, which would park a chaser or an echo against a pillar. Floating
## with no minimum angle keeps any sideways part of its movement.
static func slide_around_pillars(body: CharacterBody2D) -> void:
	body.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	body.wall_min_slide_angle = 0.0


func _mark_cleared() -> void:
	state = STATE_CLEARED
	arena.set_exit_open(is_exit_open())
	room_cleared.emit(room_id, index)


func _mcp_state() -> Dictionary:
	var sequence_ids: Array[String] = []
	for entry in sequence:
		sequence_ids.append(String(entry))
	return {
		"room_id": String(room_id),
		"index": index,
		"count": sequence.size(),
		"state": String(state),
		"waves_spawned": waves_spawned,
		"waves_total": RoomCatalog.get_waves(room_id).size(),
		"alive_enemies": get_alive_enemy_count(),
		"exit_open": is_exit_open(),
		"run_seed": run_seed,
		"sequence": sequence_ids,
	}
