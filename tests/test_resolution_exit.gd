extends SceneTree
## Roster resolution: the opening input guard (the death-click bug), saving and
## restoring an open decision through the title, the wording of the fallen
## summary, and the discard and zones-full messages.

const MainScene := preload("res://src/main/main.tscn")
const TEST_ROOT := "user://test_saves/"
const COMBAT_ACTIONS := ResolutionScreen.COMBAT_ACTIONS

var _failures: Array[String] = []
var _checks := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_death_click_reproduction_and_guard()
	_test_guard_waits_for_release()
	_test_guard_covers_every_button_and_key()
	_test_title_round_trip()
	_test_discard_round_trip_and_commit_saves()
	_test_esc_cancels_before_title()
	_test_zones_full_messages()
	_test_discard_messages()
	_test_fallen_line_and_levels()
	_test_killed_by_line()

	_release_all()
	paused = false
	if _failures.is_empty():
		print("Resolution exit and input tests passed (10 cases, %d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


## Hero 7's death at 07:21: rapid attack clicks, and the pointer is over row 5
## (a memorial hero) when the screen opens.
func _test_death_click_reproduction_and_guard() -> void:
	var main := _resolution_main(&"mender", 5, [&"vanguard", &"arcanist"], 2, [&"mender", &"vanguard"], 2, 0, true)
	var screen: ResolutionScreen = main.resolution_screen
	_expect(not screen.input_ready(), "a freshly opened screen is guarded")
	screen.row_buttons[4].pressed.emit()
	_expect(
		screen._mcp_state()["selected"] == "" and not screen.get_outcome_text().begins_with("Moving"),
		"a click on row 5 right after the screen opens selects nothing: %s" % screen.get_outcome_text()
	)
	screen._process(0.2)
	screen.row_buttons[4].pressed.emit()
	_expect(screen._mcp_state()["selected"] == "", "0.2 s after death the guard still holds")
	# Without the guard (the old behaviour) the same click picks the memorial hero.
	screen.end_input_guard()
	screen.row_buttons[4].pressed.emit()
	_expect(
		screen._mcp_state()["selected"] == "memorial:1" and screen.get_outcome_text().begins_with("Moving Hero 4"),
		"unguarded, the same click selects the memorial hero (the reported bug): %s" % screen.get_outcome_text()
	)
	main.free()
	paused = false


func _test_guard_waits_for_release() -> void:
	var main := _resolution_main(&"mender", 5, [&"vanguard"], 1, [&"arcanist"], 1, 0, true)
	var screen: ResolutionScreen = main.resolution_screen
	Input.action_press(&"basic_attack")
	_expect(ResolutionScreen.combat_input_held(), "the helper sees a held attack")
	for step in 20:
		screen._process(0.1)
	_expect(not screen.input_ready(), "holding attack keeps the guard up however long it lasts")
	Input.action_release(&"basic_attack")
	screen._process(0.3)
	_expect(not screen.input_ready(), "0.3 s after release is still guarded")
	screen._process(0.2)
	_expect(screen.input_ready(), "release plus the 0.4 s guard opens the screen")
	Input.action_press(&"spell_1")
	screen._process(0.1)
	_expect(screen.input_ready(), "the row-1 key (spell 1) cannot re-arm an open screen")
	Input.action_release(&"spell_1")
	screen.row_buttons[0].pressed.emit()
	_expect(screen._mcp_state()["selected"] == "candidate:0", "once open, a click selects a row")
	for action in COMBAT_ACTIONS:
		Input.action_press(action)
		screen.present(main.roster, {})
		screen._process(1.0)
		_expect(not screen.input_ready(), "holding %s keeps the guard up" % action)
		Input.action_release(action)
	main.free()
	paused = false


func _test_guard_covers_every_button_and_key() -> void:
	var main := _resolution_main(&"mender", 5, [&"vanguard"], 1, [&"arcanist"], 1, 1, true)
	var screen: ResolutionScreen = main.resolution_screen
	var title_requests: Array[int] = []
	_disconnect_title(main)
	screen.title_requested.connect(func() -> void: title_requests.append(1))
	screen.present(main.roster, {"anchors": 1})
	screen.discard_button.pressed.emit()
	_expect(screen._mcp_state()["pending_kind"] == "", "the Discard button does nothing while guarded")
	_key(screen, KEY_X)
	_expect(screen._mcp_state()["pending_kind"] == "", "X does nothing while guarded")
	screen.discard()
	screen.confirm_button.pressed.emit()
	_expect(main.roster.candidate != null and screen.anchors == 1, "the Confirm button does nothing while guarded")
	_key(screen, KEY_ENTER)
	_expect(main.roster.candidate != null and screen.anchors == 1, "Enter does nothing while guarded")
	screen.cancel()
	screen.select_row(Roster.ZONE_CANDIDATE, 0)
	screen.select_row(Roster.ZONE_PARTY, 0)
	screen.confirm_button.pressed.emit()
	_expect(main.roster.candidate != null, "Confirm cannot commit a pending loss while guarded")
	screen.cancel()
	screen.cancel_button.pressed.emit()
	screen.title_button.pressed.emit()
	_key(screen, KEY_T)
	_key(screen, KEY_ESCAPE)
	_expect(title_requests.is_empty(), "no title request leaves a guarded screen")
	screen.end_input_guard()
	screen.discard_button.pressed.emit()
	_expect(screen._mcp_state()["pending_kind"] == "discard", "the Discard button works once the guard is released")
	screen.confirm_button.pressed.emit()
	_expect(main.roster.candidate == null and screen.anchors == 0, "so does Confirm")
	main.free()
	paused = false

	main = _resolution_main(&"", 2, [&"vanguard"], 1, [&"arcanist"], 1, 0, true)
	screen = main.resolution_screen
	screen.present(main.roster, {})
	screen.start_button.pressed.emit()
	_expect(screen.visible and paused, "the Start button does nothing while guarded")
	_key(screen, KEY_ENTER)
	_expect(screen.visible, "Enter does not start a guarded screen")
	screen.end_input_guard()
	screen.start_button.pressed.emit()
	_expect(not screen.visible and not paused, "the Start button works once the guard is released")
	main.free()
	paused = false


func _test_title_round_trip() -> void:
	var path := TEST_ROOT + "exit_title.json"
	_cleanup(path)
	var main := _main(path)
	_expect(_apply(main, 1), "resolution scenario builds with a save file")
	var screen: ResolutionScreen = main.resolution_screen
	screen.end_input_guard()
	# A harmless swap made on this screen, before leaving.
	screen.select_row(Roster.ZONE_PARTY, 0)
	_expect(screen.select_row(Roster.ZONE_MEMORIAL, 0) == ResolutionScreen.RESULT_COMMITTED, "party and memorial swap")
	var swapped_party := _ids(main.roster.party)
	var swapped_memorial := _ids(main.roster.memorial)
	var saved := _load_document(path)
	_expect(
		saved != null and saved.pending and saved.pending_anchors == 1
		and _ids(saved.roster.party) == swapped_party and _ids(saved.roster.memorial) == swapped_memorial
		and saved.roster.candidate != null,
		"a committed swap is saved at once with the resolution still pending"
	)
	_expect(
		screen.title_requested.is_connected(main._on_resolution_title_requested),
		"Main handles the title request"
	)
	# One more selection in progress: Return to title drops it, keeps the rest.
	screen.select_row(Roster.ZONE_CANDIDATE, 0)
	_disconnect_title(main)
	var requested: Array[int] = []
	screen.title_requested.connect(func() -> void: requested.append(1))
	_expect(screen.request_title() and requested.size() == 1, "request_title emits")
	screen._refresh()
	var before := _snapshot(screen)
	_expect(screen._mcp_state()["selected"] == "", "leaving drops a selection that was in progress")
	_expect(main._save_open_resolution(), "Main saves the open resolution on exit")
	_free_main(main)

	main = _main(path)
	screen = main.resolution_screen
	var after := _snapshot(screen)
	_expect(
		screen.visible and paused and main.document.pending
		and after["candidate"] == before["candidate"]
		and after["party"] == before["party"]
		and after["memorial"] == before["memorial"]
		and after["anchors"] == before["anchors"]
		and after["rows"] == before["rows"],
		"Continue reopens the same decision: before %s, after %s" % [before, after]
	)
	_expect(
		screen.title_label.text == "HERO 3 HAS FALLEN" and screen.get_text().contains("Saved where you left off"),
		"the restored screen names the waiting hero: %s" % screen.title_label.text
	)
	screen.end_input_guard()
	screen.select_row(Roster.ZONE_CANDIDATE, 0)
	screen.select_row(Roster.ZONE_MEMORIAL, 0)
	_expect(screen.select_row(Roster.ZONE_MEMORIAL, 0) == ResolutionScreen.RESULT_COMMITTED and screen.start(), "the restored decision resolves and starts")
	var done := _load_document(path)
	_expect(done != null and not done.pending and done.pending_anchors == 0, "starting clears pending")
	_free_main(main)
	_cleanup(path)


func _test_discard_round_trip_and_commit_saves() -> void:
	var path := TEST_ROOT + "exit_discard.json"
	_cleanup(path)
	var main := _main(path)
	_apply(main, 1)
	var screen: ResolutionScreen = main.resolution_screen
	screen.end_input_guard()
	screen.discard()
	_expect(screen.discard() == ResolutionScreen.RESULT_COMMITTED, "the Anchor is spent on the discard")
	# Close the window now: nothing else runs.
	var saved := _load_document(path)
	_expect(
		saved != null and saved.pending and saved.roster.candidate == null and saved.pending_anchors == 0
		and _ids(saved.roster.party) == ["hero-1"],
		"a discard is saved at once: pending set, candidate gone, Anchor spent"
	)
	_free_main(main)
	main = _main(path)
	screen = main.resolution_screen
	_expect(
		screen.visible and main.roster.candidate == null and screen.anchors == 0 and screen.can_start()
		and not screen.discard_box.visible,
		"a closed window reopens the screen with the discard already paid for"
	)
	_free_main(main)
	_cleanup(path)


func _test_esc_cancels_before_title() -> void:
	var main := _resolution_main(&"mender", 5, [&"vanguard"], 1, [&"arcanist"], 1, 0)
	var screen: ResolutionScreen = main.resolution_screen
	_disconnect_title(main)
	var requested: Array[int] = []
	screen.title_requested.connect(func() -> void: requested.append(1))
	_key(screen, KEY_1)
	_key(screen, KEY_ESCAPE)
	_expect(requested.is_empty() and screen._mcp_state()["selected"] == "", "Esc cancels a selection and does not leave")
	_key(screen, KEY_1)
	_key(screen, KEY_2)
	_expect(screen._mcp_state()["pending_kind"] == "move", "a loss is pending")
	_key(screen, KEY_ESCAPE)
	_expect(requested.is_empty() and screen._mcp_state()["pending_kind"] == "", "Esc cancels a pending loss first")
	_key(screen, KEY_ESCAPE)
	_expect(requested.size() == 1, "Esc on an idle screen returns to the title")
	_key(screen, KEY_T)
	_expect(requested.size() == 2, "T returns to the title")
	var before := screen._mcp_state()
	_key(screen, KEY_D)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_Y
	pad.pressed = true
	_expect(not screen._pad_input(pad) and before == screen._mcp_state() and not screen.has_node("Center/Panel/Margin/Content/Strip/Details"),
		"D and Y no longer toggle a separate breakdown")
	main.free()
	paused = false


func _test_zones_full_messages() -> void:
	var main := _resolution_main(&"mender", 5, [&"vanguard"], 1, [&"arcanist"], 1, 0)
	var screen: ResolutionScreen = main.resolution_screen
	_expect(
		screen.get_outcome_text().contains("Both zones are full") and screen.get_outcome_text().contains("replaces a hero"),
		"full zones are announced up front: %s" % screen.get_outcome_text()
	)
	screen.select_row(Roster.ZONE_CANDIDATE, 0)
	_expect(screen.get_outcome_text().contains("is lost for good"), "selecting the candidate repeats that a slot's hero is lost")
	screen.select_row(Roster.ZONE_MEMORIAL, 0)
	_expect(
		screen.get_outcome_text().contains("Hero 2 will be lost for good") and _ids(main.roster.memorial) == ["hero-2"],
		"the displaced hero is named before confirmation: %s" % screen.get_outcome_text()
	)
	main.free()
	paused = false

	main = _resolution_main(&"mender", 5, [&"vanguard"], 2, [], 1, 0)
	_expect(
		not main.resolution_screen.get_outcome_text().contains("replaces"),
		"a free slot does not warn about replacement"
	)
	main.free()
	paused = false


func _test_discard_messages() -> void:
	var main := _resolution_main(&"mender", 5, [&"vanguard"], 1, [&"arcanist"], 1, 0)
	var screen: ResolutionScreen = main.resolution_screen
	screen.discard()
	_expect(
		screen.get_outcome_text().contains("needs an Echo Anchor") and screen.get_outcome_text().contains("Clear a Trial to earn one"),
		"discarding without an Anchor says how to get one: %s" % screen.get_outcome_text()
	)
	main.free()
	paused = false

	main = _resolution_main(&"mender", 5, [&"vanguard"], 1, [&"arcanist"], 1, 1)
	screen = main.resolution_screen
	_expect(
		screen.discard_button.text == "Discard Hero 3 [X]"
		and not screen.discard_button.disabled
		and screen.discard_note.visible and screen.discard_note.text == "Costs 1 Echo Anchor, you have 1",
		"with an Anchor the Discard button is enabled and shows 1 held: %s" % screen.discard_button.text
	)
	screen.discard()
	_expect(
		not screen.discard_box.visible and screen.confirm_button.visible
		and screen.confirm_button.text == "Confirm discard [Enter]",
		"Confirm takes the Discard button's place while a discard is armed"
	)
	_expect(screen.cancel() and screen.discard_box.visible, "Cancel brings the Discard button back")
	main.free()
	paused = false


func _test_fallen_line_and_levels() -> void:
	_expect(ResolutionScreen.with_article("Arcanist") == "an Arcanist", "an before a vowel")
	_expect(ResolutionScreen.with_article("Mender") == "a Mender", "a before a consonant")
	_expect(
		ResolutionScreen.fallen_line("Hero 10", "Arcanist", "Slinger dart") == "Hero 10 fell as an Arcanist. Killed by Slinger dart.",
		"the fallen line"
	)
	_expect(ResolutionScreen.fallen_line("Hero 4", "Vanguard", "") == "Hero 4 fell as a Vanguard.", "no cause, no clause")
	_expect(ResolutionScreen.reached_note(12, 11) == "Reached 12 · recorded 11 · 1 choice unspent", "reached note, one choice")
	_expect(ResolutionScreen.reached_note(13, 11) == "Reached 13 · recorded 11 · 2 choices unspent", "reached note, two choices")
	_expect(ResolutionScreen.reached_note(11, 11) == "", "no note when the levels match")

	var main := MainScene.instantiate()
	main.save_path = ""
	root.add_child(main)
	var hero: HeroProgression = main._build_scenario_progression(&"arcanist", 11)
	hero.grant_experience(HeroProgression.xp_to_reach(12) - HeroProgression.xp_to_reach(11))
	main.progression = hero
	main.run_number = 10
	main._on_enemy_dealt_damage(&"slinger", main.player, 14.0)
	main._start_next_run()
	var screen: ResolutionScreen = main.resolution_screen
	_expect(
		hero.level == 12 and screen.visible
		and screen.summary_label.text == "Hero 10 fell as an Arcanist. Killed by Slinger dart."
		and screen.get_row_text(0).begins_with("[1] WAITING · Hero 10 · Arcanist · Lv 11\nReached 12"),
		"the screen explains the death: %s | %s" % [screen.summary_label.text, screen.get_row_text(0)]
	)
	_expect(
		screen.row_buttons[0].accessibility_name.contains("Reached 12 · recorded 11 · 1 choice unspent")
		and screen.row_buttons[1].accessibility_name.contains("Reached") == false,
		"the candidate row carries the reached/recorded note"
	)
	main.free()
	paused = false


func _test_killed_by_line() -> void:
	var main := MainScene.instantiate()
	main.save_path = ""
	root.add_child(main)
	main.player.invulnerability_time_left = 0.0
	var enemy := EnemyCatalog.instantiate(&"slinger")
	main.add_child(enemy)
	enemy._deal_damage(main.player, 5.0)
	_expect(main._last_hero_damage_source == &"slinger", "a real enemy hit records its id through dealt_damage")
	enemy.dealt_damage.emit(&"hexcaller", main.player, 0.0)
	_expect(main._last_hero_damage_source == &"slinger", "a hit that dealt nothing is ignored")
	var bystander := Node.new()
	enemy.dealt_damage.emit(&"brute", bystander, 30.0)
	bystander.free()
	_expect(main._last_hero_damage_source == &"slinger", "damage to anyone but the hero is ignored")
	enemy.dealt_damage.emit(&"hexcaller", main.player, 20.0)
	_expect(main._last_hero_damage_source == &"hexcaller", "the last source wins")
	_expect(ResolutionScreen.cause_label(&"hexcaller") == "Hexcaller field", "Hexcaller reads as a field")
	_expect(ResolutionScreen.cause_label(&"brute") == "Brute slam", "Brute reads as a slam")
	_expect(ResolutionScreen.cause_label(&"mystery") == "Mystery", "unknown enemies fall back to their id")
	_expect(ResolutionScreen.cause_label(&"") == "", "no source, no label")
	main.progression = main._build_scenario_progression(&"mender", 5)
	main._start_next_run()
	_expect(
		main.resolution_screen.summary_label.text.ends_with("Killed by Hexcaller field.")
		and main._last_hero_damage_source == &"",
		"the cause shows once and then resets: %s" % main.resolution_screen.summary_label.text
	)
	main.free()
	paused = false


func _snapshot(screen: ResolutionScreen) -> Dictionary:
	var state := screen._mcp_state()
	return {
		"candidate": state["candidate"],
		"party": state["party"],
		"memorial": state["memorial"],
		"anchors": state["anchors"],
		"rows": state["rows"],
	}


func _resolution_main(
	fallen_job: StringName, fallen_level: int, party_jobs: Array[StringName], party_slot_count: int,
	memorial_jobs: Array[StringName], memorial_slot_count: int, anchor_count: int,
	guarded := false
) -> Node:
	var main := MainScene.instantiate()
	main.party_slots = party_slot_count
	root.add_child(main)
	var party_levels: Array[int] = []
	_expect(
		main.apply_resolution_scenario(
			fallen_job, fallen_level, party_jobs, party_levels, memorial_jobs, memorial_slot_count, anchor_count, 5
		),
		"resolution scenario builds"
	)
	if not guarded:
		main.resolution_screen.end_input_guard()
	return main


func _apply(main: Node, anchor_count: int) -> bool:
	var party_jobs: Array[StringName] = [&"vanguard"]
	var memorial_jobs: Array[StringName] = [&"arcanist"]
	var party_levels: Array[int] = []
	return main.apply_resolution_scenario(&"mender", 5, party_jobs, party_levels, memorial_jobs, 1, anchor_count, 5)


func _main(path: String) -> Node:
	var main := MainScene.instantiate()
	main.save_path = path
	root.add_child(main)
	return main


## The real title handler changes scene; tests call `_save_open_resolution`.
func _disconnect_title(main: Node) -> void:
	for connection in main.resolution_screen.title_requested.get_connections():
		main.resolution_screen.title_requested.disconnect(connection["callable"])


func _load_document(path: String) -> SaveDocument:
	var loaded := SaveStore.new(path).load_document()
	return loaded["document"] as SaveDocument if loaded["status"] == &"ok" else null


func _cleanup(path: String) -> void:
	for suffix: String in ["", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)


func _free_main(main: Node) -> void:
	paused = false
	main.free()


func _key(screen: ResolutionScreen, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = true
	screen._unhandled_input(event)


func _ids(records: Array[HeroRecord]) -> Array[String]:
	var ids: Array[String] = []
	for record in records:
		ids.append(record.runtime_id)
	return ids


func _release_all() -> void:
	for action in COMBAT_ACTIONS:
		Input.action_release(action)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
