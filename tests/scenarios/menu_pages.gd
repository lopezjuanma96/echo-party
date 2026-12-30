extends Node
## MENU_PAGE=title, title_options, pause, pause_options or controls. MENU_PAD=1 for pad prompts.


func _ready() -> void:
	var page := OS.get_environment("MENU_PAGE")
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD if OS.get_environment("MENU_PAD") == "1" else InputPrompt.Device.KEYBOARD_MOUSE)
	var menu: Control
	if page.begins_with("pause"):
		var main := preload("res://src/main/main.tscn").instantiate()
		main.save_path = ""
		add_child(main)
		main.apply_scenario(&"vanguard", &"mender", 5, &"")
		await get_tree().process_frame
		await get_tree().process_frame
		main._pause_run()
		menu = main.pause_menu
	else:
		menu = preload("res://src/ui/title_screen.tscn").instantiate()
		add_child(menu)
	if page.ends_with("options"):
		menu.options_button.pressed.emit()
		if page == "pause_options":
			menu.options.rows[&"click_casting"].grab_focus()
	elif page == "controls":
		menu.controls.pressed.emit()
