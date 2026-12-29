extends SceneTree
## The two attack buttons: left click is the first loadout weapon, right click the
## second, each with its own cooldown and a short shared lockout, and the new bindings.


const MainScene := preload("res://src/main/main.tscn")
const MainScript := preload("res://src/main/main.gd")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_bindings()
	_test_two_buttons_have_independent_cooldowns()
	_test_shared_lockout()
	_test_holding_repeats_and_both_buttons_work()
	_test_no_second_weapon_and_defeat()
	_test_echo_weapon_api_still_selects_by_range()

	if _failures.is_empty():
		print("Attack button tests passed (6 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _key_codes(action: StringName) -> Array[int]:
	var codes: Array[int] = []
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			codes.append((event as InputEventKey).physical_keycode)
	return codes


func _mouse_buttons(action: StringName) -> Array[int]:
	var buttons: Array[int] = []
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton:
			buttons.append((event as InputEventMouseButton).button_index)
	return buttons


func _main(job: StringName) -> Node:
	var main := MainScene.instantiate()
	root.add_child(main)
	current_scene = main
	main.apply_scenario(job, &"mender", 5, &"")
	main.player.set_physics_process(false)
	for enemy in main.get_node("Enemies").get_children():
		enemy.set_physics_process(false)
	return main


func _free(main: Node) -> void:
	main.free()
	current_scene = null


func _dummy(main: Node, offset: Vector2, health := 1000.0) -> EnemyActor:
	var enemy := main.get_node("Enemies").get_child(0) as EnemyActor
	enemy.set_physics_process(false)
	enemy.spawn_grace = 0.0
	enemy.max_health = health
	enemy.health = health
	enemy.global_position = main.player.global_position + offset
	return enemy


func _test_bindings() -> void:
	var main := _main(&"vanguard")
	_expect(_mouse_buttons(&"basic_attack") == [MOUSE_BUTTON_LEFT], "left click is the first attack")
	_expect(_mouse_buttons(&"secondary_attack") == [MOUSE_BUTTON_RIGHT], "right click is the second attack")
	_expect(_mouse_buttons(&"echo_focus") == [MOUSE_BUTTON_MIDDLE], "echo focus moved to the middle button")
	_expect(
		_mouse_buttons(&"address_previous") == [MOUSE_BUTTON_WHEEL_UP]
		and _mouse_buttons(&"address_next") == [MOUSE_BUTTON_WHEEL_DOWN],
		"the wheel still cycles the addressed echo"
	)
	var keys := [KEY_1, KEY_2, KEY_3, KEY_4]
	for slot in 4:
		_expect(_key_codes(StringName("spell_%d" % (slot + 1))) == [keys[slot]], "spell_%d is key %d" % [slot + 1, slot + 1])
	for gone in [&"ability_1", &"weapon_slot_1", &"weapon_slot_2", &"weapon_previous", &"weapon_next"]:
		_expect(not InputMap.has_action(gone), "%s no longer exists" % gone)
	_expect(_key_codes(&"echo_strategy") == [KEY_E], "E is only the echo strategy now")
	var clash := false
	for action in InputMap.get_actions():
		if action not in [&"echo_strategy", &"interact"] and KEY_E in _key_codes(action):
			clash = true
	_expect(not clash, "no other combat action shares E (interact is the hub's)")
	_free(main)


func _test_two_buttons_have_independent_cooldowns() -> void:
	var main := _main(&"vanguard")
	var player: HeroActor = main.player
	_expect(player.weapon_loadout == [&"sword", &"lance"], "setup: Vanguard has Sword and Lance")
	_expect(player.attack_slot(0), "left click swings the Sword")
	_expect(not player.attack_slot(0), "the Sword is cooling")
	player.tick_combat(HeroActor.ATTACK_LOCKOUT)
	_expect(player.attack_slot(1), "right click thrusts the Lance while the Sword cools")
	var sword := WeaponCatalog.get_weapon(&"sword")
	var lance := WeaponCatalog.get_weapon(&"lance")
	_expect(
		is_equal_approx(float(player.attack_cooldowns[&"sword"]), sword.cooldown - HeroActor.ATTACK_LOCKOUT)
		and is_equal_approx(float(player.attack_cooldowns[&"lance"]), lance.cooldown),
		"each weapon keeps its own cooldown: %s" % player.attack_cooldowns
	)
	player.tick_combat(sword.cooldown)
	_expect(player.can_attack_with(&"sword") and not player.can_attack_with(&"lance"), "the Sword is ready before the Lance")
	_expect(player.attack_slot(0) and not player.attack_slot(1), "the Sword swings again, the Lance is still cooling")
	_free(main)


func _test_shared_lockout() -> void:
	var main := _main(&"arcanist")
	var player: HeroActor = main.player
	_expect(player.attack_slot(0), "the Wand fires")
	_expect(not player.attack_slot(1), "the Staff waits out the 0.12 s shared lockout")
	player.tick_combat(HeroActor.ATTACK_LOCKOUT - 0.01)
	_expect(not player.attack_slot(1), "still locked just before 0.12 s")
	player.tick_combat(0.01)
	_expect(player.attack_slot(1), "the Staff is allowed at 0.12 s")
	_expect(not player.attack_slot(0), "and the Wand's own cooldown still holds")
	_free(main)

	# Both buttons in one stroke land only one hit: no double damage.
	main = _main(&"vanguard")
	var dummy := _dummy(main, Vector2(50.0, 0.0))
	main.player.set_aim_direction(Vector2.RIGHT)
	var hits_before := dummy.health
	main.player.attack_slot(0)
	main.player.attack_slot(1)
	_expect(
		is_equal_approx(hits_before - dummy.health, main.player.attack_damage * WeaponCatalog.get_weapon(&"sword").damage_multiplier),
		"pressing both at once deals one swing, not two: %s" % (hits_before - dummy.health)
	)
	_free(main)


func _test_holding_repeats_and_both_buttons_work() -> void:
	var main := _main(&"vanguard")
	var player: HeroActor = main.player
	player.set_physics_process(true)
	player.set_aim_direction(Vector2.RIGHT)
	var dummy := _dummy(main, Vector2(55.0, 0.0))
	Input.action_press(&"basic_attack")
	for _frame in 60:
		await physics_frame
		player.set_aim_direction(Vector2.RIGHT)
	Input.action_release(&"basic_attack")
	var sword_hits := roundi((1000.0 - dummy.health) / (player.attack_damage * WeaponCatalog.get_weapon(&"sword").damage_multiplier))
	_expect(sword_hits >= 2 and sword_hits <= 3, "holding left click repeats the Sword about every 0.42 s: %d hits in 1 s" % sword_hits)
	dummy.health = 1000.0
	player.tick_combat(1.0)
	Input.action_press(&"secondary_attack")
	for _frame in 60:
		await physics_frame
		player.set_aim_direction(Vector2.RIGHT)
	Input.action_release(&"secondary_attack")
	var lance_hits := roundi((1000.0 - dummy.health) / (player.attack_damage * WeaponCatalog.get_weapon(&"lance").damage_multiplier))
	_expect(lance_hits >= 1 and lance_hits <= 2, "holding right click repeats the Lance every 0.58 s: %d hits" % lance_hits)
	# A held button does nothing while combat input is suppressed (after a menu).
	player.suppress_combat_input_until_released()
	dummy.health = 1000.0
	player.tick_combat(1.0)
	Input.action_press(&"basic_attack")
	for _frame in 10:
		await physics_frame
	_expect(dummy.health == 1000.0, "a button still held from a menu does not attack")
	Input.action_release(&"basic_attack")
	for _frame in 3:
		await physics_frame
	_expect(not player.suppress_combat_input, "releasing it ends the suppression")
	# A click that starts and ends between two physics ticks.
	for action: StringName in [&"basic_attack", &"secondary_attack"]:
		player.tick_combat(2.0)
		dummy.health = 1000.0
		Input.action_press(action)
		Input.action_release(action)
		for _frame in 3:
			await physics_frame
			player.set_aim_direction(Vector2.RIGHT)
		_expect(player.attack_cooldowns.values().any(func(left: float) -> bool: return left > 0.0),
			"a quick %s click still attacks" % action)
	_free(main)


func _test_no_second_weapon_and_defeat() -> void:
	var main := MainScene.instantiate()
	root.add_child(main)
	current_scene = main
	var player: HeroActor = main.player
	_expect(player.weapon_loadout == [&"knife"], "setup: a fresh Novice holds only the Knife")
	_expect(not player.attack_slot(1), "right click does nothing without a second weapon")
	_expect(player.attack_slot(0), "left click still swings the Knife")
	player.tick_combat(1.0)
	player.is_defeated = true
	_expect(not player.attack_slot(0), "a defeated hero cannot attack")
	_free(main)


func _test_echo_weapon_api_still_selects_by_range() -> void:
	var main := _main(&"mender")
	var echo: EchoActor = main.echo
	_expect(echo != null and echo.get_weapon_loadout().size() == 2, "setup: the echo has two weapons")
	var first := echo.choose_weapon_for_distance(40.0)
	var second := echo.choose_weapon_for_distance(5000.0)
	_expect(first == echo.weapon_loadout[0] and second == echo.weapon_loadout[1], "an echo still picks its weapon by range")
	_expect(echo.selected_weapon_id == second, "and holds the one it chose")
	echo.tick_combat(10.0)
	_expect(echo.attack_selected_weapon(), "attack_selected_weapon still fires the chosen weapon")
	_free(main)
