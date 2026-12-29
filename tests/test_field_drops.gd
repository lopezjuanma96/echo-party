extends SceneTree
## Field drops (ember_heart, frost_bell) and the freeze status they use.


const MainScene := preload("res://src/main/main.tscn")
const BruteScene := preload("res://src/enemy/brute.tscn")
const HexcallerScene := preload("res://src/enemy/hexcaller.tscn")
const SkitterScene := preload("res://src/enemy/skitter.tscn")
const SlingerScene := preload("res://src/enemy/slinger.tscn")
const DrifterScene := preload("res://src/enemy/enemy.tscn")
const ShotScene := preload("res://src/enemy/enemy_shot.tscn")
const STEP := 1.0 / 60.0

var _failures: Array[String] = []
var _cases := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	for test: Callable in [
		_test_definitions_and_art,
		_test_roll_determinism_and_rates,
		_test_kill_draws_only_its_own_stream,
		_test_floor_cap_and_lifetime,
		_test_heart_heals_everyone_and_waits,
		_test_magnet_and_collection,
		_test_echoes_do_not_collect,
		_test_bell_freezes_every_enemy,
		_test_kills_drop_in_every_room_kind,
		_test_cleanup,
		_test_freeze_status,
		_test_freeze_drifter_and_skitter,
		_test_freeze_brute,
		_test_freeze_hexcaller,
		_test_freeze_slinger,
		_test_freeze_look_and_state,
	]:
		_cases += 1
		await test.call()

	if _failures.is_empty():
		print("Field drop tests passed (%d cases)." % _cases)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


# --- Data and rolls ---


func _test_definitions_and_art() -> void:
	var heart := FieldDropCatalog.get_drop(&"ember_heart")
	var bell := FieldDropCatalog.get_drop(&"frost_bell")
	_expect(
		heart != null and heart.id == &"ember_heart" and is_equal_approx(heart.heal_fraction, 0.12)
		and is_equal_approx(heart.chance, 0.12) and heart.freeze_seconds == 0.0,
		"ember_heart heals 12% and drops at 12%"
	)
	_expect(
		bell != null and bell.id == &"frost_bell" and is_equal_approx(bell.freeze_seconds, 2.5)
		and is_equal_approx(bell.chance, 0.02) and bell.heal_fraction == 0.0,
		"frost_bell freezes for 2.5 s and drops at 2%"
	)
	for definition: FieldDropDefinition in [heart, bell]:
		_expect(
			not definition.display_name.is_empty() and not definition.summary.is_empty()
			and not definition.callout.is_empty(),
			"%s is named and described" % definition.id
		)
	_expect(FieldDropCatalog.get_drop(&"clapper_charm") == null, "charms are not field drops")
	_expect(
		FieldDropTable.MAX_ON_FLOOR == 4 and FieldDropTable.LIFETIME_SECONDS == 12.0
		and FieldDropTable.BLINK_SECONDS == 3.0 and FieldDropTable.COLLECT_RADIUS == 30.0
		and FieldDropTable.MAGNET_RADIUS == 90.0,
		"the provisional numbers are the briefed ones"
	)
	for rows: Array in [FieldDrop.HEART, FieldDrop.BELL]:
		var widths := {}
		for row: String in rows:
			widths[row.length()] = true
		_expect(widths.size() == 1, "every row of a drop picture is as wide as the first: %s" % [widths.keys()])
	for colors_and_rows: Array in [[FieldDrop.HEART, FieldDrop.HEART_COLORS], [FieldDrop.BELL, FieldDrop.BELL_COLORS]]:
		for row: String in colors_and_rows[0]:
			for key in row:
				_expect(key == "." or colors_and_rows[1].has(key), "art key %s has a colour" % key)


func _test_roll_determinism_and_rates() -> void:
	var hearts := 0
	var bells := 0
	var kills := 0
	for hero_number in range(1, 101):
		var run_seed := 1000 + hero_number * 7919
		for room_index in range(-1, 4):
			var first := RandomNumberGenerator.new()
			var second := RandomNumberGenerator.new()
			first.seed = FieldDropTable.seed_for(run_seed, room_index)
			second.seed = FieldDropTable.seed_for(run_seed, room_index)
			for _kill in 200:
				var rolled := FieldDropTable.roll(first)
				_expect(rolled == FieldDropTable.roll(second), "the same seed rolls the same drops")
				_expect(FieldDropTable.draws_for(rolled) <= 2, "a kill takes at most two numbers")
				kills += 1
				if rolled == &"ember_heart":
					hearts += 1
				elif rolled == &"frost_bell":
					bells += 1
			_expect(first.state == second.state, "both streams end in the same place")
	var heart_rate := float(hearts) / kills
	var bell_rate := float(bells) / kills
	_expect(absf(heart_rate - 0.12) < 0.005, "about 12%% of kills drop a heart: %.4f" % heart_rate)
	_expect(
		absf(bell_rate - 0.88 * 0.02) < 0.002,
		"about 2%% of the rest drop a bell: %.4f" % bell_rate
	)
	var starts := {}
	for room_index in range(-1, 6):
		starts[FieldDropTable.seed_for(8919, room_index)] = true
	_expect(starts.size() == 7, "each room of a run has its own stream")
	_expect(
		FieldDropTable.seed_for(8919, 1) != FieldDropTable.seed_for(16838, 1),
		"each run has its own stream"
	)
	# A heart takes one number, a bell two, and nothing two.
	_expect(
		FieldDropTable.draws_for(&"ember_heart") == 1 and FieldDropTable.draws_for(&"frost_bell") == 2
		and FieldDropTable.draws_for(&"") == 2,
		"draws per result"
	)


func _test_kill_draws_only_its_own_stream() -> void:
	var main := _make_main(&"gate_yard")
	var spawner := main.get_node("Enemies") as EnemySpawner
	var director: EncounterDirector = main.encounter_director
	var drops: FieldDrops = main.field_drops
	var before := [
		spawner.random.state, spawner.type_random.state, main.room_runner.random.state,
		director.random.state,
	]
	seed(11)
	var expected_global := randi()
	seed(11)
	for index in 30:
		var enemy := _enemy(main, DrifterScene, Vector2(300.0 + index, 200.0))
		enemy.health = 1.0
		enemy.take_damage(5.0)
	_expect(drops.draws >= 30 and drops.draws <= 60, "each kill drew one or two numbers: %d" % drops.draws)
	_expect(randi() == expected_global, "the global random stream is untouched")
	_expect(
		before == [
			spawner.random.state, spawner.type_random.state, main.room_runner.random.state,
			director.random.state,
		],
		"the spawner, room runner and director streams are untouched"
	)
	var replay := RandomNumberGenerator.new()
	replay.seed = FieldDropTable.seed_for(main.room_runner.run_seed, main.room_runner.index)
	for _kill in 30:
		FieldDropTable.roll(replay)
	_expect(replay.state == drops.random.state, "drops draw in kill order from the room's stream")
	_free_main(main)


# --- Floor ---


func _test_floor_cap_and_lifetime() -> void:
	var main := _make_main(&"gate_yard")
	var drops: FieldDrops = main.field_drops
	main.player.position = Vector2(-300.0, 300.0)
	for index in 4:
		_expect(drops.spawn(&"ember_heart", Vector2(100.0 * index, 0.0)) != null, "drop %d fits" % index)
	_expect(drops.spawn(&"frost_bell", Vector2.ZERO) == null, "a fifth is skipped")
	drops.random.seed = _seed_giving(&"ember_heart")
	var draws_before := drops.draws
	_expect(drops.on_kill(Vector2.ZERO) == null, "a kill on a full floor drops nothing")
	_expect(drops.draws == draws_before + 1, "but it still drew, so the stream does not shift")
	_expect(drops.get_drops().size() == 4, "four on the floor")

	# 12 s, blinking over the last 3. Nobody is hurt, so the hearts only wait.
	for _tick in roundi(8.9 / STEP):
		drops.step(STEP)
	_expect(drops.get_drops().size() == 4 and not drops.get_drops()[0].is_blinking(), "no blink before 9 s")
	for _tick in roundi(0.3 / STEP):
		drops.step(STEP)
	_expect(drops.get_drops()[0].is_blinking(), "the last 3 s blink")
	var seen_dim := false
	var seen_bright := false
	for _tick in roundi(2.0 / STEP):
		drops.step(STEP)
		var alpha := drops.get_drops()[0].modulate.a
		seen_dim = seen_dim or alpha < 1.0
		seen_bright = seen_bright or alpha == 1.0
	_expect(seen_dim and seen_bright, "blinking alternates")
	_expect(drops.get_drops().size() == 4, "still there just before 12 s")
	for _tick in roundi(1.0 / STEP):
		drops.step(STEP)
	_expect(drops.get_drops().is_empty(), "gone after 12 s")
	_expect(drops.spawn(&"frost_bell", Vector2.ZERO) != null, "room again once they expire")
	_free_main(main)


func _test_heart_heals_everyone_and_waits() -> void:
	var main := _echo_party(&"arcanist", [&"vanguard", &"mender"])
	var hero: HeroActor = main.player
	var first: EchoActor = main.echoes[0]
	var second: EchoActor = main.echoes[1]
	var drops: FieldDrops = main.field_drops
	hero.position = Vector2.ZERO
	first.position = Vector2(300.0, 0.0)
	second.position = Vector2(-300.0, 0.0)
	var heart := drops.spawn(&"ember_heart", Vector2(10.0, 0.0))
	drops.step(STEP)
	_expect(
		not drops.get_drops().is_empty() and drops.get_drops()[0] == heart,
		"with nobody wounded the heart is not used"
	)
	_expect(heart.global_position == Vector2(10.0, 0.0), "and does not creep up on the hero")
	_expect(_callouts(main).is_empty(), "and says nothing")

	hero.health = 10.0
	first.health = first.max_health - 3.0
	var hero_healing := hero.total_healing_done
	drops.step(STEP)
	_expect(drops.get_drops().is_empty(), "a wounded hero uses it")
	_expect(is_equal_approx(hero.health, 10.0 + hero.max_health * 0.12), "hero +12%% of maximum: %s" % hero.health)
	_expect(first.health == first.max_health, "an echo is topped up, not over: %s" % first.health)
	_expect(second.health == second.max_health, "a healthy echo is untouched")
	_expect(hero.total_healing_done == hero_healing, "it is not the hero's own healing in the report")
	_expect(_callouts(main) == ["Ember Heart +12%"], "a callout names it: %s" % [_callouts(main)])
	var effects := 0
	for node in main.get_children():
		effects += 1 if node is Node2D and node.get_script() == FieldDrops.HEAL_TARGET_EFFECT else 0
	for node in drops.get_children():
		effects += 1 if node.get_script() == FieldDrops.HEAL_TARGET_EFFECT else 0
	_expect(effects == 2, "the heal effect plays on each healed actor, not the healthy one: %d" % effects)

	# Echoes at full health are healed too when hurt, hero full.
	hero.health = hero.max_health
	second.health = 10.0
	drops.spawn(&"ember_heart", hero.position)
	drops.step(STEP)
	_expect(
		is_equal_approx(second.health, 10.0 + second.max_health * 0.12) and drops.get_drops().is_empty(),
		"a hurt echo alone is reason enough: %s" % second.health
	)
	_free_main(main)


func _test_magnet_and_collection() -> void:
	var main := _make_main(&"gate_yard")
	var hero: HeroActor = main.player
	var drops: FieldDrops = main.field_drops
	hero.position = Vector2.ZERO
	hero.health = 50.0
	var heart := drops.spawn(&"ember_heart", Vector2(100.0, 0.0))
	drops.step(STEP)
	_expect(heart.global_position == Vector2(100.0, 0.0), "beyond 90 px nothing moves")
	heart.global_position = Vector2(89.0, 0.0)
	drops.step(STEP)
	_expect(
		heart.global_position.x < 89.0 and heart.global_position.x > 80.0,
		"within 90 px it slides toward the hero: %s" % heart.global_position.x
	)
	var steps := 0
	while not drops.get_drops().is_empty() and steps < 120:
		drops.step(STEP)
		steps += 1
	_expect(drops.get_drops().is_empty() and hero.health > 50.0, "it reaches the hero and heals")
	_expect(steps < 20, "faster than walking away: %d steps" % steps)
	hero.health = 50.0
	drops.spawn(&"ember_heart", Vector2(29.0, 0.0))
	drops.step(STEP)
	_expect(drops.get_drops().is_empty(), "inside 30 px it is collected at once")
	hero.health = 50.0
	drops.spawn(&"ember_heart", Vector2(31.0, 0.0))
	var before := drops.get_drops()[0].global_position
	drops.step(STEP)
	_expect(
		drops.get_drops().size() == 1 and drops.get_drops()[0].global_position.x < before.x,
		"31 px is the magnet's, not the hand's"
	)
	# A dead hero collects nothing.
	hero.is_defeated = true
	drops.step(STEP)
	_expect(drops.get_drops().size() == 1, "a defeated hero collects nothing")
	hero.is_defeated = false
	_free_main(main)


func _test_echoes_do_not_collect() -> void:
	var main := _echo_party(&"arcanist", [&"vanguard"])
	var hero: HeroActor = main.player
	var echo: EchoActor = main.echoes[0]
	var drops: FieldDrops = main.field_drops
	hero.position = Vector2(500.0, 500.0)
	echo.position = Vector2.ZERO
	echo.health = 5.0
	drops.spawn(&"ember_heart", Vector2(5.0, 0.0))
	for _tick in 30:
		drops.step(STEP)
	_expect(drops.get_drops().size() == 1 and echo.health == 5.0, "an echo standing on a drop does nothing")
	_free_main(main)


func _test_bell_freezes_every_enemy() -> void:
	var main := _make_main(&"gate_yard")
	var hero: HeroActor = main.player
	var drops: FieldDrops = main.field_drops
	(main.get_node("Enemies") as EnemySpawner).clear_enemies()
	main.room_runner.set_physics_process(false)
	hero.position = Vector2.ZERO
	drops.spawn(&"frost_bell", Vector2(10.0, 0.0))
	drops.step(STEP)
	_expect(drops.get_drops().size() == 1, "with no enemy alive the bell waits")
	var enemies: Array[EnemyActor] = [
		_enemy(main, DrifterScene, Vector2(400.0, 0.0)),
		_enemy(main, BruteScene, Vector2(-400.0, 0.0)),
		_enemy(main, HexcallerScene, Vector2(0.0, 400.0)),
	]
	enemies[1].apply_freeze(1.0)
	drops.step(STEP)
	_expect(drops.get_drops().is_empty(), "a living enemy takes it")
	for enemy in enemies:
		_expect(enemy.is_frozen() and is_equal_approx(enemy.get_freeze_left(), 2.5), "%s is frozen 2.5 s" % enemy.name)
	_expect(_callouts(main) == ["Frost Bell! Frozen 2.5 s"], "a callout names it: %s" % [_callouts(main)])
	_free_main(main)


# --- Where drops come from ---


func _test_kills_drop_in_every_room_kind() -> void:
	# A combat room: the hero's kill puts a heart down where the enemy fell.
	var main := _make_main(&"gate_yard")
	main.field_drops.random.seed = _seed_giving(&"ember_heart")
	var enemy := _enemy(main, DrifterScene, Vector2(300.0, -200.0))
	enemy.take_damage(1000.0)
	var drops: Array[FieldDrop] = main.field_drops.get_drops()
	_expect(
		drops.size() == 1 and drops[0].definition.id == &"ember_heart"
		and drops[0].global_position.is_equal_approx(Vector2(300.0, -200.0)),
		"a room kill drops where the enemy fell"
	)
	_expect(main._mcp_state()["field_drops"]["drops"].size() == 1, "the state dump lists it")
	_free_main(main)

	# The open arena.
	main = _make_main(RoomCatalog.ARENA_ROOM_ID)
	main.field_drops.random.seed = _seed_giving(&"frost_bell")
	enemy = _enemy(main, DrifterScene, Vector2(-300.0, 100.0))
	enemy.take_damage(1000.0)
	drops = main.field_drops.get_drops()
	_expect(drops.size() == 1 and drops[0].definition.id == &"frost_bell", "the arena drops too")
	_free_main(main)

	# The Trial: enemies belong to the director.
	main = _make_main(RoomCatalog.TRIAL_ROOM_ID)
	main.field_drops.random.seed = _seed_giving(&"ember_heart")
	var trial_enemy: EnemyActor = main.encounter_director._spawn_enemy(&"drifter", Vector2(200.0, 200.0), 0.0)
	trial_enemy.take_damage(1000.0)
	drops = main.field_drops.get_drops()
	_expect(drops.size() == 1 and drops[0].definition.id == &"ember_heart", "Trial kills drop")
	_free_main(main)

	# Clearing or trimming enemies is not a kill.
	main = _make_main(&"gate_yard")
	var draws_before: int = main.field_drops.draws
	(main.get_node("Enemies") as EnemySpawner).clear_enemies()
	_expect(main.field_drops.draws == draws_before, "clearing enemies rolls nothing")
	_free_main(main)


func _test_cleanup() -> void:
	var main := _make_main(&"gate_yard")
	var drops: FieldDrops = main.field_drops
	drops.spawn(&"ember_heart", Vector2(200.0, 200.0))
	drops.spawn(&"frost_bell", Vector2(-200.0, 200.0))
	drops.draws = 5
	main._enter_room(&"slinger_walk", main.room_runner.run_seed, 1)
	_expect(drops.get_drops().is_empty(), "a room change clears the floor")
	_expect(drops.draws == 0, "and restarts the stream")
	var fresh := RandomNumberGenerator.new()
	fresh.seed = FieldDropTable.seed_for(main.room_runner.run_seed, 1)
	_expect(fresh.state == drops.random.state, "seeded from the run seed and the room index")

	drops.spawn(&"ember_heart", Vector2(200.0, 200.0))
	main._on_player_defeated()
	_expect(drops.get_drops().is_empty(), "the hero's death clears the floor")
	_free_main(main)

	main = _make_main(&"gate_yard")
	drops = main.field_drops
	drops.spawn(&"ember_heart", Vector2(200.0, 200.0))
	main._begin_run()
	_expect(drops.get_drops().is_empty(), "a new run starts with an empty floor")
	drops.spawn(&"ember_heart", Vector2(200.0, 200.0))
	var kills_during_death: Array = []
	main._defeat_transition_pending = true
	var enemy := _enemy(main, DrifterScene, Vector2(300.0, 0.0))
	var draws_before: int = drops.draws
	enemy.take_damage(1000.0)
	kills_during_death.append(drops.draws)
	_expect(kills_during_death[0] == draws_before, "no drops while the hero is going down")
	_free_main(main)


# --- Freeze ---


func _test_freeze_status() -> void:
	var main := _make_main(&"gate_yard")
	var enemy := _enemy(main, DrifterScene, Vector2(400.0, 400.0))
	_expect(not enemy.is_frozen(), "not frozen to begin with")
	enemy.apply_freeze(0.0)
	enemy.apply_freeze(-1.0)
	_expect(not enemy.is_frozen(), "nothing to freeze for")
	enemy.apply_freeze(1.0)
	enemy.apply_freeze(0.4)
	_expect(is_equal_approx(enemy.get_freeze_left(), 1.0), "a shorter freeze never cuts a longer one")
	enemy.apply_freeze(2.5)
	_expect(is_equal_approx(enemy.get_freeze_left(), 2.5), "a longer one replaces it")
	_expect(enemy._mcp_state()["is_frozen"] == true, "the state dump says so")
	# Damage lands on a frozen enemy.
	enemy.take_damage(10.0)
	_expect(enemy.health == enemy.max_health - 10.0 and enemy.is_frozen(), "it still takes damage, and stays frozen")
	enemy.take_damage(1000.0)
	_expect(enemy.is_defeated, "and can be killed")
	var dead := _enemy(main, DrifterScene, Vector2(400.0, 400.0))
	dead.take_damage(1000.0)
	dead.apply_freeze(2.0)
	_expect(not dead.is_frozen(), "the dead are not frozen")
	_free_main(main)


func _test_freeze_drifter_and_skitter() -> void:
	var main := _quiet_main()
	var hero: HeroActor = main.player
	hero.position = Vector2(-300.0, 0.0)
	var drifter = _enemy(main, DrifterScene, Vector2(300.0, 0.0))
	drifter.move_direction = Vector2.LEFT
	drifter.direction_time_left = 1.5
	var skitter = _enemy(main, SkitterScene, Vector2(300.0, 300.0))
	skitter.contact_time_left = 0.3
	for enemy in [drifter, skitter]:
		enemy.apply_freeze(1.0)
	var drifter_start: Vector2 = drifter.position
	var skitter_start: Vector2 = skitter.position
	for _tick in 50:
		drifter._physics_process(STEP)
		skitter._physics_process(STEP)
	_expect(drifter.position == drifter_start and drifter.direction_time_left == 1.5, "a frozen Drifter neither moves nor turns")
	_expect(skitter.position == skitter_start and skitter.contact_time_left == 0.3, "a frozen Skitter neither chases nor counts contact")
	_expect(drifter.velocity == Vector2.ZERO and skitter.velocity == Vector2.ZERO, "both stand still")
	for _tick in 20:
		drifter._physics_process(STEP)
		skitter._physics_process(STEP)
	_expect(not drifter.is_frozen() and not skitter.is_frozen(), "the freeze ends")
	_expect(drifter.position != drifter_start and drifter.direction_time_left < 1.5, "the Drifter wanders on")
	_expect(skitter.position != skitter_start, "the Skitter resumes its chase")

	# Contact damage: stand on the hero, in the real physics loop.
	hero.position = Vector2.ZERO
	hero.health = hero.max_health
	var biter = _enemy(main, SkitterScene, Vector2.ZERO)
	biter.set_physics_process(true)
	hero.set_physics_process(false)
	biter.apply_freeze(1.0)
	for _frame in 40:
		await physics_frame
	_expect(hero.health == hero.max_health, "a frozen Skitter on the hero deals no contact damage")
	for _frame in 40:
		await physics_frame
	_expect(hero.health < hero.max_health, "and bites once thawed: %s" % hero.health)
	_free_main(main)


func _test_freeze_brute() -> void:
	var main := _quiet_main()
	var hero: HeroActor = main.player
	hero.position = Vector2(50.0, 0.0)
	var brute = _enemy(main, BruteScene, Vector2.ZERO)
	brute._physics_process(STEP)
	_expect(brute.state == &"windup", "setup: the Brute winds up")
	for _tick in 18:
		brute._physics_process(STEP)
	var left: float = brute.state_time_left
	brute.apply_freeze(1.0)
	for _tick in 50:
		brute._physics_process(STEP)
	_expect(brute.state == &"windup" and brute.state_time_left == left, "the windup is held where it was")
	_expect(hero.health == hero.max_health, "no slam while frozen")
	for _tick in 40:
		brute._physics_process(STEP)
	_expect(brute.state_time_left < left, "the windup resumes")
	for _tick in 40:
		brute._physics_process(STEP)
	_expect(hero.health < hero.max_health, "and the slam lands in the end")

	# Between states: recover turns the body grey; a freeze and thaw leave it so.
	var brute_two = _enemy(main, BruteScene, Vector2(600.0, 600.0))
	brute_two.state = &"recover"
	brute_two.state_time_left = 0.7
	var recover_color := _base_color(brute_two).lerp(Color(0.45, 0.45, 0.45), 0.65)
	brute_two.body.color = recover_color
	brute_two.apply_freeze(0.9)
	_expect(brute_two.body.color == recover_color, "freezing does not repaint the body")
	for _tick in 40:
		brute_two._physics_process(STEP)
	_expect(
		brute_two.state_time_left == 0.7 and brute_two.state == &"recover"
		and brute_two.body.color == recover_color,
		"recover waits frozen with its colour"
	)
	for _tick in 20:
		brute_two._physics_process(STEP)
	_expect(not brute_two.is_frozen() and brute_two.body.color == recover_color and brute_two.body.modulate == Color.WHITE, "thawed: the same colour, no tint")
	for _tick in 50:
		brute_two._physics_process(STEP)
	_expect(brute_two.state_time_left < 0.7, "recover runs on")
	_free_main(main)


func _test_freeze_hexcaller() -> void:
	var main := _quiet_main()
	var hero: HeroActor = main.player
	hero.position = Vector2.ZERO
	var caster = _enemy(main, HexcallerScene, Vector2(600.0, 0.0))
	var cooldown: float = caster.cast_cooldown_left
	caster.apply_freeze(1.0)
	var start: Vector2 = caster.position
	for _tick in 50:
		caster._physics_process(STEP)
	_expect(caster.position == start and caster.cast_cooldown_left == cooldown, "frozen: no approach, no cooldown")
	for _tick in 60:
		caster._physics_process(STEP)
	_expect(caster.position != start or caster.cast_cooldown_left < cooldown, "it carries on after thawing")

	# Frozen mid-cast: the circle holds, then can be broken or killed.
	var second = _enemy(main, HexcallerScene, Vector2(300.0, 0.0))
	second.set("target", hero)
	second.cast_cooldown_left = 0.0
	second._physics_process(STEP)
	_expect(second.is_casting(), "setup: casting")
	for _tick in 30:
		second._physics_process(STEP)
	var cast_left: float = second.state_time_left
	second.apply_freeze(2.0)
	for _tick in 90:
		second._physics_process(STEP)
	_expect(second.is_casting() and second.state_time_left == cast_left, "the cast waits")
	_expect(hero.health == hero.max_health, "the circle does not resolve")
	var interrupted: Array[bool] = [false]
	second.cast_interrupted.connect(func() -> void: interrupted[0] = true)
	second.take_damage(1.0, true)
	_expect(interrupted[0] and not second.is_casting() and second.is_frozen(), "an interrupting hit breaks a frozen cast")

	var third = _enemy(main, HexcallerScene, Vector2(300.0, 100.0))
	third.set("target", hero)
	third.cast_cooldown_left = 0.0
	third._physics_process(STEP)
	third.apply_freeze(2.0)
	var defeats: Array[int] = [0]
	third.defeated.connect(func(_xp: int) -> void: defeats[0] += 1)
	third.take_damage(third.max_health)
	_expect(third.is_defeated and defeats[0] == 1, "a frozen caster can be killed")
	_free_main(main)


func _test_freeze_slinger() -> void:
	var main := _quiet_main()
	var hero: HeroActor = main.player
	hero.position = Vector2.ZERO
	var slinger = _enemy(main, SlingerScene, Vector2(300.0, 0.0))
	var cooldown: float = slinger.fire_cooldown_left
	slinger.apply_freeze(2.0)
	var start: Vector2 = slinger.position
	for _tick in 100:
		slinger._physics_process(STEP)
	_expect(
		slinger.fire_cooldown_left == cooldown and slinger.state == &"kite" and slinger.position == start,
		"a frozen Slinger holds its fire timer and its place"
	)
	_expect(_shots(main).is_empty(), "no dart leaves it")
	for _tick in 90:
		slinger._physics_process(STEP)
	_expect(slinger.state == &"windup", "once thawed it aims")
	# A dart already in flight keeps flying when the Slinger is frozen.
	var shot := ShotScene.instantiate() as EnemyShot
	main.add_child(shot)
	shot.launch(Vector2(100.0, 400.0), Vector2.RIGHT, 14.0, 420.0, 640.0)
	slinger.apply_freeze(2.0)
	var shot_start := shot.position
	shot._physics_process(0.1)
	_expect(shot.position.x > shot_start.x + 40.0, "a dart in flight keeps flying")
	shot.queue_free()
	# Frozen mid-windup the aim is held, and nothing fires.
	var windup = _enemy(main, SlingerScene, Vector2(300.0, 200.0))
	windup._start_windup(hero)
	for _tick in 10:
		windup._physics_process(STEP)
	var windup_left: float = windup.state_time_left
	windup.apply_freeze(1.0)
	for _tick in 50:
		windup._physics_process(STEP)
	_expect(windup.state == &"windup" and windup.state_time_left == windup_left, "the windup is held")
	_expect(_shots(main).is_empty(), "and nothing is fired")
	_free_main(main)


func _test_freeze_look_and_state() -> void:
	var main := _quiet_main()
	for scene: PackedScene in [DrifterScene, SkitterScene, BruteScene, HexcallerScene, SlingerScene]:
		var enemy := _enemy(main, scene, Vector2(600.0, 500.0))
		var id := String(enemy.enemy_id)
		_expect(enemy._mcp_state().has("is_frozen") and enemy._mcp_state()["is_frozen"] == false, "%s reports is_frozen" % id)
		enemy.apply_freeze(1.0)
		enemy._process(STEP)
		var shell := enemy.get_node_or_null("FrostShell")
		_expect(enemy._mcp_state()["is_frozen"] == true, "%s reports it frozen" % id)
		_expect(shell != null, "%s shows a shell and shards, not only a colour" % id)
		_expect(enemy.body.modulate == FrostShell.TINT, "%s is tinted" % id)
		_expect(
			is_equal_approx(enemy.sprite.modulate.b, FrostShell.TINT.b) and enemy.sprite.frozen,
			"%s's art is tinted and its animation held" % id
		)
		var colour := enemy.body.color
		for _tick in 62:
			enemy._physics_process(STEP)
		enemy._process(STEP)
		_expect(not enemy.is_frozen(), "%s thaws" % id)
		_expect(enemy.body.modulate == Color.WHITE and enemy.sprite.modulate == Color(1, 1, 1, colour.a), "%s: colours restored" % id)
		_expect(not enemy.sprite.frozen, "%s: animation runs again" % id)
		_expect(shell == null or shell.is_queued_for_deletion(), "%s: the shell is gone" % id)
		_expect(enemy.body.color == colour, "%s: its own body colour was never touched" % id)
	_free_main(main)


# --- Helpers ---


func _make_main(room_id: StringName = &"") -> Node:
	var main := MainScene.instantiate()
	main.start_room_id = room_id
	root.add_child(main)
	current_scene = main
	return main


## A room with no enemies and nothing running by itself: tests step what they test.
func _quiet_main() -> Node:
	var main := _make_main(&"gate_yard")
	(main.get_node("Enemies") as EnemySpawner).clear_enemies()
	main.room_runner.set_physics_process(false)
	main.field_drops.set_physics_process(false)
	main.player.set_physics_process(false)
	main.player.invulnerability_time_left = 0.0
	return main


func _echo_party(hero_job: StringName, echo_jobs: Array[StringName]) -> Node:
	var main := MainScene.instantiate()
	main.party_slots = echo_jobs.size()
	main.start_room_id = &"gate_yard"
	root.add_child(main)
	current_scene = main
	var none: Array[int] = []
	var levels: Array[int] = []
	levels.resize(echo_jobs.size())
	levels.fill(3)
	_expect(
		main.apply_scenario(hero_job, &"", 3, &"", echo_jobs, levels, none, &"gate_yard"),
		"setup: a party with echoes"
	)
	(main.get_node("Enemies") as EnemySpawner).clear_enemies()
	main.room_runner.set_physics_process(false)
	main.field_drops.set_physics_process(false)
	main.player.set_physics_process(false)
	for echo: EchoActor in main.echoes:
		echo.set_physics_process(false)
	return main


func _enemy(main: Node, scene: PackedScene, position: Vector2) -> EnemyActor:
	var spawner := main.get_node("Enemies") as EnemySpawner
	var enemy: EnemyActor = scene.instantiate()
	spawner.add_child(enemy)
	enemy.defeated.connect(spawner._on_enemy_defeated)
	enemy.killed.connect(spawner.enemy_killed.emit)
	enemy.set_physics_process(false)
	enemy.global_position = position
	return enemy


func _base_color(enemy: EnemyActor) -> Color:
	return enemy._base_body_color


func _shots(main: Node) -> Array[Node]:
	var shots: Array[Node] = []
	for child in main.get_children():
		if child is EnemyShot and not child.is_queued_for_deletion():
			shots.append(child)
	return shots


## A seed whose first roll gives `drop_id`.
func _seed_giving(drop_id: StringName) -> int:
	var rng := RandomNumberGenerator.new()
	for candidate in range(1, 5000):
		rng.seed = candidate
		if FieldDropTable.roll(rng) == drop_id:
			return candidate
	return 1


func _callouts(main: Node) -> Array[String]:
	var texts: Array[String] = []
	for child in main.get_children():
		if child is LootCallout and not child.is_queued_for_deletion():
			texts.append(child._label.text)
	return texts


func _free_main(main: Node) -> void:
	main.free()
	current_scene = null
	paused = false


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

