extends SceneTree

const MainScene := preload("res://src/main/main.tscn")
const SAVE_PATH := "user://test_saves/pause_menu.json"

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	root.size = Vector2i(1280, 720)
	await _test_open_controls_and_resume()
	_test_exclusive_modals()
	_test_warning()
	await _test_quit_to_title()
	if _failures.is_empty():
		print("Pause menu, modal ownership and quit-to-title tests passed.")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _main(path := "") -> Node:
	var main := MainScene.instantiate()
	main.save_path = path
	root.add_child(main)
	current_scene = main
	return main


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


func _test_open_controls_and_resume() -> void:
	var main := _main()
	var menu: Control = main.pause_menu
	await process_frame
	_key(KEY_ESCAPE)
	_expect(paused and menu.visible and menu.resume.has_focus(), "Esc pauses and focuses Resume")
	main.player.dodge_cooldown_left = 0.4
	await physics_frame
	await physics_frame
	_expect(is_equal_approx(main.player.dodge_cooldown_left, 0.4), "simulation stops")
	_key(KEY_DOWN)
	_pad(JOY_BUTTON_A)
	_expect(paused and menu.guide.visible and menu.back.has_focus(), "Controls opens with Back focused")
	await process_frame
	await process_frame
	var panel: Control = menu.guide.get_node("Panel")
	var guide_rect := panel.get_global_rect()
	var sheet_row := false
	for label: Label in menu.columns.find_children("*", "Label", true, false):
		if label.text == "Character sheets":
			var row := label.get_parent()
			sheet_row = row.get_child(1).text == "C" and row.get_child(2).text == "Back"
		_expect(guide_rect.encloses(label.get_global_rect()), "Controls fits " + label.text)
	_expect(sheet_row, "Controls lists the keyboard and pad character sheet bindings")
	_expect(
		Rect2(Vector2.ZERO, root.size).encloses(guide_rect)
		and guide_rect.encloses(menu.back.get_global_rect())
		and menu.columns.get_global_rect().end.y < menu.back.get_global_rect().position.y,
		"Controls and Back fit in the viewport without overlap"
	)
	_key(KEY_ESCAPE)
	_expect(paused and not menu.guide.visible and menu.controls.has_focus(), "Esc backs out of Controls")
	menu.get_node("Menu/Quit").pressed.emit()
	_expect(
		paused and menu.confirm.visible and menu.leave.text == "Quit game"
		and menu.get_node("Confirm/Cancel").has_focus(), "Quit game defaults to Back"
	)
	_pad(JOY_BUTTON_B)
	_expect(paused and menu.menu.visible and not menu.confirm.visible, "B cancels exit without resuming")
	_pad(JOY_BUTTON_START)
	_expect(not paused and not menu.visible, "Start resumes from the menu")
	_pad(JOY_BUTTON_START)
	_expect(paused and menu.visible and menu.resume.has_focus(), "Start opens with fresh focus")
	_key(KEY_ENTER)
	_expect(not paused and not menu.visible, "Resume releases the pause")
	paused = true
	_key(KEY_ESCAPE)
	main._resume_run()
	_expect(paused and not menu.visible, "the menu cannot take or release an unrelated pause")
	paused = false
	main.free()


## Esc and Start are the panel's way out while it is open: they close it without
## choosing and never open the pause menu from behind it.
func _expect_choice_blocked(main: Node, label: String) -> void:
	var before: Array = main._pending_choice_subjects()
	_expect(paused and main.choice_modal.visible and not before.is_empty(), "the panel is open for " + label)
	_key(KEY_ESCAPE)
	_expect(
		not paused and not main.choice_modal.visible and not main.pause_menu.visible
		and main._pending_choice_subjects() == before,
		"Esc closes the panel for %s without choosing or pausing" % label
	)
	main.open_level_up()
	_pad(JOY_BUTTON_START)
	_expect(
		not paused and not main.choice_modal.visible and not main.pause_menu.visible
		and main._pending_choice_subjects() == before,
		"Start closes it too, for %s" % label
	)
	main.open_level_up()
	_expect(paused and main.choice_modal.visible, "and the panel opens again for %s" % label)


func _test_exclusive_modals() -> void:
	var main := _main()
	main.debug_grant_experience(200)
	main.open_level_up()
	_expect_choice_blocked(main, "attribute choice")
	main.choice_modal.active.buttons[0].pressed.emit()
	_expect_choice_blocked(main, "job advancement")
	main.choice_modal.active.buttons[1].pressed.emit()
	main.apply_scenario(&"vanguard", &"mender", 4, &"")
	main.debug_grant_experience(100)
	main.open_level_up()
	main.choice_modal.active.buttons[0].pressed.emit()
	_expect(main.choice_modal.title.text.begins_with("ECHO 1"), "extension fixture opens")
	_expect_choice_blocked(main, "echo history extension")
	main.choice_modal.active.buttons[1].pressed.emit()
	_expect(paused and main.choice_modal.visible and main._pending_choice_count() == 0, "answering all choices leaves the sheets open")
	_key(KEY_ESCAPE)
	_expect(not paused and not main.choice_modal.visible and not main.pause_menu.visible, "Esc then closes them and resumes combat")
	main._on_player_defeated()
	_key(KEY_ESCAPE)
	_expect(not main.pause_menu.visible, "pause cannot interrupt the deferred defeat transition")
	main._start_next_run()
	var screen: ResolutionScreen = main.resolution_screen
	screen.end_input_guard()
	_key(KEY_1)
	_expect(not screen._mcp_state()["selected"].is_empty(), "roster selection is active")
	_key(KEY_ESCAPE)
	_pad(JOY_BUTTON_START)
	_expect(
		paused and screen.visible and not main.pause_menu.visible and not screen.can_start()
		and screen._mcp_state()["selected"].is_empty() and main.document.pending,
		"Esc still cancels selection and neither key skips the mandatory roster decision"
	)
	main.free()
	paused = false


func _test_warning() -> void:
	var main := _main()
	main.apply_scenario(&"vanguard", &"mender", 5, &"bell_court")
	_pad(JOY_BUTTON_START)
	_expect(paused and main.trial_banner.visible and main.pause_menu.visible, "the countdown can be paused")
	_key(KEY_ESCAPE)
	_expect(not paused and main.encounter_director.state == EncounterDirector.STATE_WARNING, "and goes on where it was")
	main.encounter_director.state = EncounterDirector.STATE_ACTIVE
	main._update_trial_hud()
	_key(KEY_ESCAPE)
	_expect(paused and main.pause_menu.visible, "active Trial permits pause")
	_key(KEY_ESCAPE)
	_expect(not paused and not main.pause_menu.visible, "Esc resumes the Trial")
	main.free()


func _test_quit_to_title() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	var main := _main(SAVE_PATH)
	main.apply_scenario(&"vanguard", &"mender", 4, &"")
	main._save_progress(false)
	var before := FileAccess.get_file_as_string(SAVE_PATH)
	main.debug_grant_experience(100)
	main.open_level_up()
	main.choice_modal.active.buttons[0].pressed.emit()
	main.choice_modal.active.buttons[1].pressed.emit()
	_expect(main.roster.party[0].replay_progression().level == 5, "run has an unsaved extension")
	main.close_level_up()
	_key(KEY_ESCAPE)
	var menu: Control = main.pause_menu
	menu.get_node("Menu/Title").pressed.emit()
	_expect(paused and menu.confirm.visible and menu.leave.text == "Quit to title", "title exit needs confirmation")
	_key(KEY_ESCAPE)
	_expect(paused and menu.get_node("Menu/Title").has_focus(), "cancel returns to the same button")
	menu.get_node("Menu/Title").pressed.emit()
	menu.leave.pressed.emit()
	await process_frame
	await process_frame
	_expect(
		not paused and current_scene != null and current_scene.scene_file_path == "res://src/ui/title_screen.tscn",
		"confirmed quit returns to an unpaused title"
	)
	_expect(not before.is_empty() and FileAccess.get_file_as_string(SAVE_PATH) == before, "no mid-run save")
	if current_scene != null and current_scene.name == &"TitleScreen":
		current_scene.controls.pressed.emit()
		_expect(current_scene.guide.visible, "the title still opens the shared controls guide")
		_key(KEY_ESCAPE)
		_expect(not current_scene.guide.visible and current_scene.controls.has_focus(), "title regains focus")
	DirAccess.remove_absolute(SAVE_PATH)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
