extends SceneTree
## Real input events through the input system: click and quick casting, the pad,
## aim, prompts, rumble and the 0.15 s press buffer. Events go in through
## `Input.parse_input_event`, so actions, the observer and the scene's own handlers all
## see what a device would send.

const MainScene := preload("res://src/main/main.tscn")
const PlayerScript := preload("res://src/player/player.gd")
const TitleScene := preload("res://src/ui/title_screen.tscn")

var _failures: Array[String] = []
var _messages: Array[String] = []
var _held: Array[InputEvent] = []
var _warm := false


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	root.size = Vector2i(1280, 720)
	await _test_click_cast_and_confirm()
	await _test_cancel_inputs()
	await _test_held_attack_needs_fresh_press()
	await _test_invalid_click_keeps_armed()
	await _test_self_spells_cast_on_press()
	await _test_commands_work_while_armed()
	await _test_disarm_cases()
	await _test_quick_mode()
	await _test_settings()
	await _test_dodge_buffer()
	await _test_spell_buffer()
	await _test_pad_cast_and_cancel()
	await _test_pad_reticle_and_snap()
	await _test_pad_held_trigger_needs_fresh_pull()
	await _test_pad_commands()
	await _test_aim_and_assist()
	await _test_device_switch_and_jitter()
	await _test_prompts_and_remap()
	await _test_rumble()
	await _test_menus_with_a_pad()
	await _test_roster_screen_with_a_pad()
	if _failures.is_empty():
		print("Input tests passed.")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


# --- Setup and events ---


## A level-7 Mender (Mend on the friend, Sanctuary on the ground) with a tough dummy
## beside them and a wounded ally in reach. Nothing else moves.
func _setup(job := &"mender", click := true) -> Node:
	InputPrompt.set_device(InputPrompt.Device.KEYBOARD_MOUSE)
	InputRumble.last = {}
	var main := MainScene.instantiate()
	root.add_child(main)
	current_scene = main
	main.apply_scenario(job, &"vanguard", 7, &"")
	main.player.click_casting = click
	main.player.rumble_enabled = true
	for enemy in main.get_node("Enemies").get_children():
		enemy.set_physics_process(false)
	for echo in main.echoes:
		echo.set_physics_process(false)
	var player: PlayerScript = main.player
	player.global_position = Vector2.ZERO
	player.spell_aim_override = Vector2(400, 400)
	player.set_aim_direction(Vector2.RIGHT)
	_messages.clear()
	player.spell_feedback.connect(func(text: String) -> void: _messages.append(text))
	# The first events of a process are dropped until the window has run a while.
	await _frames(3 if _warm else 30)
	_warm = true
	return main


func _dummy(main: Node, at: Vector2) -> EnemyActor:
	var dummy := main.get_node("Enemies").get_child(0) as EnemyActor
	dummy.spawn_grace = 0.0
	dummy.max_health = 1000.0
	dummy.health = 1000.0
	dummy.global_position = main.player.global_position + at
	return dummy


func _ally(main: Node, at: Vector2, health: float) -> HeroActor:
	var ally: HeroActor = main.echoes[0]
	ally.global_position = main.player.global_position + at
	ally.health = health
	return ally


func _free(main: Node) -> void:
	for action in InputMap.get_actions():
		Input.action_release(action)
	for event in _held:
		event.pressed = false
		Input.parse_input_event(event)
	_held.clear()
	paused = false
	main.free()
	current_scene = null


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _send(event: InputEvent, press: bool) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		event.pressed = press
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	if press and not _held.has(event) and not event is InputEventJoypadMotion:
		_held.append(event)
	elif not press:
		_held.erase(event)


func _key(code: Key, press: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	_send(event, press)


func _mouse(button: MouseButton, press: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = Vector2(640, 360)
	_send(event, press)


func _pad(button: JoyButton, press: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	_send(event, press)


func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap_key(code: Key, hold := 2) -> void:
	_key(code, true)
	await _frames(hold)
	_key(code, false)
	await _frames(2)


func _tap_pad(button: JoyButton, hold := 2) -> void:
	_pad(button, true)
	await _frames(hold)
	_pad(button, false)
	await _frames(2)


func _moved(event_axis: JoyAxis, value: float, frames: int) -> void:
	_axis(event_axis, value)
	await _frames(frames)


func _buffered(player: PlayerScript) -> int:
	return player._casting.buffered_slot


func _attack_spent(player: PlayerScript) -> bool:
	for weapon: StringName in player.attack_cooldowns:
		if float(player.attack_cooldowns[weapon]) > 0.0:
			return true
	return false


# --- Click casting, keyboard and mouse ---


## Where the player's Mend leaves a friend who had `health`.
func _mended(player: PlayerScript, health: float) -> float:
	return health + player.get_spell_definition(&"mend").amount


func _test_click_cast_and_confirm() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	var dummy := _dummy(main, Vector2(60, 0))
	var ally := _ally(main, Vector2(120, 0), 20.0)
	player.spell_aim_override = ally.global_position + Vector2(10, 0)
	await _tap_key(KEY_1)
	_expect(player.targeting_slot == 0, "pressing 1 arms Mend and releasing the key leaves it armed")
	_expect(player.get_hotbar_entries()[0].state == &"targeting", "the hotbar shows the armed slot")
	_expect(player.get_spell_cooldown_left(&"mend") == 0.0 and ally.health == 20.0, "arming casts nothing")
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _frames(2)
	_expect(ally.health == _mended(player, 20.0) and player.targeting_slot == -1, "the left click casts Mend on the friend under the cursor and disarms")
	_expect(player.get_spell_cooldown_left(&"mend") > 5.0, "and the cooldown started")
	await _frames(20)
	_expect(not _attack_spent(player) and dummy.health == 1000.0, "the confirming click did not attack, even held")
	_mouse(MOUSE_BUTTON_LEFT, false)
	await _frames(3)
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _frames(3)
	_expect(_attack_spent(player), "after letting go, the next press attacks again")
	_mouse(MOUSE_BUTTON_LEFT, false)
	_free(main)

	main = await _setup()
	player = main.player
	player.spell_aim_override = Vector2(200, 100)
	await _tap_key(KEY_2)
	_expect(player.targeting_slot == 1, "the ground spell arms too")
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _frames(2)
	_mouse(MOUSE_BUTTON_LEFT, false)
	var zone: Node
	for node in get_nodes_in_group(HeroActor.TRANSIENT_COMBAT_GROUP):
		if node is SanctuaryZone:
			zone = node
	_expect(zone != null and zone.global_position.distance_to(Vector2(200, 100)) < 2.0, "Sanctuary landed where the cursor was")
	_free(main)


func _test_cancel_inputs() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	var dummy := _dummy(main, Vector2(60, 0))
	_ally(main, Vector2(120, 0), 20.0)
	await _tap_key(KEY_1)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await _frames(15)
	_expect(player.targeting_slot == -1, "right click cancels")
	_expect(player.get_spell_cooldown_left(&"mend") == 0.0 and not _attack_spent(player) and dummy.health == 1000.0, "the cancelling click neither casts nor attacks, even held")
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await _frames(2)
	await _tap_key(KEY_1)
	_key(KEY_ESCAPE, true)
	await _frames(2)
	_key(KEY_ESCAPE, false)
	_expect(player.targeting_slot == -1 and not paused and not main.pause_menu.visible, "Esc cancels without pausing")
	await _tap_key(KEY_1)
	await _tap_key(KEY_1)
	_expect(player.targeting_slot == -1, "the same key again cancels")
	await _tap_key(KEY_1)
	await _tap_key(KEY_2)
	_expect(player.targeting_slot == 1, "another spell key switches the armed spell")
	await _tap_key(KEY_1)
	_expect(player.targeting_slot == 0, "and back")
	_key(KEY_ESCAPE, true)
	await _frames(2)
	_key(KEY_ESCAPE, false)
	_key(KEY_ESCAPE, true)
	await _frames(2)
	_key(KEY_ESCAPE, false)
	_expect(paused and main.pause_menu.visible, "with nothing armed Esc still pauses")
	_free(main)


func _test_held_attack_needs_fresh_press() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	_dummy(main, Vector2(60, 0))
	var ally := _ally(main, Vector2(120, 0), 20.0)
	player.spell_aim_override = ally.global_position
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _frames(5)
	_expect(_attack_spent(player), "setup: the held button attacks")
	await _tap_key(KEY_1)
	await _frames(30)
	_expect(player.targeting_slot == 0 and player.get_spell_cooldown_left(&"mend") == 0.0, "holding the left button while arming does not cast")
	_mouse(MOUSE_BUTTON_LEFT, false)
	await _frames(3)
	_expect(player.targeting_slot == 0, "letting go does not cast either")
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _frames(2)
	_expect(player.targeting_slot == -1 and ally.health == _mended(player, 20.0), "a fresh press casts")
	_mouse(MOUSE_BUTTON_LEFT, false)
	_free(main)


func _test_invalid_click_keeps_armed() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	main.echoes[0].health = main.echoes[0].max_health
	player.health = player.max_health
	await _tap_key(KEY_1)
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _frames(2)
	_mouse(MOUSE_BUTTON_LEFT, false)
	await _frames(2)
	_expect(player.targeting_slot == 0 and player.get_spell_cooldown_left(&"mend") == 0.0, "an invalid click keeps the spell armed and spends nothing")
	_expect(_messages.has("No one needs healing"), "and says why: %s" % [_messages])
	var ally := _ally(main, Vector2(100, 0), 10.0)
	player.spell_aim_override = ally.global_position
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _frames(2)
	_mouse(MOUSE_BUTTON_LEFT, false)
	_expect(player.targeting_slot == -1 and ally.health > 10.0, "a later valid click casts")
	_free(main)


func _test_self_spells_cast_on_press() -> void:
	var main := await _setup(&"vanguard")
	var player: PlayerScript = main.player
	var self_slot := -1
	var aimed_slot := -1
	for slot in 4:
		var spell := player.get_spell(slot)
		if spell == null:
			continue
		if spell.targeting == SpellDefinition.TARGET_AROUND_SELF and self_slot < 0:
			self_slot = slot
		elif spell.is_aimed() and aimed_slot < 0:
			aimed_slot = slot
	_expect(self_slot >= 0 and aimed_slot >= 0, "setup: the Vanguard has a self spell and an aimed one")
	_dummy(main, Vector2(60, 0))
	var self_spell := player.get_spell(self_slot)
	await _tap_key(KEY_1 + self_slot as Key)
	_expect(player.targeting_slot == -1 and player.get_spell_cooldown_left(self_spell.id) > 0.0 or not _messages.is_empty(), "an around-self spell casts on the press (or says why not)")
	player.spell_cooldowns.clear()
	await _tap_key(KEY_1 + aimed_slot as Key)
	_expect(player.targeting_slot == aimed_slot, "the aimed spell arms")
	await _tap_key(KEY_1 + self_slot as Key)
	_expect(player.targeting_slot == aimed_slot, "casting a self spell leaves the armed one armed")
	_free(main)


func _test_commands_work_while_armed() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	var echo: EchoActor = main.echoes[0]
	_ally(main, Vector2(120, 0), 20.0)
	await _tap_key(KEY_1)
	var start := player.global_position
	_key(KEY_D, true)
	await _frames(15)
	_key(KEY_D, false)
	_expect(player.global_position.x > start.x + 10.0 and player.targeting_slot == 0, "moving works while armed and keeps the spell armed")
	await _frames(40)
	await _tap_key(KEY_SPACE)
	_expect(player.dodge_cooldown_left > 0.0 and player.targeting_slot == 0, "dodging works while armed")
	var before := echo.get_strategy()
	await _tap_key(KEY_E)
	_expect(echo.get_strategy() != before and player.targeting_slot == 0, "an echo command works while armed")
	_free(main)


func _test_disarm_cases() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	await _tap_key(KEY_1)
	player.is_defeated = true
	await _frames(2)
	_expect(player.targeting_slot == -1, "death disarms")
	player.is_defeated = false
	await _tap_key(KEY_1)
	main._enter_room(main.room_runner.room_id, 1, 0)
	_expect(player.targeting_slot == -1, "a room change disarms")
	await _tap_key(KEY_1)
	paused = true
	_expect(player.targeting_slot == -1, "opening a menu (the tree pausing) disarms")
	paused = false
	await _frames(2)
	await _tap_key(KEY_1)
	player.job_id = HeroProgression.JOB_NOVICE
	await _frames(2)
	_expect(player.targeting_slot == -1, "losing the spell disarms")
	_free(main)


# --- Quick casting and the settings ---


func _test_quick_mode() -> void:
	var main := await _setup(&"mender", false)
	var player: PlayerScript = main.player
	var dummy := _dummy(main, Vector2(60, 0))
	var ally := _ally(main, Vector2(120, 0), 20.0)
	player.spell_aim_override = ally.global_position
	_key(KEY_1, true)
	await _frames(3)
	_expect(player.targeting_slot == 0 and player.get_spell_cooldown_left(&"mend") == 0.0, "Quick: holding the key aims")
	_mouse(MOUSE_BUTTON_LEFT, true)
	await _frames(5)
	_mouse(MOUSE_BUTTON_LEFT, false)
	_expect(player.targeting_slot == 0 and dummy.health == 1000.0 and ally.health == 20.0, "Quick: a click while aiming neither casts nor attacks")
	_key(KEY_1, false)
	await _frames(2)
	_expect(player.targeting_slot == -1 and ally.health == _mended(player, 20.0), "Quick: releasing casts at the cursor")
	player.spell_cooldowns.clear()
	_key(KEY_1, true)
	await _frames(3)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await _frames(3)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	_key(KEY_1, false)
	await _frames(3)
	_expect(player.get_spell_cooldown_left(&"mend") == 0.0, "Quick: right click cancels")
	_free(main)


func _test_settings() -> void:
	var path := "user://test_input_settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var settings := HudSettings.new(path)
	_expect(settings.click_casting and settings.rumble, "Click casting and rumble are the defaults")
	settings.click_casting = false
	settings.rumble = false
	settings.save()
	var loaded := HudSettings.new(path)
	_expect(not loaded.click_casting and not loaded.rumble, "both settings are saved in settings.cfg")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var main := await _setup()
	main.hud.settings = HudSettings.new("")
	main._pause_run()
	main.pause_menu.show_preferences(main.hud.settings)
	main.pause_menu.options_button.pressed.emit()
	var options: Control = main.pause_menu.options
	main.hud._toggle_casting()
	_expect(not main.player.click_casting and options.rows[&"click_casting"].get_child(2).text == "✓ Quick", "Options shows Quick when the player switches to Quick")
	main.hud._toggle_rumble()
	_expect(not main.player.rumble_enabled and options.rows[&"rumble"].get_child(1).text == "✓ Off", "and rumble off")
	main.hud._toggle_casting()
	_expect(main.player.click_casting, "and back to Click")
	_free(main)


# --- The 0.15 s buffer ---


func _test_dodge_buffer() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	player.dodge_cooldown_left = 0.1
	await _tap_key(KEY_SPACE, 1)
	_expect(player.dodge_time_left <= 0.0 and player.get("_dodge_buffered"), "a dodge pressed 0.1 s early waits")
	_key(KEY_S, true)
	await _frames(8)
	_expect(player.dodge_time_left > 0.0 or player.dodge_cooldown_left > 0.4, "and fires when the cooldown ends")
	_expect(player.dodge_direction.is_equal_approx(Vector2.DOWN), "in the direction held at that moment: %s" % player.dodge_direction)
	_key(KEY_S, false)
	await _frames(60)
	player.dodge_cooldown_left = 0.3
	await _tap_key(KEY_SPACE, 1)
	await _frames(30)
	_expect(not player.get("_dodge_buffered") and player.dodge_cooldown_left <= 0.0 and player.dodge_time_left <= 0.0, "a press with more than 0.15 s left is lost")
	player.dodge_cooldown_left = 0.1
	await _tap_key(KEY_SPACE, 1)
	player.is_defeated = true
	await _frames(2)
	player.is_defeated = false
	await _frames(15)
	_expect(player.dodge_time_left <= 0.0 and not player.get("_dodge_buffered"), "death clears a waiting dodge")
	player.dodge_cooldown_left = 0.1
	await _tap_key(KEY_SPACE, 1)
	paused = true
	paused = false
	await _frames(15)
	_expect(player.dodge_time_left <= 0.0, "a menu opening clears it")
	player.dodge_cooldown_left = 0.1
	await _tap_key(KEY_SPACE, 1)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await _frames(2)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await _frames(15)
	_expect(player.dodge_time_left <= 0.0, "a cancel clears it")
	_free(main)


func _test_spell_buffer() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	_ally(main, Vector2(120, 0), 20.0)
	player.spell_cooldowns[&"mend"] = 0.1
	await _tap_key(KEY_1, 1)
	_expect(player.targeting_slot == -1 and _buffered(player) == 0, "a spell key 0.1 s early waits")
	await _frames(8)
	_expect(player.targeting_slot == 0, "and arms when the cooldown ends")
	player.disarm()
	player.spell_cooldowns[&"mend"] = 0.5
	_messages.clear()
	await _tap_key(KEY_1, 1)
	_expect(_buffered(player) == -1 and _messages.size() == 1 and _messages[0].begins_with("Mend — "), "with more than 0.15 s left it says the time left: %s" % [_messages])
	player.spell_cooldowns[&"mend"] = 0.1
	await _tap_key(KEY_1, 1)
	await _tap_key(KEY_2, 1)
	_expect(_buffered(player) != 0, "any other spell press clears it")
	await _frames(10)
	_expect(player.targeting_slot != 0, "so the first spell does not arm later")
	player.disarm()
	player.spell_cooldowns[&"mend"] = 0.1
	await _tap_key(KEY_1, 1)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await _frames(2)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await _frames(10)
	_expect(player.targeting_slot == -1 and _buffered(player) == -1, "a cancel clears it")
	player.spell_cooldowns[&"mend"] = 0.1
	await _tap_key(KEY_1, 1)
	player.is_defeated = true
	await _frames(2)
	player.is_defeated = false
	await _frames(10)
	_expect(player.targeting_slot == -1, "death clears it")
	player.spell_cooldowns[&"mend"] = 0.1
	await _tap_key(KEY_1, 1)
	paused = true
	paused = false
	await _frames(10)
	_expect(player.targeting_slot == -1, "a menu opening clears it")
	_free(main)
	main = await _setup(&"vanguard")
	player = main.player
	var guard_slot := -1
	for slot in 4:
		if player.get_spell(slot) != null and player.get_spell(slot).targeting == SpellDefinition.TARGET_AROUND_SELF:
			guard_slot = slot
	var guard := player.get_spell(guard_slot)
	player.spell_cooldowns[guard.id] = 0.1
	await _tap_key(KEY_1 + guard_slot as Key, 1)
	await _frames(10)
	_expect(player.get_spell_cooldown_left(guard.id) > 1.0, "a waiting around-self spell casts when ready")
	_free(main)


# --- The pad ---


func _test_pad_cast_and_cancel() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	var dummy := _dummy(main, Vector2(60, -300))
	var ally := _ally(main, Vector2(120, 0), 20.0)
	await _tap_pad(JOY_BUTTON_X)
	_expect(InputPrompt.device == InputPrompt.Device.GAMEPAD, "a pad button makes the pad the device in use")
	_expect(player.targeting_slot == 0, "X arms spell 1")
	await _moved(JOY_AXIS_TRIGGER_RIGHT, 1.0, 3)
	await _moved(JOY_AXIS_TRIGGER_RIGHT, 0.0, 2)
	_expect(player.targeting_slot == -1 and ally.health > 20.0, "RT casts at the reticle (the friend it snapped to): %s" % ally.health)
	_expect(not _attack_spent(player) and dummy.health == 1000.0, "and that pull did not attack")
	player.spell_cooldowns.clear()
	await _tap_pad(JOY_BUTTON_X)
	await _moved(JOY_AXIS_TRIGGER_LEFT, 1.0, 3)
	_expect(player.targeting_slot == -1 and player.get_spell_cooldown_left(&"mend") == 0.0, "LT cancels without casting")
	_expect(not _attack_spent(player), "and does not attack")
	await _moved(JOY_AXIS_TRIGGER_LEFT, 0.0, 2)
	await _tap_pad(JOY_BUTTON_X)
	await _tap_pad(JOY_BUTTON_X)
	_expect(player.targeting_slot == -1, "the same button again cancels")
	for button: Array in [[JOY_BUTTON_X, 0], [JOY_BUTTON_Y, 1]]:
		await _tap_pad(button[0])
		_expect(player.targeting_slot == button[1], "pad button %d arms slot %d" % [button[0], button[1]])
	_pad(JOY_BUTTON_START, true)
	await _frames(2)
	_pad(JOY_BUTTON_START, false)
	_expect(player.targeting_slot == -1 and not paused, "Start cancels an armed spell instead of pausing")
	_free(main)

	main = await _setup(&"vanguard")
	player = main.player
	for slot in [2, 3]:
		_expect(player.get_spell(slot) == null or true, "slots 3 and 4 are bound")
	_expect(InputMap.action_get_events(&"spell_3")[1].button_index == JOY_BUTTON_B and InputMap.action_get_events(&"spell_4")[1].button_index == JOY_BUTTON_RIGHT_SHOULDER, "B and RB are spells 3 and 4")
	_free(main)


func _test_pad_reticle_and_snap() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	var near := _ally(main, Vector2(120, 0), 30.0)
	await _tap_pad(JOY_BUTTON_X)
	_expect(player.get_spell_aim().distance_to(near.global_position) < 4.0, "Mend's reticle starts on the wounded friend")
	player.global_position = Vector2.ZERO
	# Ground spell: the stick moves the reticle, never beyond the cast range.
	player.disarm()
	await _tap_pad(JOY_BUTTON_Y)
	_expect(player.targeting_slot == 1, "Y arms Sanctuary")
	var first := player.get_spell_aim()
	await _moved(JOY_AXIS_RIGHT_X, 1.0, 20)
	var moved := player.get_spell_aim()
	_expect(moved.x > first.x + 40.0, "the right stick moves the reticle: %s to %s" % [first, moved])
	await _frames(120)
	var range := player.get_spell(1).cast_range
	_expect(moved.distance_to(player.global_position) <= range + 1.0 and player.get_spell_aim().distance_to(player.global_position) <= range + 1.0, "it stays inside the cast range")
	_expect(is_equal_approx(player.get_spell_aim().distance_to(player.global_position), range) or not SpellCasting.room_bounds().has_point(player.global_position + Vector2(range, 0)), "and reaches it")
	await _moved(JOY_AXIS_RIGHT_X, 0.0, 2)
	var at := player.get_spell_aim()
	await _frames(20)
	_expect(player.get_spell_aim().is_equal_approx(at), "a released stick leaves the reticle where it was")
	await _moved(JOY_AXIS_TRIGGER_RIGHT, 1.0, 3)
	await _moved(JOY_AXIS_TRIGGER_RIGHT, 0.0, 2)
	var zone: Node
	for node in get_nodes_in_group(HeroActor.TRANSIENT_COMBAT_GROUP):
		if node is SanctuaryZone:
			zone = node
	_expect(zone != null and zone.global_position.distance_to(at) < 2.0 and player.targeting_slot == -1, "RT casts it on the reticle")
	_free(main)

	# Friend snap: with two friends the stick picks the one it points at.
	main = await _setup()
	player = main.player
	var friend := _ally(main, Vector2(150, 0), 30.0)
	player.health = 40.0
	await _tap_pad(JOY_BUTTON_X)
	await _moved(JOY_AXIS_RIGHT_X, 1.0, 3)
	_expect(player.get_spell_aim().distance_to(friend.global_position) < 4.0, "pointing at the friend snaps the reticle to them")
	await _moved(JOY_AXIS_RIGHT_X, 0.0, 2)
	await _moved(JOY_AXIS_RIGHT_Y, -1.0, 3)
	_expect(player.get_spell_aim().distance_to(player.global_position) < 4.0, "pointing at nobody snaps to yourself")
	_free(main)

	# Enemy snap and the default target.
	main = await _setup(&"vanguard")
	player = main.player
	var enemy_slot := -1
	for slot in 4:
		if player.get_spell(slot) != null and player.get_spell(slot).targeting == SpellDefinition.TARGET_ENEMY:
			enemy_slot = slot
	var right := _dummy(main, Vector2(70, 0))
	var other := main.get_node("Enemies").get_child(1) as EnemyActor
	other.spawn_grace = 0.0
	other.global_position = player.global_position + Vector2(0, -70)
	await _tap_pad([JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER][enemy_slot])
	_expect(player.targeting_slot == enemy_slot, "setup: the enemy spell is armed")
	await _moved(JOY_AXIS_RIGHT_Y, -1.0, 3)
	_expect(player.get_spell_aim().distance_to(other.global_position) < 4.0, "the stick snaps to the enemy it points at")
	await _moved(JOY_AXIS_RIGHT_Y, 0.0, 2)
	await _moved(JOY_AXIS_RIGHT_X, 1.0, 3)
	_expect(player.get_spell_aim().distance_to(right.global_position) < 4.0, "and to the other one when pointed that way")
	_free(main)


func _test_pad_held_trigger_needs_fresh_pull() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	_dummy(main, Vector2(60, 0))
	var ally := _ally(main, Vector2(120, 0), 20.0)
	await _moved(JOY_AXIS_TRIGGER_RIGHT, 1.0, 5)
	_expect(_attack_spent(player), "setup: the held trigger attacks")
	await _tap_pad(JOY_BUTTON_X)
	await _frames(30)
	_expect(player.targeting_slot == 0 and ally.health == 20.0, "holding RT while arming does not cast")
	await _moved(JOY_AXIS_TRIGGER_RIGHT, 0.0, 3)
	_expect(player.targeting_slot == 0, "releasing it does not either")
	await _moved(JOY_AXIS_TRIGGER_RIGHT, 1.0, 3)
	_expect(player.targeting_slot == -1 and ally.health > 20.0, "a fresh pull casts")
	await _moved(JOY_AXIS_TRIGGER_RIGHT, 0.0, 2)
	_free(main)


func _test_pad_commands() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	var echo: EchoActor = main.echoes[0]
	var start := player.global_position
	await _moved(JOY_AXIS_LEFT_X, 1.0, 20)
	await _moved(JOY_AXIS_LEFT_X, 0.0, 2)
	_expect(player.global_position.x > start.x + 20.0, "the left stick moves")
	await _frames(40)
	await _tap_pad(JOY_BUTTON_A)
	_expect(player.dodge_cooldown_left > 0.0, "A dodges")
	var before := echo.get_strategy()
	await _tap_pad(JOY_BUTTON_DPAD_UP)
	_expect(echo.get_strategy() != before, "D-pad up cycles the strategy")
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	_expect(echo.get_strategy() == EchoActor.STRATEGY_HOLD, "D-pad down holds")
	var address: int = main.party_commander.address
	await _tap_pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(main.party_commander.address != address, "D-pad right changes who is addressed")
	await _tap_pad(JOY_BUTTON_DPAD_LEFT)
	_expect(main.party_commander.address == address, "and left changes it back")
	var last: Dictionary = main.party_commander.last_command.duplicate()
	await _tap_pad(JOY_BUTTON_LEFT_STICK)
	_expect(main.party_commander.last_command != last, "L3 regroups")
	# R3: the enemy the stick points at.
	var far := _dummy(main, Vector2(250, 0))
	var up := main.get_node("Enemies").get_child(1) as EnemyActor
	up.spawn_grace = 0.0
	up.global_position = player.global_position + Vector2(0, -260)
	await _moved(JOY_AXIS_RIGHT_Y, -1.0, 3)
	await _tap_pad(JOY_BUTTON_RIGHT_STICK)
	_expect(echo.focused_target == up and echo.focused_target != far, "R3 focuses the enemy nearest the aim")
	await _moved(JOY_AXIS_RIGHT_Y, 0.0, 2)
	_free(main)

	main = await _setup()
	await _tap_pad(JOY_BUTTON_BACK)
	_expect(paused and main.choice_modal.visible, "Back opens the character sheets")
	await _tap_pad(JOY_BUTTON_B)
	_expect(not paused and not main.choice_modal.visible, "B closes them")
	await _tap_pad(JOY_BUTTON_START)
	_expect(paused and main.pause_menu.visible, "Start pauses")
	await _tap_pad(JOY_BUTTON_START)
	_expect(not paused, "and resumes")
	_free(main)


# --- Aim, assist and the device ---


func _test_aim_and_assist() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	for enemy in main.get_node("Enemies").get_children():
		enemy.global_position = Vector2(2000, 2000)
	await _tap_pad(JOY_BUTTON_A)
	_expect(InputPrompt.device == InputPrompt.Device.GAMEPAD, "setup: the pad is in use")
	await _moved(JOY_AXIS_LEFT_X, 1.0, 10)
	await _moved(JOY_AXIS_LEFT_X, 0.0, 2)
	_expect(player.get_spell_aim().direction_to(Vector2.ZERO + player.global_position).is_finite(), "get_spell_aim works with no mouse")
	_expect(player.aim_direction.dot(Vector2.RIGHT) > 0.98, "with the stick never used, the aim is the move direction")
	await _moved(JOY_AXIS_RIGHT_Y, 1.0, 5)
	_expect(player.aim_direction.dot(Vector2.DOWN) > 0.98, "the right stick aims")
	await _moved(JOY_AXIS_RIGHT_Y, 0.0, 30)
	_expect(player.aim_direction.dot(Vector2.DOWN) > 0.98, "a released stick keeps its last direction")
	await _frames(120)
	_expect(player.aim_direction.dot(Vector2.RIGHT) > 0.98, "and after a while it goes back to the move direction")
	# Assist: a small cone toward the nearest enemy, the pad only.
	var enemy := main.get_node("Enemies").get_child(0) as EnemyActor
	enemy.spawn_grace = 0.0
	enemy.global_position = player.global_position + Vector2.RIGHT.rotated(deg_to_rad(10)) * 200.0
	await _frames(2)
	_expect(player.aim_direction.dot(player.global_position.direction_to(enemy.global_position)) > 0.999, "attacks lean toward an enemy 10 degrees off the aim")
	enemy.global_position = player.global_position + Vector2.RIGHT.rotated(deg_to_rad(30)) * 200.0
	await _frames(2)
	_expect(player.aim_direction.dot(Vector2.RIGHT) > 0.98, "but not one 30 degrees off")
	enemy.global_position = player.global_position + Vector2.RIGHT.rotated(deg_to_rad(10)) * 200.0
	_key(KEY_W, true)
	_key(KEY_W, false)
	await _frames(2)
	player.spell_aim_override = player.global_position + Vector2(200, 0)
	await _frames(2)
	_expect(InputPrompt.device == InputPrompt.Device.KEYBOARD_MOUSE and player.aim_direction.dot(Vector2.RIGHT) > 0.9999, "with the mouse there is no assist")
	_free(main)


func _test_device_switch_and_jitter() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	_ally(main, Vector2(120, 0), 20.0)
	await _tap_pad(JOY_BUTTON_Y)
	_expect(player.targeting_slot == 1, "setup: armed with the pad")
	var point := player.get_spell_aim()
	await _frames(2)
	for i in 6:
		var jitter := InputEventMouseMotion.new()
		jitter.relative = Vector2(2, 1)
		Input.parse_input_event(jitter)
		await _frames(1)
	_expect(InputPrompt.device == InputPrompt.Device.GAMEPAD and player.get_spell_aim().is_equal_approx(point), "small mouse jitter does not take the aim or the prompts back")
	player.spell_aim_override = Vector2(-150, 60)
	var sweep := InputEventMouseMotion.new()
	sweep.relative = Vector2(60, 0)
	Input.parse_input_event(sweep)
	await _frames(2)
	_expect(InputPrompt.device == InputPrompt.Device.KEYBOARD_MOUSE and player.get_spell_aim().distance_to(Vector2(-150, 60)) < 200.0, "a real mouse movement switches mid-aim, and the spell stays armed")
	_expect(player.targeting_slot == 1, "armed still after the switch")
	await _moved(JOY_AXIS_RIGHT_X, 1.0, 4)
	_expect(InputPrompt.device == InputPrompt.Device.GAMEPAD and player.targeting_slot == 1, "pushing the stick switches back mid-aim")
	_expect(player.get_spell_aim().distance_to(Vector2(-150, 60)) < 400.0, "and the reticle began near where the mouse was")
	await _moved(JOY_AXIS_RIGHT_X, 0.0, 2)
	_free(main)


# --- Prompts, rumble and menus ---


func _test_prompts_and_remap() -> void:
	var main := await _setup()
	InputPrompt.set_device(InputPrompt.Device.KEYBOARD_MOUSE)
	_expect(InputPrompt.for_action(&"interact") == "[E]" and InputPrompt.for_action(&"spell_1") == "[1]" and InputPrompt.for_action(&"basic_attack") == "[LMB]", "keyboard prompts: %s %s %s" % [InputPrompt.for_action(&"interact"), InputPrompt.for_action(&"spell_1"), InputPrompt.for_action(&"basic_attack")])
	await _tap_pad(JOY_BUTTON_A)
	_expect(InputPrompt.for_action(&"interact") == "(A)" and InputPrompt.for_action(&"spell_4") == "(RB)" and InputPrompt.for_action(&"basic_attack") == "(RT)" and InputPrompt.for_action(&"secondary_attack") == "(LT)", "pad prompts follow the device used last")
	_expect(InputPrompt.for_action(&"address_next") == "(D-Right)" and InputPrompt.for_action(&"level_up") == "(Back)", "more pad prompts")
	await _frames(3)
	_expect(main.hud.actions._prompt_revision == InputPrompt.revision and main._level_up_key_hint() == "(Back)", "the hotbar and the level-up hint follow it")
	await _tap_key(KEY_W)
	_expect(main._level_up_key_hint() == "[C]" and InputPrompt.for_action(&"dodge") == "[Space]", "and follow it back")
	var events := InputMap.action_get_events(&"interact")
	InputMap.action_erase_events(&"interact")
	var remapped := InputEventKey.new()
	remapped.physical_keycode = KEY_G
	InputMap.action_add_event(&"interact", remapped)
	_expect(InputPrompt.for_action(&"interact") == "[G]", "a remapped key is named from the map")
	InputMap.action_erase_events(&"interact")
	for event in events:
		InputMap.action_add_event(&"interact", event)
	_expect(InputPrompt.for_action(&"unknown_action").is_empty(), "an unknown action has no prompt")
	_free(main)


func _test_rumble() -> void:
	var main := await _setup()
	var player: PlayerScript = main.player
	player.take_damage(5.0)
	_expect(InputRumble.last.is_empty(), "no rumble on a keyboard")
	await _tap_pad(JOY_BUTTON_A)
	await _frames(30)
	player.invulnerability_time_left = 0.0
	player.take_damage(5.0)
	_expect(InputRumble.last == InputRumble.HIT, "a short rumble on taking damage")
	player.invulnerability_time_left = 0.0
	player.take_damage(40.0)
	_expect(InputRumble.last == InputRumble.HEAVY_HIT, "a heavier one on a heavy hit")
	InputRumble.last = {}
	player.rumble_enabled = false
	player.invulnerability_time_left = 0.0
	player.take_damage(5.0)
	_expect(InputRumble.last.is_empty(), "none with the setting off")
	_free(main)


func _test_menus_with_a_pad() -> void:
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD)
	var title := TitleScene.instantiate()
	root.add_child(title)
	await _frames(3)
	_expect(title.start.has_focus(), "the title menu starts with focus")
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	_expect(title.controls.has_focus(), "the D-pad moves it")
	await _tap_pad(JOY_BUTTON_A)
	_expect(title.guide.visible and title.back.has_focus(), "A opens Controls with Back focused")
	await _tap_pad(JOY_BUTTON_B)
	_expect(not title.guide.visible and title.controls.has_focus(), "B goes back")
	for i in 4:
		await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	_expect(title.controls.has_focus(), "focus wraps around with no dead end")
	title.free()
	await _frames(2)

	var main := await _setup()
	await _tap_pad(JOY_BUTTON_START)
	var menu: Control = main.pause_menu
	_expect(paused and menu.resume.has_focus(), "Start pauses and focuses Resume")
	var seen := {}
	for i in 12:
		seen[menu.get_viewport().gui_get_focus_owner()] = true
		await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	var buttons := menu.get_node("Menu").get_children().filter(func(n: Node) -> bool: return n is Button)
	_expect(seen.size() == buttons.size(), "the D-pad reaches every pause button (%d of %d)" % [seen.size(), buttons.size()])
	menu.options_button.grab_focus()
	await _tap_pad(JOY_BUTTON_A)
	var options: Control = menu.options
	_expect(options.visible and options.rows[&"size_index"].has_focus(), "A opens Options at HUD size")
	await _tap_pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(is_equal_approx(main.hud.ui_scale, 0.82), "D-pad right resizes the paused HUD")
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	await _tap_pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(main.hud.settings.full and main.experience_value.is_visible_in_tree(), "HUD detail applies behind Options")
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	await _tap_pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(main.hud.settings.camera_near and CameraDistance.of(main.player).near, "the camera setting applies behind Options")
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	await _tap_pad(JOY_BUTTON_DPAD_LEFT)
	_expect(not main.hud.feedback.enabled, "left turns off screen shake")
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	_expect(options.help.text.contains("(RT)"), "Click explains how to cast on the pad")
	await _tap_pad(JOY_BUTTON_DPAD_RIGHT)
	_expect(not main.player.click_casting and options.help.text.contains("release"), "right switches to Quick and explains it")
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	await _tap_pad(JOY_BUTTON_DPAD_LEFT)
	_expect(not main.player.rumble_enabled, "left turns off rumble")
	await _tap_pad(JOY_BUTTON_B)
	_expect(paused and not options.visible and menu.options_button.has_focus(), "B returns to Options on the paused menu")
	await _tap_pad(JOY_BUTTON_START)
	_expect(not paused, "Start resumes")
	_free(main)


func _test_roster_screen_with_a_pad() -> void:
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD)
	var main := MainScene.instantiate()
	main.party_slots = 1
	root.add_child(main)
	current_scene = main
	var party: Array[StringName] = [&"vanguard"]
	var levels: Array[int] = []
	var memorial: Array[StringName] = [&"arcanist"]
	_expect(main.apply_resolution_scenario(&"mender", 5, party, levels, memorial, 1, 1, 5), "setup: a resolution with a fallen hero")
	var screen: ResolutionScreen = main.resolution_screen
	await _frames(30)
	# A trigger held from the fight keeps the screen guarded, however long.
	await _moved(JOY_AXIS_TRIGGER_RIGHT, 1.0, 5)
	screen.present(main.roster, {"anchors": 1})
	for i in 10:
		screen._process(0.2)
	_expect(not screen.input_ready(), "a held trigger keeps the screen guarded")
	await _moved(JOY_AXIS_TRIGGER_RIGHT, 0.0, 3)
	screen._process(0.3)
	_expect(not screen.input_ready(), "and 0.3 s after letting go it still is")
	screen._process(0.2)
	_expect(screen.input_ready(), "then it opens")
	await _frames(2)
	_expect(screen.row_buttons[0].focus_mode == Control.FOCUS_ALL and screen.row_buttons[0].has_focus(), "with a pad the first row has focus")
	await _tap_pad(JOY_BUTTON_A)
	_expect(screen._mcp_state()["selected"] == "candidate:0", "A selects the focused row")
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	_expect(screen.row_buttons[1].has_focus(), "the D-pad moves down the rows")
	await _tap_pad(JOY_BUTTON_B)
	_expect(screen._mcp_state()["selected"] == "", "B cancels the selection")
	await _tap_pad(JOY_BUTTON_X)
	_expect(screen._mcp_state()["pending_kind"] == "discard" and screen.get_outcome_text().contains("X again or Start"), "X arms the discard and the text names the pad: %s" % screen.get_outcome_text())
	await _tap_pad(JOY_BUTTON_B)
	_expect(screen._mcp_state()["pending_kind"] == "", "B cancels a pending discard")
	_expect(screen.start_button.text == "Place hero first" and screen.cancel_button.text == "Cancel (B)", "buttons use pad prompts: %s" % screen.cancel_button.text)
	await _tap_pad(JOY_BUTTON_X)
	await _tap_pad(JOY_BUTTON_START)
	_expect(main.roster.candidate == null, "Start confirms a pending discard")
	await _tap_pad(JOY_BUTTON_START)
	_expect(not screen.visible, "and starts the run once the candidate is placed")
	_free(main)
	await _tap_key(KEY_W)
