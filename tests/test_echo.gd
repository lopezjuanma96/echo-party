extends SceneTree


const Builds := preload("res://tests/support/builds.gd")
const EchoScene := preload("res://src/echo/echo.tscn")
const EnemyScene := preload("res://src/enemy/enemy.tscn")
const MainScene := preload("res://src/main/main.tscn")
const PlayerScript := preload("res://src/player/player.gd")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_hero_record_round_trip_and_independence()
	_test_hero_record_rejection()
	_test_echo_replays_history_by_level()
	_test_multi_level_replay_and_incomplete_history()
	_test_deterministic_target_and_weapon_selection()
	_test_echo_commands()
	_test_new_run_reset()
	_test_run_transition_clears_stale_choice()
	_test_third_job_choice()
	await _test_hud_panels_do_not_overlap()

	if _failures.is_empty():
		print("Hero record, echo, and run reset tests passed (10 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
	return


func _test_hero_record_round_trip_and_independence() -> void:
	var progression := _arcanist_progression()
	var record := HeroRecord.capture("hero-7", "Hero 7", progression)
	var original := record.to_dict()
	var parsed: Variant = JSON.parse_string(JSON.stringify(original))
	var replayed := HeroRecord.from_dict(parsed)
	_expect(replayed != null and replayed.to_dict() == original, "HeroRecord JSON round-trip is lossless")
	progression.grant_experience(HeroProgression.xp_to_next(Builds.JOB_LEVEL))
	progression.apply_attribute_choice(Builds.JOB_LEVEL + 1, HeroProgression.ATTRIBUTE_MIGHT)
	_expect(record.to_dict() == original, "HeroRecord is independent from later progression mutation")


func _test_hero_record_rejection() -> void:
	_expect(HeroRecord.from_dict({}) == null, "HeroRecord rejects missing fields")
	_expect(
		HeroRecord.from_dict({
			"runtime_id": "hero-1",
			"display_name": "Hero 1",
			"progression": {"level": 2, "experience": 0, "choices": [], "skills": []},
			"equipment": HeroEquipment.new().to_dict(),
		}) == null,
		"HeroRecord rejects progression that cannot be replayed"
	)
	_expect(
		HeroRecord.from_dict({
			"runtime_id": "hero-1",
			"display_name": "Hero 1",
			"progression": HeroProgression.new().to_dict(),
			"equipment": HeroEquipment.new().to_dict(),
			"extra": true,
		}) == null,
		"HeroRecord rejects unknown fields"
	)


func _test_echo_replays_history_by_level() -> void:
	var active := Node2D.new()
	root.add_child(active)
	var progression := _arcanist_progression()
	var record := HeroRecord.capture("hero-2", "Hero 2", progression)
	var echo := EchoScene.instantiate() as EchoActor
	root.add_child(echo)
	_expect(echo.configure(record, active), "echo accepts a valid HeroRecord")
	_expect(
		echo.progression.level == 1
		and echo.job_id == HeroProgression.JOB_NOVICE
		and echo.get_weapon_loadout() == [&"knife"]
		and echo.max_health == HeroProgression.BASE_MAX_HEALTH,
		"echo restarts as a level-1 Novice"
	)
	echo.grant_shared_experience(HeroProgression.xp_to_next(1))
	_expect(
		echo.progression.level == 2
		and echo.job_id == HeroProgression.JOB_NOVICE
		and echo.max_health == float(HeroProgression.BASE_MAX_HEALTH + HeroProgression.VITALITY_HEALTH_BONUS),
		"echo replays its recorded level-2 Vitality choice"
	)
	echo.grant_shared_experience(HeroProgression.xp_to_reach(Builds.JOB_LEVEL) - HeroProgression.xp_to_reach(2))
	_expect(
		echo.progression.level == Builds.JOB_LEVEL
		and echo.job_id == HeroProgression.JOB_ARCANIST
		and echo.get_weapon_loadout() == [&"wand", &"staff"],
		"echo replays its recorded level-5 job choice"
	)
	_expect(
		echo.grant_shared_experience(HeroProgression.xp_to_next(Builds.JOB_LEVEL)) == 1
		and echo.progression.level == Builds.JOB_LEVEL + 1
		and echo.progression.experience == HeroProgression.xp_to_reach(Builds.JOB_LEVEL + 1)
		and echo.get_pending_extension_levels() == [Builds.JOB_LEVEL + 1]
		and echo.get_record_level() == Builds.JOB_LEVEL,
		"XP past the recorded level is kept and leaves an extension choice pending"
	)
	echo.free()
	active.free()


func _test_multi_level_replay_and_incomplete_history() -> void:
	var active := Node2D.new()
	root.add_child(active)
	var progression := Builds.at_level(Builds.JOB_LEVEL, HeroProgression.JOB_VANGUARD)
	var past := HeroProgression.xp_to_reach(Builds.JOB_LEVEL) + 50
	progression.grant_experience(past - progression.experience)
	var echo := EchoScene.instantiate() as EchoActor
	root.add_child(echo)
	echo.configure(HeroRecord.capture("hero-4", "Hero 4", progression), active)
	_expect(
		echo.grant_shared_experience(past) == Builds.JOB_LEVEL - 1
		and echo.progression.experience == past
		and echo.attack_damage == progression.get_stats().might_power
		and echo.job_id == HeroProgression.JOB_VANGUARD
		and echo.get_weapon_loadout() == [&"sword", &"lance"],
		"one large grant replays Might and Vanguard and stops at the recorded level"
	)
	var incomplete_progression := HeroProgression.new()
	incomplete_progression.grant_experience(HeroProgression.xp_to_next(1))
	var incomplete_echo := EchoScene.instantiate() as EchoActor
	root.add_child(incomplete_echo)
	incomplete_echo.configure(
		HeroRecord.capture("hero-5", "Hero 5", incomplete_progression),
		active
	)
	_expect(
		incomplete_echo.get_replay_level_limit() == 1
		and incomplete_echo.grant_shared_experience(HeroProgression.xp_to_next(1)) == 1
		and incomplete_echo.progression.level == 2
		and incomplete_echo.get_pending_extension_levels() == [2],
		"incomplete history replays nothing and leaves its unresolved level to the player"
	)
	echo.free()
	incomplete_echo.free()
	active.free()


func _test_deterministic_target_and_weapon_selection() -> void:
	var active := Node2D.new()
	root.add_child(active)
	var echo := EchoScene.instantiate() as EchoActor
	root.add_child(echo)
	echo.configure(HeroRecord.capture("hero-3", "Hero 3", _arcanist_progression()), active)
	echo.grant_shared_experience(HeroProgression.xp_to_reach(Builds.JOB_LEVEL))
	var later := EnemyScene.instantiate()
	later.name = "EnemyA"
	later.stable_spawn_order = 9
	later.position = Vector2(100.0, 0.0)
	root.add_child(later)
	var earlier := EnemyScene.instantiate()
	earlier.name = "EnemyZ"
	earlier.stable_spawn_order = 4
	earlier.position = Vector2(-100.0, 0.0)
	root.add_child(earlier)
	var candidates: Array[Node] = [later, earlier]
	_expect(echo.choose_target(candidates) == earlier, "equal-distance targets use stable spawn order")
	_expect(echo.choose_weapon_for_distance(300.0) == &"wand", "echo chooses shortest ranged weapon that reaches")
	_expect(echo.choose_weapon_for_distance(600.0) == &"staff", "echo chooses long-range weapon when needed")
	var mender_progression := Builds.at_level(Builds.JOB_LEVEL, HeroProgression.JOB_MENDER)
	var mender_echo := EchoScene.instantiate() as EchoActor
	root.add_child(mender_echo)
	mender_echo.configure(HeroRecord.capture("hero-mender", "Hero Mender", mender_progression), active)
	mender_echo.grant_shared_experience(HeroProgression.xp_to_reach(Builds.JOB_LEVEL))
	_expect(mender_echo.choose_weapon_for_distance(70.0) == &"mace", "Mender echo uses Mace in melee range")
	_expect(mender_echo.choose_weapon_for_distance(100.0) == &"sling", "Mender echo uses Sling beyond melee range")
	mender_echo.free()
	echo.free()
	later.free()
	earlier.free()
	active.free()


func _test_echo_commands() -> void:
	var active := Node2D.new()
	root.add_child(active)
	var echo := EchoScene.instantiate() as EchoActor
	root.add_child(echo)
	echo.configure(HeroRecord.capture("hero-6", "Hero 6", _arcanist_progression()), active)
	echo.grant_shared_experience(HeroProgression.xp_to_reach(Builds.JOB_LEVEL))
	var nearest := EnemyScene.instantiate()
	nearest.stable_spawn_order = 1
	nearest.position = Vector2(-100.0, 0.0)
	root.add_child(nearest)
	var focused := EnemyScene.instantiate()
	focused.stable_spawn_order = 2
	focused.position = Vector2(300.0, 0.0)
	root.add_child(focused)
	var candidates: Array[Node] = [nearest, focused]
	_expect(echo.command_focus(focused), "focus command accepts a live enemy inside the leash")
	_expect(
		echo.choose_target(candidates) == focused
		and echo.get_command_status() == &"focus",
		"focused target overrides nearest-target selection"
	)
	_expect(echo.toggle_hold_position() and echo.is_holding_position, "hold stance can be enabled")
	echo.attack_cooldowns[&"wand"] = 1.0
	echo.attack_cooldowns[&"staff"] = 1.0
	echo.current_target = focused
	echo._fight_target()
	_expect(
		echo.velocity == Vector2.ZERO and echo.current_intent in [&"hold", &"attack"],
		"hold stance attacks without approach or retreat movement"
	)
	echo.command_regroup()
	_expect(
		echo.focused_target == null
		and echo.is_holding_position
		and echo.is_regrouping
		and echo.get_command_status() == &"regroup",
		"regroup clears focus but keeps the hold strategy"
	)
	echo.position = Vector2(300.0, 0.0)
	echo._physics_process(0.0)
	_expect(
		echo.current_intent == &"regroup" and echo.velocity.x < 0.0,
		"regroup moves toward the active hero instead of fighting"
	)
	echo.position = Vector2(10.0, 0.0)
	echo._physics_process(0.0)
	_expect(
		not echo.is_regrouping
		and echo.is_holding_position
		and echo.hold_point.is_equal_approx(echo.global_position),
		"regroup completes after reaching the active hero and the hold post moves there"
	)
	echo.position = Vector2(300.0, 0.0)
	nearest.position = Vector2(2000.0, 0.0)
	focused.position = Vector2(2000.0, 0.0)
	echo._physics_process(0.0)
	_expect(
		echo.velocity == Vector2.ZERO and echo.current_intent == &"hold",
		"hold stance stays in place when no target is available"
	)
	echo.free()
	nearest.free()
	focused.free()
	active.free()


func _test_new_run_reset() -> void:
	var player = PlayerScript.new()
	player.max_health = 160.0
	player.health = 12.0
	player.attack_damage = 55.0
	player.apply_job_loadout(HeroProgression.JOB_VANGUARD)
	player.attack_cooldowns[&"sword"] = 2.0
	player.apply_job_loadout(HeroProgression.JOB_MENDER)
	player.spell_cooldowns[&"mend"] = 3.0
	player.dodge_time_left = 0.1
	player.dodge_cooldown_left = 0.4
	player.suppress_combat_input = true
	player.reset_for_new_run(Vector2(12.0, 8.0))
	_expect(player.position == Vector2(12.0, 8.0), "new run moves active hero to spawn")
	_expect(
		player.max_health == 100.0 and player.health == 100.0 and player.attack_damage == 25.0,
		"new run restores level-1 Novice stats and full health"
	)
	_expect(
		player.get_weapon_loadout() == [&"knife"]
		and player.get_selected_weapon_id() == &"knife"
		and float(player.attack_cooldowns[&"knife"]) == 0.0
		and player.get_spell_slots() == [&"", &"", &"", &""]
		and player.spell_cooldowns.is_empty(),
		"new run restores Knife and clears attack and spell cooldowns"
	)
	_expect(
		player.dodge_time_left == 0.0
		and player.dodge_cooldown_left == 0.0
		and not player.suppress_combat_input,
		"new run clears dodge and input state"
	)
	player.free()


func _test_run_transition_clears_stale_choice() -> void:
	var main := MainScene.instantiate()
	root.add_child(main)
	main.progression = _arcanist_progression()
	main._defeat_transition_pending = true
	main.choice_modal.show()
	paused = true
	main._on_enemy_defeated(50)
	_expect(main.progression.experience == HeroProgression.xp_to_reach(Builds.JOB_LEVEL), "old-run rewards are ignored during defeat transition")
	main._start_next_run()
	_expect(
		paused and not main.choice_modal.visible and main.resolution_screen.visible,
		"a job-holding death opens the paused roster screen and clears the stale choice modal"
	)
	_expect(main.resolve_default(), "the default placement resolves the open screen")
	_expect(not paused and not main.choice_modal.visible, "starting the run clears stale modal pause state")
	_expect(
		main.run_number == 2
		and main.progression.level == 1
		and main.progression.experience == 0,
		"defeat transition starts a fresh numbered run"
	)
	_expect(
		main.latest_echo_record != null
		and main.latest_echo_record.replay_progression().experience == HeroProgression.xp_to_reach(Builds.JOB_LEVEL)
		and is_instance_valid(main.echo),
		"defeat transition records the old build and spawns its echo"
	)
	_expect(
		main.echo.progression.level == 1
		and main.echo.job_id == HeroProgression.JOB_NOVICE,
		"new echo starts its recorded history from level 1"
	)
	var focus_target := main.get_node("Enemies").get_child(0) as Node2D
	focus_target.position = main.player.position + Vector2(320.0, 0.0)
	_expect(
		main.command_echo_focus_at(focus_target.global_position) == 1
		and main.echo.focused_target == focus_target,
		"mouse-world focus command selects the intended arena enemy"
	)
	main._process(0.0)
	_expect(
		main.focus_marker.get("target") == focus_target
		and main.echo_command_value.text.begins_with("Command: Focus"),
		"focus command updates its target marker and HUD status"
	)
	main.echo.command_regroup()
	main._update_run_hud()
	_expect(
		main.echo_command_value.text.begins_with("Command: Regroup"),
		"regroup command is visible in the HUD"
	)
	main._defeat_transition_pending = false
	main.debug_grant_experience(20)
	main.debug_grant_experience(20)
	_expect(
		main.progression.level == 2
		and main.echo.progression.level == 2
		and main.echo.max_health == 120.0,
		"active hero and echo gain shared XP while echo replays its choice"
	)
	main._apply_pending_choice(0)
	main._on_echo_defeated()
	main._on_enemy_defeated(50)
	_expect(main.echo_value.text == "Echo 1: Defeated", "echo defeat status persists for the run")
	main.free()
	paused = false


func _test_third_job_choice() -> void:
	var main := MainScene.instantiate()
	root.add_child(main)
	main.progression = Builds.awaiting_job()
	main.open_level_up()
	_expect(
		main.choice_modal.active.advancing and main.choice_modal.active.buttons.size() == 3,
		"advancement shows all three job buttons"
	)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_3
	key.pressed = true
	root.push_input(key)
	key.pressed = false
	root.push_input(key)
	_expect(
		main.progression.get_job_id() == HeroProgression.JOB_MENDER
		and main.player.get_weapon_loadout() == [&"mace", &"sling"]
		and main.player.get_spell_slots()[0] == &"mend",
		"third choice applies the Mender job and Mend"
	)
	main.free()
	paused = false


func _test_hud_panels_do_not_overlap() -> void:
	root.size = Vector2i(1280, 720)
	var main := MainScene.instantiate()
	root.add_child(main)
	main.hud.toggle_detail()
	current_scene = main
	main.apply_scenario(&"mender", &"mender", 5, &"")
	await process_frame
	await process_frame
	var run_status := main.get_node("HUD/RunStatus") as Control
	var weapon := main.get_node("HUD/Weapon") as Control
	var health := main.get_node("HUD/Health") as Control
	var panels: Array[Control] = [run_status, weapon, health]
	var viewport := Rect2(Vector2.ZERO, root.size)
	_expect(not main.has_node("HUD/Instructions"), "the controls list stays out of combat")
	_expect(
		health.get_rect().end.y + 12.0 <= run_status.get_rect().position.y
		and health.get_global_rect().encloses(main.experience_value.get_global_rect()),
		"health and progression fit in the same panel above the run line"
	)
	for panel in panels:
		_expect(
			viewport.encloses(panel.get_rect())
			and panel.size.y >= panel.get_combined_minimum_size().y
			and panel.size.x >= panel.get_combined_minimum_size().x,
			"%s fits its content inside the viewport" % panel.name
		)
		for other in panels:
			if panel != other:
				_expect(not panel.get_rect().intersects(other.get_rect()), "%s clears %s" % [panel.name, other.name])
	var trial := main.get_node("HUD/Trial") as Control
	var banner := main.get_node("HUD/TrialBanner") as Control
	var report := main.get_node("HUD/TrialReport") as Control
	main.encounter_director.state = EncounterDirector.STATE_WARNING
	main.encounter_director.state_time_left = 3.0
	main._update_trial_hud()
	main._on_trial_report_ready({
		"display_name": "Bell Court",
		"outcome": "failed",
		"time": 31.0,
		"casts_landed": 3,
		"casts_broken": 1,
		"damage_taken": {
			"brute": {"hero": 80.0, "echo": 40.0},
			"hexcaller": {"hero": 45.0, "echo": 45.0},
			"skitter": {"hero": 60.0, "echo": 30.0},
			"slinger": {"hero": 15.0, "echo": 15.0},
		},
		"healing_done": 0.0,
		"had_echo": true,
		"echo_survived": false,
		"uncovered": ["interrupt", "area", "sustain"],
	})
	await process_frame
	await process_frame
	_expect(
		trial.visible
		and trial.get_rect().position.y >= 0.0
		and trial.get_rect().size.y >= trial.get_combined_minimum_size().y
		and trial.get_rect().end.y + 12.0 <= banner.get_rect().position.y,
		"Trial panel is visible, fits its content, and sits above the warning banner"
	)
	var trial_clear := true
	var report_clear := true
	for other in panels:
		trial_clear = trial_clear and not trial.get_rect().grow(8.0).intersects(other.get_rect())
		report_clear = report_clear and not report.get_rect().grow(8.0).intersects(other.get_rect())
	_expect(trial_clear, "Trial panel keeps 8 px clear of every existing panel")
	_expect(
		banner.visible
		and banner.get_rect().end.y <= root.size.y
		and not banner.get_rect().grow(8.0).intersects(run_status.get_rect())
		and not banner.get_rect().intersects(health.get_rect())
		and not banner.get_rect().intersects(trial.get_rect()),
		"warning banner overlaps no panel"
	)
	_expect(
		report.visible
		and report.get_rect().position.y >= 0.0
		and report.get_rect().end.y <= root.size.y
		and report.get_rect().end.x <= root.size.x
		and report.get_rect().size.y >= report.get_combined_minimum_size().y
		and report_clear
		and not report.get_rect().intersects(trial.get_rect())
		and not report.get_rect().intersects(banner.get_rect()),
		"worst-case Trial report fits the viewport and overlaps no panel: %s" % [report.get_rect()]
	)
	main.encounter_director.state = EncounterDirector.STATE_IDLE
	current_scene = null
	main.free()


func _arcanist_progression() -> HeroProgression:
	return Builds.at_level(Builds.JOB_LEVEL, HeroProgression.JOB_ARCANIST, [&"vitality"])


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
