class_name RoomRunner
extends Node
## Runs the current room: applies its geometry, spawns its waves and props, hands
## the objective to `ObjectiveRunner`, opens the doors when it is done, and
## reports the active hero standing in one. Main creates it in code and owns the
## transition between rooms.


signal room_cleared(room_id: StringName, index: int)
## Emitted on every step while the hero stands in an open door.
signal exit_reached
## A short line for the run notice: a clapper found, the bell fallen.
signal announced(text: String)
## Experience the room owes the party when its objective is done.
signal experience_awarded(amount: int)

const STATE_IDLE := &"idle"
const STATE_FIGHTING := &"fighting"
const STATE_CLEARED := &"cleared"
const ENEMY_SPAWN_GRACE := 1.0
const DISMISSED_META := &"dismissed"
const PACK_JITTER_RADIUS := 40.0
## Keeps each room's random stream apart within one run.
const ROOM_SEED_STRIDE := 104729
## Distance from the wall the arena's enemies spawn at, as before.
const ARENA_SPAWN_INSET := 80.0
const KIND_LABELS := {
	&"clear": "Fight", &"survive": "Survive", &"find": "Find", &"destroy": "Destroy",
	&"hunt": "Hunt", &"defend": "Defend",
}

var spawner: EnemySpawner
var arena: Node2D
var hero: HeroActor
var director: EncounterDirector
## Population the open arena keeps alive; every other room spawns its own.
var arena_population := 0
## Echoes that walked into this room. Each one brings that wave's next
## `per_echo` reinforcements, so an early room is not over before the hero acts.
var echo_count := 0
## Reward types that would pay nothing now; the doors do not offer them.
var unavailable_rewards: Array[StringName] = []

var room_id := &""
var zone_id := &""
## Position in the run: 0 to `RunPlan.total() - 1`, `RunPlan.total()` in the open
## arena after the last Trial, or -1 for a fixture that starts in the open arena.
var index := -1
var run_seed := 0
## The rooms walked so far, this one last.
var sequence: Array[StringName] = []
var state := STATE_IDLE
var waves_spawned := 0
var random := RandomNumberGenerator.new()
## What clearing this room pays out (see `RunPlan`), as the door promised.
var reward_type := RunPlan.REWARD_NONE
## The doors of this room's exit: {room, reward, rect, label}.
var doors: Array[Dictionary] = []
var reached_door := 0
var objective: ObjectiveRunner
var hazards: RoomHazards
var bonus: BonusGoal
var beacon: ObjectiveBeacon
var props_root: Node2D
var elapsed := 0.0
var hero_hits := 0
var echo_falls := 0
var casts_broken := 0
var _echoes_at_entry := 0
var _last_hero_health := 0.0
var _authored_open := true


func _ready() -> void:
	props_root = Node2D.new()
	props_root.name = "RoomProps"
	hazards = RoomHazards.new()
	objective = ObjectiveRunner.new()
	objective.name = "ObjectiveRunner"
	objective.runner = self
	objective.experience_awarded.connect(func(amount: int) -> void: experience_awarded.emit(amount))
	add_child(objective)
	beacon = ObjectiveBeacon.new()
	beacon.runner = self
	spawner.enemy_defeated.connect(objective.on_enemy_defeated)
	hero.health_changed.connect(_on_hero_health_changed)
	get_tree().node_added.connect(_on_node_added)


## Main calls this once, right after adding the runner: the floor hazards and props
## sit above the arena and below every actor.
func attach(main: Node) -> void:
	var floor_index := arena.get_index() + 1
	for node: Node in [hazards, props_root, beacon]:
		main.add_child(node)
	main.move_child(hazards, floor_index)
	main.move_child(props_root, floor_index + 1)
	beacon.z_index = 6


func _on_node_added(node: Node) -> void:
	var enemy := node as EnemyActor
	if enemy == null:
		return
	ZoneScaling.apply(enemy)
	# Covers the ones no wave names: a wisp's twin, a called Skitter, a shard.
	if RoomCatalog.get_kind(room_id) == RoomCatalog.KIND_COMBAT:
		slide_around_pillars(enemy)


func _on_hero_health_changed(current: float, _maximum: float) -> void:
	if state == STATE_FIGHTING and current < _last_hero_health - 0.01:
		hero_hits += 1
	_last_hero_health = current


## The caller places the hero first: the arena fill spawns away from them.
func enter(new_room_id: StringName, new_run_seed: int, new_index: int, new_reward := &"") -> void:
	_empty_room()
	room_id = new_room_id
	run_seed = new_run_seed
	index = new_index
	zone_id = RoomCatalog.get_zone(room_id)
	if index >= 0:
		zone_id = RunPlan.zone_at(index)
		ZoneScaling.set_zone(zone_id, RoomCatalog.get_kind(room_id) == RoomCatalog.KIND_TRIAL)
	else:
		ZoneScaling.reset()
	if index >= 0 and index <= RunPlan.total():
		sequence.resize(index)
		sequence.append(room_id)
	else:
		sequence = [room_id]
	reward_type = new_reward if not new_reward.is_empty() else _planned_reward()
	random.seed = run_seed + index * ROOM_SEED_STRIDE
	state = STATE_FIGHTING
	elapsed = 0.0
	hero_hits = 0
	echo_falls = 0
	casts_broken = 0
	_echoes_at_entry = echo_count
	_last_hero_health = hero.health
	spawner.spawn_bounds = RoomCatalog.get_bounds(room_id).grow(-ARENA_SPAWN_INSET)
	arena.apply_room(room_id, zone_id)
	_apply_camera_limits()
	_build_doors()
	hazards.setup(RoomCatalog.get_hazards(room_id))
	bonus = BonusGoal.pick(run_seed, index, room_id, echo_count)
	match RoomCatalog.get_kind(room_id):
		RoomCatalog.KIND_COMBAT:
			objective.begin(room_id, run_seed, index)
			spawn_due_waves()
		RoomCatalog.KIND_ARENA:
			spawner.set_population(arena_population)
			spawner.fill_population()


## Between runs: no enemies, no room, no door.
func reset() -> void:
	_empty_room()
	room_id = &""
	zone_id = &""
	index = -1
	sequence = []
	state = STATE_IDLE
	doors.clear()
	bonus = null
	hazards.setup([])
	ZoneScaling.reset()
	arena.apply_room(&"", &"")
	_apply_camera_limits()


func _planned_reward() -> StringName:
	if index < 0:
		return RunPlan.REWARD_NONE
	var options := RunPlan.options(run_seed, index, unavailable_rewards)
	for option in options:
		if option["room"] == room_id:
			return option["reward"]
	# A fixture room no door led to: the reward its slot would have promised first.
	return options[0]["reward"] if not options.is_empty() else RunPlan.REWARD_NONE


func _apply_camera_limits() -> void:
	var bounds := RoomCatalog.get_bounds(room_id) if not room_id.is_empty() else Rect2(-RoomCatalog.DEFAULT_SIZE / 2.0, RoomCatalog.DEFAULT_SIZE)
	var camera := hero.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return
	camera.limit_left = int(bounds.position.x)
	camera.limit_top = int(bounds.position.y)
	camera.limit_right = int(bounds.end.x)
	camera.limit_bottom = int(bounds.end.y)


func _build_doors() -> void:
	doors.clear()
	reached_door = 0
	var kind := RoomCatalog.get_kind(room_id)
	if kind == RoomCatalog.KIND_ARENA or index < 0 and kind != RoomCatalog.KIND_COMBAT and kind != RoomCatalog.KIND_TRIAL:
		arena.set_doors([], [])
		return
	var position := maxi(index, 0)
	var options: Array[Dictionary] = RunPlan.exit_options(run_seed, position, unavailable_rewards)
	if index < 0 or position >= RunPlan.total():
		options = [options[0]] if not options.is_empty() else []
	var rects := RoomCatalog.get_doors(room_id, options.size())
	var labels: Array[String] = []
	for door in options.size():
		var door_info: Dictionary = options[door].duplicate()
		door_info["rect"] = rects[door]
		door_info["label"] = door_label(door_info)
		doors.append(door_info)
		labels.append(door_info["label"])
	arena.set_doors(rects, labels)


## What a door says about the room behind it: its kind, then its reward.
static func door_label(option: Dictionary) -> String:
	var next_id: StringName = option["room"]
	if next_id == RunPlan.HOME_ID:
		return "Go home\nEnd the run"
	if next_id == RoomCatalog.ARENA_ROOM_ID:
		return "Walk on\nEndless arena"
	var kind := RoomCatalog.get_kind(next_id)
	var name: String = "Trial" if kind == RoomCatalog.KIND_TRIAL else KIND_LABELS.get(RoomCatalog.get_objective_kind(next_id), "Fight")
	var reward := RunPlan.reward_label(option["reward"])
	return name if reward.is_empty() else "%s\n%s" % [name, reward]


func _physics_process(delta: float) -> void:
	step(delta)


## `delta` is the time that has passed; a call without one only re-checks the room.
func step(delta := 0.0) -> void:
	if room_id.is_empty():
		return
	if state == STATE_FIGHTING:
		match RoomCatalog.get_kind(room_id):
			RoomCatalog.KIND_COMBAT:
				elapsed += delta
				_track_bonus()
				if objective.step(delta):
					_mark_cleared()
			RoomCatalog.KIND_TRIAL:
				if director.state == EncounterDirector.STATE_CLEARED:
					_mark_cleared()
	if is_hero_at_exit():
		exit_reached.emit()


func _track_bonus() -> void:
	if bonus == null:
		return
	var living := 0
	for node in get_tree().get_nodes_in_group(&"friendly_actors"):
		var echo := node as EchoActor
		if echo != null and not echo.is_defeated and not echo.is_queued_for_deletion():
			living += 1
	echo_falls = maxi(_echoes_at_entry - living, 0)
	bonus.elapsed = elapsed
	bonus.hero_hits = hero_hits
	bonus.echo_falls = echo_falls
	bonus.casts_broken = casts_broken
	bonus.update()


func exit_arrow() -> String:
	return {&"east": "▶", &"north": "▲", &"south": "▼"}[RoomCatalog.get_exit_side(room_id)]


func is_exit_open() -> bool:
	return state == STATE_CLEARED and not doors.is_empty()


func is_hero_at_exit() -> bool:
	if not is_exit_open() or hero.is_defeated:
		return false
	for door in doors.size():
		if (doors[door]["rect"] as Rect2).has_point(hero.position):
			reached_door = door
			return true
	return false


## The room behind the door the hero stands in: a room ID, `RunPlan.HOME_ID`, or
## the open arena.
func get_next_room_id() -> StringName:
	if doors.is_empty():
		return RoomCatalog.ARENA_ROOM_ID
	return doors[clampi(reached_door, 0, doors.size() - 1)]["room"]


## The reward the door the hero stands in promised.
func get_next_reward() -> StringName:
	if doors.is_empty():
		return RunPlan.REWARD_NONE
	return doors[clampi(reached_door, 0, doors.size() - 1)]["reward"]


## The Trial may only start in the Trial room, or in an open-arena fixture.
func allows_trial() -> bool:
	var kind := RoomCatalog.get_kind(room_id)
	return kind == RoomCatalog.KIND_TRIAL or kind == RoomCatalog.KIND_ARENA


func get_alive_enemy_count() -> int:
	if RoomCatalog.get_kind(room_id) == RoomCatalog.KIND_TRIAL:
		return director.get_alive_enemy_count()
	return spawner.get_alive_enemy_count()


## Zone and room, as the HUD's first line says it: "Sunken Cloister 2/5 · Reed Walk".
func get_room_line() -> String:
	if room_id.is_empty() or index < 0:
		return ""
	if index >= RunPlan.total():
		return "Beyond the Trials"
	var line := "%s %d/%d" % [
		ZoneCatalog.get_display_name(zone_id).trim_prefix("The "),
		RunPlan.slot_at(index) + 1, ZoneCatalog.ROOMS_PER_ZONE,
	]
	return "%s · %s" % [line, RoomCatalog.get_display_name(room_id)]


## Fixture hook: removes a combat room's enemies and opens its door. The room pays
## no XP unless asked to.
func debug_clear_room(pay_experience := false) -> bool:
	if RoomCatalog.get_kind(room_id) != RoomCatalog.KIND_COMBAT:
		return false
	spawner.clear_enemies()
	waves_spawned = RoomCatalog.get_waves(room_id).size()
	for prop in objective.props:
		if is_instance_valid(prop):
			prop.hide()
	objective.finish(pay_experience)
	_mark_cleared()
	step()
	return true


func _empty_room() -> void:
	spawner.clear_enemies()
	spawner.set_population(0)
	objective.end()
	waves_spawned = 0
	hazards.release_all()


func announce(text: String) -> void:
	announced.emit(text)


func spawn_due_waves() -> void:
	var waves := RoomCatalog.get_waves(room_id)
	while waves_spawned < waves.size():
		var wave: Dictionary = waves[waves_spawned]
		if get_alive_enemy_count() > int(wave.get("max_alive", 0)):
			break
		_spawn_wave(wave)
		waves_spawned += 1


func _spawn_wave(wave: Dictionary) -> void:
	for spawn: Dictionary in wave["spawns"]:
		_spawn_group(spawn, true)
	if objective.kind != &"clear":
		return
	for reinforcements: Array in (wave.get("per_echo", []) as Array).slice(0, echo_count):
		for spawn: Dictionary in reinforcements:
			# The rooms' XP totals must not depend on the party.
			_spawn_group(spawn, false)


func _spawn_group(spawn: Dictionary, authored: bool) -> Array[EnemyActor]:
	var group: Array[EnemyActor] = []
	for member in int(spawn.get("count", 1)):
		var spawn_position: Vector2 = spawn["position"]
		if member > 0:
			var angle := random.randf_range(0.0, TAU)
			var distance := sqrt(random.randf()) * PACK_JITTER_RADIUS
			spawn_position += Vector2.RIGHT.rotated(angle) * distance
		var reward := objective.next_authored_reward() if authored else 0
		group.append(spawn_enemy(spawn["enemy_id"], spawn_position, reward, random.randi(), spawn.get("modifier", &"")))
	return group


## One room enemy with spawn grace and a reward the room chose; a linked pair
## splits it, so the room still pays its budget exactly.
func spawn_enemy(
	enemy_id: StringName, spawn_position: Vector2, reward: int, enemy_seed := -1, modifier := &""
) -> EnemyActor:
	var seed_value := enemy_seed if enemy_seed >= 0 else random.randi()
	var enemy := spawner.spawn_authored(
		enemy_id, spawn_position, seed_value, ENEMY_SPAWN_GRACE, modifier
	)
	enemy.experience_reward = reward
	var twin := enemy.get("partner") as EnemyActor
	if twin != null:
		twin.experience_reward = floori(reward / 2.0)
		enemy.experience_reward = reward - twin.experience_reward
	if enemy.has_signal(&"cast_interrupted"):
		enemy.connect(&"cast_interrupted", _on_cast_interrupted)
	return enemy


func _on_cast_interrupted() -> void:
	casts_broken += 1


## Godot's default motion mode stops a body that meets a face within 15 degrees
## of head-on, which would park a chaser or an echo against a pillar. Floating
## with no minimum angle keeps any sideways part of its movement.
static func slide_around_pillars(body: CharacterBody2D) -> void:
	body.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	body.wall_min_slide_angle = 0.0


## The monsters left when an objective is done stop and fade, with no XP: nothing in
## flight can still hit them. One that another enemy was just making joins at the end
## of the frame, so they are swept once more then.
func dismiss_enemies(seconds: float) -> void:
	_sweep_enemies(seconds)
	_sweep_enemies.call_deferred(seconds)


func _sweep_enemies(seconds: float) -> void:
	for child in spawner.get_children():
		var enemy := child as EnemyActor
		if enemy == null or enemy.is_queued_for_deletion() or enemy.has_meta(DISMISSED_META):
			continue
		enemy.set_meta(DISMISSED_META, true)
		enemy.experience_reward = 0
		enemy.set_deferred(&"collision_layer", 0)
		enemy.remove_from_group(&"enemies")
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		enemy.modulate.a = 0.4
		var enemy_id := enemy.get_instance_id()
		get_tree().create_timer(seconds).timeout.connect(func() -> void:
			var fading := instance_from_id(enemy_id) as Node
			if fading != null and not fading.is_queued_for_deletion():
				fading.queue_free()
		)


func _mark_cleared() -> void:
	state = STATE_CLEARED
	if bonus != null:
		bonus.finish()
	arena.set_exit_open(is_exit_open())
	room_cleared.emit(room_id, index)


func _mcp_state() -> Dictionary:
	var sequence_ids: Array[String] = []
	for entry in sequence:
		sequence_ids.append(String(entry))
	var door_states: Array[Dictionary] = []
	for door in doors:
		door_states.append({
			"room": String(door["room"]), "reward": String(door["reward"]), "label": door["label"],
		})
	return {
		"room_id": String(room_id),
		"zone_id": String(zone_id),
		"index": index,
		"count": RunPlan.total(),
		"state": String(state),
		"waves_spawned": waves_spawned,
		"waves_total": RoomCatalog.get_waves(room_id).size(),
		"alive_enemies": get_alive_enemy_count(),
		"exit_open": is_exit_open(),
		"run_seed": run_seed,
		"sequence": sequence_ids,
		"reward": String(reward_type),
		"doors": door_states,
		"elapsed": elapsed,
		"objective": objective._mcp_state(),
		"bonus": bonus._mcp_state() if bonus != null else {},
		"hero_hits": hero_hits,
		"echo_falls": echo_falls,
		"casts_broken": casts_broken,
		"hazards": {"flares": hazards.flares, "water": hazards.water_rects.size(), "vents": hazards.vent_points.size()},
	}
