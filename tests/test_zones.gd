extends SceneTree
## Slice C: zones, room shapes and bounds, doors, rewards and the run plan. The
## objectives themselves are in test_objectives.gd.


const MainScene := preload("res://src/main/main.tscn")
const OBJECTIVE_KINDS: Array[StringName] = [&"clear", &"survive", &"find", &"destroy", &"hunt", &"defend"]

var _failures: Array[String] = []
var _cases := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	for test: Callable in [
		_test_zone_data,
		_test_slot_experience,
		_test_shapes_and_sides,
		_test_everything_is_inside_its_room,
		_test_objective_kinds_per_zone,
		_test_enemy_mix,
		_test_door_counts_and_options,
		_test_doors_are_seeded,
		_test_room_geometry_follows_the_room,
		_test_door_labels,
		_test_last_trial_doors,
		_test_equipment_rewards,
		_test_reward_payment,
		_test_zone_first_clear_unlocks_equipment,
		_test_every_trial_counts_and_is_saved,
		_test_runs_do_not_remember_each_other,
		_test_zone_scaling,
		_test_run_determinism,
		_test_whole_run_walk,
		_test_victory_flow,
		_test_walk_on,
		_test_trial_waits_for_the_level_choice,
		_test_hud_lines,
		_test_bonus_goals,
	]:
		_cases += 1
		await test.call()

	if _failures.is_empty():
		print("Zone, room and door tests passed (%d cases)." % _cases)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


# --- Data ---


func _test_zone_data() -> void:
	_expect(ZoneCatalog.order() == [&"old_court", &"sunken_cloister", &"ember_foundry"], "three zones in order")
	_expect(RunPlan.total() == 15, "a run is three zones of five rooms: %d" % RunPlan.total())
	var previous_health := 0.0
	var previous_damage := 0.0
	for zone_id in ZoneCatalog.order():
		var rooms := ZoneCatalog.rooms_of(zone_id)
		_expect(rooms.size() >= 6, "%s has at least six rooms: %d" % [zone_id, rooms.size()])
		for slot in ZoneCatalog.SLOT_COUNT:
			_expect(ZoneCatalog.get_slot(zone_id, slot).size() >= 1, "%s slot %d has a room" % [zone_id, slot])
		for room_id in rooms:
			_expect(
				RoomCatalog.has_room(room_id) and RoomCatalog.get_zone(room_id) == zone_id
				and RoomCatalog.get_kind(room_id) == RoomCatalog.KIND_COMBAT,
				"%s is a combat room of %s" % [room_id, zone_id]
			)
		_expect(
			ZoneCatalog.get_enemy_health(zone_id) >= previous_health
			and ZoneCatalog.get_enemy_damage(zone_id) >= previous_damage,
			"%s is no easier than the zone before it" % zone_id
		)
		previous_health = ZoneCatalog.get_enemy_health(zone_id)
		previous_damage = ZoneCatalog.get_enemy_damage(zone_id)
		for hero_number in range(1, 9):
			var trial := ZoneCatalog.trial_for(zone_id, hero_number)
			_expect(EncounterCatalog.has_encounter(trial), "%s Trial %s for hero %d exists" % [zone_id, trial, hero_number])
	_expect(
		ZoneCatalog.get_enemy_health(&"old_court") == 1.0 and ZoneCatalog.get_enemy_damage(&"old_court") == 1.0,
		"the first zone keeps today's numbers"
	)
	_expect(
		ZoneCatalog.get_floor(&"old_court") != ZoneCatalog.get_floor(&"sunken_cloister")
		and ZoneCatalog.get_pattern(&"sunken_cloister") != ZoneCatalog.get_pattern(&"ember_foundry"),
		"each zone looks its own"
	)
	# Every room of every pool is reachable by some hero.
	var all_rooms := 0
	for room_id in RoomCatalog.all_ids():
		if RoomCatalog.get_kind(room_id) == RoomCatalog.KIND_COMBAT:
			all_rooms += 1
			_expect(RunPlan.position_of(room_id) >= 0, "%s fills a slot of the run" % room_id)
	_expect(all_rooms == 25, "twenty-five authored rooms: %d" % all_rooms)


## Rooms that fill one slot of one zone are worth the same XP, so the door a hero
## takes never changes how fast they level. Zone 1 keeps today's 200/90/150 table.
func _test_slot_experience() -> void:
	for zone_id in ZoneCatalog.order():
		for slot in ZoneCatalog.SLOT_COUNT:
			var rewards: Array[int] = []
			for room_id in ZoneCatalog.get_slot(zone_id, slot):
				rewards.append(RoomCatalog.get_xp(room_id))
			_expect(rewards.min() == rewards.max() and rewards[0] > 0, "%s slot %d pays one amount: %s" % [zone_id, slot, rewards])
	_expect(
		[RoomCatalog.get_xp(&"gate_yard"), RoomCatalog.get_xp(&"slinger_walk"), RoomCatalog.get_xp(&"brute_yard")] == [200, 90, 150],
		"the first zone's first three slots pay 200, 90 and 150"
	)


## At least three clearly different shapes, and doors on more than one wall.
func _test_shapes_and_sides() -> void:
	var shapes := {}
	var sides := {}
	var long_halls := 0
	var rings := 0
	var small_squares := 0
	var large := 0
	for room_id in RoomCatalog.all_ids():
		if RoomCatalog.get_kind(room_id) != RoomCatalog.KIND_COMBAT:
			continue
		var size := RoomCatalog.get_size(room_id)
		var aspect := maxf(size.x, size.y) / minf(size.x, size.y)
		if aspect >= 3.0:
			long_halls += 1
		if size.x <= 1500.0 and size.y <= 1500.0 and aspect < 1.5:
			small_squares += 1
		if size.x * size.y >= 1.5 * RoomCatalog.DEFAULT_SIZE.x * RoomCatalog.DEFAULT_SIZE.y:
			large += 1
		for block in RoomCatalog.get_obstacles(room_id):
			if block.size.x >= 600.0 and block.size.y >= 400.0 and block.get_center().length() < 100.0:
				rings += 1
		shapes[size] = true
		sides[RoomCatalog.get_exit_side(room_id)] = true
	_expect(long_halls >= 3, "at least three long halls: %d" % long_halls)
	_expect(rings >= 2, "at least two rings around a solid centre: %d" % rings)
	_expect(small_squares >= 3, "at least three small squares: %d" % small_squares)
	_expect(large >= 4, "at least four rooms much larger than the old box: %d" % large)
	_expect(shapes.size() >= 8, "at least eight different sizes: %d" % shapes.size())
	_expect(sides.size() == 3, "exits on the east, north and south walls: %s" % [sides.keys()])
	for zone_id in ZoneCatalog.order():
		var zone_sides := {}
		for room_id in ZoneCatalog.rooms_of(zone_id):
			zone_sides[RoomCatalog.get_exit_side(room_id)] = true
		_expect(zone_sides.size() >= 2, "%s does not keep every door on one side" % zone_id)


## Walls, spawns, doors, props and hazards all lie in the room, and nothing that
## has to stand in the open stands in a pillar or a block.
func _test_everything_is_inside_its_room() -> void:
	for room_id in RoomCatalog.all_ids():
		if RoomCatalog.get_kind(room_id) != RoomCatalog.KIND_COMBAT:
			continue
		var bounds := RoomCatalog.get_bounds(room_id)
		var open := bounds.grow(-80.0)
		var obstacles := RoomCatalog.get_obstacles(room_id)
		_expect(bounds.size.x >= 1300.0 and bounds.size.y >= 800.0, "%s is big enough for the camera: %s" % [room_id, bounds.size])
		_expect(bounds.grow(0.0).encloses(RoomCatalog.get_exit(room_id)), "%s's door lies in its wall" % room_id)
		for door_count in [1, 2]:
			for door in RoomCatalog.get_doors(room_id, door_count):
				_expect(bounds.encloses(door), "%s door %s is inside" % [room_id, door])
		_expect(open.has_point(RoomCatalog.get_entry(room_id)), "%s's entry is on the floor" % room_id)
		var points: Array[Vector2] = []
		for wave: Dictionary in RoomCatalog.get_waves(room_id):
			for spawn: Dictionary in wave["spawns"]:
				points.append(spawn["position"])
			for group: Array in wave.get("per_echo", []):
				for spawn: Dictionary in group:
					points.append(spawn["position"])
		var objective := RoomCatalog.get_objective(room_id)
		for key in ["candidates", "totems"]:
			for point: Vector2 in objective.get(key, []):
				points.append(point)
		for key in ["position"]:
			if objective.has(key):
				points.append(objective[key])
		for guard: Dictionary in objective.get("guard", []):
			points.append(guard["position"])
		for point in points:
			_expect(open.has_point(point), "%s: %s is on the floor" % [room_id, point])
			for obstacle in obstacles:
				_expect(not obstacle.grow(40.0).has_point(point), "%s: %s is clear of %s" % [room_id, point, obstacle])
		for hazard: Dictionary in RoomCatalog.get_hazards(room_id):
			for rect: Rect2 in hazard.get("rects", []):
				_expect(bounds.grow(1.0).encloses(rect), "%s: water %s is inside" % [room_id, rect])
			for point: Vector2 in hazard.get("points", []):
				_expect(open.has_point(point), "%s: a vent at %s is on the floor" % [room_id, point])
				var radius: float = hazard.get("radius", 110.0)
				for door in RoomCatalog.get_doors(room_id, 2) + RoomCatalog.get_doors(room_id, 1):
					_expect(point.distance_to(door.get_center()) >= radius + 80.0, "%s: a vent does not cover a door" % room_id)
				_expect(point.distance_to(RoomCatalog.get_entry(room_id)) >= radius + 200.0, "%s: a vent does not cover the entry" % room_id)
		if objective.get("kind", &"clear") == &"find":
			_expect(
				(objective["candidates"] as Array).size() >= int(objective.get("count", 3)) + 2,
				"%s has spare places to hide the clappers" % room_id
			)


func _test_objective_kinds_per_zone() -> void:
	for zone_id: StringName in [&"sunken_cloister", &"ember_foundry"]:
		var kinds := {}
		for room_id in ZoneCatalog.rooms_of(zone_id):
			kinds[RoomCatalog.get_objective_kind(room_id)] = true
		for kind in OBJECTIVE_KINDS:
			_expect(kinds.has(kind), "%s has a %s room" % [zone_id, kind])
	# Find rooms are large rooms.
	for room_id in RoomCatalog.all_ids():
		if RoomCatalog.get_objective_kind(room_id) == &"find":
			var size := RoomCatalog.get_size(room_id)
			_expect(size.x * size.y >= 1.5 * RoomCatalog.DEFAULT_SIZE.x * RoomCatalog.DEFAULT_SIZE.y, "%s is large" % room_id)


## Rooms after the first of each zone mix at least two enemy types, and later zones
## use every new enemy.
func _test_enemy_mix() -> void:
	for zone_id in ZoneCatalog.order():
		for slot in range(1, ZoneCatalog.SLOT_COUNT):
			for room_id in ZoneCatalog.get_slot(zone_id, slot):
				_expect(RoomCatalog.enemy_ids(room_id).size() >= 2, "%s mixes two enemy types: %s" % [room_id, RoomCatalog.enemy_ids(room_id)])
	var new_ids: Array[StringName] = [&"shieldbearer", &"cinderling", &"bellringer", &"chanter", &"burrower", &"twin_wisp"]
	var used := {}
	for zone_id: StringName in [&"sunken_cloister", &"ember_foundry"]:
		for room_id in ZoneCatalog.rooms_of(zone_id):
			for enemy_id in RoomCatalog.enemy_ids(room_id):
				used[enemy_id] = true
	for enemy_id in new_ids:
		_expect(used.has(enemy_id), "later zones use %s" % enemy_id)
		_expect(EnemyCatalog.get_scene(enemy_id) != null, "%s is a real enemy" % enemy_id)
		_expect(RoomCatalog.natural_xp(enemy_id) > 0, "%s has XP to share" % enemy_id)


# --- Doors ---


func _test_door_counts_and_options() -> void:
	for run_seed in [3, 8919, 123457]:
		for position in RunPlan.total():
			var options := RunPlan.exit_options(run_seed, position)
			var expected := 1
			if RunPlan.is_last_trial(position):
				expected = 2
			elif position > 0 and not RunPlan.is_trial(position) and not RunPlan.is_trial(position + 1):
				expected = 2
			_expect(options.size() == expected, "seed %d position %d shows %d doors: %d" % [run_seed, position, expected, options.size()])
			_expect(RunPlan.door_count(position) == expected, "door_count agrees at %d" % position)
			var seen := {}
			for option in options:
				seen[option["room"]] = true
				if not RunPlan.is_last_trial(position):
					_expect(RunPlan.position_of(option["room"]) % ZoneCatalog.ROOMS_PER_ZONE == (position + 1) % ZoneCatalog.ROOMS_PER_ZONE or option["room"] == RoomCatalog.TRIAL_ROOM_ID, "a door at %d leads to the next slot: %s" % [position, option["room"]])
				_expect(option["reward"] in RunPlan.REWARD_TYPES or option["reward"] == RunPlan.REWARD_NONE, "a known reward")
			_expect(seen.size() == options.size(), "two doors lead to two different rooms")
			if options.size() == 2 and not RunPlan.is_trial(position + 1) and not RunPlan.is_last_trial(position):
				_expect(options[0]["reward"] != options[1]["reward"], "two doors promise different rewards at %d" % position)
	# First room: one door, and its room offers the charm pair.
	_expect(RunPlan.first_room(77) == &"gate_yard", "the run starts in the Gate Yard")
	_expect(RunPlan.options(77, 0)[0]["reward"] == RunPlan.REWARD_CHARM, "the first room pays two charms")
	_expect(RunPlan.options(77, RunPlan.total()) == [{"room": RoomCatalog.ARENA_ROOM_ID, "reward": RunPlan.REWARD_NONE}], "walking on leads to the arena")
	# Reward types the party cannot use are not offered.
	var unavailable: Array[StringName] = [RunPlan.REWARD_ECHO_XP, RunPlan.REWARD_EQUIPMENT]
	for run_seed in 30:
		for option in RunPlan.options(run_seed, 6, unavailable):
			_expect(not unavailable.has(option["reward"]), "an unavailable reward is not promised")


func _test_doors_are_seeded() -> void:
	var rewards := {}
	var rooms := {}
	for hero_number in range(1, 40):
		var run_seed := 1000 + hero_number * 7919
		for position in range(1, RunPlan.total()):
			var first := RunPlan.options(run_seed, position)
			_expect(first == RunPlan.options(run_seed, position), "doors repeat for a seed")
			for option in first:
				rewards[option["reward"]] = true
				rooms[option["room"]] = true
	for reward in RunPlan.REWARD_TYPES:
		_expect(rewards.has(reward), "some seed offers %s" % reward)
	_expect(rooms.size() >= 22, "seeds reach nearly every room: %d" % rooms.size())
	# Consuming no random number: the global generator is left alone.
	seed(4242)
	var before := randi()
	seed(4242)
	RunPlan.options(99, 3)
	_expect(randi() == before, "building doors draws nothing from the global generator")


func _test_door_labels() -> void:
	var main := _make_main()
	var runner: RoomRunner = main.room_runner
	runner.debug_clear_room()
	_expect(runner.doors.size() == 1, "the first room shows one door")
	_expect(
		(runner.doors[0]["label"] as String).begins_with(_kind_word(runner.doors[0]["room"])),
		"a door names the kind of the next room: %s" % runner.doors[0]["label"]
	)
	_go(main, 0)
	var two := _go_to_position(main, 2)
	_expect(two.doors.size() == 2, "a room in the middle of a zone shows two doors")
	for door in two.doors:
		var label: String = door["label"]
		_expect(
			label.begins_with(_kind_word(door["room"])) and label.contains(RunPlan.reward_label(door["reward"])),
			"a door names the room's kind and its reward: %s" % label
		)
	var arena := main.get_node("Arena")
	_expect(arena.door_rects.size() == 2 and arena.door_labels.size() == 2, "the arena draws both doors with labels")
	_expect(not (arena.door_rects[0] as Rect2).intersects(arena.door_rects[1]), "the two doors do not overlap")
	_free_main(main)


func _test_last_trial_doors() -> void:
	var main := _make_main(&"", 5)
	var runner: RoomRunner = main.room_runner
	main._enter_room(&"trial_hall", runner.run_seed, RunPlan.total() - 1)
	runner.state = RoomRunner.STATE_CLEARED
	runner._build_doors()
	_expect(runner.doors.size() == 2, "the last Trial shows two doors")
	_expect(
		runner.doors[0]["room"] == RunPlan.HOME_ID and runner.doors[1]["room"] == RoomCatalog.ARENA_ROOM_ID,
		"they are Go home and Walk on: %s" % [runner.doors]
	)
	_expect(
		(runner.doors[0]["label"] as String).contains("Go home") and (runner.doors[1]["label"] as String).contains("Walk on"),
		"and say so: %s / %s" % [runner.doors[0]["label"], runner.doors[1]["label"]]
	)
	_free_main(main)


# --- Rooms ---


func _test_room_geometry_follows_the_room() -> void:
	var main := _make_main()
	var runner: RoomRunner = main.room_runner
	var arena := main.get_node("Arena")
	var spawner := main.get_node("Enemies") as EnemySpawner
	for room_id in RoomCatalog.all_ids():
		if RoomCatalog.get_kind(room_id) != RoomCatalog.KIND_COMBAT:
			continue
		main.player.position = RoomCatalog.get_entry(room_id)
		runner.enter(room_id, 5, RoomCatalog.get_tier(room_id))
		var bounds := RoomCatalog.get_bounds(room_id)
		_expect(arena.room_rect == bounds, "%s: the arena draws the room: %s" % [room_id, arena.room_rect])
		_expect(spawner.spawn_bounds == bounds.grow(-RoomRunner.ARENA_SPAWN_INSET), "%s: the spawner reads the room" % room_id)
		var camera := main.player.get_node("Camera2D") as Camera2D
		# Its walls, or widened about its middle where the room is smaller than the view.
		var limits := CameraDistance.limits_for(bounds, Vector2(1280, 720) / camera.zoom.x)
		_expect(
			camera.limit_left == limits.position.x and camera.limit_right == limits.end.x
			and camera.limit_top == limits.position.y and camera.limit_bottom == limits.end.y,
			"%s: the camera stops at the walls" % room_id
		)
		_expect(
			SpellCasting.room_bounds() == bounds.grow(-SpellCasting.ROOM_MARGIN),
			"%s: spells clamp to the room: %s" % [room_id, SpellCasting.room_bounds()]
		)
		var walls := arena.get_node("Walls")
		var wall_rect := Rect2()
		for wall in walls.get_children():
			var shape := (wall as CollisionShape2D).shape as RectangleShape2D if wall is CollisionShape2D else null
			if shape != null:
				wall_rect = wall_rect.merge(Rect2(wall.position - shape.size / 2.0, shape.size))
		_expect(wall_rect.encloses(bounds) and not wall_rect.grow(-1.0).encloses(bounds.grow(400.0)), "%s: the walls stand at the room's edge: %s" % [room_id, wall_rect])
		_expect(spawner.get_alive_enemy_count() > 0 or RoomCatalog.get_waves(room_id).is_empty(), "%s starts with enemies" % room_id)
		for enemy: EnemyActor in spawner.get_children():
			_expect(bounds.has_point(enemy.position), "%s: %s spawns in the room" % [room_id, enemy.position])
	# The open arena and a fresh run restore the old box.
	runner.enter(RoomCatalog.ARENA_ROOM_ID, 5, RunPlan.total())
	_expect(arena.room_rect.size == RoomCatalog.DEFAULT_SIZE, "the open arena is the old box")
	_free_main(main)


# --- Rewards ---


func _test_equipment_rewards() -> void:
	var owned: Array[StringName] = []
	var seen := {}
	for step in EquipmentCatalog.all_ids().size():
		var piece := RoomRewards.roll_equipment(77, 3 + step, owned)
		_expect(not piece.is_empty() and not owned.has(piece), "a roll gives a piece not owned yet: %s" % piece)
		_expect(piece == RoomRewards.roll_equipment(77, 3 + step, owned), "a roll repeats for its inputs")
		owned.append(piece)
		seen[piece] = true
	_expect(seen.size() == EquipmentCatalog.all_ids().size(), "every piece can be unlocked")
	_expect(RoomRewards.roll_equipment(77, 3, owned).is_empty(), "nothing is left to unlock once everything is owned")
	var none: Array[StringName] = []
	_expect(
		RunPlan.REWARD_EQUIPMENT in RoomRewards.unavailable(owned, 1) and not RunPlan.REWARD_EQUIPMENT in RoomRewards.unavailable(none, 1),
		"an owned catalogue stops offering equipment"
	)
	_expect(RunPlan.REWARD_ECHO_XP in RoomRewards.unavailable(none, 0), "no echoes, no echo XP door")


func _test_reward_payment() -> void:
	# Healing.
	var main := _make_main(&"", 11)
	var runner: RoomRunner = main.room_runner
	_go_to_position(main, 1)
	runner.bonus = null
	runner.reward_type = RunPlan.REWARD_HEALING
	main.player.health = 20.0
	runner.debug_clear_room()
	_expect(
		is_equal_approx(main.player.health, minf(20.0 + main.player.max_health * RoomRewards.HEAL_FRACTION, main.player.max_health)),
		"a healing door heals half: %.1f" % main.player.health
	)
	_free_main(main)
	# Echo XP.
	main = _make_main(&"", 11)
	runner = main.room_runner
	main.party_slots = 1
	var jobs: Array[StringName] = [&"vanguard"]
	var levels: Array[int] = [3]
	var start: Array[int] = []
	main.apply_scenario(&"", &"", 1, &"", jobs, levels, start, &"slinger_walk")
	runner = main.room_runner
	var echo: EchoActor = main.echoes[0]
	var before := echo.progression.experience
	runner.bonus = null
	runner.reward_type = RunPlan.REWARD_ECHO_XP
	runner.debug_clear_room()
	_expect(echo.progression.experience > before, "an echo-XP door pays the echo: %d -> %d" % [before, echo.progression.experience])
	_free_main(main)
	# Equipment: a seeded, unowned piece goes into the document.
	main = _make_main(&"slinger_walk", 11)
	runner = main.room_runner
	runner.bonus = null
	runner.reward_type = RunPlan.REWARD_EQUIPMENT
	var owned_before: int = main.document.owned_equipment.size()
	runner.debug_clear_room()
	_expect(main.document.owned_equipment.size() == owned_before + 1, "an equipment door unlocks one piece")
	var piece: StringName = main.document.owned_equipment[owned_before]
	_expect(EquipmentCatalog.has_item(piece), "it is a real piece: %s" % piece)
	_expect(main.run_notice.visible and main.run_notice_text.text.contains("Unlocked"), "with a callout: %s" % main.run_notice_text.text)
	var twin := _make_main(&"slinger_walk", 11)
	twin.room_runner.bonus = null
	twin.room_runner.reward_type = RunPlan.REWARD_EQUIPMENT
	twin.room_runner.debug_clear_room()
	_expect(twin.document.owned_equipment.size() > owned_before and twin.document.owned_equipment[owned_before] == piece, "the same seed unlocks the same piece")
	_free_main(twin)
	_free_main(main)


func _test_zone_first_clear_unlocks_equipment() -> void:
	var main := _make_main(&"", 21)
	var runner: RoomRunner = main.room_runner
	var owned_before: int = main.document.owned_equipment.size()
	main._enter_room(&"trial_hall", runner.run_seed, 4)
	main.encounter_director.try_trigger(5, false, [&"vanguard"])
	main.debug_clear_encounter()
	runner.step()
	_expect(int(main.document.zone_clears.get("old_court", 0)) == 1, "the zone clear is recorded")
	_expect(main.document.owned_equipment.size() == owned_before + 1, "the first clear of a zone unlocks a piece")
	_expect(main.run_notice.visible and main.run_notice_text.text.contains("cleared"), "and says so: %s" % main.run_notice_text.text)
	# A second clear of the same zone is not a first.
	main._enter_room(&"trial_hall", runner.run_seed, 4)
	main.encounter_director.reset_for_new_run()
	main.encounter_director.try_trigger(5, false, [&"vanguard"])
	main.debug_clear_encounter()
	runner.step()
	_expect(int(main.document.zone_clears.get("old_court", 0)) == 2, "clears are counted")
	_expect(main.document.owned_equipment.size() == owned_before + 1, "only the first clear unlocks")
	_free_main(main)


## All three Trials of one run pay their clear, and closing the game right after one
## loses none of it.
func _test_every_trial_counts_and_is_saved() -> void:
	var path := "user://test_saves/zones_trials.json"
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var main := MainScene.instantiate()
	main.save_path = path
	root.add_child(main)
	current_scene = main
	var runner: RoomRunner = main.room_runner
	for zone in 3:
		main._enter_room(&"trial_hall", runner.run_seed, zone * 5 + 4)
		main.encounter_director.try_trigger(5, false, [&"vanguard"])
		main.debug_clear_encounter()
		runner.step()
		var saved := SaveStore.new(path).load_document()["document"] as SaveDocument
		_expect(main._total_trial_clears() == zone + 1, "Trial %d counts: %s" % [zone + 1, main.trial_clears])
		_expect(saved.trial_clears == main.trial_clears, "its clear is on disk")
		_expect(saved.zone_clears.size() == zone + 1, "so is the zone's: %s" % saved.zone_clears)
		_expect(saved.owned_equipment.size() == main.document.owned_equipment.size(), "and its equipment")
	_expect(main.run_anchors == 1, "one Anchor is still the most a run holds")
	main._enter_room(&"reed_walk", runner.run_seed, 5)
	_expect(main.encounter_director.encounter_id == &"drowned_choir" and main.encounter_director.state == EncounterDirector.STATE_IDLE,
		"a new zone names its own Trial from its first room: %s" % main.encounter_director.encounter_id)
	_expect(runner.get_alive_enemy_count() > 0 and main.get_node("Enemies").target_population == 0, "and its room is still only a room")
	_free_main(main)
	DirAccess.remove_absolute(path)


## The same hero number meets the same enemies however many runs came before.
func _test_runs_do_not_remember_each_other() -> void:
	var main := _make_main(&"", 21)
	var spawner: EnemySpawner = main.get_node("Enemies")
	var opening := func() -> Array:
		main._enter_first_room()
		spawner.clear_enemies()
		var enemy := spawner.spawn_authored(&"skitter", Vector2(100.0, 100.0), 42, 0.0)
		return [enemy.stable_spawn_order, EnemyChase.slot_direction(enemy), spawner.random.randi(), spawner.type_random.randi()]
	var first: Array = opening.call()
	for index in 5:
		spawner.spawn_authored(&"drifter", Vector2(200.0, 0.0), index, 0.0)
	var second: Array = opening.call()
	_expect(first == second, "a second run starts like the first: %s, %s" % [first, second])
	_free_main(main)


func _test_zone_scaling() -> void:
	var main := _make_main()
	var runner: RoomRunner = main.room_runner
	var spawner := main.get_node("Enemies") as EnemySpawner
	for zone_id in ZoneCatalog.order():
		var room_id := ZoneCatalog.get_slot(zone_id, 0)[0]
		main.player.position = RoomCatalog.get_entry(room_id)
		runner.enter(room_id, 3, ZoneCatalog.order().find(zone_id) * ZoneCatalog.ROOMS_PER_ZONE)
		_expect(ZoneScaling.health == ZoneCatalog.get_enemy_health(zone_id), "%s sets the health factor" % zone_id)
		_expect(ZoneScaling.damage == ZoneCatalog.get_enemy_damage(zone_id), "%s sets the damage factor" % zone_id)
		var drifter := runner.spawn_enemy(&"drifter", Vector2(200.0, 0.0), 0)
		var plain := EnemyCatalog.instantiate(&"drifter")
		_expect(
			is_equal_approx(drifter.max_health, plain.max_health * ZoneCatalog.get_enemy_health(zone_id)),
			"%s Drifters carry the zone's health factor: %.1f" % [zone_id, drifter.max_health]
		)
		plain.free()
	# The hero takes the zone's damage factor.
	runner.enter(&"flooded_nave", 3, 5)
	main.player.invulnerability_time_left = 0.0
	var before: float = main.player.health
	main.player.take_damage(10.0)
	_expect(is_equal_approx(before - main.player.health, 10.0 * ZoneCatalog.get_enemy_damage(&"sunken_cloister")), "damage is scaled in the Cloister: %.2f" % (before - main.player.health))
	runner.reset()
	main.player.invulnerability_time_left = 0.0
	before = main.player.health
	main.player.take_damage(10.0)
	_expect(is_equal_approx(before - main.player.health, 10.0), "and not between runs")
	_free_main(main)


# --- Runs ---


func _test_run_determinism() -> void:
	var first := _run_trace(777)
	var second := _run_trace(777)
	var other := _run_trace(778)
	_expect(first == second and first.size() > 20, "the same run seed gives the same rooms, doors and rewards: %d entries" % first.size())
	_expect(first != other, "another run seed differs")


func _run_trace(run_seed: int) -> Array:
	var main := _make_main(&"", run_seed)
	var runner: RoomRunner = main.room_runner
	var trace: Array = []
	for position in RunPlan.total():
		trace.append([runner.room_id, runner.reward_type, runner.doors.map(func(door: Dictionary) -> Array: return [door["room"], door["reward"]])])
		if runner.bonus != null:
			trace.append(runner.bonus.get_text())
		runner.debug_clear_room(true)
		if RoomCatalog.get_kind(runner.room_id) == RoomCatalog.KIND_TRIAL:
			main.encounter_director.try_trigger(5, false, [&"vanguard"])
			main.debug_clear_encounter()
			runner.step()
		_answer_choices(main)
		trace.append(main.progression.experience)
		if position < RunPlan.total() - 1:
			_go(main, 0)
	_free_main(main)
	return trace


## Every room of a run in order: the zone, the position, the room kind and the Trial.
func _test_whole_run_walk() -> void:
	var main := _make_main(&"", 31)
	var runner: RoomRunner = main.room_runner
	for position in RunPlan.total():
		_expect(runner.index == position, "position %d" % position)
		_expect(runner.zone_id == RunPlan.zone_at(position), "position %d is in %s" % [position, RunPlan.zone_at(position)])
		_expect(
			(RoomCatalog.get_kind(runner.room_id) == RoomCatalog.KIND_TRIAL) == RunPlan.is_trial(position),
			"%s is a Trial exactly at slot 4" % runner.room_id
		)
		if RunPlan.is_trial(position):
			var director: EncounterDirector = main.encounter_director
			_expect(
				director.encounter_id == ZoneCatalog.trial_for(runner.zone_id, main.run_number),
				"the zone's Trial is picked by hero number: %s" % director.encounter_id
			)
			main.debug_clear_encounter()
			runner.step()
		else:
			runner.debug_clear_room(true)
		_answer_choices(main)
		_expect(runner.is_exit_open(), "position %d opens its door" % position)
		if position < RunPlan.total() - 1:
			_go(main, position % 2)
	_free_main(main)


func _test_victory_flow() -> void:
	var main := _make_main(&"", 41)
	var runner: RoomRunner = main.room_runner
	main.progression = main._build_scenario_progression(&"vanguard", 6)
	main._enter_room(&"trial_hall", runner.run_seed, RunPlan.total() - 1)
	main.encounter_director.try_trigger(5, false, [&"vanguard"])
	main.debug_clear_encounter()
	runner.step()
	_answer_choices(main)
	_expect(runner.is_exit_open() and runner.doors.size() == 2, "the last Trial opens two doors")
	var run_before: int = main.run_number
	main.player.position = (runner.doors[0]["rect"] as Rect2).get_center()
	main._on_room_exit_reached()
	await process_frame
	await process_frame
	_expect(main.run_number == run_before + 1, "Go home ends the run: run %d" % main.run_number)
	_expect(main.resolution_screen.visible and main.roster.candidate != null, "the living hero is offered to the roster")
	_expect(
		main.resolution_screen.title_label.text == "HERO %d CAME HOME VICTORIOUS" % run_before,
		"with a victory title: %s" % main.resolution_screen.title_label.text
	)
	_expect(runner.room_id.is_empty(), "no room is left behind")
	_free_main(main)


func _test_walk_on() -> void:
	var main := _make_main(&"", 41)
	var runner: RoomRunner = main.room_runner
	main._enter_room(&"trial_hall", runner.run_seed, RunPlan.total() - 1)
	main.encounter_director.try_trigger(5, false, [&"vanguard"])
	main.debug_clear_encounter()
	runner.step()
	_answer_choices(main)
	main.player.position = (runner.doors[1]["rect"] as Rect2).get_center()
	main._on_room_exit_reached()
	_expect(runner.room_id == RoomCatalog.ARENA_ROOM_ID and runner.index == RunPlan.total(), "Walk on enters the open arena")
	_expect(ZoneScaling.health == ZoneCatalog.get_enemy_health(&"ember_foundry"), "the arena inherits the last zone's scale")
	_expect(main.run_value.text.contains("Beyond the Trials"), "the run line says so: %s" % main.run_value.text)
	_expect(not runner.is_exit_open(), "the arena has no door")
	_free_main(main)


# --- HUD ---


func _test_trial_waits_for_the_level_choice() -> void:
	var main := _make_main(&"", 51)
	var runner: RoomRunner = main.room_runner
	main.progression = main._build_scenario_progression(&"vanguard", 5)
	main.progression.grant_experience(1000)
	main._enter_room(&"trial_hall", runner.run_seed, 4)
	_expect(main.progression.has_pending_choice(), "setup: a level choice is pending")
	main._update_encounter(0.0)
	_expect(main.encounter_director.state == EncounterDirector.STATE_IDLE, "the Trial waits")
	var line: String = main._objective_line()
	_expect(line.begins_with("Choose your level-up to begin the Trial"), "and says why: %s" % line)
	_expect(not line.contains("[") and line.contains("("), "naming the key without brackets: %s" % line)
	main._update_objective_hud()
	_expect(main._objective_label.visible, "the line is shown even in compact mode")
	_answer_choices(main)
	main._update_encounter(0.0)
	_expect(main._objective_line() != line and not main._objective_line().begins_with("Choose"), "the message clears as soon as the choice is spent: %s" % main._objective_line())
	_expect(main.encounter_director.state == EncounterDirector.STATE_WARNING, "the Trial begins")
	_free_main(main)
	# A skill point never blocks the Trial.
	main = _make_main(&"", 51)
	runner = main.room_runner
	main.progression = main._build_scenario_progression(&"vanguard", 5)
	main._enter_room(&"trial_hall", runner.run_seed, 4)
	_expect(main.progression.get_skill_points() > 0, "setup: unspent skill points")
	main._update_encounter(0.0)
	_expect(not main._trial_waits_for_choice() and main.encounter_director.state == EncounterDirector.STATE_WARNING, "unspent skill points do not hold the Trial")
	_free_main(main)
	# Later zones start their Trial on entry as well.
	main = _make_main(&"", 51)
	runner = main.room_runner
	main.progression = main._build_scenario_progression(&"vanguard", 5)
	main._enter_room(&"trial_hall", runner.run_seed, 9)
	main._update_encounter(0.0)
	_expect(main.encounter_director.state == EncounterDirector.STATE_WARNING, "a later zone's Trial starts when the party arrives")
	_expect(main.encounter_director.encounter_id == ZoneCatalog.trial_for(&"sunken_cloister", main.run_number), "with that zone's Trial: %s" % main.encounter_director.encounter_id)
	_free_main(main)


func _test_hud_lines() -> void:
	var main := _make_main()
	var runner: RoomRunner = main.room_runner
	main.hud.toggle_detail()
	main._update_run_hud()
	main._update_objective_hud()
	_expect(main.run_value.text == "Run 1 · Old Court 1/5 · Gate Yard", "one line names zone and room: %s" % main.run_value.text)
	_expect(not main._objective_label.visible or main._objective_label.text.is_empty(), "a clear room shows no objective line")
	_go_to_position(main, 3)
	main._update_run_hud()
	main._update_objective_hud()
	_expect(main.run_value.text.contains("Old Court 4/5"), "the room counts up: %s" % main.run_value.text)
	for room_id in [&"cellar_stair", &"archive_loft", &"hex_hall", &"pale_gallery"]:
		main.player.position = RoomCatalog.get_entry(room_id)
		runner.enter(room_id, 9, RoomCatalog.get_tier(room_id))
		main._update_objective_hud()
		_expect(main._objective_label.visible and not main._objective_label.text.is_empty(), "%s shows its objective: %s" % [room_id, main._objective_label.text])
	# Compact mode stays quiet for clear rooms and hides the bonus line.
	main.hud.toggle_detail()
	runner.enter(&"slinger_walk", 9, 1)
	main._update_objective_hud()
	_expect(not main._objective_label.visible and not main._bonus_label.visible, "compact stays quiet in a clear room")
	_free_main(main)


func _test_bonus_goals() -> void:
	var kinds := {}
	for run_seed in range(1, 200):
		for position in range(1, RunPlan.total()):
			for option in RunPlan.options(run_seed, position):
				var room_id: StringName = option["room"]
				if RoomCatalog.get_kind(room_id) != RoomCatalog.KIND_COMBAT:
					continue
				var goal := BonusGoal.pick(run_seed, position, room_id, 2)
				_expect(goal == null or BonusGoal.pick(run_seed, position, room_id, 2).kind == goal.kind, "a bonus goal repeats for its seed")
				if goal != null:
					kinds[goal.kind] = true
	_expect(kinds.size() == 4, "all four bonus kinds appear: %s" % [kinds.keys()])
	_expect(BonusGoal.pick(5, 0, &"gate_yard", 2) == null, "the first room has no bonus goal")
	_expect(BonusGoal.pick(5, 4, RoomCatalog.TRIAL_ROOM_ID, 2) == null, "nor does a Trial")
	# The states: pending, done, missed.
	var goal := BonusGoal.new()
	goal.kind = BonusGoal.KIND_FEW_HITS
	goal.value = 3
	goal.update()
	_expect(goal.state == BonusGoal.STATE_PENDING and goal.get_text().contains("Take at most 3 hits"), "a goal starts pending: %s" % goal.get_text())
	goal.hero_hits = 4
	goal.update()
	_expect(goal.state == BonusGoal.STATE_MISSED and goal.get_text().contains("missed"), "too many hits misses it: %s" % goal.get_text())
	goal = BonusGoal.new()
	goal.kind = BonusGoal.KIND_TIME
	goal.value = 40.0
	goal.elapsed = 39.0
	goal.finish()
	_expect(goal.is_done() and goal.get_text().contains("done"), "finishing in time meets it: %s" % goal.get_text())
	goal = BonusGoal.new()
	goal.kind = BonusGoal.KIND_NO_FALL
	goal.echo_falls = 1
	goal.update()
	_expect(goal.state == BonusGoal.STATE_MISSED, "an echo that falls misses its goal")
	goal = BonusGoal.new()
	goal.kind = BonusGoal.KIND_BREAK_CASTS
	goal.value = 2
	goal.casts_broken = 2
	goal.update()
	_expect(goal.is_done() and goal.rewards_equipment(), "breaking enough casts meets it and pays equipment")
	# In a room: a met goal improves the offer; a missed one costs nothing.
	for met in [true, false]:
		var main := _make_main(&"slinger_walk", 61)
		var runner: RoomRunner = main.room_runner
		runner.reward_type = RunPlan.REWARD_CHARM
		runner.bonus = BonusGoal.new()
		runner.bonus.kind = BonusGoal.KIND_NO_FALL
		runner.bonus.echo_falls = 0 if met else 1
		runner.debug_clear_room()
		var pickups := 0
		for pickup in main._loot_pickups:
			if is_instance_valid(pickup):
				pickups += 1
		_expect(pickups == (3 if met else 2), "a %s bonus goal gives %d pickups: %d" % ["met" if met else "missed", 3 if met else 2, pickups])
		_expect(runner.is_exit_open(), "the door opens either way")
		_free_main(main)


# --- Helpers ---


func _make_main(room_id: StringName = &"", run_seed := -1) -> Node:
	var main := MainScene.instantiate()
	main.run_seed_override = run_seed
	main.start_room_id = room_id
	root.add_child(main)
	current_scene = main
	return main


func _free_main(main: Node) -> void:
	main.free()
	current_scene = null
	paused = false


func _kind_word(room_id: StringName) -> String:
	if RoomCatalog.get_kind(room_id) == RoomCatalog.KIND_TRIAL:
		return "Trial"
	return RoomRunner.KIND_LABELS[RoomCatalog.get_objective_kind(room_id)]


## Walks through door `door` of the open exit.
func _go(main: Node, door: int) -> void:
	var runner: RoomRunner = main.room_runner
	if not runner.is_exit_open():
		runner.debug_clear_room()
	var rect: Rect2 = runner.doors[mini(door, runner.doors.size() - 1)]["rect"]
	main.player.position = rect.get_center()
	main._on_room_exit_reached()


## Clears rooms with the first door until the run is at `position`.
func _go_to_position(main: Node, position: int) -> RoomRunner:
	var runner: RoomRunner = main.room_runner
	while runner.index < position:
		_go(main, 0)
	return runner


func _answer_choices(main: Node) -> void:
	var guard := 0
	while not main._pending_choice_subjects().is_empty() and guard < 16:
		main._apply_pending_choice(0)
		guard += 1
	paused = false


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
