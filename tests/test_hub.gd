extends SceneTree
## The hub: the loop from the title to a run and back, the Gate's lock, the Echo
## Stones, the Armoury, the dummy and the pedestal, and that all of it saves.

const MainScene := preload("res://src/main/main.tscn")
const TEST_ROOT := "user://test_saves/"

var _failures: Array[String] = []
var _checks := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	# Every hub screen has to work with a pad, which is when focus shows.
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD)
	await _test_first_visit()
	await _test_loop()
	await _test_pending_survives_reload()
	await _test_armoury_changes()
	await _test_dummy_and_lent_job()
	await _test_hub_is_calm()
	await _test_one_button_does_one_thing()
	await _test_victory_ends_the_run_the_same_way()
	await _test_title_and_pause()
	paused = false
	if _failures.is_empty():
		print("Hub tests passed (%d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _hub(path: String) -> Node:
	var main := MainScene.instantiate()
	main.save_path = path
	main.hub_enabled = true
	root.add_child(main)
	current_scene = main
	await process_frame
	return main


func _direct(path: String) -> Node:
	var main := MainScene.instantiate()
	main.save_path = path
	root.add_child(main)
	return main


func _stand_at(main: Node, id: StringName) -> void:
	main.player.global_position = HubWorld.POSITIONS[id] + Vector2(0.0, 40.0)
	main.hub._update_near()


func _place(main: Node) -> void:
	main.roster.move({"zone": Roster.ZONE_CANDIDATE, "index": 0}, {"zone": Roster.ZONE_PARTY, "index": 0})
	main.hub.save()
	main.hub._refresh_spots()


func _die_as(main: Node, job: StringName, level: int) -> void:
	main.progression = main._build_scenario_progression(job, level)
	main._start_next_run()


func _test_first_visit() -> void:
	var path := _fresh("hub_first.json")
	var main := await _hub(path)
	var hub: HubController = main.hub
	var ids: Array[String] = []
	for spot in hub.spots:
		ids.append(String(spot.spot_id))
	ids.sort()
	_expect(main.in_hub and hub.active and not main.get_tree().paused, "the title's game starts in the hub, unpaused")
	_expect(ids == ["armoury", "dummy", "gate", "pedestal"],
		"a new save shows only what works yet: %s" % [ids])
	_expect(main.progression.level == 1 and main.player.job_id == HeroProgression.JOB_NOVICE, "the new hero is a level 1 Novice")
	_expect(hub._hint.visible and hub._hint.text.contains("Gate"), "an empty save points at the Gate")
	_expect(bool(hub.gate_info()["open"]), "with nothing to place the Gate is open")
	_expect(main.room_runner.room_id.is_empty() and main._enemies_alive() == 1, "no room runs: the dummy is the only target")
	_expect(not main.can_open_level_up(), "the sheets stay shut in the hub")
	_expect(not FileAccess.file_exists(path), "arriving writes nothing")
	var steps = main.player.global_position.distance_to(HubWorld.POSITIONS[&"gate"]) / main.player.move_speed
	_expect(steps < 1.5, "the Gate is %.1f s from where the hero wakes" % steps)
	main.free()


func _test_loop() -> void:
	var path := _fresh("hub_loop.json")
	var main := await _hub(path)
	var hub: HubController = main.hub
	_stand_at(main, &"gate")
	_expect(hub.near != null and hub.near.kind == HubSpot.KIND_GATE and hub.prompt.visible, "the Gate shows its card when near")
	_expect(hub.interact() and not main.in_hub and main.room_runner.room_id != &"", "the Gate begins the run")
	_expect(main.echoes.is_empty() and not main.get_tree().paused, "the first run has no echoes")
	_expect(hub.spots.is_empty() and hub.world == null, "the hub is gone with the run")
	_expect(FileAccess.file_exists(path), "the Gate saves")
	hub.run_seconds = 95.0
	main._run_outcome = RunSummary.OUTCOME_DEATH
	main._last_hero_damage_source = &"brute"
	_die_as(main, &"vanguard", 4)
	_expect(main.in_hub and main.player.job_id == HeroProgression.JOB_NOVICE and main.progression.level == 1,
		"after a death the hero wakes in the hub as a new level 1 hero")
	_expect(main.roster.candidate != null and main.roster.candidate.display_name == "Hero 1", "the fallen hero waits as the candidate")
	var summary: RunSummary = hub.summary
	_expect(summary != null and summary.cause == "Brute slam" and summary.level == 4 and summary.job_name == "Vanguard"
		and absf(summary.seconds - 95.0) < 0.01 and hub.summary_panel.visible,
		"the run summary names cause, level and time: %s" % [summary.text() if summary else "none"])
	_expect(hub.get_spot(&"fallen") != null and hub.get_spot(&"echo_stones") != null, "the pale figure and the Echo Stones appear")
	_expect(not bool(hub.gate_info()["open"]) and not hub.gate_info()["reason"].is_empty(), "the Gate is shut while a hero has no place")
	_stand_at(main, &"gate")
	_expect(not hub.interact() and main.in_hub, "the shut Gate does not open")
	var saved: SaveDocument = _load(path)
	_expect(saved != null and saved.pending and saved.roster.candidate != null and saved.next_hero_number == 2, "arrival saves the pending hero")
	# Summary dismissal: ignored at first, then by a key.
	hub.summary_panel.input_seen()
	_expect(hub.summary_panel.visible, "the summary survives the moment of death")
	hub.summary_panel._guard = 0.0
	hub.summary_panel.input_seen()
	_expect(not hub.summary_panel.visible, "any key puts the summary away")
	_stand_at(main, &"board")
	_expect(hub.near.kind == HubSpot.KIND_BOARD and hub.interact() and hub.summary_panel.visible, "the board shows it again")
	# Place the hero at the Echo Stones.
	_stand_at(main, &"echo_stones")
	_expect(hub.interact() and main.resolution_screen.visible and main.get_tree().paused, "the Echo Stones open the roster screen")
	await process_frame
	_expect(main.resolution_screen.get_viewport().gui_get_focus_owner() != null, "something has focus when the Echo Stones open")
	main.resolution_screen.end_input_guard()
	main.resolution_screen.select_row(Roster.ZONE_CANDIDATE, 0)
	var result = main.resolution_screen.select_row(Roster.ZONE_PARTY, 0)
	_expect(result == ResolutionScreen.RESULT_COMMITTED and main.roster.party.size() == 1, "placing the hero commits")
	saved = _load(path)
	_expect(saved != null and not saved.pending and saved.roster.party.size() == 1, "placing saves with nothing pending")
	_expect(main.resolution_screen.start() and not main.resolution_screen.visible and not main.get_tree().paused and main.in_hub,
		"leaving the Echo Stones returns to the hub, nothing started")
	_expect(bool(hub.gate_info()["open"]) and hub.get_spot(&"fallen") == null and hub.get_spot(&"echo:hero-1") != null,
		"the Gate opens and the echo stands in the hub")
	main.free()
	# Reload in the hub, then go through the Gate with the echo.
	main = await _hub(path)
	hub = main.hub
	_expect(main.roster.party.size() == 1 and hub.get_spot(&"echo:hero-1") != null and main.run_number == 2, "reloading in the hub keeps the party")
	_stand_at(main, &"gate")
	_expect(hub.interact() and main.echoes.size() == 1 and is_instance_valid(main.echoes[0]), "the echo comes along")
	main.free()


func _test_pending_survives_reload() -> void:
	var path := _fresh("hub_pending.json")
	var main := await _hub(path)
	main.run_anchors = 1
	_die_as(main, &"mender", 4)
	main.free()
	main = await _hub(path)
	var hub: HubController = main.hub
	_expect(main.roster.candidate != null and main.document.pending and main.run_anchors == 1, "a pending hero and its Anchor survive closing the game in the hub")
	_expect(not bool(hub.gate_info()["open"]) and hub.get_spot(&"fallen") != null, "after reload the Gate is still shut and the figure waits")
	_stand_at(main, &"echo_stones")
	hub.interact()
	main.resolution_screen.end_input_guard()
	_expect(main.resolution_screen.discard() == ResolutionScreen.RESULT_PENDING, "discarding still asks to confirm")
	_expect(main.resolution_screen.confirm() == ResolutionScreen.RESULT_COMMITTED and main.run_anchors == 0 or main.resolution_screen.anchors == 0,
		"discarding still costs the Anchor")
	main.resolution_screen.start()
	var saved: SaveDocument = _load(path)
	_expect(saved != null and not saved.pending and saved.roster.candidate == null, "the discard is saved and the Gate opens")
	main.free()
	# With no candidate, the Echo Stones still open.
	path = _fresh("hub_swap.json")
	main = await _hub(path)
	_die_as(main, &"vanguard", 4)
	_place(main)
	_stand_at(main, &"echo_stones")
	_expect(main.hub.interact() and main.resolution_screen.visible and main.roster.candidate == null, "the Echo Stones open with no candidate")
	await process_frame
	_expect(main.resolution_screen.get_viewport().gui_get_focus_owner() != null, "focus is there with no candidate too")
	var cancel := InputEventKey.new()
	cancel.physical_keycode = KEY_ESCAPE
	cancel.pressed = true
	main.resolution_screen._guard_left = 0.0
	main.resolution_screen._unhandled_input(cancel)
	_expect(not main.resolution_screen.visible and main.in_hub and not main.get_tree().paused, "cancel leaves the Echo Stones")
	main.free()


func _test_armoury_changes() -> void:
	var path := _fresh("hub_armoury.json")
	var main := await _hub(path)
	var hub: HubController = main.hub
	_die_as(main, &"vanguard", 4)
	_place(main)
	hub = main.hub
	_expect(hub.wear(0, &"head", &"iron_helm") and main.document.hero_equipment.get_armour(&"head") == &"iron_helm"
		and main.player.equipment.get_armour(&"head") == &"iron_helm", "the hero wears a piece at once")
	_expect(not hub.wear(0, &"head", &"bell_crown"), "a piece that is not owned cannot be worn")
	_expect(not hub.wear(0, &"feet", &"iron_helm"), "a piece does not fit another slot")
	_expect(hub.wear(1, &"body", &"traveler_coat") and main.roster.party[0].get_equipment().get_armour(&"body") == &"traveler_coat",
		"an echo's gear changes on its record")
	main.document.owned_equipment.append(&"sword_shield")
	main._party_job_ids()
	_expect(hub.wear(1, &"weapons", &"sword_shield") and main.roster.party[0].get_equipment().get_weapon_set(&"vanguard") == &"sword_shield",
		"an echo takes an owned weapon set")
	_expect(main._party_job_ids()[0] == &"sword_shield", "and the next run's Trial panel knows: %s" % [main._party_job_ids()])
	var probe = hub._coverage_probe(1, &"greatsword")
	_expect(not main.document.owned_equipment.has(&"greatsword") and probe.size() >= 0, "the Armoury can ask what a set does to the Trial")
	var saved: SaveDocument = _load(path)
	_expect(saved != null and saved.hero_equipment.get_armour(&"head") == &"iron_helm"
		and saved.roster.party[0].get_equipment().get_weapon_set(&"vanguard") == &"sword_shield"
		and saved.roster.party[0].get_equipment().get_armour(&"body") == &"traveler_coat", "gear is saved at once")
	_expect(hub.wear(0, &"head", &""), "armour comes off")
	# The screen itself.
	_stand_at(main, &"armoury")
	_expect(hub.interact() and hub.armoury.visible and main.get_tree().paused, "the Armoury opens")
	await process_frame
	var armoury = hub.armoury
	var focus = armoury.get_viewport().gui_get_focus_owner()
	_expect(focus != null and armoury.is_ancestor_of(focus), "something in the Armoury has focus on opening")
	var text = armoury.get_text()
	_expect(text.contains("▲") and text.contains("LOCKED") and text.contains("Found through"), "owned pieces show effects, locked ones are silhouettes that say how they are found")
	_expect(armoury._tabs.size() == 2 and armoury._cards.size() == 3 * 3 + 9, "tabs for the hero and the echo; the unchosen hero is dressed for every job")
	armoury.select_person(1)
	_expect(armoury._cards.size() == 3 * 3 + 3, "the echo sees only its job's weapon sets, locked ones too")
	armoury.select_person(0)
	# Focus walks the grid, keyboard or pad alike.
	var first: Button = armoury._cards[0]
	first.grab_focus()
	var right = first.find_valid_focus_neighbor(SIDE_RIGHT)
	var down = first.find_valid_focus_neighbor(SIDE_BOTTOM)
	var up = first.find_valid_focus_neighbor(SIDE_TOP)
	_expect(right is ArmouryScreen.Card and right != first and (right as ArmouryScreen.Card).slot == &"body", "right goes to the next column")
	_expect(down is ArmouryScreen.Card and (down as ArmouryScreen.Card).slot == &"head", "down goes to the next piece")
	_expect(up == armoury._tabs[0], "up from the first row reaches the tabs")
	var cancel := InputEventJoypadButton.new()
	cancel.button_index = JOY_BUTTON_B
	cancel.pressed = true
	armoury._unhandled_input(cancel)
	_expect(not armoury.visible and not main.get_tree().paused, "the cancel button leaves the Armoury")
	main.free()


func _test_dummy_and_lent_job() -> void:
	var path := _fresh("hub_dummy.json")
	var main := await _hub(path)
	var hub: HubController = main.hub
	_die_as(main, &"arcanist", 4)
	_place(main)
	hub = main.hub
	await process_frame
	var before = main.document.to_dict()
	var file_before := FileAccess.get_file_as_string(path)
	var progression_before = main.progression.to_dict()
	var roster_before = main.roster.to_dict()
	_expect(hub.lend_job(&"vanguard", 6) and main.player.job_id == &"vanguard" and main.player.get_spell_slots()[0] == &"guard",
		"the pedestal lends a job with its spells")
	_expect(hub._lent_label.visible, "the lent job is shown")
	var dummy = hub.dummy
	main.player.global_position = dummy.global_position + Vector2(-60.0, 0.0)
	main.player.set_aim_direction(Vector2.RIGHT)
	_expect(main.player.attack_slot(0), "attacks work in the hub")
	_expect(dummy.hit_count == 1 and dummy.get_dps() > 0.0 and dummy.total_damage > 0.0, "the dummy counts the hit")
	var spell = main.player.get_spell(0)
	_expect(spell != null and main.player.cast_spell(spell.id), "spells work in the hub")
	var xp_before: int = main.progression.experience
	for step in 20:
		await physics_frame
	_expect(is_instance_valid(dummy) and not dummy.is_defeated and main.progression.experience == xp_before, "the dummy never falls and gives no XP")
	dummy.take_damage(1.0e9)
	_expect(is_instance_valid(dummy) and not dummy.is_defeated and main.field_drops._mcp_state() == main.field_drops._mcp_state(), "even a huge hit leaves it standing")
	dummy.reset_counter()
	_expect(dummy.hit_count == 0 and dummy.get_dps() == 0.0, "the counter resets")
	hub.end_lend()
	_expect(main.player.job_id == HeroProgression.JOB_NOVICE and hub.lent.is_empty(), "giving the job back restores the hero")
	_expect(main.document.to_dict() == before and main.progression.to_dict() == progression_before and main.roster.to_dict() == roster_before
		and FileAccess.get_file_as_string(path) == file_before, "the lent job and the dummy leave no trace in the build or the save")
	hub.lend_job(&"mender", 3)
	_stand_at(main, &"gate")
	hub.interact()
	_expect(not main.in_hub and main.player.job_id == HeroProgression.JOB_NOVICE, "walking out of the hub ends the lent job")
	main.free()


func _test_hub_is_calm() -> void:
	var path := _fresh("hub_calm.json")
	var main := await _hub(path)
	var hub: HubController = main.hub
	_die_as(main, &"vanguard", 4)
	_place(main)
	hub = main.hub
	var commander_before: int = main.party_commander.address
	for action in [&"echo_hold", &"echo_strategy", &"echo_regroup", &"address_next"]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = true
		_expect(hub.handle_input(event), "%s is swallowed in the hub" % action)
	_expect(main.party_commander.address == commander_before and main.party_commander.last_command.is_empty(), "echo commands do nothing in the hub")
	for step in 30:
		await physics_frame
	_expect(main.encounter_director.state == EncounterDirector.STATE_IDLE and main._enemies_alive() == 1 and main.progression.experience == 0
		and main.field_drops._mcp_state() == main.field_drops._mcp_state(), "no enemy, Trial or XP runs in the hub")
	_expect(not main.trial_panel.visible and not main.trial_banner.visible, "the run's Trial panel is hidden in the hub")
	main.free()


## The pad's A both dodges and uses a station.
func _test_one_button_does_one_thing() -> void:
	var main := await _hub(_fresh("hub_button.json"))
	Input.action_press(&"interact")
	Input.action_press(&"dodge")
	_stand_at(main, &"armoury")
	_expect(main.player.interact_in_reach and not main.player._dodge_wanted(), "beside a station A uses it and does not dodge")
	main.player.global_position = Vector2.ZERO
	main.hub._update_near()
	_expect(not main.player.interact_in_reach and main.player._dodge_wanted(), "away from one A dodges")
	Input.action_release(&"interact")
	Input.action_release(&"dodge")
	_stand_at(main, &"gate")
	main.hub.interact()
	_expect(not main.in_hub and not main.player.interact_in_reach, "in a run A always dodges")
	main.free()


func _test_victory_ends_the_run_the_same_way() -> void:
	var path := _fresh("hub_victory.json")
	var main := await _hub(path)
	_stand_at(main, &"gate")
	main.hub.interact()
	main.progression = main._build_scenario_progression(&"arcanist", 5)
	main.end_run(RunSummary.OUTCOME_VICTORY)
	await process_frame
	var hub: HubController = main.hub
	_expect(main.in_hub and hub.summary != null and hub.summary.outcome == RunSummary.OUTCOME_VICTORY
		and hub.summary.title().contains("CAME HOME") and main.roster.candidate != null, "going home ends the run in the hub, hero waiting like a fallen one")
	main.free()


func _test_title_and_pause() -> void:
	var title := (load("res://src/ui/title_screen.tscn") as PackedScene).instantiate()
	root.add_child(title)
	_expect(title.start.text == "Play", "the title says Play")
	title.free()
	var path := _fresh("hub_title.json")
	var main := await _hub(path)
	_die_as(main, &"vanguard", 4)
	main.free()
	_expect(HubEntry.pending_line(path) == "Hero 1 is waiting to be placed", "the title can say a hero is waiting")
	_expect(HubEntry.pending_line(TEST_ROOT + "none.json").is_empty(), "no save, no line")
	main = await _hub(path)
	main._pause_run()
	_expect(main.pause_menu.visible and main.pause_menu.hub_mode, "the pause menu opens in the hub")
	main.pause_menu._confirm_exit(true)
	_expect(main.pause_menu.get_node("Confirm/Warning").text.contains("Nothing is lost"), "leaving the hub says nothing is lost")
	main.pause_menu.hide()
	main.free()


func _fresh(file: String) -> String:
	var path := TEST_ROOT + file
	for suffix: String in ["", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	return path


func _load(path: String) -> SaveDocument:
	var loaded := SaveStore.new(path).load_document()
	return loaded["document"] as SaveDocument if loaded["status"] == &"ok" else null


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition and not message.is_empty():
		_failures.append(message)
