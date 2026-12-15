extends SceneTree
## Deferred level-ups: XP raises the level at once, nothing opens by itself, and
## the choice panel opens from an indicator and a key. Echo extensions and the
## job choice go through the same queue.

const MainScene := preload("res://src/main/main.tscn")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	root.size = Vector2i(1280, 720)
	_test_policy()
	_test_indicator_text()
	_test_indicator_placement()
	_test_xp_opens_nothing_and_shows_the_indicator()
	_test_open_close_and_queue_order()
	_test_hotkey_and_cancel_keys()
	_test_echo_choices_share_the_queue()
	_test_job_choice_waits_and_a_death_keeps_what_was_chosen()
	_test_pending_survives_the_door_and_still_gates_the_trial()
	_test_require_clear_rule()
	_test_pause_menu_and_panel_do_not_overlap()
	_test_mcp_state_fields()
	_test_sheet_navigation()
	_test_sheet_pages()
	if _failures.is_empty():
		print("Deferred level-up tests passed (14 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _main(hero_level := 1, echo_jobs: Array[StringName] = [], echo_levels: Array[int] = []) -> Node:
	var main := MainScene.instantiate()
	main.party_slots = maxi(echo_jobs.size(), 1)
	root.add_child(main)
	current_scene = main
	if hero_level > 1 or not echo_jobs.is_empty():
		main.apply_scenario(&"vanguard", &"", hero_level, &"", echo_jobs, echo_levels)
	_clear_enemies(main)
	return main


func _clear_enemies(main: Node) -> void:
	(main.get_node("Enemies") as EnemySpawner).set_population(0)
	for enemy in get_nodes_in_group(&"enemies"):
		enemy.queue_free()


func _finish(main: Node) -> void:
	main.free()
	current_scene = null
	paused = false


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _pad(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.device = 2
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _test_policy() -> void:
	_expect(not LevelUpPolicy.REQUIRE_CLEAR_DEFAULT, "the only-between-fights rule is off by default")
	_expect(not LevelUpPolicy.can_open(0, false, 0), "nothing pending never opens")
	_expect(LevelUpPolicy.can_open(2, false, 9), "with the rule off, enemies do not matter")
	_expect(not LevelUpPolicy.can_open(2, true, 1), "with the rule on, one living enemy blocks it")
	_expect(LevelUpPolicy.can_open(2, true, 0), "with the rule on, an empty room allows it")


func _test_indicator_text() -> void:
	_expect(LevelUpIndicator.text_for(1, "[C / RB]", "") == "LEVEL UP · [C / RB]", "one level reads LEVEL UP with the key")
	_expect(LevelUpIndicator.text_for(3, "[C / RB]", "") == "LEVEL UP ×3 · [C / RB]", "several levels show the count")
	_expect(
		LevelUpIndicator.text_for(2, "[C]", "clear the room first") == "LEVEL UP ×2 · clear the room first",
		"a blocked panel says why instead of the key"
	)


func _test_indicator_placement() -> void:
	var main := _main()
	main.debug_grant_experience(100)
	var cue: LevelUpIndicator = main.level_up_indicator
	var center := cue.get_rect().get_center()
	_expect(not cue.has_echo and not cue.locked, "a hero point has no echo marker or lock")
	cue.place(640.0, center, Rect2(930, 550, 230, 100))
	_expect(
		cue.get_rect().end.y <= 632 and cue.get_rect().end.x < center.x
		and Rect2(Vector2.ZERO, root.size).encloses(cue.get_rect()),
		"the cue clears a tall notice, the hero's feet and a callout on the right"
	)
	cue.place(INF, Vector2.ZERO, Rect2())
	_expect(cue.get_rect().get_center() == center, "the indicator returns to bottom centre")
	cue.modulate.a = 0.24
	cue._process(0.5)
	_expect(is_equal_approx(cue.modulate.a, 0.24), "the pulse preserves the HUD fade")
	_finish(main)


func _test_xp_opens_nothing_and_shows_the_indicator() -> void:
	var main := _main()
	main.debug_grant_experience(200)
	_expect(main.progression.level == 3, "XP still raises the level at once")
	_expect(
		not paused and not main.choice_modal.visible and not main.resolution_screen.visible,
		"two levels gained open nothing and do not pause"
	)
	_expect(main._pending_choice_count() == 2, "both levels are queued")
	_expect(
		main.level_up_indicator.visible and main.level_up_indicator.accessibility_name == "LEVEL UP ×2 · [C / RB]",
		"the indicator shows the count and both keys: %s" % main.level_up_indicator.accessibility_name
	)
	_expect(
		main.player.attack_damage == float(HeroProgression.BASE_ATTACK_DAMAGE)
		and main.player.max_health == float(HeroProgression.BASE_MAX_HEALTH),
		"stats wait for the choice, as before"
	)
	main._on_enemy_defeated(50)
	_expect(not paused and not main.choice_modal.visible, "an ordinary kill never opens the panel either")
	_finish(main)


func _test_open_close_and_queue_order() -> void:
	var main := _main()
	main.debug_grant_experience(200)
	_expect(main.can_open_level_up() and main.open_level_up(), "the panel opens on request")
	_expect(
		paused and main.choice_modal.visible and main.choice_modal.title.text == "LEVEL 2 — CHOOSE AN ATTRIBUTE"
		and not main.level_up_indicator.visible,
		"it shows the first pending level, pauses, and hides the indicator"
	)
	main.close_level_up()
	_expect(
		not paused and not main.choice_modal.visible and main._pending_choice_count() == 2
		and main.level_up_indicator.visible,
		"closing keeps both choices pending and brings the indicator back"
	)
	main.toggle_level_up()
	_expect(paused and main.choice_modal.visible, "toggle opens it again")
	main._apply_pending_choice(1)
	_expect(
		main.choice_modal.visible and main.choice_modal.title.text == "LEVEL 3 — CHOOSE A JOB"
		and main.choice_modal.active.advancing and paused,
		"an answer shows the next level, and level 3 is the job"
	)
	var sheet: CharacterSheet = main.choice_modal.active
	for i in sheet.buttons.size():
		var rect := sheet.buttons[i].get_rect()
		_expect(Rect2(Vector2.ZERO, sheet.size).encloses(rect), "the job stays inside its column")
		if i > 0:
			_expect(not rect.intersects(sheet.buttons[i - 1].get_rect()), "Trial annotations fit each job")
	main._apply_pending_choice(2)
	_expect(
		not paused and not main.choice_modal.visible and main._pending_choice_count() == 0
		and not main.level_up_indicator.visible and main.progression.get_job_id() == HeroProgression.JOB_MENDER,
		"answering the last one closes the panel and resumes play"
	)
	_expect(not main.open_level_up(), "nothing pending cannot open")
	# Choices made with the panel closed (the matrices do this) leave it closed.
	main.debug_grant_experience(HeroProgression.xp_to_next(3))
	main._apply_pending_choice(0)
	_expect(not paused and not main.choice_modal.visible and main._pending_choice_count() == 0, "answering without the panel does not open it")
	_finish(main)


func _test_hotkey_and_cancel_keys() -> void:
	var main := _main()
	main.debug_grant_experience(100)
	_key(KEY_C)
	_expect(paused and main.choice_modal.visible, "C opens the panel")
	_key(KEY_C)
	_expect(not paused and not main.choice_modal.visible and main._pending_choice_count() == 1, "C closes it again with nothing chosen")
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	_expect(paused and main.choice_modal.visible, "the right shoulder button opens it")
	_key(KEY_ESCAPE)
	_expect(not paused and not main.choice_modal.visible and not main.pause_menu.visible, "Esc closes it without pausing")
	_key(KEY_C)
	_pad(JOY_BUTTON_B)
	_expect(not paused and not main.choice_modal.visible, "controller B closes it")
	_key(KEY_ESCAPE)
	_expect(paused and main.pause_menu.visible, "with the panel shut, Esc is the pause menu again")
	_key(KEY_C)
	_expect(not main.choice_modal.visible, "C does nothing behind the pause menu")
	main.pause_menu.hide()
	paused = false
	for action: StringName in InputMap.get_actions():
		if action == &"level_up":
			continue
		for event in InputMap.action_get_events(action):
			var key := event as InputEventKey
			_expect(
				key == null or key.physical_keycode != KEY_C,
				"no other action uses C (%s)" % action
			)
	_finish(main)


func _test_echo_choices_share_the_queue() -> void:
	var main := _main(4, [&"mender", &"arcanist"] as Array[StringName], [4, 4] as Array[int])
	main.debug_grant_experience(100)
	_expect(not paused and not main.choice_modal.visible, "echo extension levels do not open anything either")
	_expect(main._pending_choice_count() == 3, "the hero and both echoes are counted: %d" % main._pending_choice_count())
	_expect(
		main.level_up_indicator.has_echo and main.level_up_indicator.count == 3
		and main.level_up_indicator.accessibility_name == "LEVEL UP ×3 · [C / RB] · Echo choice pending",
		"the indicator counts the echoes' levels too"
	)
	var titles: Array[String] = []
	main.open_level_up()
	var guard := 0
	while main.choice_modal.visible and guard < 8:
		titles.append(main.choice_modal.title.text)
		main._apply_pending_choice(0)
		guard += 1
	_expect(
		titles == [
			"LEVEL 5 — CHOOSE AN ATTRIBUTE",
			"ECHO 1 · Hero 1 (Mender) · LEVEL 5 — CHOOSE AN ATTRIBUTE",
			"ECHO 2 · Hero 2 (Arcanist) · LEVEL 5 — CHOOSE AN ATTRIBUTE",
		],
		"one panel drains the hero, then each echo in slot order: %s" % [titles]
	)
	# An echo that falls drops its pending levels from the count.
	main.debug_grant_experience(HeroProgression.xp_to_next(5))
	_expect(main._pending_choice_count() == 3, "a second round queues three more")
	main.echoes[0].invulnerability_time_left = 0.0
	main.echoes[0].take_damage(100000.0)
	_expect(main._pending_choice_count() == 2, "a defeated echo's pending level leaves the queue")
	_finish(main)


func _test_job_choice_waits_and_a_death_keeps_what_was_chosen() -> void:
	var main := _main(1)
	main.debug_grant_experience(200)
	main._apply_pending_choice(0)
	# Level 3's job is left unchosen: the hero dies with it pending.
	_expect(main._pending_choice_count() == 1, "the level-3 job is still waiting")
	main._on_player_defeated()
	main._start_next_run()
	_expect(
		main.roster.candidate == null and main.run_number == 2 and main._pending_choice_count() == 0,
		"a hero who dies with the job unchosen is not a candidate and the queue is cleared"
	)
	main.resolve_default()
	_finish(main)


func _test_pending_survives_the_door_and_still_gates_the_trial() -> void:
	var main := _main(1)
	main.start_room_id = &""
	main.apply_scenario(&"", &"", 1, &"", [] as Array[StringName], [] as Array[int], [] as Array[int], &"gate_yard")
	main.debug_grant_experience(200)
	main.room_runner.debug_clear_room()
	main.room_runner.step()
	main.player.position = RoomCatalog.get_exit(&"gate_yard").get_center()
	main._on_room_exit_reached()
	_expect(main.room_runner.index == 1, "the hero can leave a room with level-ups still pending")
	_expect(main._pending_choice_count() == 2, "and they come along to the next room")
	var director: EncounterDirector = main.encounter_director
	_expect(
		not director.can_trigger(5, true) and director.can_trigger(5, false),
		"a Trial still waits for every choice at level 5"
	)
	_finish(main)


func _test_require_clear_rule() -> void:
	var main := _main()
	main.debug_grant_experience(100)
	main.level_up_requires_clear = true
	var spawner := main.get_node("Enemies") as EnemySpawner
	spawner.set_population(0)
	var enemy := (load("res://src/enemy/enemy.tscn") as PackedScene).instantiate() as EnemyActor
	enemy.position = Vector2(400.0, 0.0)
	spawner.add_child(enemy)
	_expect(not main.can_open_level_up() and not main.open_level_up() and not paused, "a living enemy blocks the panel with the rule on")
	main._update_level_up_indicator()
	_expect(
		main.level_up_indicator.visible and main.level_up_indicator.locked
		and main.level_up_indicator.accessibility_name == "LEVEL UP · clear the room first",
		"the indicator says why: %s" % main.level_up_indicator.accessibility_name
	)
	_key(KEY_C)
	_expect(not paused and not main.choice_modal.visible, "the key does nothing while an enemy lives")
	enemy.queue_free()
	_expect(main.can_open_level_up() and main.open_level_up() and paused, "an empty room lets it open")
	main.level_up_requires_clear = false
	main.close_level_up()
	var other := (load("res://src/enemy/enemy.tscn") as PackedScene).instantiate() as EnemyActor
	other.position = Vector2(400.0, 0.0)
	spawner.add_child(other)
	_expect(main.open_level_up(), "with the rule off an enemy does not matter")
	other.queue_free()
	_finish(main)


func _test_pause_menu_and_panel_do_not_overlap() -> void:
	var main := _main()
	main.debug_grant_experience(100)
	main._pause_run()
	_expect(main.pause_menu.visible and not main.open_level_up(), "the panel cannot open behind the pause menu")
	main.pause_menu.hide()
	paused = false
	main.open_level_up()
	main._pause_run()
	_expect(not main.pause_menu.visible, "the pause menu cannot open behind the panel")
	_finish(main)


func _test_mcp_state_fields() -> void:
	var main := _main()
	var idle: Dictionary = main._mcp_state()
	_expect(
		idle["level_up_pending"] == 0 and not idle["level_up_openable"]
		and not idle["level_up_indicator_visible"] and not idle["level_up_requires_clear"],
		"the state reports an empty queue"
	)
	main.debug_grant_experience(100)
	var state: Dictionary = main._mcp_state()
	_expect(
		state["level_up_pending"] == 1 and state["level_up_openable"]
		and state["level_up_indicator_visible"] and state["level_up_indicator_text"] == "LEVEL UP · [C / RB]"
		and not state["choice_modal_visible"],
		"and then one waiting level with its indicator text"
	)
	_finish(main)


func _test_sheet_navigation() -> void:
	for count in 3:
		var jobs: Array[StringName] = []
		jobs.resize(count)
		jobs.fill(&"mender")
		var main := _main(4, jobs)
		main.debug_grant_experience(100)
		_key(KEY_C)
		var panel: CharacterSheets = main.choice_modal
		_expect(panel.sheets.size() == count + 1 and not panel.pages.visible, "small parties fit on one page")
		_expect(panel.active.slot == -1 and panel.active.buttons[0].has_focus(), "player receives initial focus")
		if count > 0:
			var old: HeroRecord = main.roster.party[0]
			_pad(JOY_BUTTON_DPAD_RIGHT)
			_pad(JOY_BUTTON_DPAD_DOWN)
			_expect(panel.active.slot == 0 and panel.active.buttons[1].has_focus(), "D-pad focuses Echo 1 Vitality")
			_pad(JOY_BUTTON_A)
			_expect(
				main.roster.party[0] != old and main.echo.max_health == 120
				and main.progression.has_pending_choice() and panel.sheets[1].buttons[0].disabled,
				"pad extends the selected echo first and disables the spent sheet"
			)
			_key(KEY_RIGHT)
			_key(KEY_1)
			_expect(panel.active.slot == 0 and main.progression.has_pending_choice(), "read-only sheets ignore shortcuts")
			_key(KEY_LEFT)
		_key(KEY_DOWN)
		_key(KEY_ENTER)
		_expect(main.player.max_health == 120 and not main.progression.has_pending_choice(), "Enter takes the focused option")
		if count == 2:
			_expect(panel.active.slot == 1 and panel.sheets[0].buttons[0].disabled, "focus moves to the remaining echo")
			_key(KEY_1)
		_expect(not paused and not panel.visible, "last choice resumes play")
		_finish(main)


func _test_sheet_pages() -> void:
	var fixture := preload("res://tests/scenarios/character_sheets.tscn").instantiate()
	root.add_child(fixture)
	var main := fixture.get_node("Main")
	var panel: CharacterSheets = main.choice_modal
	var hero_x := panel.sheets[0].position.x
	_expect(
		panel.pages.visible and panel.sheets.size() == 5 and panel.sheets[1].slot == 1
		and panel.sheets[2].slot == 3 and not panel.sheets[3].visible,
		"pending echoes 2 and 4 lead page one in slot order"
	)
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	_expect(
		panel.page == 1 and panel.active.slot == 0 and panel.sheets[4].slot == 2
		and not panel.sheets[1].visible and panel.sheets[4].visible
		and panel.sheets[0].visible and panel.sheets[0].position.x == hero_x,
		"LB pages echoes without moving the hero"
	)
	_pad(JOY_BUTTON_A)
	_expect(main._pending_choice_count() == 4, "a replaying echo cannot spend a point")
	_key(KEY_PAGEUP)
	_pad(JOY_BUTTON_DPAD_RIGHT)
	_key(KEY_2)
	_expect(
		panel.active.slot == 3 and panel.active.level == 5 and main.echoes[3].max_health == 120
		and main._pending_choice_count() == 3, "a numbered choice extends the correct record in level order"
	)
	panel.chosen.emit(0, 3, 4)
	_expect(main._pending_choice_count() == 3, "a stale request cannot spend the next level")
	_pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(panel.page == 1, "D-pad crosses the page boundary")
	panel.get_node("Pages/Previous").pressed.emit()
	_expect(panel.page == 0, "previous arrow returns to the first two echoes")
	var button := panel.sheets[1].buttons[0]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = button.get_global_rect().get_center()
	click.pressed = true
	root.push_input(click)
	click.pressed = false
	root.push_input(click)
	_expect(main.echoes[1].get_record_level() == 5, "a click reaches the correct plus button")
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	_expect(not paused and not panel.visible and main._pending_choice_count() == 2, "RB closes even with pages")
	_finish(fixture)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
