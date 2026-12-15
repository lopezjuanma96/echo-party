extends SceneTree
## The open arena grows with time so a party at the level cap can still lose.

const MainScene := preload("res://src/main/main.tscn")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_pure_ramp()
	_test_main_grows_the_live_arena()
	_test_fixtures_trial_and_defeat_are_left_alone()
	if _failures.is_empty():
		print("Arena pressure tests passed (3 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _arena_main(population := -1) -> Node:
	var main := MainScene.instantiate()
	root.add_child(main)
	current_scene = main
	main.apply_scenario(&"vanguard", &"", 5, &"")
	if population >= 0:
		(main.get_node("Enemies") as EnemySpawner).set_population(population)
	return main


func _finish(main: Node) -> void:
	main.free()
	current_scene = null
	paused = false


func _test_pure_ramp() -> void:
	_expect(ArenaPressure.extra_enemies(7, 0.0) == 0 and ArenaPressure.extra_enemies(7, 29.9) == 0, "nothing is added before the first step")
	_expect(ArenaPressure.extra_enemies(7, 30.0) == 1 and ArenaPressure.extra_enemies(7, 95.0) == 3, "one more enemy per step")
	_expect(
		ArenaPressure.extra_enemies(7, 100000.0) == ArenaPressure.MAX_POPULATION - 7,
		"the crowd stops at the cap"
	)
	_expect(ArenaPressure.extra_enemies(20, 600.0) == 0, "a population already past the cap gets nothing")
	_expect(ArenaPressure.extra_enemies(0, 600.0) == 0, "an empty arena stays empty")
	_expect(ArenaPressure.extra_enemies(7, -5.0) == 0, "negative time adds nothing")


func _test_main_grows_the_live_arena() -> void:
	var main := _arena_main()
	var spawner := main.get_node("Enemies") as EnemySpawner
	_expect(spawner.target_population == 7, "the arena starts at seven")
	main._update_arena_pressure(29.0)
	_expect(spawner.target_population == 7, "29 s adds nobody")
	main._update_arena_pressure(2.0)
	_expect(spawner.target_population == 8 and main._mcp_state()["arena_extra_enemies"] == 1, "31 s adds one")
	main._update_arena_pressure(60.0)
	_expect(spawner.target_population == 10, "and the crowd keeps growing with time")
	main._update_arena_pressure(100000.0)
	_expect(spawner.target_population == ArenaPressure.MAX_POPULATION, "up to the cap, never past it")
	main._enter_first_room(RoomCatalog.ARENA_ROOM_ID)
	_expect(
		spawner.target_population == 7 and main._arena_seconds == 0.0 and main._arena_extra == 0,
		"entering the arena again starts the clock and the crowd over"
	)
	_finish(main)


func _test_fixtures_trial_and_defeat_are_left_alone() -> void:
	var empty := _arena_main(0)
	empty._update_arena_pressure(1000.0)
	_expect(
		(empty.get_node("Enemies") as EnemySpawner).target_population == 0,
		"a fixture that emptied the arena stays empty"
	)
	_finish(empty)
	var trial := _arena_main()
	trial.encounter_director.state = EncounterDirector.STATE_ACTIVE
	trial._update_arena_pressure(1000.0)
	_expect((trial.get_node("Enemies") as EnemySpawner).target_population == 7, "an active encounter holds the clock")
	trial.encounter_director.state = EncounterDirector.STATE_IDLE
	trial._defeat_transition_pending = true
	trial._update_arena_pressure(1000.0)
	_expect((trial.get_node("Enemies") as EnemySpawner).target_population == 7, "so does a defeat transition")
	_finish(trial)
	var room := MainScene.instantiate()
	root.add_child(room)
	current_scene = room
	room._update_arena_pressure(1000.0)
	_expect(
		(room.get_node("Enemies") as EnemySpawner).target_population == 0 and room._arena_extra == 0,
		"a combat room never grows"
	)
	_finish(room)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
