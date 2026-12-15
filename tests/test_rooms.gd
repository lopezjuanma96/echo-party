extends SceneTree


const MainScene := preload("res://src/main/main.tscn")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_catalog()
	_test_wave_gating_and_door()
	_test_transition_with_two_echoes()
	_test_death_returns_to_first_room()
	_test_seed_determinism()
	_test_scenario_rooms()
	await _test_exit_signal_drives_one_transition()

	if _failures.is_empty():
		print("Room sequence tests passed (7 cases).")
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
			for spawn: Dictionary in wave["spawns"]:
				_expect(
					entry.distance_to(spawn["position"]) >= 320.0,
					"%s spawns at least 320 px from its entry: %s" % [room_id, spawn["position"]]
				)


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
	_expect(main.run_value.text == "Run 1 · Room 1/1", "the run line names the room: %s" % main.run_value.text)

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
	_expect(paused and main.choice_modal.visible, "the level-up modal pauses on the last kill")
	runner.step()
	_expect(
		runner.state == RoomRunner.STATE_CLEARED and runner.is_exit_open() and arena.exit_open,
		"the door opens when every wave is dead"
	)
	main._on_room_exit_reached()
	_expect(runner.room_id == &"gate_yard", "the door cannot be used while paused on a choice")
	paused = false
	main._on_room_exit_reached()
	_expect(runner.room_id == &"gate_yard", "nor with a choice still pending")
	_answer_choices(main)
	main._defeat_transition_pending = true
	main._on_room_exit_reached()
	_expect(runner.room_id == &"gate_yard", "nor during a defeat transition")
	main._defeat_transition_pending = false
	main._update_run_hud()
	_expect(
		main.run_value.text == "Run 1 · Room 1/1 · Exit east ▶",
		"the run line points at the open door: %s" % main.run_value.text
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

	var alive := spawner.get_alive_enemy_count()
	_expect(
		runner.room_id == &"open_arena" and runner.index == runner.sequence.size(),
		"the door leads to the open arena"
	)
	# A Skitter pack can overshoot the target, as renewal does.
	_expect(
		alive >= 7 and alive < 7 + EnemySpawner.SKITTER_PACK_SIZE and spawner.target_population == 7,
		"the arena fills to seven: %d" % alive
	)
	_expect(_live_transients().is_empty(), "no transient nodes survive")
	_expect(
		main.player.position == Vector2.ZERO
		and main.player.velocity == Vector2.ZERO
		and main.player.dodge_time_left == 0.0,
		"the hero stands at the entry with no dodge"
	)
	_expect(
		survivor.position == EchoActor.FOLLOW_ANCHOR_OFFSETS[1]
		and survivor.velocity == Vector2.ZERO
		and survivor.focused_target == null
		and not survivor.is_holding_position
		and not survivor.is_regrouping
		and main.party_commander.address == PartyCommander.ADDRESS_ALL,
		"the living echo arrives at its anchor with no orders"
	)
	_expect(main.echoes[0] == null, "a defeated echo stays absent")
	_expect(main.run_value.text == "Run 1 · Open arena", "the run line names the arena: %s" % main.run_value.text)
	main.player.position = RoomCatalog.EAST_EXIT.get_center()
	runner.step()
	_expect(not runner.is_exit_open(), "the arena has no exit")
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
	_expect(runner.room_id == &"open_arena", "setup: reach the arena")
	main._start_next_run()
	_expect(
		runner.room_id == &"gate_yard"
		and runner.index == 0
		and spawner.get_alive_enemy_count() == 2
		and spawner.target_population == 0
		and main.player.position == RoomCatalog.get_entry(&"gate_yard")
		and not runner.is_exit_open(),
		"death in the arena starts the next run in the Gate Yard"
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
		runner.room_id == &"gate_yard" and spawner.get_alive_enemy_count() == 2
		and is_instance_valid(main.echo),
		"starting the run enters the first room with the party"
	)
	_free_main(main)


func _test_seed_determinism() -> void:
	var first := _room_fingerprint(555)
	var second := _room_fingerprint(555)
	var other := _room_fingerprint(556)
	_expect(
		first["seeds"].size() == 4 and first == second,
		"the same run seed gives the same enemy positions and seeds"
	)
	_expect(first["seeds"] != other["seeds"], "another run seed gives other enemy seeds")


func _room_fingerprint(run_seed: int) -> Dictionary:
	var main := _make_main(1, run_seed)
	var spawner := main.get_node("Enemies") as EnemySpawner
	var positions: Array[Vector2] = []
	var seeds: Array[int] = []
	for wave in 2:
		for enemy: EnemyActor in spawner.get_children():
			if enemy.is_queued_for_deletion():
				continue
			positions.append(enemy.position)
			seeds.append(enemy.simulation_seed)
			_kill(enemy)
		main.room_runner.step()
	_free_main(main)
	return {"positions": positions, "seeds": seeds}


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
		main.room_runner.room_id == &"open_arena" and main.room_runner.index == 1,
		"standing in the open door moves to the next room exactly once"
	)
	_free_main(main)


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
	while main.choice_modal.visible and guard < 16:
		main._apply_pending_choice(0)
		guard += 1


func _live_transients() -> Array[Node]:
	return get_nodes_in_group(HeroActor.TRANSIENT_COMBAT_GROUP).filter(
		func(node: Node) -> bool: return not node.is_queued_for_deletion()
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
