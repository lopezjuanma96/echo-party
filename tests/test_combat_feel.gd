extends SceneTree
## Feedback that never changes a rule: health bars, the camera shake and its setting,
## first-time tips, and the order line that hides without echoes. Also the open arena's
## late pressure.

const MainScene := preload("res://src/main/main.tscn")
const CONFIG := "user://test_combat_feel.cfg"

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	await _test_health_bars()
	_test_shake()
	await _test_hints()
	await _test_order_line()
	_test_arena_toughness()
	if _failures.is_empty():
		print("Combat feel tests passed (5 cases).")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _main(room := &"open_arena") -> Node:
	var main := MainScene.instantiate()
	main.start_room_id = room
	root.add_child(main)
	current_scene = main
	return main


func _finish(main: Node) -> void:
	main.free()
	current_scene = null
	paused = false


func _bar(enemy: EnemyActor) -> EnemyHealthBar:
	for child in enemy.get_children():
		if child is EnemyHealthBar:
			return child
	return null


func _test_health_bars() -> void:
	var main := _main()
	var spawner := main.get_node("Enemies") as EnemySpawner
	var brute := spawner.spawn_authored(&"brute", Vector2(300, 0), 1, 0.0)
	var skitter := spawner.spawn_authored(&"skitter", Vector2(300, 200), 2, 0.0)
	var swift := spawner.spawn_authored(&"skitter", Vector2(300, -200), 3, 0.0, &"swift")
	_expect(_bar(brute) != null and _bar(swift) != null and _bar(skitter) == null, "heavy enemies and elites have a bar, small ones do not")
	await process_frame
	_expect(not _bar(brute).visible, "hidden at full health")
	var before := brute.health
	brute.take_damage(100.0)
	await process_frame
	_expect(_bar(brute).visible and brute.health == before - 100.0, "shown once hurt, and the hold costs no health")
	_finish(main)


func _test_shake() -> void:
	var main := _main()
	var feedback: CombatFeedback = main.hud.feedback
	main.player.invulnerability_time_left = 0.0
	main.player.take_damage(10.0)
	feedback._process(0.02)
	_expect(feedback.camera.offset != Vector2.ZERO, "a hit on the hero shakes the camera")
	feedback._process(CombatFeedback.DURATION)
	_expect(feedback.camera.offset == Vector2.ZERO, "and it comes back to rest")
	main._pause_run()
	main.pause_menu.options_button.pressed.emit()
	var off: Button = main.pause_menu.options.rows[&"shake"].get_child(1)
	off.pressed.emit()
	_expect(off.text == "✓ Off" and not feedback.enabled, "Options marks screen shake Off")
	main._resume_run()
	main.player.invulnerability_time_left = 0.0
	main.player.take_damage(10.0)
	feedback._process(0.02)
	_expect(feedback.camera.offset == Vector2.ZERO, "and then nothing shakes")
	_finish(main)


func _test_hints() -> void:
	var main := _main(&"gate_yard")
	var settings := HudSettings.new(CONFIG)
	settings.hints_seen.clear()
	var hints: FirstHints = main.hud.hints
	hints.settings = settings
	hints.step(10.0)
	_expect(hints.visible and hints.current == &"controls", "the first fight explains the controls: %s" % hints.current)
	hints.step(FirstHints.SHOW_SECONDS + 0.1)
	_expect(not hints.visible, "then it goes")
	hints.step(10.0)
	_expect(hints.current != &"controls", "and never comes back")
	_expect(HudSettings.new(CONFIG).hints_seen.has(&"controls"), "the settings file remembers it")
	for id in FirstHints.ORDER:
		_expect(not FirstHints.text_for(id).is_empty(), "%s has words" % id)
	DirAccess.remove_absolute(CONFIG)
	_finish(main)


func _test_order_line() -> void:
	var main := _main(&"gate_yard")
	main.hud.refresh(0.0)
	var alone: float = main.hud.party.custom_minimum_size.y
	_expect(main.hud.party._solo, "no echoes, no order line")
	main.apply_scenario(&"vanguard", &"mender", 5, &"")
	await process_frame
	main.hud.refresh(0.0)
	_expect(not main.hud.party._solo and main.hud.party.custom_minimum_size.y > alone, "an echo brings it back")
	_finish(main)


func _test_arena_toughness() -> void:
	var full := (ArenaPressure.MAX_POPULATION - 7) * ArenaPressure.RAMP_SECONDS
	_expect(ArenaPressure.toughness(7, full) == {"health": 1.0, "damage": 1.0}, "the crowd fills first")
	var later := ArenaPressure.toughness(7, full + 3.0 * ArenaPressure.RAMP_SECONDS)
	_expect(is_equal_approx(later["health"], 1.36) and is_equal_approx(later["damage"], 1.3), "then every ramp makes it harder: %s" % later)
	_expect(ArenaPressure.toughness(0, 9999.0) == {"health": 1.0, "damage": 1.0}, "an emptied arena stays as it was")
	ZoneScaling.set_zone(&"ember_foundry")
	var base := ZoneScaling.health
	ZoneScaling.press(later)
	ZoneScaling.press(later)
	_expect(is_equal_approx(ZoneScaling.health, base * 1.36), "pressing twice does not compound")
	ZoneScaling.reset()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
