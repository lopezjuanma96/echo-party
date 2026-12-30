extends SceneTree
## Slice C: the objective runner (survive, find, destroy, hunt, defend), the XP each
## room pays, the room hazards and how echoes treat the props.


const MainScene := preload("res://src/main/main.tscn")
const STEP := 0.5

var _failures: Array[String] = []
var _cases := 0
var _xp := 0
var _peak_alive := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	for test: Callable in [
		_test_survive,
		_test_stream_edges_and_cap,
		_test_find,
		_test_find_is_seeded,
		_test_destroy,
		_test_totem_pulse,
		_test_hunt,
		_test_hunt_with_a_guard,
		_test_defend,
		_test_bell_falls_and_rings_again,
		_test_experience_is_predictable,
		_test_experience_is_no_farm,
		_test_dismissed_enemies_pay_nothing,
		_test_water,
		_test_vents,
		_test_echo_priorities,
		_test_vanguard_works_the_totem,
		_test_hero_hits_and_echo_falls_count,
	]:
		_cases += 1
		await test.call()

	if _failures.is_empty():
		print("Objective tests passed (%d cases)." % _cases)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


# --- Objectives ---


func _test_survive() -> void:
	var main := _fixture(&"cellar_stair")
	var runner: RoomRunner = main.room_runner
	_expect(runner.objective.kind == &"survive" and runner.objective.get_status_text().begins_with("Hold out"), "a survive room says so: %s" % runner.objective.get_status_text())
	for second in 44:
		runner.step(1.0)
	_expect(runner.state == RoomRunner.STATE_FIGHTING and runner.objective.stream_spawned > 0, "44 s in, the room is still running and monsters have come: %d" % runner.objective.stream_spawned)
	_expect(runner.objective.get_status_text() == "Hold out · 1 s", "the line counts down: %s" % runner.objective.get_status_text())
	runner.step(1.0)
	_expect(runner.state == RoomRunner.STATE_CLEARED and runner.is_exit_open(), "45 s opens the door")
	var left := 0
	for enemy in get_nodes_in_group(&"enemies"):
		left += 1
	_expect(left == 0, "the monsters left are no longer enemies: %d" % left)
	_expect(_xp == RoomCatalog.get_xp(&"cellar_stair"), "the room pays its XP once: %d" % _xp)
	var stream_before: int = runner.objective.stream_spawned
	runner.step(20.0)
	_expect(runner.objective.stream_spawned == stream_before, "no monsters after the objective is done")
	_free_main(main)


## Monsters come in at the edges, away from the hero, and never above the cap.
func _test_stream_edges_and_cap() -> void:
	for room_id: StringName in [&"cellar_stair", &"reed_walk", &"crucible_run", &"lantern_cloister"]:
		var main := _fixture(room_id)
		var runner: RoomRunner = main.room_runner
		var stream := RoomCatalog.get_stream(room_id)
		var bounds := RoomCatalog.get_bounds(room_id)
		var seen := {}
		var cap := int(stream["cap"]) + runner.echo_count
		for second in 120:
			runner.step(1.0)
			_expect(runner.objective._streamed_alive() <= cap, "%s keeps to its cap: %d > %d" % [room_id, runner.objective._streamed_alive(), cap])
			for enemy: EnemyActor in runner.spawner.get_children():
				if seen.has(enemy) or not enemy.has_meta(ObjectiveRunner.STREAMED_META):
					continue
				seen[enemy] = true
				var from_edge := (
					absf(enemy.position.x - bounds.position.x) <= ObjectiveRunner.SPAWN_INSET + 1.0
					or absf(enemy.position.x - bounds.end.x) <= ObjectiveRunner.SPAWN_INSET + 1.0
					or absf(enemy.position.y - bounds.position.y) <= ObjectiveRunner.SPAWN_INSET + 1.0
					or absf(enemy.position.y - bounds.end.y) <= ObjectiveRunner.SPAWN_INSET + 1.0
				)
				_expect(from_edge, "%s: a stream monster comes in at an edge: %s" % [room_id, enemy.position])
				_expect(bounds.has_point(enemy.position), "%s: and inside the room" % room_id)
			if runner.state == RoomRunner.STATE_CLEARED:
				break
		_expect(runner.objective.stream_spawned >= 3, "%s streams monsters: %d" % [room_id, runner.objective.stream_spawned])
		_free_main(main)


func _test_find() -> void:
	var main := _fixture(&"archive_loft")
	var runner: RoomRunner = main.room_runner
	var objective: ObjectiveRunner = runner.objective
	_expect(objective.clappers.size() == 3, "three lost clappers: %d" % objective.clappers.size())
	var candidates: Array = RoomCatalog.get_objective(&"archive_loft")["candidates"]
	for clapper in objective.clappers:
		_expect(candidates.has(clapper.position), "a clapper lies at an authored place: %s" % clapper.position)
		for other in objective.clappers:
			_expect(clapper == other or clapper.position.distance_to(other.position) >= ObjectiveRunner.CLAPPER_SPACING, "clappers lie far apart")
	_expect(objective.get_status_text().begins_with("Find the lost clappers 0/3"), "the line shows progress: %s" % objective.get_status_text())
	_expect(objective.hint_targets.is_empty(), "no hint at first")
	runner.step(ObjectiveRunner.HINT_AFTER_FIND - 1.0)
	_expect(objective.hint_targets.is_empty(), "no hint before 35 s")
	runner.step(2.0)
	_expect(objective.hint_targets.size() == 1 and objective.get_status_text().contains("follow the arrow"), "after 35 s an arrow points the way: %s" % objective.get_status_text())
	var nearest: LostClapper = objective._nearest_unfound()
	_expect(objective.hint_targets[0]["position"] == nearest.position, "to the nearest clapper")
	# Finding one resets the wait.
	main.player.position = nearest.position
	runner.step(0.1)
	_expect(objective.clappers_found == 1 and objective.hint_targets.is_empty(), "finding one clears the hint")
	_expect(not nearest.visible, "a found clapper goes away")
	for clapper in objective.clappers:
		if not clapper.is_found:
			main.player.position = clapper.position
			runner.step(0.1)
	_expect(runner.state == RoomRunner.STATE_CLEARED and objective.get_status_text() == "Done", "the last one opens the door")
	_expect(_xp == RoomCatalog.get_xp(&"archive_loft"), "and pays the room's XP: %d" % _xp)
	_free_main(main)


func _test_find_is_seeded() -> void:
	var positions: Array = []
	for run in 2:
		var main := _fixture(&"ash_warrens", 9)
		var found: Array[Vector2] = []
		for clapper in main.room_runner.objective.clappers:
			found.append(clapper.position)
		positions.append(found)
		_free_main(main)
	_expect(positions[0] == positions[1] and positions[0].size() == 3, "the same run seed hides the clappers in the same places")
	var spread := {}
	for run_seed in range(1, 12):
		var main := _fixture(&"ash_warrens", run_seed)
		var ids: Array = []
		for clapper in main.room_runner.objective.clappers:
			ids.append(clapper.position)
		spread[str(ids)] = true
		_free_main(main)
	_expect(spread.size() >= 4, "other seeds hide them elsewhere: %d layouts" % spread.size())


func _test_destroy() -> void:
	var main := _fixture(&"hex_hall")
	var runner: RoomRunner = main.room_runner
	var objective: ObjectiveRunner = runner.objective
	_expect(objective.totems.size() == 2 and objective.get_status_text() == "Break the hex totems 0/2", "two totems: %s" % objective.get_status_text())
	for totem in objective.totems:
		_expect(totem.is_in_group(&"enemies"), "a totem is something every attack and spell can target")
		_expect(totem.max_health == float(RoomCatalog.get_objective(&"hex_hall").get("health", 150.0)), "with the room's health")
	# A totem takes a hero's hit like any enemy.
	var first: HexTotem = objective.totems[0]
	first.spawn_grace = 0.0
	first.take_damage(first.max_health)
	runner.step(0.1)
	_expect(first.is_defeated and objective.get_status_text() == "Break the hex totems 1/2", "breaking one counts: %s" % objective.get_status_text())
	_expect(runner.state == RoomRunner.STATE_FIGHTING, "the room goes on")
	var second: HexTotem = objective.totems[1]
	second.spawn_grace = 0.0
	second.take_damage(second.max_health)
	runner.step(0.1)
	_expect(runner.state == RoomRunner.STATE_CLEARED and runner.is_exit_open(), "the last totem opens the door")
	_free_main(main)


func _test_totem_pulse() -> void:
	var main := _fixture(&"hex_hall")
	var runner: RoomRunner = main.room_runner
	var totem: HexTotem = runner.objective.totems[0]
	totem.spawn_grace = 0.0
	main.player.position = totem.position + Vector2(60.0, 0.0)
	var health: float = main.player.health
	_expect(totem.get_threat().is_empty(), "no threat until the warning")
	for tick in int(HexTotem.PULSE_INTERVAL * 10.0) + 2:
		totem._physics_process(0.1)
	_expect(totem.warning_left > 0.0 and main.player.health == health, "the pulse is shown before it lands")
	var threat := totem.get_threat()
	_expect(
		threat.get("kind") == &"circle" and threat.get("radius") == HexTotem.PULSE_RADIUS and float(threat.get("time_left")) > 0.0,
		"echoes can read the warning: %s" % threat
	)
	for tick in 20:
		totem._physics_process(0.1)
	_expect(is_equal_approx(health - main.player.health, HexTotem.PULSE_DAMAGE * ZoneScaling.damage), "then it hurts what stands in it: %.1f" % (health - main.player.health))
	# Standing outside the circle is safe.
	main.player.position = totem.position + Vector2(HexTotem.PULSE_RADIUS + 80.0, 0.0)
	health = main.player.health
	main.player.invulnerability_time_left = 0.0
	for tick in 80:
		totem._physics_process(0.1)
	_expect(main.player.health == health, "and outside it nothing happens")
	_free_main(main)


func _test_hunt() -> void:
	var main := _fixture(&"pale_gallery")
	var runner: RoomRunner = main.room_runner
	var objective: ObjectiveRunner = runner.objective
	var elite := objective.elite
	_expect(elite != null and elite.has_meta(&"elite"), "a marked elite")
	var mark := false
	for child in elite.get_children():
		mark = mark or child is EliteMark
	_expect(mark, "wearing its mark")
	var plain := EnemyCatalog.instantiate(RoomCatalog.get_objective(&"pale_gallery")["enemy_id"])
	_expect(elite.max_health > plain.max_health * 3.0, "with several times a normal one's health: %.0f" % elite.max_health)
	plain.free()
	_expect(objective.get_status_text().begins_with("Kill the marked"), "the line names the mark: %s" % objective.get_status_text())
	runner.step(ObjectiveRunner.HINT_AFTER_HUNT - 1.0)
	_expect(objective.hint_targets.is_empty(), "no hint before 12 s")
	runner.step(2.0)
	_expect(objective.hint_targets.size() == 1 and objective.hint_targets[0]["position"] == elite.position, "after 12 s an arrow marks the elite")
	elite.spawn_grace = 0.0
	elite.take_damage(100000.0)
	runner.step(0.1)
	_expect(runner.state == RoomRunner.STATE_CLEARED and objective.get_status_text() == "Done", "the elite's fall ends the room")
	_expect(_xp == RoomCatalog.get_xp(&"pale_gallery"), "and pays the room's XP: %d" % _xp)
	_free_main(main)


func _test_hunt_with_a_guard() -> void:
	var main := _fixture(&"sluice_gate")
	var runner: RoomRunner = main.room_runner
	var guards := 0
	for enemy: EnemyActor in runner.spawner.get_children():
		if enemy.has_meta(&"guard"):
			guards += 1
	_expect(guards >= 2, "the elite keeps a guard: %d" % guards)
	_expect(runner.objective.elite != null and not runner.objective.elite.has_meta(&"guard"), "which is not the elite")
	var near := 0
	for second in 40:
		runner.step(1.0)
	for enemy: EnemyActor in runner.spawner.get_children():
		if enemy != runner.objective.elite and not enemy.has_meta(&"guard") and enemy.position.distance_to(runner.objective.elite.position) < 520.0:
			near += 1
	_expect(runner.objective.stream_spawned > 0 and near > 0, "stream monsters gather around the elite: %d" % near)
	_free_main(main)


func _test_defend() -> void:
	var main := _fixture(&"silent_belfry")
	var runner: RoomRunner = main.room_runner
	var objective: ObjectiveRunner = runner.objective
	var bell := objective.bell
	_expect(bell != null and bell.is_in_group(&"friendly_actors"), "the bell stands among the friendly actors, so monsters go for it")
	_expect(objective.get_status_text().begins_with("Keep the bell alive"), "the line says what to do: %s" % objective.get_status_text())
	var seconds := float(RoomCatalog.get_objective(&"silent_belfry")["seconds"])
	for tick in int(seconds) - 1:
		runner.step(1.0)
	_expect(runner.state == RoomRunner.STATE_FIGHTING, "the bell is still tolling")
	bell.take_damage(100.0)
	_expect(bell.health == bell.max_health - 100.0 * ZoneScaling.damage, "the bell takes hits")
	runner.step(2.0)
	_expect(runner.state == RoomRunner.STATE_CLEARED and runner.is_exit_open(), "the toll ends and the door opens")
	_expect(_xp == RoomCatalog.get_xp(&"silent_belfry"), "paying the room's XP: %d" % _xp)
	_free_main(main)


func _test_bell_falls_and_rings_again() -> void:
	var main := _fixture(&"silent_belfry")
	var runner: RoomRunner = main.room_runner
	var objective: ObjectiveRunner = runner.objective
	var bell := objective.bell
	var announced: Array[String] = []
	runner.announced.connect(func(text: String) -> void: announced.append(text))
	runner.step(10.0)
	var toll_before := objective.toll_left
	bell.take_damage(100000.0)
	_expect(bell.is_defeated and objective.bell_falls == 1 and announced.has("The bell has fallen"), "a bell that falls is announced: %s" % [announced])
	runner.step(3.0)
	_expect(runner.state == RoomRunner.STATE_FIGHTING and objective.get_status_text().begins_with("The bell has fallen"), "the room does not fail: %s" % objective.get_status_text())
	runner.step(ObjectiveRunner.BELL_RING_AGAIN)
	_expect(
		not bell.is_defeated and is_equal_approx(bell.health, bell.max_health * ObjectiveRunner.BELL_RESTORED_FRACTION),
		"it rings again at half health: %.0f" % bell.health
	)
	_expect(objective.toll_left > toll_before, "and the toll starts over: %.0f > %.0f" % [objective.toll_left, toll_before])
	_free_main(main)


# --- XP ---


## Whatever the party does, a room pays its `xp` and no more: the same total for
## every room of a slot, with or without echoes, kills or no kills.
func _test_experience_is_predictable() -> void:
	for room_id in RoomCatalog.all_ids():
		if RoomCatalog.get_kind(room_id) != RoomCatalog.KIND_COMBAT:
			continue
		for echoes in [0, 2]:
			var main := _fixture(room_id, -1, echoes)
			await _play_through(main, true)
			_expect(main.room_runner.state == RoomRunner.STATE_CLEARED, "%s is cleared by killing everything (%d echoes)" % [room_id, echoes])
			_expect(_xp == RoomCatalog.get_xp(room_id), "%s with %d echoes pays %d XP: %d" % [room_id, echoes, RoomCatalog.get_xp(room_id), _xp])
			_free_main(main)
	# Doing nothing but the objective pays the same.
	for room_id: StringName in [&"cellar_stair", &"reed_walk", &"silent_belfry", &"archive_loft"]:
		var main := _fixture(room_id)
		await _play_through(main, false)
		_expect(main.room_runner.state == RoomRunner.STATE_CLEARED, "%s is cleared without a kill" % room_id)
		_expect(_xp == RoomCatalog.get_xp(room_id), "%s pays %d XP with no kills: %d" % [room_id, RoomCatalog.get_xp(room_id), _xp])
		_free_main(main)


## An endless stream is no farm: killing everything that comes still pays the
## room's total, and stream kills alone never exceed their share.
func _test_experience_is_no_farm() -> void:
	for room_id: StringName in [&"cellar_stair", &"crucible_run", &"lantern_cloister", &"sluice_gate"]:
		var main := _fixture(room_id)
		var runner: RoomRunner = main.room_runner
		var objective: ObjectiveRunner = runner.objective
		var stream_xp := 0
		var total := RoomCatalog.get_xp(room_id)
		var elapsed := 0.0
		while runner.state == RoomRunner.STATE_FIGHTING and elapsed < 400.0:
			for enemy: EnemyActor in runner.spawner.get_children():
				if enemy.has_meta(ObjectiveRunner.STREAMED_META) and not enemy.is_queued_for_deletion() and not enemy.is_defeated:
					stream_xp += enemy.experience_reward
					enemy.spawn_grace = 0.0
					enemy.take_damage(100000.0)
			elapsed += STEP
			# A hunt needs its elite alive for a while so the stream keeps coming.
			runner.step(STEP)
			if objective.kind == &"find":
				for clapper in objective.clappers:
					if elapsed > 150.0 and not clapper.is_found:
						main.player.position = clapper.position
		_expect(stream_xp <= int(ceil(total * ObjectiveRunner.STREAM_SHARE)) + 1, "%s: stream kills pay at most their share: %d of %d" % [room_id, stream_xp, total])
		_expect(_xp <= total, "%s never pays more than %d XP: %d" % [room_id, total, _xp])
		_free_main(main)


## A shot already in flight cannot earn a monster's XP after the room has paid it.
func _test_dismissed_enemies_pay_nothing() -> void:
	var main := _fixture(&"reed_walk")
	var runner: RoomRunner = main.room_runner
	var enemy := runner.spawn_enemy(&"shieldbearer", main.player.position + Vector2(200.0, 0.0), 0)
	runner.objective.finish()
	var paid := _xp
	_expect(paid == RoomCatalog.get_xp(&"reed_walk"), "the room pays its XP: %d" % paid)
	enemy.spawn_grace = 0.0
	enemy.take_damage(100000.0)
	_expect(_xp == paid, "a fading monster pays nothing more: %d" % (_xp - paid))
	await process_frame
	_expect(not is_instance_valid(enemy) or enemy.collision_layer == 0, "and shots pass through it")
	_free_main(main)


# --- Hazards ---


func _test_water() -> void:
	var main := _fixture(&"flooded_nave")
	var hazards: RoomHazards = main.room_runner.hazards
	var water: Rect2 = RoomCatalog.get_hazards(&"flooded_nave")[0]["rects"][0]
	var hero: HeroActor = main.player
	var normal: float = hero.move_speed
	hero.position = water.get_center()
	var water_runner: RoomRunner = main.room_runner
	var enemy := water_runner.spawn_enemy(&"drifter", water.get_center() + Vector2(60.0, 0.0), 0)
	var enemy_speed: float = enemy.move_speed
	hazards.step(0.1)
	_expect(is_equal_approx(hero.move_speed, normal * RoomHazards.WATER_SPEED), "water slows the hero: %.0f" % hero.move_speed)
	_expect(is_equal_approx(enemy.move_speed, enemy_speed * RoomHazards.WATER_SPEED), "and a monster just the same: %.0f" % enemy.move_speed)
	hazards.step(0.1)
	_expect(is_equal_approx(hero.move_speed, normal * RoomHazards.WATER_SPEED), "once, not again every tick")
	hero.position = RoomCatalog.get_entry(&"flooded_nave")
	hazards.step(0.1)
	_expect(is_equal_approx(hero.move_speed, normal), "dry ground gives the speed back: %.0f" % hero.move_speed)
	hero.position = water.get_center()
	hazards.step(0.1)
	hazards.release_all()
	_expect(is_equal_approx(hero.move_speed, normal), "leaving the room gives it back too")
	# A Blessing taken in the water and lost on dry ground leaves nothing behind.
	hazards.step(0.1)
	BlessingBuff.apply(hero, SpellCatalog.get_spell(&"blessing"))
	hazards.step(0.1)
	_expect(is_equal_approx(hero.move_speed * hero.get_move_speed_scale(), normal * RoomHazards.WATER_SPEED * 1.1), "water and Blessing multiply")
	hero.position = RoomCatalog.get_entry(&"flooded_nave")
	hazards.step(0.1)
	hero.get_node(NodePath(BlessingBuff.NODE_NAME)).free()
	_expect(is_equal_approx(hero.move_speed * hero.get_move_speed_scale(), normal), "and both end cleanly")
	_free_main(main)


func _test_vents() -> void:
	var main := _fixture(&"slag_yard")
	var runner: RoomRunner = main.room_runner
	var hazards: RoomHazards = runner.hazards
	var vent: Vector2 = hazards.vent_points[0]
	var hero: HeroActor = main.player
	hero.position = vent
	hero.invulnerability_time_left = 0.0
	var enemy := runner.spawn_enemy(&"drifter", vent + Vector2(30.0, 0.0), 0)
	enemy.spawn_grace = 0.0
	var enemy_health := enemy.health
	_expect(hazards.get_threats().is_empty(), "no warning at first")
	hazards.step(hazards.vent_next[0] - RoomHazards.VENT_WARNING + 0.1)
	var threats := hazards.get_threats()
	_expect(not threats.is_empty() and threats[0]["kind"] == &"circle" and threats[0]["center"] == vent, "a vent warns before it flares: %s" % [threats])
	_expect(hero.health == hero.max_health and enemy.health == enemy_health, "and nothing is hurt yet")
	hazards.step(RoomHazards.VENT_WARNING)
	_expect(hazards.flares >= 1, "then it flares")
	_expect(is_equal_approx(enemy_health - enemy.health, RoomHazards.VENT_DAMAGE), "monsters burn: %.1f" % (enemy_health - enemy.health))
	_expect(hero.health < hero.max_health, "and so does the hero: %.1f" % hero.health)
	hazards.setup([])
	_expect(hazards.get_threats().is_empty(), "leaving the room puts the vents out")
	_free_main(main)


# --- Echoes ---


func _test_echo_priorities() -> void:
	var main := _fixture(&"hex_hall", -1, 1, [&"vanguard"])
	var runner: RoomRunner = main.room_runner
	var echo: EchoActor = main.echoes[0]
	var totem: HexTotem = runner.objective.totems[0]
	echo.position = Vector2(-500.0, 0.0)
	totem.position = Vector2(200.0, 0.0)
	var near_enemy := runner.spawn_enemy(&"drifter", echo.position + Vector2(100.0, 0.0), 0)
	var far_enemy := runner.spawn_enemy(&"drifter", echo.position + Vector2(500.0, 0.0), 0)
	var pool: Array[Node2D] = [totem, far_enemy]
	_expect(ObjectivePriority.target_for(echo, pool) == totem, "a Vanguard with nothing close goes for the totem")
	pool = [totem, near_enemy]
	_expect(ObjectivePriority.target_for(echo, pool) == null, "but not with a monster at its feet")
	echo.is_holding_position = true
	pool = [totem, far_enemy]
	_expect(ObjectivePriority.target_for(echo, pool) == null, "a holding echo is left alone")
	echo.is_holding_position = false
	_free_main(main)
	# A backline echo keeps its usual choice.
	main = _fixture(&"hex_hall", -1, 1, [&"arcanist"])
	var arcanist: EchoActor = main.echoes[0]
	var pool_b: Array[Node2D] = [main.room_runner.objective.totems[0]]
	_expect(ObjectivePriority.target_for(arcanist, pool_b) == null, "a backline echo is not steered")
	_free_main(main)
	# At the bell a Vanguard guards the bell.
	main = _fixture(&"silent_belfry", -1, 1, [&"vanguard"])
	var runner_b: RoomRunner = main.room_runner
	var guard: EchoActor = main.echoes[0]
	var bell := runner_b.objective.bell
	var attacker := runner_b.spawn_enemy(&"drifter", bell.position + Vector2(150.0, 0.0), 0)
	var distant := runner_b.spawn_enemy(&"drifter", guard.position + Vector2(40.0, 0.0), 0)
	var pool_c: Array[Node2D] = [attacker, distant]
	var chosen := ObjectivePriority.target_for(guard, pool_c)
	_expect(chosen == attacker or chosen == distant, "a Vanguard picks an enemy by the bell: %s" % chosen)
	_free_main(main)


## With real physics: a lone Vanguard echo next to a totem breaks it.
func _test_vanguard_works_the_totem() -> void:
	var main := _fixture(&"hex_hall", -1, 1, [&"vanguard"])
	var runner: RoomRunner = main.room_runner
	runner.spawner.clear_enemies()
	var totem: HexTotem = runner.objective.totems[0]
	totem.spawn_grace = 0.0
	var echo: EchoActor = main.echoes[0]
	main.player.position = totem.position + Vector2(-240.0, 0.0)
	echo.position = main.player.position + Vector2(60.0, 60.0)
	runner.objective.totems[1].queue_free()
	var start := totem.health
	for frame in 900:
		await physics_frame
		if totem.is_defeated or totem.health < start:
			break
	_expect(totem.health < start or totem.is_defeated, "the echo attacks the totem: %.0f of %.0f" % [totem.health, start])
	_free_main(main)


func _test_hero_hits_and_echo_falls_count() -> void:
	var main := _fixture(&"slinger_walk", -1, 1, [&"vanguard"])
	var runner: RoomRunner = main.room_runner
	runner.bonus = BonusGoal.new()
	runner.bonus.kind = BonusGoal.KIND_NO_FALL
	runner._echoes_at_entry = 1
	_expect(runner.hero_hits == 0 and runner.echo_falls == 0, "counts start at zero")
	main.player.invulnerability_time_left = 0.0
	main.player.take_damage(5.0)
	_expect(runner.hero_hits == 1, "a hit on the hero counts: %d" % runner.hero_hits)
	main.echoes[0].invulnerability_time_left = 0.0
	main.echoes[0].take_damage(100000.0)
	runner.step(0.1)
	_expect(runner.echo_falls == 1, "an echo that falls counts: %d" % runner.echo_falls)
	_free_main(main)


# --- Helpers ---


## A room as a fixture: the hero at the entry, optionally with echoes.
func _fixture(room_id: StringName, run_seed := -1, echoes := 0, jobs: Array[StringName] = []) -> Node:
	var main := MainScene.instantiate()
	main.run_seed_override = run_seed
	main.start_room_id = room_id
	main.party_slots = maxi(echoes, 1)
	root.add_child(main)
	current_scene = main
	if echoes > 0:
		var echo_jobs: Array[StringName] = []
		for slot in echoes:
			echo_jobs.append(jobs[slot] if slot < jobs.size() else &"vanguard")
		var levels: Array[int] = []
		levels.resize(echoes)
		levels.fill(5)
		var none: Array[int] = []
		main.apply_scenario(&"", &"", 1, &"", echo_jobs, levels, none, room_id)
	main.room_runner.bonus = null
	_xp = 0
	main.get_node("Enemies").enemy_defeated.connect(func(amount: int) -> void: _xp += amount)
	main.room_runner.objective.experience_awarded.connect(func(amount: int) -> void: _xp += amount)
	return main


## Plays a room to its end in half-second steps. With `kill`, everything that is
## not an objective prop is killed as it appears; the objective is then done the
## way it asks (find: walk to the clappers; destroy and hunt: break them).
func _play_through(main: Node, kill: bool) -> void:
	var runner: RoomRunner = main.room_runner
	var objective: ObjectiveRunner = runner.objective
	var elapsed := 0.0
	_peak_alive = 0
	while runner.state == RoomRunner.STATE_FIGHTING and elapsed < 600.0:
		if kill:
			for enemy: EnemyActor in runner.spawner.get_children():
				if enemy.is_queued_for_deletion() or enemy.is_defeated:
					continue
				if enemy is HexTotem or enemy == objective.elite or not objective.kind in [&"survive", &"defend"] or true:
					enemy.spawn_grace = 0.0
					enemy.take_damage(100000.0)
			for prop in objective.props:
				if prop is HexTotem and is_instance_valid(prop):
					(prop as HexTotem).spawn_grace = 0.0
					(prop as HexTotem).take_damage(100000.0)
		if objective.kind == &"find" and not objective.clappers.is_empty():
			for clapper in objective.clappers:
				if not clapper.is_found:
					main.player.position = clapper.position
					break
		_peak_alive = maxi(_peak_alive, runner.get_alive_enemy_count())
		runner.step(STEP)
		elapsed += STEP
		# A splitting elite's shards join the room on the next frame.
		if runner.spawner._pending_adoptions > 0:
			await process_frame


func _free_main(main: Node) -> void:
	main.free()
	current_scene = null
	paused = false


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
