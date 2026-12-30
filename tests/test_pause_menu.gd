extends SceneTree

const MainScene := preload("res://src/main/main.tscn")
const TitleScene := preload("res://src/ui/title_screen.tscn")
const CONFIG := "user://test_menu_settings.cfg"
const SAVE_PATH := "user://test_saves/pause_menu.json"

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	root.size = Vector2i(1280, 720)
	await _test_open_controls_and_resume()
	await _test_guide_layout()
	await _test_options()
	await _test_five_sizes()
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
			var index := label.get_index()
			sheet_row = row.get_child(index + 1).text == "C" and row.get_child(index + 2).text == "Back"
		_expect(guide_rect.encloses(label.get_global_rect()), "Controls fits " + label.text)
	_check_guide(menu)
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


func _test_guide_layout() -> void:
	var main := _main()
	main._pause_run()
	var menu: Control = main.pause_menu
	for size_index in HudSettings.SIZES.size():
		main.hud.settings.size_index = size_index
		for full: bool in [false, true]:
			if full != main.hud.settings.full:
				main.hud.toggle_detail()
			main.hud.refresh(0.0)
			for click: bool in [false, true]:
				main.hud.settings.click_casting = click
				menu.controls.pressed.emit()
				for device in [InputPrompt.Device.KEYBOARD_MOUSE, InputPrompt.Device.GAMEPAD]:
					InputPrompt.set_device(device)
					await process_frame
					await process_frame
					_check_guide(menu)
					_expect(menu.back.text.contains(InputPrompt.for_action(&"ui_cancel")), "guide follows the active device")
				menu.back.pressed.emit()
	main.free()
	paused = false


func _check_guide(menu: Control) -> void:
	var panel: Rect2 = menu.guide.get_node("Panel").get_global_rect()
	_expect(Rect2(Vector2.ZERO, root.size).encloses(panel), "Controls fits the viewport")
	_expect(panel.encloses(menu.back.get_global_rect()) and panel.encloses(menu._hud_note.get_global_rect()),
		"Controls footer and Back stay within the panel")
	_expect(menu.columns.get_global_rect().end.y < menu._hud_note.global_position.y
		and menu._hud_note.get_global_rect().end.y < menu.back.global_position.y, "footer has space above and below")
	var previous_end := 0.0
	for grid: GridContainer in menu.columns.get_children():
		_expect(grid.columns == 3 and grid.global_position.x > previous_end, "Controls has two separate grids")
		previous_end = grid.get_global_rect().end.x
		var labels: Array[String] = []
		for cell: Label in grid.get_children():
			labels.append(cell.text)
			_expect(panel.encloses(cell.get_global_rect()) and cell.get_theme_font_size(&"font_size") >= 19,
				"legible guide text inside the panel for " + cell.text)
			var index := cell.get_index()
			var header := grid.get_child(index % 3) as Label
			_expect(cell.global_position.x == header.global_position.x, "aligned column for " + cell.text)
			if index % 3 != 0:
				var previous := grid.get_child(index - 1) as Label
				_expect(previous.get_global_rect().end.x + 12 <= cell.global_position.x, "gap before " + cell.text)
			if index >= 3:
				var above := grid.get_child(index - 3) as Label
				_expect(above.get_global_rect().end.y < cell.global_position.y, "gap above " + cell.text)
		_expect(labels.count("Keys · Mouse") == 1 and labels.count("Controller") == 1, "one header per half")
		if grid.get_index() == 1:
			_expect(labels.has("Echoes") and labels.has("Sheets"), "short section titles")
	_expect(menu._hud_note.text.contains("Options"), "the guide points to Options")


func _click(button: Button) -> void:
	var event := InputEventMouseButton.new()
	event.position = button.get_global_rect().get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _button_names(menu: Control) -> Array[String]:
	var names: Array[String] = []
	for child in menu.menu.get_children():
		if child is Button:
			names.append(child.text)
	return names


func _test_options() -> void:
	DirAccess.remove_absolute(CONFIG)
	var initial := HudSettings.new(CONFIG)
	initial.hints_seen.append(&"controls")
	initial.save()
	var title := TitleScene.instantiate()
	root.add_child(title)
	title.show_preferences(HudSettings.new(CONFIG))
	await process_frame
	_expect(_button_names(title) == ["Play", "Controls", "Options", "Quit"], "short title menu")
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_A)
	var options: Control = title.options
	_expect(options.visible and options.rows[&"size_index"].has_focus(), "title opens Options")
	for direction: JoyButton in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_RIGHT,
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT]:
		_pad(direction)
		_pad(JOY_BUTTON_DPAD_DOWN)
	_expect(options.back.has_focus(), "Back is reachable after the six settings")
	await process_frame
	await process_frame
	_expect(options.back.text.contains("(B)"), "pad back prompt")
	_pad(JOY_BUTTON_B)
	_expect(title.options_button.has_focus() and not options.visible, "B returns to Options on the title")
	title.free()

	# Load a fresh instance from the same isolated file before RunHud.setup.
	var main := MainScene.instantiate()
	main.save_path = ""
	main.get_node("HUD").settings = HudSettings.new(CONFIG)
	root.add_child(main)
	current_scene = main
	await process_frame
	var menu: Control = main.pause_menu
	var saved: HudSettings = main.hud.settings
	_expect(saved.size_index == 1 and saved.full and not main.hud.feedback.enabled
		and saved.camera_near and CameraDistance.of(main.player).near
		and not main.player.click_casting and not main.player.rumble_enabled, "title settings reach a new run")
	_expect(saved.hints_seen == [&"controls"], "changing all six settings preserves seen tips")
	_key(KEY_ESCAPE)
	_expect(_button_names(menu) == ["Resume", "Controls", "Options", "Quit to title", "Quit game"], "short pause menu")
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	options = menu.options
	await process_frame
	await process_frame
	_expect(options.visible and options.back.text.contains("[Esc]"), "keyboard back prompt")
	var expected := ["✓ Small", "✓ Full", "✓ Near", "✓ Off", "✓ Quick", "✓ Off"]
	for row: HBoxContainer in options.rows.values():
		var marked: Array[String] = []
		for button: Button in row.find_children("*", "Button", false, false):
			if button.button_pressed:
				marked.append(button.text)
		_expect(marked == [expected.pop_front()], "exactly one persisted value marked in " + row.name)
	_key(KEY_F10)
	_expect(paused and not saved.full and options.rows[&"full"].get_child(1).button_pressed, "F10 updates open Options")
	_click(options.rows[&"size_index"].get_child(4))
	_expect(HudSettings.new(CONFIG).size_index == 3 and is_equal_approx(main.hud.ui_scale, 1.14),
		"a click jumps to Large, saves and resizes behind the menu")
	_click(options.rows[&"click_casting"].get_child(1))
	_expect(main.player.click_casting and options.help.text.contains("click the target"), "mouse selects Click casting")
	_click(options.rows[&"click_casting"].get_child(1))
	_expect(main.player.click_casting and options.rows[&"click_casting"].get_child(1).button_pressed, "reselect keeps the mark")
	_key(KEY_ESCAPE)
	_expect(paused and menu.options_button.has_focus() and not options.visible, "Esc backs out without resuming")
	_key(KEY_F10)
	_key(KEY_ENTER)
	_expect(paused and options.rows[&"full"].get_child(2).button_pressed, "Options reflects F10 from Pause")
	_click(options.back)
	_expect(paused and menu.options_button.has_focus(), "clicking Back restores focus")
	_key(KEY_ESCAPE)
	main.free()
	paused = false
	DirAccess.remove_absolute(CONFIG)


func _test_five_sizes() -> void:
	var title := TitleScene.instantiate()
	title.get_node("Options").sizes = ["Auto", "Small", "Normal", "Large", "Extra large"]
	root.add_child(title)
	title.show_preferences(HudSettings.new(""))
	title.options_button.pressed.emit()
	_key(KEY_LEFT)
	await process_frame
	await process_frame
	var row: HBoxContainer = title.options.rows[&"size_index"]
	_expect(row.get_child_count() == 6 and row.get_child(5).text == "✓ Extra large", "left wraps to the fifth size")
	var panel: Control = title.options.get_node("Panel")
	_expect(Rect2(Vector2.ZERO, root.size).encloses(panel.get_global_rect()), "Options fits the viewport")
	for child: Control in row.get_children():
		_expect(panel.get_global_rect().encloses(child.get_global_rect())
			and child.size.x >= child.get_combined_minimum_size().x, "size and its mark fit " + child.text)
	_key(KEY_RIGHT)
	_expect(row.get_child(1).button_pressed, "right wraps to Auto")
	title.free()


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
	main.apply_scenario(&"vanguard", &"mender", 6, &"")
	main.debug_grant_experience(HeroProgression.xp_to_next(6))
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
	main.apply_scenario(&"vanguard", &"mender", 6, &"")
	main._save_progress(false)
	var before := FileAccess.get_file_as_string(SAVE_PATH)
	main.debug_grant_experience(HeroProgression.xp_to_next(6))
	main.open_level_up()
	main.choice_modal.active.buttons[0].pressed.emit()
	main.choice_modal.active.buttons[1].pressed.emit()
	_expect(main.roster.party[0].replay_progression().level == 7, "run has an unsaved extension")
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
