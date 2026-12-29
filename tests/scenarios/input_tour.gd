extends "res://tests/scenarios/scenario_launcher.gd"
## Plays the real game with injected mouse button, key and pad events, for checks a
## headless test cannot make: button handling, HUD and effects in motion. Each job plays
## with the mouse (click casting, then Quick casting) and then again with a pad. Prints
## one line per step with what the input did, then the number of failed checks.
##
##   godot --path . --fixed-fps 60 --write-movie /tmp/tour.avi \
##     res://tests/scenarios/input_tour.tscn -- --job=mender

const ENEMIES: Array[StringName] = [&"drifter", &"slinger", &"skitter", &"drifter"]
const OTHERS := {
	&"vanguard": [&"mender", &"arcanist"],
	&"arcanist": [&"vanguard", &"mender"],
	&"mender": [&"vanguard", &"arcanist"],
}

var _main: Node
var _hero: HeroActor
var _failures := 0
var _frame := 0


func _ready() -> void:
	var job := &"mender"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--job="):
			job = StringName(arg.trim_prefix("--job="))
	player_job = job
	echo_jobs.assign(OTHERS[job])
	party_slots = 2
	level = 6
	enemy_population = 0
	debug_enemies = ENEMIES
	player_health_fraction = 0.6
	echo_health_fraction = 0.6
	super()
	_main = get_node("Main")
	_hero = _main.player
	_hero.spell_feedback.connect(func(text: String) -> void: print("      says: ", text))
	_play()


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame > 3600:
		print("TOUR stalled")
		get_tree().quit(99)


func _play() -> void:
	await _wait(50)
	var slots: Array[StringName] = _hero.get_spell_slots()
	print("TOUR %s spells %s loadout %s" % [_hero.job_id, slots, _hero.weapon_loadout])
	_point_at(_nearest())
	await _wait(2)
	var aim := _hero.aim_direction.angle_to(_hero.global_position.direction_to(_nearest().global_position))
	_check(absf(aim) < 0.2, "the hero aims at the aim point")

	for i in 2:
		var button: MouseButton = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT][i]
		var weapon := _hero.weapon_loadout[i]
		_mouse(button, true)
		var fired := 0
		var last := 0.0
		for _n in 90:
			var enemy := _nearest()
			if enemy != null:
				_point_at(enemy)
			await _wait(1)
			var left: float = _hero.attack_cooldowns.get(weapon, 0.0)
			fired += int(left > last)
			last = left
		_mouse(button, false)
		_check(fired >= 2, "holding %s repeats %s (%d attacks in 1.5 s)" % [["left", "right"][i], weapon, fired])
		await _wait(20)

	for slot in 2:
		await _try_spell(slot, SpellCatalog.get_spell(slots[slot]))
	await _wait(60)
	for slot in 2:
		await _try_cancel(slot, SpellCatalog.get_spell(slots[slot]))
	_hero.click_casting = false
	for slot in 2:
		await _try_quick_spell(slot, SpellCatalog.get_spell(slots[slot]))
	_hero.click_casting = true
	await _wait(60)

	var echo: EchoActor = _main.echoes[0]
	var before := echo.get_strategy()
	await _tap(KEY_E)
	_check(echo.get_strategy() != before, "E changes strategy (%s to %s)" % [before, echo.get_strategy()])
	await _wait(60)
	await _tap(KEY_Q)
	_check(echo.get_strategy() == EchoActor.STRATEGY_HOLD, "Q holds")
	await _wait(60)
	await _tap(KEY_R)
	await _wait(30)
	await _tap(KEY_C)
	_check(get_tree().paused, "C opens the sheets")
	await _wait(60)
	await _tap(KEY_ESCAPE)
	_check(not get_tree().paused, "Esc closes the sheets")
	await _wait(20)
	await _pad_tour(slots)
	await _tap(KEY_F10)
	await _wait(60)
	print("TOUR done, failures: %d" % _failures)
	get_tree().quit(_failures)


## Click casting: the key arms, the left click casts, nothing attacks.
func _try_spell(slot: int, spell: SpellDefinition) -> void:
	_refresh_enemies()
	_hero.spell_cooldowns.erase(spell.id)
	_hero.health = _hero.max_health * 0.5
	_hero.attack_cooldowns.clear()
	var key := KEY_1 + slot as Key
	_point_for(spell)
	await _wait(2)
	await _tap(key)
	_check((_hero.targeting_slot == slot) == spell.is_aimed(), "%s: the key arms only an aimed spell" % spell.id)
	for step in 30:
		if step == 29 and spell.targeting == SpellDefinition.TARGET_ENEMY:
			_refresh_enemies()
		_point_for(spell)
		await _wait(1)
	if spell.is_aimed():
		_check(_hero.get_spell_cooldown_left(spell.id) <= 0.0, "%s: nothing is cast while armed" % spell.id)
		_mouse(MOUSE_BUTTON_LEFT, true)
		await _wait(3)
		_mouse(MOUSE_BUTTON_LEFT, false)
	await _wait(3)
	_check(_hero.get_spell_cooldown_left(spell.id) > 0.0, "%s: the click casts" % spell.id)
	_check(_hero.targeting_slot < 0 and not _attack_spent(), "%s: and neither stays armed nor attacks" % spell.id)
	await _wait(80)


## Quick casting: hold to aim, release to cast.
func _try_quick_spell(slot: int, spell: SpellDefinition) -> void:
	_refresh_enemies()
	_hero.spell_cooldowns.erase(spell.id)
	_hero.health = _hero.max_health * 0.5
	var key := KEY_1 + slot as Key
	_point_for(spell)
	await _wait(2)
	_key(key, true)
	await _wait(2)
	_check((_hero.targeting_slot == slot) == spell.is_aimed(), "%s: Quick aims only an aimed spell" % spell.id)
	for step in 30:
		if step == 29 and spell.targeting == SpellDefinition.TARGET_ENEMY:
			_refresh_enemies()
		_point_for(spell)
		await _wait(1)
	_key(key, false)
	await _wait(3)
	_check(_hero.get_spell_cooldown_left(spell.id) > 0.0, "%s: Quick casts on release" % spell.id)
	await _wait(80)


func _attack_spent() -> bool:
	for weapon: StringName in _hero.attack_cooldowns:
		if float(_hero.attack_cooldowns[weapon]) > 0.0:
			return true
	return false


func _try_cancel(slot: int, spell: SpellDefinition) -> void:
	if not spell.is_aimed():
		return
	_refresh_enemies()
	_hero.spell_cooldowns.erase(spell.id)
	_hero.health = _hero.max_health * 0.5
	_hero.attack_cooldowns.clear()
	var key := KEY_1 + slot as Key
	_point_for(spell)
	await _tap(key)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await _wait(15)
	var spent := _hero.get_spell_cooldown_left(spell.id) > 0.0
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await _wait(3)
	_check(not spent and not _attack_spent() and _hero.targeting_slot < 0, "%s: right click cancels without casting or attacking" % spell.id)
	await _tap(key)
	_key(KEY_ESCAPE, true)
	await _wait(2)
	_key(KEY_ESCAPE, false)
	_check(_hero.targeting_slot < 0 and not get_tree().paused, "%s: Esc cancels without pausing" % spell.id)
	await _tap(key)
	await _tap(key)
	_check(_hero.targeting_slot < 0, "%s: the same key cancels" % spell.id)
	await _wait(10)


## The same jobs again with a pad: sticks, triggers, face buttons and the d-pad.
func _pad_tour(slots: Array[StringName]) -> void:
	_refresh_enemies()
	_hero.spell_aim_override = null
	_pad_button(JOY_BUTTON_A, true)
	await _wait(1)
	_pad_button(JOY_BUTTON_A, false)
	_check(InputPrompt.device == InputPrompt.Device.GAMEPAD, "PAD: the pad is the device in use")
	var start := _hero.global_position
	await _stick(JOY_AXIS_LEFT_X, 1.0, 30)
	await _stick(JOY_AXIS_LEFT_X, 0.0, 5)
	_check(_hero.global_position.distance_to(start) > 20.0, "PAD: the left stick moves")
	_refresh_enemies()
	await _stick(JOY_AXIS_RIGHT_X, 1.0, 5)
	await _stick(JOY_AXIS_RIGHT_X, 0.0, 2)
	_check(_hero.aim_direction.dot(Vector2.RIGHT) > 0.7, "PAD: the right stick aims")
	for i in 2:
		var axis: JoyAxis = [JOY_AXIS_TRIGGER_RIGHT, JOY_AXIS_TRIGGER_LEFT][i]
		var weapon := _hero.weapon_loadout[i]
		_stick_value(axis, 1.0)
		var fired := 0
		var last := 0.0
		for _n in 90:
			var left: float = _hero.attack_cooldowns.get(weapon, 0.0)
			fired += int(left > last)
			last = left
			await _wait(1)
		_stick_value(axis, 0.0)
		_check(fired >= 2, "PAD: holding %s repeats %s (%d attacks)" % [["RT", "LT"][i], weapon, fired])
		await _wait(20)
	var buttons: Array[JoyButton] = [JOY_BUTTON_X, JOY_BUTTON_Y]
	for slot in 2:
		var spell := SpellCatalog.get_spell(slots[slot])
		_refresh_enemies()
		_hero.spell_cooldowns.erase(spell.id)
		_hero.health = _hero.max_health * 0.5
		_hero.attack_cooldowns.clear()
		await _tap_pad(buttons[slot])
		_check((_hero.targeting_slot == slot) == spell.is_aimed(), "PAD %s: the button arms only an aimed spell" % spell.id)
		await _stick(JOY_AXIS_RIGHT_X, 0.6, 10)
		await _stick(JOY_AXIS_RIGHT_X, 0.0, 20)
		if spell.is_aimed():
			_stick_value(JOY_AXIS_TRIGGER_LEFT, 1.0)
			await _wait(3)
			_stick_value(JOY_AXIS_TRIGGER_LEFT, 0.0)
			_check(_hero.targeting_slot < 0 and _hero.get_spell_cooldown_left(spell.id) <= 0.0 and not _attack_spent(), "PAD %s: LT cancels without casting or attacking" % spell.id)
			_hero.health = _hero.max_health * 0.5
			await _tap_pad(buttons[slot])
			await _wait(30)
			_refresh_enemies()
			await _wait(2)
			_stick_value(JOY_AXIS_TRIGGER_RIGHT, 1.0)
			await _wait(3)
			_stick_value(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		await _wait(3)
		_check(_hero.get_spell_cooldown_left(spell.id) > 0.0, "PAD %s: RT casts" % spell.id)
		_check(not _attack_spent(), "PAD %s: and the pull does not attack %s" % [spell.id, _hero.attack_cooldowns])
		await _wait(80)
	var echo: EchoActor = _main.echoes[0]
	var before := echo.get_strategy()
	await _tap_pad(JOY_BUTTON_DPAD_UP)
	_check(echo.get_strategy() != before, "PAD: D-pad up changes strategy")
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	_check(echo.get_strategy() == EchoActor.STRATEGY_HOLD, "PAD: D-pad down holds")
	await _tap_pad(JOY_BUTTON_LEFT_STICK)
	await _tap_pad(JOY_BUTTON_BACK)
	_check(get_tree().paused, "PAD: Back opens the sheets")
	await _wait(40)
	await _tap_pad(JOY_BUTTON_B)
	_check(not get_tree().paused, "PAD: B closes them")
	await _tap_pad(JOY_BUTTON_START)
	_check(get_tree().paused, "PAD: Start pauses")
	await _wait(40)
	await _tap_pad(JOY_BUTTON_START)
	_check(not get_tree().paused, "PAD: Start resumes")


func _pad_button(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap_pad(button: JoyButton) -> void:
	_pad_button(button, true)
	await _wait(3)
	_pad_button(button, false)
	await _wait(3)


func _stick_value(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _stick(axis: JoyAxis, value: float, frames: int) -> void:
	_stick_value(axis, value)
	await _wait(frames)


func _point_for(spell: SpellDefinition) -> void:
	if spell.targeting == SpellDefinition.TARGET_FRIEND:
		_point(_hero.global_position + Vector2(6, 6))
		return
	var enemy := _nearest()
	if enemy != null:
		_point_at(enemy)


## The echoes kill things quickly; keep something nearby to aim at.
func _refresh_enemies() -> void:
	if get_tree().get_nodes_in_group(&"enemies").size() < 3:
		_spawn_debug_enemies(_main.get_node("Enemies"))
	var enemy := _nearest()
	if enemy != null:
		enemy.spawn_grace = 0.0
		enemy.global_position = _hero.global_position + Vector2(70, -20)


func _nearest() -> EnemyActor:
	var best: EnemyActor
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyActor
		if enemy == null or enemy.is_defeated or enemy.is_queued_for_deletion():
			continue
		if best == null or _hero.global_position.distance_to(enemy.global_position) < _hero.global_position.distance_to(best.global_position):
			best = enemy
	return best


func _point_at(target: Node2D) -> void:
	_point(target.global_position)


## The engine reads the desktop pointer for the cursor position, so the tour sets
## the aim point instead of moving the real mouse.
func _point(world: Vector2) -> void:
	_hero.spell_aim_override = world


func _mouse(button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _tap(key: Key) -> void:
	_key(key, true)
	await _wait(3)
	_key(key, false)
	await _wait(3)


func _wait(frames: int) -> void:
	for _n in frames:
		await get_tree().physics_frame


func _check(ok: bool, what: String) -> void:
	_failures += int(not ok)
	print("%5d %s %s" % [_frame, "ok  " if ok else "FAIL", what])
