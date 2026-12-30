extends SceneTree
## The hub: the loop from the title to a run and back, the Gate's lock, the Echo
## Stones, the Armoury, the dummy and the pedestal, and that all of it saves.

const MainScene := preload("res://src/main/main.tscn")
const TEST_ROOT := "user://test_saves/"
const HINTS_CONFIG := "user://test_hub_hints.cfg"

var _failures: Array[String] = []
var _checks := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	# Every hub screen has to work with a pad, which is when focus shows.
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD)
	await _test_first_visit()
	await _test_loop()
	await _test_one_message()
	await _test_first_fall_tip()
	await _test_pending_survives_reload()
	await _test_armoury_changes()
	await _test_mouse_dresses_who_is_shown()
	await _test_armoury_navigation()
	await _test_focus_marks()
	await _test_prompts_follow_the_device()
	await _test_dummy_and_lent_job()
	await _test_hub_is_calm()
	await _test_one_button_does_one_thing()
	await _test_victory_ends_the_run_the_same_way()
	await _test_title_and_pause()
	await _test_levelling_notice()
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
	# Walking up to a station puts an open summary away and the spots are rebuilt, so
	# the station is found on the second look.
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
	_expect(not hub._hint.text.to_lower().contains("echo") and not hub._hint.text.to_lower().contains("dummy"),
		"the first visit says only what the Gate needs: %s" % hub._hint.text)
	_expect(not main.hud.hints.wants(&"premise"), "the idea of echoes waits until a hero has fallen")
	_expect(hub.current_message() == HubRules.MSG_NEXT_STEP and not hub.prompt.visible, "one message: the Gate")
	_expect(bool(hub.gate_info()["open"]), "with nothing to place the Gate is open")
	_expect(main.room_runner.room_id.is_empty() and main._enemies_alive() == 1, "no room runs: the dummy is the only target")
	_expect(not main.can_open_level_up(), "the sheets stay shut in the hub")
	_expect(not FileAccess.file_exists(path), "arriving writes nothing")
	var steps = main.player.global_position.distance_to(HubWorld.POSITIONS[&"gate"]) / main.player.move_speed
	_expect(steps < 1.5, "the Gate is %.1f s from where the hero wakes" % steps)
	for frame in 3:
		await process_frame
	var line_rect := hub._hint.get_global_rect()
	_expect(_covered(hub, line_rect).is_empty(), "the Gate line covers %s" % [_covered(hub, line_rect)])
	_stand_at(main, &"dummy")
	await process_frame
	var card_rect := hub.prompt.get_global_rect()
	_expect(hub.prompt.visible and _covered(hub, card_rect).filter(func(name: String) -> bool: return name.begins_with("the name")).is_empty(),
		"a station's card covers no station's name: %s" % [_covered(hub, card_rect)])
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
	_die_as(main, &"vanguard", 6)
	_expect(main.in_hub and main.player.job_id == HeroProgression.JOB_NOVICE and main.progression.level == 1,
		"after a death the hero wakes in the hub as a new level 1 hero")
	_expect(main.roster.candidate != null and main.roster.candidate.display_name == "Hero 1", "the fallen hero waits as the candidate")
	var summary: RunSummary = hub.summary
	_expect(summary != null and summary.cause == "Brute slam" and summary.level == 6 and summary.job_name == "Vanguard"
		and absf(summary.seconds - 95.0) < 0.01 and hub.summary_panel.visible,
		"the run summary names cause, level and time: %s" % [summary.text() if summary else "none"])
	_expect(hub.get_spot(&"fallen") != null and hub.get_spot(&"echo_stones") != null, "the pale figure and the Echo Stones appear")
	_expect(not bool(hub.gate_info()["open"]) and not hub.gate_info()["reason"].is_empty(), "the Gate is shut while a hero has no place")
	_stand_at(main, &"gate")
	_expect(not hub.interact() and main.in_hub, "the shut Gate does not open")
	var saved: SaveDocument = _load(path)
	_expect(saved != null and saved.pending and saved.roster.candidate != null and saved.next_hero_number == 2, "arrival saves the pending hero")
	# Walking up to the Gate put the summary away: a station's prompt outranks it. The
	# board brings it back; then it is dismissed from where the hero wakes.
	_expect(not hub.summary_panel.visible, "walking up to a station puts the summary away")
	main.player.global_position = HubWorld.SPAWN
	hub._update_near()
	hub._show_summary()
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


func _hints(main: Node, seen: Array[StringName] = []) -> FirstHints:
	if FileAccess.file_exists(HINTS_CONFIG):
		DirAccess.remove_absolute(HINTS_CONFIG)
	var hints: FirstHints = main.hud.hints
	hints.settings = HudSettings.new(HINTS_CONFIG)
	hints.settings.hints_seen.assign(seen)
	return hints


## What the rect covers in the hub: station names, and the figures and stations themselves.
func _covered(hub: HubController, rect: Rect2) -> Array[String]:
	var hit: Array[String] = []
	for spot in hub.spots:
		var label: Label = spot._name_label
		# The label's box is wider than its centred words, which are what can be covered.
		var words := Vector2(minf(label.get_minimum_size().x, label.size.x), label.size.y)
		var label_rect: Rect2 = label.get_global_transform_with_canvas() * Rect2(Vector2((label.size.x - words.x) / 2.0, 0.0), words)
		if rect.intersects(label_rect):
			hit.append("the name of %s" % spot.spot_id)
		var at: Vector2 = spot.get_global_transform_with_canvas().origin
		if rect.intersects(Rect2(at - Vector2(36.0, 40.0), Vector2(72.0, 80.0))):
			hit.append(String(spot.spot_id))
	return hit


func _long_summary(main: Node) -> RunSummary:
	var report := RunSummary.new()
	report.hero_name = "Hero 12"
	report.job_name = "Arcanist"
	report.level = 11
	report.cause = "Choir Mother's resonance blast while the whole gallery chorus sang"
	report.room_number = 4
	report.room_count = 5
	report.seconds = 1412.0
	for index in 3:
		report.echoes.append({"name": "Hero %d" % (index + 1), "job": "Vanguard", "level": 9, "survived": index == 0, "healing": 140.0, "casts": 9})
	report.unlocked = ["Bell Crown", "Plate Coat", "a second party slot", "a Trial clear"]
	return report


## Only one thing is said at a time, in the order: station, summary, next step, tip.
func _test_one_message() -> void:
	_expect(HubRules.message(true, true, true, true, true) == HubRules.MSG_STATION, "a station's prompt comes first")
	_expect(HubRules.message(false, true, true, true, true) == HubRules.MSG_SUMMARY, "then the run summary")
	_expect(HubRules.message(false, false, true, true, true) == HubRules.MSG_NOTICE, "then what happened to the save")
	_expect(HubRules.message(false, false, false, true, true) == HubRules.MSG_NEXT_STEP, "then the next step")
	_expect(HubRules.message(false, false, false, false, true) == HubRules.MSG_TIP, "then a tip")
	_expect(HubRules.message(false, false, false, false, false) == HubRules.MSG_NONE, "and otherwise nothing")
	var main := await _hub(_fresh("hub_message.json"))
	var hub: HubController = main.hub
	var hints := _hints(main)
	hints.step(10.0)
	_expect(hints.current.is_empty() and not hints.visible, "no tip starts over the Gate line")
	_die_as(main, &"vanguard", 6)
	for step in 3:
		await process_frame
	var fell := "Hero 1 needs a place. Go to the Echo Stones."
	_expect(hub.summary_panel.visible and hub.current_message() == HubRules.MSG_SUMMARY, "back from a run the summary has the floor")
	_expect(hub.summary_panel.get_text().ends_with(fell), "the summary ends with the next step: %s" % hub.summary_panel.get_text())
	_expect(not hub._hint.visible and not hub.prompt.visible, "no second line while the summary shows")
	hints.step(10.0)
	_expect(hints.current.is_empty() and not hints.visible, "no tip starts over the summary")
	for spot in hub.spots:
		_expect(HubWorld.SPAWN.distance_to(spot.position) > spot.radius, "the hero wakes outside %s's reach, so no prompt competes with the summary" % spot.spot_id)
	# Shortest and longest account: neither reaches the stones, the figures, any name or the HUD.
	for report: RunSummary in [hub.summary, _long_summary(main)]:
		hub.summary = report
		hub._show_summary()
		for step in 3:
			await process_frame
		var panel_rect := hub.summary_panel.get_global_rect()
		_expect(_covered(hub, panel_rect).is_empty(), "the summary covers %s" % [_covered(hub, panel_rect)])
		_expect(not panel_rect.intersects(main.hud.get_node("Weapon").get_global_rect()), "the summary leaves the HUD at the top right alone")
		_expect(panel_rect.end.y <= main.get_viewport().get_visible_rect().size.y and panel_rect.position.x >= HubRules.BAND_LEFT,
			"the summary stays on screen, in the free band: %s" % [panel_rect])
	# Moving still dismisses it, after the same guard.
	_expect(RunSummaryPanel.GUARD_SECONDS == 0.8, "the summary's guard time is as before")
	hub.summary_panel._guard = 0.0
	hub.summary_panel.input_seen()
	_expect(not hub.summary_panel.visible, "a key still puts the summary away")
	# Then the line keeps the next step, and the stones, not the Gate, are marked.
	hub._refresh_spots()
	hub.summary_panel.hide()
	hub._refresh_spots()
	_expect(hub.world.guide_stones and not hub.world.guide_gate, "the Echo Stones carry the arrows, not the Gate")
	# Walking up to the shut Gate: its card names the Echo Stones too.
	var gate_card := hub.describe(hub.get_spot(&"gate"))
	_expect(String(gate_card["body"]).begins_with("Shut.") and String(gate_card["body"]).contains("Echo Stones"),
		"the shut Gate's card says why and where: %s" % gate_card["body"])
	main.free()


## The idea of echoes shows once, when the first hero has fallen, after the summary,
## and then the short line takes over.
func _test_first_fall_tip() -> void:
	var main := await _hub(_fresh("hub_premise.json"))
	var hub: HubController = main.hub
	var hints := _hints(main)
	_die_as(main, &"vanguard", 6)
	for step in 3:
		await process_frame
	var fell := "Hero 1 needs a place. Go to the Echo Stones."
	_expect(hints.wants(&"premise") and HubRules.is_first_fall(main.roster), "the first fall is the moment for the idea")
	hub.summary_panel._guard = 0.0
	hub.summary_panel.input_seen()
	_expect(hub.current_message() == HubRules.MSG_TIP and not hub._hint.visible, "after the summary the tip waits its turn, with no second line")
	hints.step(2.0)
	_expect(hints.current == &"premise" and hints.visible and FirstHints.text_for(&"premise").contains("Echo Stones"),
		"the tip shows, reworded for the moment, and names the stones")
	_expect(not hub._hint.visible and not hub.prompt.visible and not hub.summary_panel.visible, "and it is the only message")
	for step in 4:
		await process_frame
	var tip_rect := hints.get_global_rect()
	_expect(_covered(hub, tip_rect).is_empty() and tip_rect.position.x >= HubRules.BAND_LEFT, "the tip covers %s at %s" % [_covered(hub, tip_rect), tip_rect])
	_expect(HudSettings.new(HINTS_CONFIG).hints_seen.has(&"premise"), "it is remembered, so it shows once on this computer")
	for margins: MarginContainer in [hints._label.get_parent(), hub._hint._label.get_parent(), hub.summary_panel.get_child(0)]:
		_expect(margins.get_theme_constant("margin_left") >= 16 and margins.get_theme_constant("margin_top") >= 8,
			"tips, the hub line and the summary keep an inner margin")
	# A station's prompt outranks it.
	_stand_at(main, &"echo_stones")
	hints.step(0.0)
	_expect(hub.current_message() == HubRules.MSG_STATION and hub.prompt.visible and not hints.visible, "walking up to a station puts the tip aside")
	main.player.global_position = HubWorld.SPAWN
	hub._update_near()
	hints.step(HubController.FADE_SECONDS + FirstHints.SHOW_SECONDS)
	hub._update_near()
	_expect(hints.current.is_empty() and not hints.visible, "the tip ends")
	_expect(hub.current_message() == HubRules.MSG_NEXT_STEP and hub._hint.visible and hub._hint.text == fell,
		"then a short line keeps saying what to do: %s" % hub._hint.text)
	hints.step(20.0)
	_expect(hints.current.is_empty(), "the idea is not shown twice")
	# Placing the hero ends it: the mark goes back to the Gate.
	_place(main)
	hub._update_near()
	_expect(not hub._hint.visible and hub.world.guide_gate and not hub.world.guide_stones and hub.current_message() == HubRules.MSG_TIP,
		"with a place found the arrows go to the Gate and the line goes")
	_expect(not HubRules.is_first_fall(main.roster), "a later fall is not the first one")
	main.free()
	# Someone who saw it already never sees it again.
	main = await _hub(_fresh("hub_premise_seen.json"))
	hub = main.hub
	hints = _hints(main, [&"premise"] as Array[StringName])
	_die_as(main, &"vanguard", 6)
	for step in 3:
		await process_frame
	hub.summary_panel._guard = 0.0
	hub.summary_panel.input_seen()
	hints.step(10.0)
	_expect(not hints.wants(&"premise") and hints.current.is_empty() and hub.current_message() == HubRules.MSG_NEXT_STEP and hub._hint.text == fell,
		"a player who saw the idea goes straight to the short line")
	main.free()
	# Texts follow the device in use.
	InputPrompt.set_device(InputPrompt.Device.KEYBOARD_MOUSE)
	main = await _hub(_fresh("hub_device.json"))
	hub = main.hub
	await process_frame
	var keyboard_line: String = hub._hint.text
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD)
	await process_frame
	await process_frame
	_expect(keyboard_line.contains("[E]") and hub._hint.text != keyboard_line and not hub._hint.text.contains("[E]"),
		"the Gate line follows the device: %s / %s" % [keyboard_line, hub._hint.text])
	main.free()
	main = await _hub(_fresh("hub_device_summary.json"))
	_die_as(main, &"vanguard", 6)
	hub = main.hub
	InputPrompt.set_device(InputPrompt.Device.KEYBOARD_MOUSE)
	await process_frame
	await process_frame
	var keys_text: String = hub.summary_panel._hint.text
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD)
	await process_frame
	await process_frame
	_expect(keys_text.contains("any key") and hub.summary_panel._hint.text.contains("any button"), "the summary's note follows the device")
	main.free()
	if FileAccess.file_exists(HINTS_CONFIG):
		DirAccess.remove_absolute(HINTS_CONFIG)


func _test_pending_survives_reload() -> void:
	var path := _fresh("hub_pending.json")
	var main := await _hub(path)
	main.run_anchors = 1
	_die_as(main, &"mender", 6)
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
	_die_as(main, &"vanguard", 6)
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
	_die_as(main, &"vanguard", 6)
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
	_expect(not main.document.owned_equipment.has(&"greatsword") and probe.size() == 2, "swapping Shield for Greatsword loses Interrupt and adds Area")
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
	_expect(text.contains("Health 100 → 115 ▲") and text.contains("Spell reach 100% → 92% ▼"),
		"an empty slot previews the next hero's actual stats: %s" % text)
	_expect(armoury._tabs.size() == 2 and armoury._slots.size() == 6 and armoury._cards.size() == 3,
		"the next hero has one slot per job and only the selected slot's list")
	armoury._cards[1].grab_focus()
	_expect(armoury.get_text().contains("Found through") and not armoury.get_text().contains("Bell Crown"),
		"a locked piece says how it is found without revealing it")
	armoury.select_person(1)
	_expect(armoury._slots.size() == 4, "the echo has only one weapon slot")
	armoury._open_slot(3)
	_expect(armoury._cards[0].item_id == &"sword_shield" and armoury._cards[0].worn
		and armoury._cards[1].item_id == &"sword_lance" and armoury._cards[2].locked,
		"the worn set comes first, then owned and locked sets")
	armoury._cards[1].grab_focus()
	_expect(armoury.get_text().contains("Covers the Trial need Area") and armoury.get_text().contains("Hit power 115% → 115%"),
		"the comparison includes the Trial change and the shared Sword: %s" % armoury.get_text())
	armoury._open_slot(1)
	armoury._remove.grab_focus()
	var build: HeroProgression = main.roster.party[0].replay_progression()
	var hp := build.get_max_health()
	_expect(armoury.get_text().contains("Health %d → %d ▲" % [hp - 5, hp])
		and armoury.get_text().contains("Dodge cooldown 80% → 100% ▼"),
		"taking off previews the echo's own numbers: %s" % armoury.get_text())
	armoury.select_person(0)
	var first: Button = armoury._cards[0]
	first.grab_focus()
	_expect(first.find_valid_focus_neighbor(SIDE_LEFT) == armoury._slots[1], "left goes to the selected slot")
	_expect(first.find_valid_focus_neighbor(SIDE_BOTTOM) == armoury._cards[1], "down goes to the next piece")
	_expect(first.find_valid_focus_neighbor(SIDE_TOP) == armoury._tabs[0], "up from the first row reaches the tabs")
	var cancel := InputEventJoypadButton.new()
	cancel.button_index = JOY_BUTTON_B
	cancel.pressed = true
	armoury._unhandled_input(cancel)
	_expect(not armoury.visible and not main.get_tree().paused, "the cancel button leaves the Armoury")
	main.free()

func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event)
		await process_frame
	await process_frame


## Real clicks, because a tab and a card rebuild the screen from inside their own signal.
func _test_mouse_dresses_who_is_shown() -> void:
	# The headless window is 64 px wide; clicks need one the size of the picture.
	var window := root.size
	root.size = Vector2i(1280, 720)
	var people := _armoury_people()
	while people.size() < 3:
		var other := people[people.size() - 1].duplicate()
		other["equipment"] = HeroEquipment.new()
		people.append(other)
	var armoury := ArmouryScreen.new()
	root.add_child(armoury)
	armoury.present(people, _owned_set(), 0)
	var asked: Array = []
	armoury.wear_requested.connect(func(who: int, slot: StringName, item_id: StringName) -> void:
		asked.append([who, slot, item_id])
		if slot == ArmouryScreen.WEAPONS:
			people[who]["equipment"].set_weapon_set(item_id)
		else:
			people[who]["equipment"].set_armour(slot, item_id)
		armoury.refresh(people, _owned_set()))
	await process_frame
	await process_frame
	for index: int in [1, 2, 0, 2, 1]:
		await _click(armoury._tabs[index])
		var shown: Array[Dictionary] = armoury.columns_for(index)
		_expect(armoury.person == index and armoury._tab_row.get_child_count() == people.size()
			and armoury._tabs.size() == people.size(), "clicking tab %d keeps every tab" % index)
		_expect(armoury._slots.size() == shown.size(), "and shows person %d" % index)
		_expect((armoury._tabs[index].get_theme_stylebox(&"normal") as StyleBoxFlat).border_color == ArmouryScreen.GOLD, "and marks tab %d" % index)
		await _click(armoury._slots[3])
		_expect(armoury._cards[0].slot == &"weapons" and armoury._cards.size() == 3, "a click opens the weapon list")
		await _click(armoury._slots[0])
		asked.clear()
		await _click(armoury._cards[1])
		_expect(asked == [[index, &"head", &"bell_crown"]] and armoury._cards[0].worn
			and armoury._cards[0].item_id == &"bell_crown", "a click dresses person %d once: %s" % [index, asked])
		var motion := InputEventMouseMotion.new()
		motion.position = armoury._cards[1].get_global_rect().get_center()
		motion.relative = Vector2(0, 80)
		root.push_input(motion)
		await process_frame
		_expect(root.gui_get_focus_owner() == armoury._cards[1] and armoury.get_text().contains("Health 90 → 115 ▲"),
			"mouse hover and keyboard focus show the same trade")
		await _click(armoury._remove)
		_expect(asked.back() == [index, &"head", &""] and armoury._remove == null, "Take off empties the same slot")
	armoury.free()
	root.size = window


func _menu_input(code: int, pad := false) -> void:
	for pressed in [true, false]:
		if pad:
			var button := InputEventJoypadButton.new()
			button.button_index = code
			button.pressed = pressed
			root.push_input(button)
		else:
			var key := InputEventKey.new()
			key.keycode = code
			key.physical_keycode = code
			key.pressed = pressed
			root.push_input(key)
		await process_frame


func _test_armoury_navigation() -> void:
	var armoury := ArmouryScreen.new()
	root.add_child(armoury)
	var people := _armoury_people()
	var hero: HeroEquipment = people[0]["equipment"]
	hero.set_armour(&"feet", &"swift_boots")
	armoury.present(people, EquipmentCatalog.all_ids())
	await process_frame
	await _menu_input(KEY_LEFT)
	await _menu_input(KEY_DOWN)
	await _menu_input(KEY_ENTER)
	_expect(armoury._cards[0].slot == &"body" and root.gui_get_focus_owner() == armoury._cards[0],
		"Enter on Body moves into its list")
	await _menu_input(KEY_DOWN)
	_expect(armoury.get_text().contains("Move speed 110% → 102.3% ▼") and hero.get_armour(&"body").is_empty(),
		"Plate Coat includes the boots in both totals and preview never equips")
	await _menu_input(JOY_BUTTON_DPAD_LEFT, true)
	await _menu_input(JOY_BUTTON_DPAD_LEFT, true)
	await _menu_input(JOY_BUTTON_A, true)
	_expect(armoury._cards[0].item_id == &"wand_staff", "A opens the Arcanist weapon list")
	await _menu_input(JOY_BUTTON_RIGHT_SHOULDER, true)
	_expect(armoury.person == 1 and armoury._cards[0].item_id == &"sword_lance", "RB switches to the echo's weapon slot")
	await _menu_input(JOY_BUTTON_LEFT_SHOULDER, true)
	_expect(armoury.person == 0, "LB goes back to the hero")
	await _menu_input(KEY_E)
	_expect(armoury.person == 1, "E switches to the echo")
	await _menu_input(KEY_Q)
	_expect(armoury.person == 0, "Q switches to the hero")
	await _menu_input(JOY_BUTTON_B, true)
	_expect(not armoury.visible, "B closes the screen in one press")
	armoury.free()


func _armoury_people() -> Array[Dictionary]:
	var hero := HeroEquipment.new()
	var echo := HeroEquipment.new()
	var people: Array[Dictionary] = [
		{"name": "You", "sub": "next hero", "job_id": &"", "equipment": hero},
		{"name": "Hero 1", "sub": "Vanguard", "job_id": &"vanguard", "equipment": echo},
	]
	return people


func _owned_set() -> Array[StringName]:
	var owned: Array[StringName] = [&"iron_helm", &"bell_crown", &"sword_shield"]
	return owned


## Focus is an ivory ring outside the control; gold stays for worn and chosen. A worn card
## in focus must differ from the same card without focus, and the ring needs room.
func _test_focus_marks() -> void:
	var armoury := ArmouryScreen.new()
	root.add_child(armoury)
	var people := _armoury_people()
	(people[0]["equipment"] as HeroEquipment).set_armour(&"head", &"iron_helm")
	armoury.present(people, _owned_set(), 0)
	await process_frame
	await process_frame
	var worn: ArmouryScreen.Card = null
	var owned_card: ArmouryScreen.Card = null
	var locked_card: ArmouryScreen.Card = null
	for card: ArmouryScreen.Card in armoury._cards:
		if card.worn and worn == null:
			worn = card
		elif not card.worn and not card.locked and owned_card == null:
			owned_card = card
		elif card.locked and locked_card == null:
			locked_card = card
	_expect(worn != null and owned_card != null and locked_card != null, "the Armoury has a worn, an owned and a locked card")
	var everything: Array[Button] = []
	everything.append_array(armoury._cards)
	everything.append_array(armoury._slots)
	everything.append_array(armoury._tabs)
	everything.append(armoury._remove)
	everything.append(armoury._close)
	for button in everything:
		var ring := button.get_theme_stylebox(&"focus") as StyleBoxFlat
		_expect(ring != null and not ring.draw_center and ring.border_color == ArmouryScreen.CREAM and ring.expand_margin_left >= ArmouryScreen.RING_OFFSET,
			"%s has the ivory ring with a gap, outside the control" % button.name)
		_expect(ring.border_color != ArmouryScreen.GOLD and (button.get_theme_stylebox(&"normal") as StyleBoxFlat).border_color != ring.border_color,
			"the focus ring is not the colour of any card border (%s)" % button.name)
	# A worn card in focus shows something its unfocused self does not: the ring is drawn
	# beyond its own rectangle, and its own border is still gold.
	_expect((worn.get_theme_stylebox(&"normal") as StyleBoxFlat).border_color == ArmouryScreen.GOLD, "a worn card keeps its gold border")
	var worn_ring := worn.get_theme_stylebox(&"focus") as StyleBoxFlat
	_expect(worn_ring.expand_margin_top >= ArmouryScreen.RING_OFFSET and worn_ring.expand_margin_bottom >= ArmouryScreen.RING_OFFSET
		and worn_ring.expand_margin_right >= ArmouryScreen.RING_OFFSET, "the ring of a worn card lies outside it on every side")
	# Neighbours leave room for the ring, across and down, so none hides another's.
	var room := ArmouryScreen.RING_OFFSET
	var tight := false
	for column: Array in armoury._grid:
		for row in column.size() - 1:
			var above: Control = column[row]
			var below: Control = column[row + 1]
			if below.global_position.y - (above.global_position.y + above.size.y) < room:
				tight = true
	for index in armoury._grid.size() - 1:
		var left: Control = armoury._grid[index][0]
		var right: Control = armoury._grid[index + 1][0]
		if right.global_position.x - (left.global_position.x + left.size.x) < room:
			tight = true
	_expect(not tight, "neighbouring cards are at least the ring's reach apart")
	# Focus lands on a worn card for real, and the ring follows it.
	worn.grab_focus()
	_expect(armoury.get_viewport().gui_get_focus_owner() == worn, "focus can sit on a worn card")
	var pedestal := PedestalPanel.new()
	root.add_child(pedestal)
	pedestal.present(false)
	await process_frame
	for button: Button in pedestal._job_buttons.values() + pedestal._level_buttons.values() + [pedestal._lend, pedestal._return, pedestal._close]:
		var ring := button.get_theme_stylebox(&"focus") as StyleBoxFlat
		_expect(ring != null and ring.border_color == ArmouryScreen.CREAM and not ring.draw_center, "the pedestal's %s has the same ring" % button.text)
	armoury.free()
	pedestal.free()


## Every prompt names the device in use, also when it changes with the screen open, and
## nothing the player chose is lost on the way.
func _test_prompts_follow_the_device() -> void:
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD)
	var armoury := ArmouryScreen.new()
	root.add_child(armoury)
	armoury.present(_armoury_people(), _owned_set(), 0)
	armoury._open_slot(3)
	await process_frame
	await process_frame
	var keys := ["Esc", "Enter", "click", "Q /", "[", "Left click", "Right click"]
	var pad_text: String = armoury._close.text + armoury._guide.text + armoury._status_label.text + armoury.get_text()
	_expect(armoury._close.text == "Back (B)" and armoury._guide.text.contains("A to choose") and armoury._guide.text.contains("LB / RB"),
		"with a pad the Armoury says Back (B), A and LB / RB: %s | %s" % [armoury._close.text, armoury._guide.text])
	for key in keys:
		_expect(not pad_text.contains(key), "with a pad no keyboard prompt shows in the Armoury (%s)" % key)
	_expect(pad_text.contains("RT: ") and pad_text.contains("LT: "), "weapon cards say RT and LT with a pad: %s" % pad_text)
	# Walk to an unworn weapon set, pick the echo and leave a status message, then switch.
	armoury.select_person(1)
	await process_frame
	await process_frame
	var other: ArmouryScreen.Card = null
	for card: ArmouryScreen.Card in armoury._cards:
		if card.slot == ArmouryScreen.WEAPONS and not card.worn and not card.locked:
			other = card
	_expect(other != null, "the echo has an owned weapon set that is not worn")
	other.grab_focus()
	await process_frame
	var compare_before: String = armoury._compare.get_text()
	_expect(compare_before.contains("RT") or compare_before.contains("LT"), "the comparison names the pad's button: %s" % compare_before)
	var locked: ArmouryScreen.Card = armoury._cards.filter(func(c: ArmouryScreen.Card) -> bool: return c.locked)[0]
	armoury._pressed(locked)
	_expect(not armoury.status.is_empty(), "pressing a locked piece leaves a status message")
	var status_before: String = armoury.status
	other.grab_focus()
	await process_frame
	InputPrompt.set_device(InputPrompt.Device.KEYBOARD_MOUSE)
	await process_frame
	var keyboard_text: String = armoury._close.text + armoury.get_text()
	_expect(armoury._close.text == "Back [Esc]", "after a switch to the keyboard the button says Back [Esc]: %s" % armoury._close.text)
	_expect(keyboard_text.contains("Left click: ") and not keyboard_text.contains("RT:"), "weapon cards follow the device while the screen is open")
	_expect(armoury._compare.get_text().contains("Right click") and not armoury._compare.get_text().contains("LT"), "and so does the comparison: %s" % armoury._compare.get_text())
	_expect(armoury.person == 1 and armoury.get_viewport().gui_get_focus_owner() == other, "the person and the focus stay put")
	_expect(armoury.status == status_before and armoury._status_label.text == status_before, "the status message stays")
	armoury.status = ""
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD)
	await process_frame
	_expect(armoury._guide.text.contains("LB / RB") and not armoury._guide.text.contains("Esc"), "the footer follows the device back to the pad")
	_expect(armoury._compare.get_text().contains("LT") and not armoury._compare.get_text().contains("Right click") and armoury.person == 1 and armoury.get_viewport().gui_get_focus_owner() == other,
		"the comparison and the focus survive the switch back")
	InputPrompt.set_device(InputPrompt.Device.KEYBOARD_MOUSE)
	await process_frame
	_expect(armoury._guide.text.contains("Enter or click") and armoury._guide.text.contains("Q / E") and not armoury._guide.text.contains("LB"),
		"the keyboard footer names only keyboard keys: %s" % armoury._guide.text)
	armoury.free()
	# The pedestal.
	var pedestal := PedestalPanel.new()
	root.add_child(pedestal)
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD)
	pedestal.present(false)
	await process_frame
	_expect(pedestal._close.text == "Back (B)", "the pedestal says Back (B) with a pad: %s" % pedestal._close.text)
	_expect(pedestal._level_buttons.has(pedestal.level), "the level picked at the start is one it offers: %d" % pedestal.level)
	(pedestal._job_buttons[&"arcanist"] as Button).grab_focus()
	pedestal._pick_job(&"arcanist")
	(pedestal._level_buttons[9] as Button).grab_focus()
	InputPrompt.set_device(InputPrompt.Device.KEYBOARD_MOUSE)
	await process_frame
	_expect(pedestal._close.text == "Back [Esc]", "the pedestal follows a switch to the keyboard: %s" % pedestal._close.text)
	_expect(pedestal.visible and pedestal.job_id == &"arcanist" and pedestal.get_viewport().gui_get_focus_owner() == pedestal._level_buttons[9],
		"the pedestal keeps its choice and its focus")
	pedestal.free()
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD)


func _test_dummy_and_lent_job() -> void:
	var path := _fresh("hub_dummy.json")
	var main := await _hub(path)
	var hub: HubController = main.hub
	_die_as(main, &"arcanist", 6)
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
	var post: Vector2 = dummy.global_position
	for pushed: Array in [[&"vanguard", 12, [&"shield_bash", &"bell_breaker"]], [&"arcanist", 12, []]]:
		hub.lend_job(pushed[0], pushed[1])
		main.player.global_position = post + Vector2(-50.0, 0.0)
		main.player.set_aim_direction(Vector2.RIGHT)
		for spell_id: StringName in pushed[2]:
			var hits: int = dummy.hit_count
			var spell_pushed: SpellDefinition = SpellCatalog.get_spell(spell_id)
			if spell_id == &"shield_bash":
				SpellCasting._bash(main.player, spell_pushed, dummy)
			else:
				SpellCasting._bell_breaker(main.player, spell_pushed)
			_expect(spell_pushed.knockback > 0.0 and dummy.hit_count == hits + 1 and dummy.global_position == post, "%s hits the dummy and leaves it in place" % spell_id)
	WeaponActions.push(dummy, post + Vector2(-40.0, 0.0), 120.0)
	_expect(dummy.global_position == post, "a weapon's push leaves the dummy in place")
	_expect(dummy.sprite._rocking != null and dummy.sprite._rocking.is_running(), "but it rocks, so the push shows")
	hub.lend_job(&"vanguard", 6)
	dummy.reset_counter()
	_expect(dummy.hit_count == 0 and dummy.get_dps() == 0.0, "the counter resets")
	hub.end_lend()
	_expect(main.player.job_id == HeroProgression.JOB_NOVICE and hub.lent.is_empty(), "giving the job back restores the hero")
	_expect(main.document.to_dict() == before and main.progression.to_dict() == progression_before and main.roster.to_dict() == roster_before
		and FileAccess.get_file_as_string(path) == file_before, "the lent job and the dummy leave no trace in the build or the save")
	hub.lend_job(&"mender", 5)
	_stand_at(main, &"gate")
	hub.interact()
	_expect(not main.in_hub and main.player.job_id == HeroProgression.JOB_NOVICE, "walking out of the hub ends the lent job")
	main.free()


func _test_hub_is_calm() -> void:
	var path := _fresh("hub_calm.json")
	var main := await _hub(path)
	var hub: HubController = main.hub
	_die_as(main, &"vanguard", 6)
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
	_die_as(main, &"vanguard", 6)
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


## A save from before the level change loads into a hub that says so, once.
func _test_levelling_notice() -> void:
	var path := _fresh("hub_levelling.json")
	DirAccess.make_dir_recursive_absolute(TEST_ROOT)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string("res://tests/fixtures/save_v3_played.json"))
	file.close()
	var main := await _hub(path)
	var hub: HubController = main.hub
	_expect(main.roster.party.is_empty() and main.roster.candidate == null and not main.resolution_screen.visible,
		"the old heroes are released and nothing waits at the Echo Stones")
	_expect(main.document.owned_equipment.size() == 8 and bool(hub.gate_info()["open"]), "gear is kept and the Gate is open")
	for frame in 3:
		await process_frame
	_expect(hub.current_message() == HubRules.MSG_NOTICE and hub._hint.visible and hub._hint.text == main.LEVELLING_NOTICE,
		"the hub says what happened: %s" % hub._hint.text)
	var line_rect := hub._hint.get_global_rect()
	_expect(_covered(hub, line_rect).is_empty() and line_rect.position.x >= 0.0 and line_rect.end.x <= 1280.0,
		"the notice fits and covers nothing: %s %s" % [line_rect, _covered(hub, line_rect)])
	_stand_at(main, &"armoury")
	_expect(hub.current_message() == HubRules.MSG_STATION and not hub._hint.visible, "a station's card outranks it")
	main.player.global_position = HubWorld.SPAWN
	hub._update_near()
	_expect(hub.current_message() == HubRules.MSG_NOTICE and hub._hint.visible, "and it comes back")
	_stand_at(main, &"gate")
	_expect(hub.interact() and main.hub_notice.is_empty(), "leaving the hub puts the notice away")
	main.free()
	main = await _hub(path)
	_expect(main.hub_notice.is_empty() and main.hub.current_message() != HubRules.MSG_NOTICE, "it is not said again")
	main.free()


func _fresh(file: String) -> String:
	var path := TEST_ROOT + file
	for suffix: String in ["", ".tmp", ".corrupt", ".v3"]:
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
