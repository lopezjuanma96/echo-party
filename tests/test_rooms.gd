extends SceneTree


const MainScene := preload("res://src/main/main.tscn")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_catalog()
	_test_pillar_clearances()
	_test_seed_coverage()
	_test_wave_gating_and_door()
	_test_transition_with_two_echoes()
	_test_reinforcements_scale_with_echoes()
	_test_death_returns_to_first_room()
	_test_seed_determinism()
	_test_scenario_rooms()
	_test_full_sequence(1, &"bell_court")
	_test_full_sequence(2, &"slinger_gallery")
	_test_no_trial_in_combat_rooms()
	_test_death_in_trial_room()
	_test_pillar_collision_follows_the_room()
	await _test_pillars_block_movement_and_shots()
	await _test_exit_signal_drives_one_transition()

	if _failures.is_empty():
		print("Room sequence tests passed (16 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _test_catalog() -> void:
	_expect(
		RoomCatalog.build_sequence(11) == RoomCatalog.build_sequence(11)
		and RoomCatalog.build_sequence(11).size() == RoomCatalog.TIERS.size(),
		"the sequence has one room per tier and repeats for a seed"
	)
	for room_id: StringName in RoomCatalog.ROOMS:
		var entry := RoomCatalog.get_entry(room_id)
		for wave: Dictionary in RoomCatalog.get_waves(room_id):
			for spawn in _all_spawns(wave):
				_expect(
					entry.distance_to(spawn["position"]) >= 320.0,
					"%s spawns at least 320 px from its entry: %s" % [room_id, spawn["position"]]
				)
	var combat_total := 0
	for pool: Array in RoomCatalog.TIERS:
		var rewards: Array[int] = []
		for room_id: StringName in pool:
			rewards.append(_room_experience(room_id))
		_expect(rewards.min() == rewards.max(), "rooms in a tier grant equal XP: %s" % [pool])
		combat_total += rewards[0]
	_expect(
		combat_total >= 400 and combat_total < 500,
		"the combat rooms put the hero at level 5: %d XP" % combat_total
	)


func _room_experience(room_id: StringName) -> int:
	var total := 0
	for wave: Dictionary in RoomCatalog.get_waves(room_id):
		for spawn: Dictionary in wave["spawns"]:
			var enemy := EnemyCatalog.instantiate(spawn["enemy_id"])
			total += enemy.experience_reward * int(spawn.get("count", 1))
			enemy.free()
	return total


func _test_wave_gating_and_door() -> void:
	var main := _make_main()
	var runner: RoomRunner = main.room_runner
	var spawner := main.get_node("Enemies") as EnemySpawner
	var arena := main.get_node("Arena")
	_expect(
		runner.room_id == &"gate_yard"
		and runner.index == 0
		and spawner.get_alive_enemy_count() == 2
		and runner.waves_spawned == 1
		and main.player.position == RoomCatalog.get_entry(&"gate_yard"),
		"a fresh run starts at the Gate Yard entry with the first two Drifters"
	)
	_expect(
		spawner.get_child(0).spawn_grace == RoomRunner.ENEMY_SPAWN_GRACE,
		"room enemies spawn with grace"
	)
	_expect(main.run_value.text == "Run 1 · Room 1/4", "the run line names the room: %s" % main.run_value.text)

	_kill(spawner.get_child(0))
	runner.step()
	_expect(spawner.get_alive_enemy_count() == 1 and runner.waves_spawned == 1, "the next wave waits for both")
	_kill(spawner.get_child(1))
	runner.step()
	_expect(spawner.get_alive_enemy_count() == 2 and runner.waves_spawned == 2, "then two more arrive")

	main.player.position = RoomCatalog.get_exit(&"gate_yard").get_center()
	_expect(not runner.is_exit_open() and not runner.is_hero_at_exit(), "the exit is closed while enemies live")
	main._on_room_exit_reached()
	_expect(runner.room_id == &"gate_yard" and not arena.exit_open, "a closed exit does nothing")

	for enemy in spawner.get_children():
		if not enemy.is_queued_for_deletion():
			_kill(enemy)
	_expect(main.progression.experience == 200, "Gate Yard is worth 200 XP")
	_expect(
		not paused and not main.choice_modal.visible and main._pending_choice_count() == 2
		and main.level_up_indicator.visible,
		"the last kill queues two level-ups and opens nothing, only the indicator"
	)
	runner.step()
	_expect(
		runner.state == RoomRunner.STATE_CLEARED and runner.is_exit_open() and arena.exit_open,
		"the door opens when every wave is dead"
	)
	paused = true
	main._on_room_exit_reached()
	_expect(runner.room_id == &"gate_yard", "the door cannot be used while paused")
	paused = false
	_expect(main.open_level_up() and paused, "the player opens the panel, which pauses play")
	main._on_room_exit_reached()
	_expect(runner.room_id == &"gate_yard", "the door does not work behind the open panel")
	main.close_level_up()
	_expect(not paused and main._pending_choice_count() == 2, "closing the panel leaves both choices pending")
	main._defeat_transition_pending = true
	main._on_room_exit_reached()
	_expect(runner.room_id == &"gate_yard", "nor during a defeat transition")
	main._defeat_transition_pending = false
	_answer_choices(main)
	main._update_run_hud()
	_expect(
		main.run_value.text == "Run 1 · Room 1/4 · Loot on floor · Exit east ▶",
		"the run line points at the loot and the open door: %s" % main.run_value.text
	)
	var state: Dictionary = main._mcp_state()["room"]
	_expect(
		state["room_id"] == "gate_yard" and state["exit_open"] and state["waves_total"] == 2
		and state["alive_enemies"] == 0,
		"room state is exposed: %s" % state
	)
	_free_main(main)


func _test_transition_with_two_echoes() -> void:
	var main := _make_main(2)
	var jobs: Array[StringName] = [&"vanguard", &"mender"]
	var levels: Array[int] = [3, 3]
	var start_levels: Array[int] = []
	_expect(
		main.apply_scenario(&"", &"", 1, &"", jobs, levels, start_levels, &"gate_yard"),
		"setup: two echoes in Gate Yard"
	)
	var runner: RoomRunner = main.room_runner
	var spawner := main.get_node("Enemies") as EnemySpawner
	var fallen: EchoActor = main.echoes[0]
	var survivor: EchoActor = main.echoes[1]
	fallen.invulnerability_time_left = 0.0
	fallen.take_damage(10000.0)
	survivor.command_focus(spawner.get_child(0))
	survivor.set_strategy(&"keep_back")
	survivor.toggle_hold_position()
	main.party_commander.address = 1
	survivor.position = Vector2(500.0, 300.0)
	survivor.velocity = Vector2(50.0, 0.0)
	main.player.dodge_time_left = 0.1
	main.player.velocity = Vector2(720.0, 0.0)
	main.player.attack_selected_weapon()
	_expect(not _live_transients().is_empty(), "setup: a transient effect exists")

	_expect(runner.debug_clear_room() and runner.is_exit_open(), "the fixture hook opens the door")
	main.player.position = RoomCatalog.get_exit(&"gate_yard").get_center()
	main._on_room_exit_reached()

	var next_id: StringName = runner.sequence[1]
	var first_wave := _wave_size(next_id, 0, 1)
	_expect(
		runner.room_id == next_id
		and runner.index == 1
		and spawner.get_alive_enemy_count() == first_wave
		and spawner.target_population == 0,
		"the door leads to the next room's first wave"
	)
	_expect(_live_transients().is_empty(), "no transient nodes survive")
	_expect(
		main.player.position == RoomCatalog.get_entry(next_id)
		and main.player.velocity == Vector2.ZERO
		and main.player.dodge_time_left == 0.0,
		"the hero stands at the entry with no dodge"
	)
	_expect(
		survivor.position == main.player.position + EchoActor.FOLLOW_ANCHOR_OFFSETS[1]
		and survivor.velocity == Vector2.ZERO
		and survivor.focused_target == null
		and survivor.is_holding_position
		and survivor.hold_point == survivor.position
		and not survivor.is_regrouping
		and main.party_commander.address == PartyCommander.ADDRESS_ALL,
		"the living echo arrives at its anchor with no focus; its hold strategy carries over with a fresh post"
	)
	_expect(
		survivor.chosen_strategy == &"keep_back" and survivor.get_strategy() == &"hold",
		"the strategy to return to survives a room transition"
	)
	_expect(main.echoes[0] == null, "a defeated echo stays absent")
	_expect(main.run_value.text == "Run 1 · Room 2/4", "the run line counts up: %s" % main.run_value.text)
	main._begin_run()
	var all_follow: bool = not main.echoes.is_empty()
	for echo_value: Variant in main.echoes:
		if echo_value != null and is_instance_valid(echo_value):
			var fresh := echo_value as EchoActor
			all_follow = all_follow and fresh.get_strategy() == &"follow" and fresh.get_command_status() == &"follow"
	_expect(all_follow, "every strategy resets to follow on a new run")
	_free_main(main)


func _test_death_returns_to_first_room() -> void:
	var main := _make_main()
	var runner: RoomRunner = main.room_runner
	var spawner := main.get_node("Enemies") as EnemySpawner
	main._start_next_run()
	_expect(
		main.run_number == 2 and runner.room_id == &"gate_yard" and spawner.get_alive_enemy_count() == 2
		and runner.run_seed == main.RUN_SEED_BASE + 2 * main.RUN_SEED_STEP,
		"death in the first room restarts it with the next hero's seed"
	)
	runner.debug_clear_room()
	main.player.position = RoomCatalog.get_exit(&"gate_yard").get_center()
	main._on_room_exit_reached()
	_expect(runner.room_id == runner.sequence[1], "setup: reach the second room")
	main._start_next_run()
	_expect(
		runner.room_id == &"gate_yard"
		and runner.index == 0
		and spawner.get_alive_enemy_count() == 2
		and spawner.target_population == 0
		and main.player.position == RoomCatalog.get_entry(&"gate_yard")
		and not runner.is_exit_open(),
		"death in a later room starts the next run in the Gate Yard"
	)

	# A job-holding death waits on the roster screen with no room loaded.
	main.progression = main._build_scenario_progression(&"vanguard", 3)
	main._start_next_run()
	_expect(
		main.resolution_screen.visible and runner.room_id.is_empty() and spawner.get_alive_enemy_count() == 0,
		"the roster screen opens over an empty room"
	)
	main.resolve_default()
	_expect(
		runner.room_id == &"gate_yard"
		and spawner.get_alive_enemy_count() == _wave_size(&"gate_yard", 0, 1)
		and is_instance_valid(main.echo),
		"starting the run enters the first room with the party"
	)
	_free_main(main)


func _test_seed_determinism() -> void:
	var first := _run_fingerprint(555)
	var second := _run_fingerprint(555)
	var other := _run_fingerprint(556)
	_expect(
		first["seeds"].size() >= 4 + 5 + 2 and first == second,
		"the same run seed gives the same rooms, enemy positions, and enemy seeds"
	)
	_expect(first["seeds"] != other["seeds"], "another run seed gives other enemy seeds")


## Walks the three combat rooms and records what was spawned where.
func _run_fingerprint(run_seed: int) -> Dictionary:
	var main := _make_main(1, run_seed)
	var runner: RoomRunner = main.room_runner
	var spawner := main.get_node("Enemies") as EnemySpawner
	var rooms: Array[StringName] = []
	var positions: Array[Vector2] = []
	var seeds: Array[int] = []
	for room in 3:
		rooms.append(runner.room_id)
		var guard := 0
		while runner.state != RoomRunner.STATE_CLEARED and guard < 8:
			for enemy: EnemyActor in spawner.get_children():
				if enemy.is_queued_for_deletion():
					continue
				positions.append(enemy.position)
				seeds.append(enemy.simulation_seed)
				_kill(enemy)
			_answer_choices(main)
			paused = false
			runner.step()
			guard += 1
		_go_east(main)
	_free_main(main)
	return {"rooms": rooms, "positions": positions, "seeds": seeds}


func _test_seed_coverage() -> void:
	var seen := {}
	for hero_number in range(1, 17):
		var run_seed := 1000 + hero_number * 7919
		for room_id in RoomCatalog.build_sequence(run_seed):
			seen[room_id] = true
	for room_id: StringName in [&"slinger_walk", &"skitter_pens", &"bell_vestry", &"brute_yard"]:
		_expect(seen.has(room_id), "hero numbers 1-16 reach %s" % room_id)


## Pillars keep clear of everything that has to stand or walk somewhere.
func _test_pillar_clearances() -> void:
	var inner := Rect2(-900.0, -550.0, 1800.0, 1100.0).grow(-160.0)
	for room_id: StringName in RoomCatalog.ROOMS:
		var obstacles := RoomCatalog.get_obstacles(room_id)
		if RoomCatalog.get_kind(room_id) != RoomCatalog.KIND_COMBAT:
			_expect(obstacles.is_empty(), "%s has no pillars" % room_id)
			continue
		var entry := RoomCatalog.get_entry(room_id)
		var points: Array[Vector2] = [entry]
		for offset in EchoActor.FOLLOW_ANCHOR_OFFSETS:
			points.append(entry + offset)
		for wave: Dictionary in RoomCatalog.get_waves(room_id):
			for spawn in _all_spawns(wave):
				points.append(spawn["position"])
		var exit := RoomCatalog.get_exit(room_id)
		for pillar in obstacles:
			_expect(inner.encloses(pillar), "%s pillar %s is 160 px from the walls" % [room_id, pillar])
			for point in points:
				_expect(
					_distance_to_rect(point, pillar) >= 80.0,
					"%s pillar %s is 80 px from %s" % [room_id, pillar, point]
				)
			var gap := Vector2(
				maxf(maxf(exit.position.x - pillar.end.x, pillar.position.x - exit.end.x), 0.0),
				maxf(maxf(exit.position.y - pillar.end.y, pillar.position.y - exit.end.y), 0.0)
			)
			_expect(gap.length() >= 80.0, "%s pillar %s is 80 px from the exit" % [room_id, pillar])


func _distance_to_rect(point: Vector2, rect: Rect2) -> float:
	return point.distance_to(point.clamp(rect.position, rect.end))


func _test_pillar_collision_follows_the_room() -> void:
	var main := _make_main(1, _seed_for([&"skitter_pens", &"brute_yard"]))
	var arena := main.get_node("Arena")
	var runner: RoomRunner = main.room_runner
	_expect(_pillar_shapes(arena) == 0, "the Gate Yard has no pillars")
	for expected: StringName in [&"skitter_pens", &"brute_yard", &"trial_hall"]:
		runner.debug_clear_room()
		_go_east(main)
		var obstacles := RoomCatalog.get_obstacles(expected)
		_expect(
			runner.room_id == expected
			and arena.pillar_rects == obstacles
			and _pillar_shapes(arena) == obstacles.size(),
			"%s has %d pillar shapes and no leftovers: %d" % [expected, obstacles.size(), _pillar_shapes(arena)]
		)
	_free_main(main)


func _pillar_shapes(arena: Node) -> int:
	var body := arena.get_node_or_null("Pillars")
	return 0 if body == null else body.get_child_count()


func _seed_for(rooms: Array) -> int:
	for run_seed in 4096:
		var sequence := RoomCatalog.build_sequence(run_seed)
		if sequence[1] == rooms[0] and sequence[2] == rooms[1]:
			return run_seed
	_failures.append("no seed gives %s" % [rooms])
	return 0


func _test_pillars_block_movement_and_shots() -> void:
	var main := _make_main(1, _seed_for([&"skitter_pens", &"brute_yard"]))
	var runner: RoomRunner = main.room_runner
	runner.debug_clear_room()
	_go_east(main)
	runner.debug_clear_room()
	_go_east(main)
	# Brute Yard: one block over the centre.
	var spawner := main.get_node("Enemies") as EnemySpawner
	spawner.clear_enemies()
	var player := main.player as HeroActor
	player.position = Vector2(-200.0, 0.0)
	for _frame in 2:
		await physics_frame
	_expect(
		player.test_move(player.global_transform, Vector2(200.0, 0.0)),
		"a pillar blocks movement"
	)

	var bolt := HeroActor.BOLT_SCENE.instantiate()
	main.add_child(bolt)
	bolt.launch(Vector2(-150.0, 0.0), Vector2.RIGHT, 1.0, 600.0, 600.0, Color.WHITE)
	var shot := preload("res://src/enemy/enemy_shot.tscn").instantiate() as EnemyShot
	main.add_child(shot)
	shot.launch(Vector2(150.0, 0.0), Vector2.LEFT, 1.0, 420.0, 600.0)
	for _frame in 30:
		await physics_frame
	_expect(not is_instance_valid(bolt), "a pillar stops a bolt")
	_expect(not is_instance_valid(shot), "a pillar stops a dart")
	_expect(player.health == player.max_health, "and the dart does not reach past it")

	# A chaser whose straight path meets a pillar face at a shallow angle slides
	# around it to a hero who never moves.
	main.get_node("Arena").apply_room(&"skitter_pens")
	player.position = Vector2(-13.0, -35.0)
	var skitter := spawner.spawn_authored(&"skitter", Vector2(220.0, 100.0), 7, 0.0)
	RoomRunner.slide_around_pillars(skitter)
	for _frame in 240:
		await physics_frame
	_expect(
		skitter.global_position.distance_to(player.global_position) < 60.0,
		"a chaser gets round a pillar to a standing hero: %s" % skitter.global_position
	)
	_free_main(main)


func _test_scenario_rooms() -> void:
	var main := _make_main()
	var spawner := main.get_node("Enemies") as EnemySpawner
	_expect(main.apply_scenario(&"vanguard", &"", 5, &""), "setup: scenario without a room")
	_expect(
		main.room_runner.room_id == &"open_arena"
		and spawner.get_alive_enemy_count() == 7
		and main.player.position == Vector2.ZERO
		and main.run_value.text == "Run 1",
		"a scenario without a room gets seven arena enemies at the centre"
	)
	var jobs: Array[StringName] = []
	var levels: Array[int] = []
	_expect(
		not main.apply_scenario(&"", &"", 1, &"", jobs, levels, levels, &"no_such_room")
		and main.room_runner.room_id == &"open_arena",
		"an unknown room fails the scenario without side effects"
	)
	_free_main(main)


## The real path: the runner's signal reaches Main, once.
func _test_exit_signal_drives_one_transition() -> void:
	var main := _make_main()
	main.room_runner.debug_clear_room()
	main.player.position = RoomCatalog.get_exit(&"gate_yard").get_center()
	for _frame in 5:
		await physics_frame
	await process_frame
	_expect(
		main.room_runner.room_id == main.room_runner.sequence[1] and main.room_runner.index == 1,
		"standing in the open door moves to the next room exactly once"
	)
	_free_main(main)


## Walks every room of a run with a Vanguard and a Mender echo, one of which
## falls in the first room.
func _test_full_sequence(run_number: int, encounter_id: StringName) -> void:
	var main := _make_main(2)
	main.hud.toggle_detail()
	for job: StringName in [&"vanguard", &"mender"]:
		main.roster.party.append(HeroRecord.capture(
			"test-%s" % job, String(job).capitalize(), main._build_scenario_progression(job, 3)
		))
	if run_number == 1:
		main._begin_run()
	else:
		main._start_next_run()
		main.resolve_default()
	var runner: RoomRunner = main.room_runner
	var director: EncounterDirector = main.encounter_director
	var label := "run %d" % run_number
	_expect(
		main.run_number == run_number and director.encounter_id == encounter_id and main.echoes.size() == 2,
		"%s setup: the rotated Trial and two echoes" % label
	)
	_expect(
		main._trial_status_text() == "Trial waits in room 4",
		"%s: the Trial panel points at room 4: %s" % [label, main._trial_status_text()]
	)
	main.echoes[0].invulnerability_time_left = 0.0
	main.echoes[0].take_damage(10000.0)
	var echo: EchoActor = main.echoes[1]

	var sequence := runner.sequence
	var exits := [
		[sequence[0], 200, sequence[1], 0.25],
		[sequence[1], 290, sequence[2], 0.25],
		[sequence[2], 440, sequence[3], 1.0],
	]
	for step: Array in exits:
		_expect(runner.room_id == step[0], "%s is in %s" % [label, step[0]])
		_finish_combat_room(main)
		_expect(
			main.progression.experience == step[1] and echo.progression.experience == step[1] / 2,
			"%s leaves %s with %d XP: %d" % [label, step[0], step[1], main.progression.experience]
		)
		_expect(director.state == EncounterDirector.STATE_IDLE, "%s: no Trial in %s" % [label, step[0]])
		main.player.health = 10.0
		echo.health = echo.max_health - 5.0 if step[0] == sequence[0] else 10.0
		var expected_hero := minf(10.0 + main.player.max_health * float(step[3]), main.player.max_health)
		var expected_echo := minf(echo.health + echo.max_health * float(step[3]), echo.max_health)
		_go_east(main)
		_expect(
			runner.room_id == step[2]
			and is_equal_approx(main.player.health, expected_hero)
			and is_equal_approx(echo.health, expected_echo),
			"%s enters %s healed: %.1f / %.1f" % [label, step[2], main.player.health, echo.health]
		)
		_expect(main.echoes[0] == null, "%s: the fallen echo stays gone" % label)

	_expect(
		main.progression.level == 5
		and director.state == EncounterDirector.STATE_WARNING
		and is_equal_approx(director.state_time_left, 3.0),
		"%s: the Trial's warning starts on entry" % label
	)
	runner.step()
	_expect(not runner.is_exit_open(), "%s: the door is closed during the Trial" % label)
	_expect(main.debug_clear_encounter(), "%s setup: clear the Trial" % label)
	_answer_choices(main)
	paused = false
	runner.step()
	main._update_run_hud()
	_expect(
		runner.is_exit_open()
		and main.run_value.text == "Run %d · Room 4/4 · Exit east ▶" % run_number
		and main.trial_report.visible
		and main.run_anchors == 1
		and main.trial_clears.get(String(encounter_id), 0) == 1
		and main.unlocks.has(&"party_slot_2"),
		"%s: the Trial clear rewards and opens the door" % label
	)
	_go_east(main)
	var spawner := main.get_node("Enemies") as EnemySpawner
	var alive := spawner.get_alive_enemy_count()
	# A Skitter pack can overshoot the target, as renewal does.
	_expect(
		runner.room_id == &"open_arena"
		and alive >= 7 and alive < 7 + EnemySpawner.SKITTER_PACK_SIZE
		and spawner.target_population == 7,
		"%s: the arena beyond fills to seven: %d" % [label, alive]
	)
	_expect(
		director.state == EncounterDirector.STATE_CLEARED
		and main.run_value.text == "Run %d · Beyond the Trial" % run_number,
		"%s: beyond the Trial, which does not repeat: %s" % [label, main.run_value.text]
	)
	main.player.position = RoomCatalog.EAST_EXIT.get_center()
	runner.step()
	_expect(not runner.is_exit_open(), "%s: the arena has no exit" % label)
	_free_main(main)


func _test_no_trial_in_combat_rooms() -> void:
	var main := _make_main()
	main.progression = main._build_scenario_progression(&"vanguard", 5)
	main._update_encounter(0.0)
	_expect(
		main.encounter_director.state == EncounterDirector.STATE_IDLE,
		"level 5 in a combat room does not start the Trial"
	)
	_free_main(main)


func _test_death_in_trial_room() -> void:
	var main := _make_main()
	main.hud.toggle_detail()
	var levels: Array[int] = []
	var jobs: Array[StringName] = []
	_expect(
		main.apply_scenario(&"vanguard", &"", 5, &"", jobs, levels, levels, &"trial_hall"),
		"setup: a Trial room fixture"
	)
	main._update_encounter(0.0)
	_expect(main.encounter_director.state == EncounterDirector.STATE_WARNING, "a Trial room fixture stays armed")
	main._start_next_run()
	_expect(
		main.trial_report.visible and main.trial_report_title.text.contains("FAILED")
		and main.encounter_director.state == EncounterDirector.STATE_IDLE,
		"death in the Trial still produces the failure report"
	)
	_free_main(main)


## Every authored spawn of a wave, reinforcements for a full party included.
func _all_spawns(wave: Dictionary) -> Array[Dictionary]:
	var spawns: Array[Dictionary] = []
	spawns.assign(wave["spawns"])
	for group: Array in wave.get("per_echo", []):
		spawns.append_array(group)
	return spawns


func _wave_size(room_id: StringName, wave_index: int, echo_count := 0) -> int:
	var wave: Dictionary = RoomCatalog.get_waves(room_id)[wave_index]
	var spawns: Array = wave["spawns"].duplicate()
	for group: Array in (wave.get("per_echo", []) as Array).slice(0, echo_count):
		spawns.append_array(group)
	var size := 0
	for spawn: Dictionary in spawns:
		size += int(spawn.get("count", 1))
	return size


## Each living echo brings one reinforcement group per wave; they pay no XP, so
## a room is worth the same to every party.
func _test_reinforcements_scale_with_echoes() -> void:
	for room_id: StringName in RoomCatalog.ROOMS:
		for wave: Dictionary in RoomCatalog.get_waves(room_id):
			_expect(
				(wave.get("per_echo", []) as Array).size() >= EchoActor.FOLLOW_ANCHOR_OFFSETS.size(),
				"%s has a reinforcement group per party slot" % room_id
			)
	var main := _make_main()
	var runner: RoomRunner = main.room_runner
	var spawner := main.get_node("Enemies") as EnemySpawner
	for room_id: StringName in [&"gate_yard", &"skitter_pens", &"brute_yard"]:
		for echo_count in 3:
			runner.echo_count = echo_count
			runner.enter(room_id, 77, RoomCatalog.get_tier(room_id))
			var reward := 0
			for enemy: EnemyActor in spawner.get_children():
				reward += enemy.experience_reward
			var solo_reward := 0
			for spawn: Dictionary in RoomCatalog.get_waves(room_id)[0]["spawns"]:
				var sample := EnemyCatalog.instantiate(spawn["enemy_id"])
				solo_reward += sample.experience_reward * int(spawn.get("count", 1))
				sample.free()
			_expect(
				spawner.get_alive_enemy_count() == _wave_size(room_id, 0, echo_count)
				and reward == solo_reward,
				"%s with %d echoes: %d enemies worth %d XP" % [
					room_id, echo_count, spawner.get_alive_enemy_count(), reward,
				]
			)
	_free_main(main)


func _finish_combat_room(main: Node) -> void:
	var runner: RoomRunner = main.room_runner
	var spawner := main.get_node("Enemies") as EnemySpawner
	var guard := 0
	while runner.state != RoomRunner.STATE_CLEARED and guard < 8:
		for enemy: EnemyActor in spawner.get_children():
			if not enemy.is_queued_for_deletion():
				_kill(enemy)
		_answer_choices(main)
		paused = false
		runner.step()
		guard += 1


func _go_east(main: Node) -> void:
	main.player.position = RoomCatalog.get_exit(main.room_runner.room_id).get_center()
	main._on_room_exit_reached()


func _make_main(party_slots: int = 1, run_seed: int = -1) -> Node:
	var main := MainScene.instantiate()
	main.party_slots = party_slots
	main.run_seed_override = run_seed
	root.add_child(main)
	current_scene = main
	return main


func _free_main(main: Node) -> void:
	main.free()
	current_scene = null
	paused = false


func _kill(enemy: EnemyActor) -> void:
	enemy.spawn_grace = 0.0
	enemy.take_damage(100000.0)


func _answer_choices(main: Node) -> void:
	var guard := 0
	while not main._pending_choice_subjects().is_empty() and guard < 16:
		main._apply_pending_choice(0)
		guard += 1


func _live_transients() -> Array[Node]:
	return get_nodes_in_group(HeroActor.TRANSIENT_COMBAT_GROUP).filter(
		func(node: Node) -> bool: return not node.is_queued_for_deletion()
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
