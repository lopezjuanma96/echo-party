extends SceneTree


const MainScene := preload("res://src/main/main.tscn")
const HexcallerScene := preload("res://src/enemy/hexcaller.tscn")
const DrifterScene := preload("res://src/enemy/enemy.tscn")
const PHYSICS_STEP := 1.0 / 60.0
const PICKUP_CLEARANCE := 80.0

var _failures: Array[String] = []
var _cases := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	for test: Callable in [
		_test_catalog_and_slots,
		_test_offers_use_their_own_stream,
		_test_pickup_positions,
		_test_pickups_per_room,
		_test_pickup_dwell,
		_test_pickup_freezes_while_paused,
		_test_pickup_under_the_hero_waits,
		_test_replacement,
		_test_cleanup,
		_test_clapper_melee,
		_test_clapper_projectile,
		_test_clapper_is_not_spent,
		_test_two_charms_then_the_third,
		_test_salve_knot,
		_test_splinter_bead,
		_test_trial_panel_assist,
		_test_echoes_and_records,
	]:
		_cases += 1
		await test.call()

	if _failures.is_empty():
		print("Run loot tests passed (%d cases)." % _cases)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _test_catalog_and_slots() -> void:
	for item_id: StringName in LootTable.CHARM_POOL:
		var item := ItemCatalog.get_item(item_id)
		_expect(
			item != null and item.id == item_id and item.kind == ItemDefinition.Kind.CHARM
			and not item.display_name.is_empty() and not item.summary.is_empty(),
			"%s resolves to a named charm" % item_id
		)
	var loadout := RunLoadout.new()
	_expect(not loadout.take(&"no_such_item") and loadout.charm_id.is_empty(), "unknown IDs are refused")
	_expect(
		loadout.take(&"clapper_charm") and loadout.charm_id == &"clapper_charm" and loadout.item_id.is_empty(),
		"a charm goes in the charm slot"
	)
	loadout.item_id = &"something"
	_expect(loadout.spend_item() == &"something" and loadout.item_id.is_empty(), "spending empties the slot")
	loadout.clear()
	_expect(loadout.charm_id.is_empty(), "clear empties the slots")


func _test_offers_use_their_own_stream() -> void:
	for run_seed: int in [0, 8919, 16838]:
		for tier in RoomCatalog.TIERS.size():
			seed(1)
			var first := LootTable.offer(run_seed, tier)
			seed(2)
			_expect(
				first == LootTable.offer(run_seed, tier),
				"seed %d tier %d offers the same items" % [run_seed, tier]
			)
			for item_id in first:
				_expect(ItemCatalog.get_item(item_id) != null, "offered ID resolves: %s" % item_id)
	var orders := {}
	for hero_number in range(1, 30):
		var run_seed := 1000 + hero_number * 7919
		var offered := LootTable.offer(run_seed, 0)
		offered.append_array(LootTable.offer(run_seed, 2))
		orders[str(offered)] = true
		var distinct := {}
		for item_id in offered:
			distinct[item_id] = true
		_expect(
			offered.size() == 3 and distinct.size() == LootTable.CHARM_POOL.size(),
			"rooms 1 and 3 offer each charm once: %s" % [offered]
		)
	_expect(orders.size() == 6, "seeds reach every order: %s" % [orders.keys()])
	for tier: int in [-1, 1, 3, 4]:
		_expect(LootTable.offer(8919, tier).is_empty(), "tier %d offers nothing yet" % tier)


func _test_pickup_positions() -> void:
	for room_id: StringName in RoomCatalog.ROOMS:
		if RoomCatalog.get_kind(room_id) != RoomCatalog.KIND_COMBAT:
			continue
		var solids := RoomCatalog.get_obstacles(room_id)
		solids.append(RoomCatalog.get_exit(room_id))
		for position in LootTable.PICKUP_POSITIONS:
			for rect in solids:
				_expect(
					position.distance_to(position.clamp(rect.position, rect.end)) >= PICKUP_CLEARANCE,
					"%s: pickup %s is clear of %s" % [room_id, position, rect]
				)


func _test_pickups_per_room() -> void:
	for room_id: StringName in RoomCatalog.ROOMS:
		var main := _make_main(room_id)
		if RoomCatalog.get_kind(room_id) == RoomCatalog.KIND_COMBAT:
			main.room_runner.debug_clear_room()
		elif room_id == RoomCatalog.TRIAL_ROOM_ID:
			main.encounter_director.try_trigger(5, false, [&"vanguard"])
			main.debug_clear_encounter()
			main.room_runner.step()
		var expected: int = {&"gate_yard": 2, &"bell_vestry": 1, &"brute_yard": 1}.get(room_id, 0)
		_expect(_pickups().size() == expected, "%s drops %d pickups" % [room_id, expected])
		_expect(
			main._mcp_state()["loot"]["pickups"].size() == expected,
			"%s exposes its pickups" % room_id
		)
		_free_main(main)


func _test_pickup_dwell() -> void:
	var main := _cleared_gate_yard()
	var pickup := _pickups()[0]
	var item := pickup.item
	main._update_run_hud()
	_expect(
		main.run_value.text == "Run 1 · Room 1/4 · Loot on floor · Exit east ▶",
		"the run line mentions the loot: %s" % main.run_value.text
	)
	_expect(
		pickup.get_panel_text().contains(item.display_name)
		and pickup.get_panel_text().contains("CHARM")
		and pickup.get_panel_text().contains(item.summary)
		and not pickup.get_panel_text().contains("Replaces"),
		"the pickup names, classes, and explains itself: %s" % pickup.get_panel_text()
	)
	_expect(main._loot_charm_label.text == "Charm — none", "the empty slot is shown")

	pickup.step(PHYSICS_STEP)
	main.player.position = pickup.position + Vector2(LootPickup.TAKE_RADIUS + 1.0, 0.0)
	_step(pickup, 2.0)
	_expect(pickup.progress_seconds == 0.0, "standing outside the radius does nothing")
	main.player.position = pickup.position + Vector2(LootPickup.TAKE_RADIUS - 1.0, 0.0)
	_step(pickup, 0.7)
	_expect(
		not pickup.is_taken and pickup.get_progress() > 0.9 and main.player.run_loadout.charm_id.is_empty(),
		"0.7 s is not enough"
	)
	main.player.position = pickup.position + Vector2(100.0, 0.0)
	pickup.step(PHYSICS_STEP)
	_expect(pickup.progress_seconds == 0.0, "leaving resets the meter")
	main.player.position = pickup.position
	_step(pickup, 0.7)
	_expect(not pickup.is_taken, "the meter starts over")
	_step(pickup, 0.05)
	_expect(
		main.player.run_loadout.charm_id == item.id and _pickups().is_empty(),
		"0.75 s takes it and removes the offer"
	)
	_expect(
		main._loot_charm_label.text == "%s — Ready" % item.display_name
		and not main.run_value.text.contains("Loot"),
		"the HUD shows the charm: %s" % main._loot_charm_label.text
	)
	_free_main(main)


func _test_pickup_freezes_while_paused() -> void:
	var main := _cleared_gate_yard()
	var pickup := _pickups()[0]
	var item_id := pickup.item.id
	await physics_frame
	await physics_frame
	main.player.position = pickup.position
	paused = true
	for _frame in 60:
		await physics_frame
	_step(pickup, 2.0)
	_expect(pickup.progress_seconds == 0.0 and not pickup.is_taken, "the meter is frozen while paused")
	paused = false
	for _frame in 75:
		await physics_frame
	_expect(
		main.player.run_loadout.charm_id == item_id,
		"the real physics loop takes it once unpaused"
	)
	_free_main(main)


func _test_pickup_under_the_hero_waits() -> void:
	var main := _make_main(&"gate_yard")
	main.player.position = LootTable.PICKUP_POSITIONS[0]
	main.room_runner.debug_clear_room()
	var pickup := _pickups()[0]
	_step(pickup, 2.0)
	_expect(not pickup.is_taken and not pickup.armed, "a pickup under the hero stays unarmed")
	main.player.position += Vector2(100.0, 0.0)
	pickup.step(PHYSICS_STEP)
	main.player.position = pickup.position
	_step(pickup, 0.8)
	_expect(pickup.is_taken, "it arms once the hero steps off")
	_free_main(main)


func _test_replacement() -> void:
	var main := _make_main(&"bell_vestry")
	var third := LootTable.offer(main.room_runner.run_seed, 2)[0]
	var held := LootTable.offer(main.room_runner.run_seed, 0)[0]
	main.player.take_loot(held)
	main.player.charm_cooldown_left = 5.0
	main.room_runner.debug_clear_room()
	var pickup := _pickups()[0]
	_expect(pickup.item.id == third and third != held, "room 3 offers a charm not offered before")
	_expect(
		pickup.get_panel_text().contains("Replaces %s" % ItemCatalog.get_display_name(held)),
		"a full slot warns what it destroys: %s" % pickup.get_panel_text()
	)
	pickup.step(PHYSICS_STEP)
	main.player.position = pickup.position
	_step(pickup, 0.8)
	_expect(
		main.player.run_loadout.charm_id == third and main.player.charm_cooldown_left == 0.0,
		"the third charm replaces it and arrives ready"
	)
	_free_main(main)


func _test_cleanup() -> void:
	# The door works with the loot left behind.
	var main := _cleared_gate_yard()
	_expect(main.room_runner.is_exit_open(), "the door opens with loot on the floor")
	main.player.position = RoomCatalog.get_exit(&"gate_yard").get_center()
	main._on_room_exit_reached()
	_expect(
		main.room_runner.index == 1 and _pickups().is_empty() and main.player.run_loadout.charm_id.is_empty(),
		"leaving removes the pickup and takes nothing"
	)
	main.player.take_loot(&"clapper_charm")
	main.room_runner.debug_clear_room()
	main.player.charm_cooldown_left = 3.0
	main.room_runner.debug_clear_room()
	main.player.position = RoomCatalog.get_exit(main.room_runner.room_id).get_center()
	main._on_room_exit_reached()
	_expect(
		main.player.run_loadout.charm_id == &"clapper_charm"
		and is_equal_approx(main.player.charm_cooldown_left, 3.0),
		"the charm and its cooldown carry across rooms"
	)
	_free_main(main)

	main = _cleared_gate_yard()
	main.player.take_loot(&"clapper_charm")
	main.player.take_damage(10000.0)
	main.player.invulnerability_time_left = 0.0
	main.player.take_damage(10000.0)
	await process_frame
	_expect(
		main.run_number == 2 and _pickups().is_empty() and main.player.run_loadout.charm_id.is_empty()
		and main._loot_charm_label.text == "Charm — none",
		"death removes the pickup and empties the slot; the next run starts empty"
	)
	_free_main(main)

	main = _make_main(&"gate_yard")
	main.player.take_damage(10000.0)
	main.player.invulnerability_time_left = 0.0
	main.player.take_damage(10000.0)
	main.room_runner.debug_clear_room()
	_expect(_pickups().is_empty(), "nothing drops during a defeat transition")
	await process_frame
	_free_main(main)


func _test_clapper_melee() -> void:
	var main := _make_main(&"gate_yard", &"mender")
	var caster := _casting_hexcaller(main, main.player.position + Vector2(50.0, 0.0))
	main.player.set_aim_direction(Vector2.RIGHT)
	main.player._swing_melee(WeaponCatalog.get_weapon(&"mace"))
	_expect(caster.is_casting(), "without a charm the Mace does not break the cast")

	var fired: Array[StringName] = []
	main.player.charm_fired.connect(func(item_id: StringName, _target: Node2D) -> void: fired.append(item_id))
	main.player.take_loot(&"clapper_charm")
	main.player._swing_melee(WeaponCatalog.get_weapon(&"mace"))
	_expect(
		not caster.is_casting() and fired == [&"clapper_charm"]
		and is_equal_approx(main.player.charm_cooldown_left, 8.0),
		"one Mace hit breaks the cast and spends the charm"
	)
	_expect(
		_callouts(main) == ["Clapper Charm!"],
		"the charm says it fired: %s" % [_callouts(main)]
	)
	main._update_loot_hud()
	_expect(main._loot_charm_label.text == "Clapper Charm — 8.0s", "the HUD counts the recharge")

	_recast(caster, main.player)
	main.player.tick_combat(7.9)
	main.player._swing_melee(WeaponCatalog.get_weapon(&"mace"))
	_expect(caster.is_casting(), "the next cast within 8 s is unaffected")
	main.player.tick_combat(0.2)
	_recast(caster, main.player)
	main.player._swing_melee(WeaponCatalog.get_weapon(&"mace"))
	_expect(not caster.is_casting() and fired.size() == 2, "it works again after 8 s")
	_free_main(main)


func _test_clapper_projectile() -> void:
	var main := _make_main(&"gate_yard", &"mender")
	main.player.take_loot(&"clapper_charm")
	main.player.set_physics_process(false)
	var caster := _casting_hexcaller(main, main.player.position + Vector2(220.0, 0.0))
	main.player.set_aim_direction(Vector2.RIGHT)
	main.player.select_weapon(&"sling")
	var health_before := caster.health
	_expect(main.player.attack_selected_weapon(), "setup: the Sling fires")
	for _frame in 40:
		await physics_frame
	_expect(
		caster.health < health_before and caster.health > health_before - 60.0
		and not caster.is_casting() and main.player.charm_cooldown_left > 0.0,
		"one Sling stone in flight breaks the cast: %s -> %s" % [health_before, caster.health]
	)
	_free_main(main)


func _test_clapper_is_not_spent() -> void:
	var main := _make_main(&"gate_yard", &"vanguard")
	main.player.take_loot(&"clapper_charm")
	main.player.set_aim_direction(Vector2.RIGHT)
	var caster := _casting_hexcaller(main, main.player.position + Vector2(60.0, 0.0))
	main.player._swing_melee(WeaponCatalog.get_weapon(&"lance"))
	_expect(
		not caster.is_casting() and main.player.charm_cooldown_left == 0.0,
		"a weapon that already interrupts keeps the charm"
	)
	caster.state = &"kite"
	main.player._swing_melee(WeaponCatalog.get_weapon(&"sword"))
	_expect(main.player.charm_cooldown_left == 0.0, "a hit on a caster between casts keeps it")

	_recast(caster, main.player)
	caster.spawn_grace = 1.0
	main.player._swing_melee(WeaponCatalog.get_weapon(&"sword"))
	_expect(main.player.charm_cooldown_left == 0.0, "an enemy in spawn grace does not spend it")
	caster.spawn_grace = 0.0

	# Splash from a hit beside the caster is not a direct hit.
	var drifter: EnemyActor = DrifterScene.instantiate()
	main.get_node("Enemies").add_child(drifter)
	drifter.set_physics_process(false)
	drifter.global_position = caster.global_position + Vector2(0.0, 60.0)
	var bolt: Area2D = HeroActor.BOLT_SCENE.instantiate()
	main.add_child(bolt)
	bolt.launch(
		drifter.global_position, Vector2.RIGHT, 10.0, 500.0, 100.0, Color.WHITE,
		false, 80.0, 0.6, &"staff", main.player
	)
	bolt._on_body_entered(drifter)
	_expect(
		caster.is_casting() and main.player.charm_cooldown_left == 0.0 and caster.health < caster.max_health,
		"splash does not trigger the charm"
	)
	_free_main(main)


func _test_echoes_and_records() -> void:
	var documents: Array[String] = []
	var records: Array[String] = []
	for with_loot: bool in [false, true]:
		var main := _make_main(&"gate_yard")
		var jobs: Array[StringName] = [&"mender"]
		var levels: Array[int] = [3]
		var none: Array[int] = []
		_expect(
			main.apply_scenario(&"arcanist", &"", 3, &"", jobs, levels, none, &"gate_yard"),
			"setup: an Arcanist and a Mender echo"
		)
		if with_loot:
			main.player.take_loot(&"clapper_charm")
			var echo: EchoActor = main.echo
			_expect(echo.run_loadout.charm_id.is_empty(), "echoes hold nothing")
			var caster := _casting_hexcaller(main, echo.global_position + Vector2(50.0, 0.0))
			echo.set_aim_direction(Vector2.RIGHT)
			echo._swing_melee(WeaponCatalog.get_weapon(&"mace"))
			_expect(
				caster.is_casting() and main.player.charm_cooldown_left == 0.0,
				"an echo's hit neither interrupts nor spends the hero's charm"
			)
			main.room_runner.debug_clear_room()
			var pickup := _pickups()[0]
			echo.global_position = pickup.position
			main.player.position = Vector2.ZERO
			_step(pickup, 2.0)
			_expect(not pickup.is_taken, "an echo cannot take loot")
		main._start_next_run()
		_expect(main.roster.candidate != null, "setup: the fallen hero is offered")
		records.append(JSON.stringify(main.roster.to_dict()))
		documents.append(JSON.stringify(main.document.to_dict()))
		_expect(main.resolve_default(), "setup: resolve")
		_expect(
			main.player.run_loadout.charm_id.is_empty()
			and (main.echo == null or main.echo.run_loadout.charm_id.is_empty()),
			"a new run starts with empty slots"
		)
		_free_main(main)
	_expect(records[0] == records[1], "the captured record is the same with and without loot")
	_expect(
		documents[0] == documents[1] and not documents[1].contains("charm"),
		"the saved document is the same with and without loot"
	)


func _test_two_charms_then_the_third() -> void:
	var main := _cleared_gate_yard()
	var pickups := _pickups()
	var first := pickups[0].item.id
	var second := pickups[1].item.id
	_expect(
		first != second and pickups[0].position != pickups[1].position
		and first == LootTable.offer(main.room_runner.run_seed, 0)[0],
		"Gate Yard offers two different charms: %s, %s" % [first, second]
	)
	pickups[1].step(PHYSICS_STEP)
	main.player.position = pickups[1].position
	_step(pickups[1], 0.8)
	_expect(
		main.player.run_loadout.charm_id == second and _pickups().is_empty()
		and main._mcp_state()["loot"]["pickups"].is_empty(),
		"taking one removes both"
	)
	_free_main(main)


func _test_salve_knot() -> void:
	var main := _echo_party(&"arcanist", [&"vanguard", &"mender"])
	var hero: HeroActor = main.player
	var near: EchoActor = main.echoes[0]
	var far: EchoActor = main.echoes[1]
	for echo: EchoActor in main.echoes:
		echo.set_physics_process(false)
	hero.position = Vector2.ZERO
	near.position = Vector2(-100.0, 0.0)
	far.position = Vector2(-150.0, 0.0)
	hero.set_aim_direction(Vector2.RIGHT)
	var drifter := _drifter(main, Vector2(50.0, 0.0))
	drifter.max_health = 10000.0
	drifter.health = 10000.0
	var fired: Array[StringName] = []
	hero.charm_fired.connect(func(item_id: StringName, _target: Node2D) -> void: fired.append(item_id))
	hero.take_loot(&"salve_knot")
	hero.health = 10.0
	var sword := WeaponCatalog.get_weapon(&"sword")

	hero._swing_melee(sword)
	_expect(
		hero.health == 10.0 and hero.charm_cooldown_left == 0.0 and fired.is_empty(),
		"it never heals the hero, and keeps its charge when no echo is hurt"
	)
	near.health = near.max_health * 0.5
	far.health = far.max_health * 0.25
	var near_before := near.health
	var far_before := far.health
	hero.set_aim_direction(Vector2.LEFT)
	hero._swing_melee(sword)
	_expect(far.health == far_before and fired.is_empty(), "a swing that hits nothing heals nothing")
	hero.set_aim_direction(Vector2.RIGHT)
	drifter.spawn_grace = 1.0
	hero._swing_melee(sword)
	_expect(far.health == far_before, "an enemy in spawn grace does not trigger it")
	drifter.spawn_grace = 0.0
	hero._swing_melee(sword)
	_expect(
		is_equal_approx(far.health, far_before + 6.0) and near.health == near_before
		and is_equal_approx(hero.total_healing_done, 6.0) and fired == [&"salve_knot"]
		and is_equal_approx(hero.charm_cooldown_left, 2.0),
		"a hit heals the most wounded echo by 6 and counts it as the hero's healing"
	)
	hero._swing_melee(sword)
	_expect(is_equal_approx(far.health, far_before + 6.0), "at most once every 2 s")
	hero.tick_combat(2.0)
	far.position = Vector2(-241.0, 0.0)
	hero._swing_melee(sword)
	_expect(
		is_equal_approx(near.health, near_before + 6.0) and is_equal_approx(far.health, far_before + 6.0),
		"an echo past 240 px is skipped"
	)

	# A bolt hit triggers it too.
	hero.tick_combat(2.0)
	var bolt := _bolt(main, drifter, 0.0, &"wand")
	bolt._on_body_entered(drifter)
	_expect(is_equal_approx(near.health, near_before + 12.0), "a projectile hit heals as well")
	_free_main(main)


func _test_splinter_bead() -> void:
	var main := _make_main(&"gate_yard", &"vanguard")
	var hero: HeroActor = main.player
	(main.get_node("Enemies") as EnemySpawner).clear_enemies()
	hero.position = Vector2.ZERO
	hero.set_aim_direction(Vector2.RIGHT)
	hero.take_loot(&"splinter_bead")
	var fired: Array[StringName] = []
	hero.charm_fired.connect(func(item_id: StringName, _target: Node2D) -> void: fired.append(item_id))
	# Two in the Sword's arc; the third is beside them but out of the arc.
	var first := _drifter(main, Vector2(45.0, 0.0))
	var second := _drifter(main, Vector2(70.0, 0.0))
	var beside := _drifter(main, Vector2(45.0, 60.0))
	var distant := _drifter(main, Vector2(45.0, -90.0))
	var enemies: Array[EnemyActor] = [first, second, beside, distant]
	for enemy in enemies:
		enemy.max_health = 1000.0
		enemy.health = 1000.0
	var damage := hero.attack_damage
	hero._swing_melee(WeaponCatalog.get_weapon(&"sword"))
	_expect(
		is_equal_approx(first.health, 1000.0 - damage)
		and is_equal_approx(second.health, 1000.0 - damage * 1.5)
		and is_equal_approx(beside.health, 1000.0 - damage * 0.5)
		and distant.health == 1000.0
		and fired == [&"splinter_bead"],
		"once per swing, the nearest hit splashes half within 72 px: %s %s %s %s"
			% [first.health, second.health, beside.health, distant.health]
	)

	# A Wand bolt splinters; a Staff bolt already splashes, so it does not.
	for enemy in enemies:
		enemy.health = 1000.0
	_bolt(main, first, 0.0, &"wand")._on_body_entered(first)
	_expect(
		is_equal_approx(beside.health, 995.0) and is_equal_approx(second.health, 995.0),
		"a projectile hit splinters: %s %s" % [beside.health, second.health]
	)
	for enemy in enemies:
		enemy.health = 1000.0
	_bolt(main, first, 80.0, &"staff")._on_body_entered(first)
	_expect(
		is_equal_approx(beside.health, 994.0) and is_equal_approx(second.health, 994.0),
		"Staff splash is unchanged: %s %s" % [beside.health, second.health]
	)

	# A killing hit still splashes; a swing with no live hit does not.
	for enemy in enemies:
		enemy.health = 1000.0
	first.health = 1.0
	hero._swing_melee(WeaponCatalog.get_weapon(&"sword"))
	_expect(is_equal_approx(beside.health, 1000.0 - damage * 0.5), "a killing hit still splashes")
	await process_frame
	beside.health = 1000.0
	second.spawn_grace = 1.0
	hero._swing_melee(WeaponCatalog.get_weapon(&"sword"))
	_expect(beside.health == 1000.0, "a hit that cannot land does not splash")
	_free_main(main)


func _test_trial_panel_assist() -> void:
	# A solo Arcanist covers area, and lacks interrupt and sustain for Bell Court.
	var main := _make_main(&"gate_yard")
	var none: Array[int] = []
	var jobs: Array[StringName] = []
	main.apply_scenario(&"arcanist", &"", 3, &"", jobs, none, none, &"gate_yard")
	var bare: String = main._trial_panel_text()
	var choices := PartyNeeds.uncovered(
		main._party_job_ids(), EncounterCatalog.get_needs(main.encounter_director.encounter_id)
	)
	_expect(
		bare.contains("✗ INTERRUPT · Missing\n") and bare.contains("✓ AREA · Arcanist"),
		"setup: %s" % bare
	)
	main.player.take_loot(&"clapper_charm")
	main._update_trial_hud()
	_expect(
		main._trial_panel_text().contains("✗ INTERRUPT · Missing · Clapper helps")
		and main._trial_panel_text().contains("✗ SUSTAIN · Missing\n"),
		"the charm is named on the need it assists, still missing: %s" % main._trial_panel_text()
	)
	_expect(
		PartyNeeds.uncovered(
			main._party_job_ids(), EncounterCatalog.get_needs(main.encounter_director.encounter_id)
		) == choices,
		"the charm covers nothing, so job stars do not change"
	)
	main.player.take_loot(&"splinter_bead")
	main._update_trial_hud()
	_expect(
		main._trial_panel_text().contains("✓ AREA · Arcanist")
		and not main._trial_panel_text().contains("helps"),
		"a covered need carries no note: %s" % main._trial_panel_text()
	)
	main.player.take_loot(&"salve_knot")
	main._update_trial_hud()
	_expect(
		main._trial_panel_text().contains("✗ SUSTAIN · Missing · Salve helps")
		and main._trial_panel_text().contains("✗ INTERRUPT · Missing\n"),
		"only the assisted need changes: %s" % main._trial_panel_text()
	)
	main.player.clear_loot()
	main._update_trial_hud()
	_expect(main._trial_panel_text() == bare, "without a charm the panel is as before")
	_free_main(main)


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
	return main


func _drifter(main: Node, position: Vector2) -> EnemyActor:
	var drifter: EnemyActor = DrifterScene.instantiate()
	main.get_node("Enemies").add_child(drifter)
	drifter.set_physics_process(false)
	drifter.global_position = position
	return drifter


## A hero bolt resting on `target`, to be landed by hand.
func _bolt(main: Node, target: Node2D, splash_radius: float, weapon_id: StringName) -> Area2D:
	var bolt: Area2D = HeroActor.BOLT_SCENE.instantiate()
	main.add_child(bolt)
	bolt.launch(
		target.global_position, Vector2.RIGHT, 10.0, 500.0, 100.0, Color.WHITE,
		false, splash_radius, 0.6, weapon_id, main.player
	)
	bolt.set_physics_process(false)
	bolt.monitoring = false
	return bolt


func _make_main(room_id: StringName = &"", job_id: StringName = &"") -> Node:
	var main := MainScene.instantiate()
	main.start_room_id = room_id
	root.add_child(main)
	current_scene = main
	if not job_id.is_empty():
		main.player.apply_job_loadout(job_id)
	return main


func _cleared_gate_yard() -> Node:
	var main := _make_main(&"gate_yard")
	main.room_runner.debug_clear_room()
	_expect(_pickups().size() == 2, "setup: two pickups")
	return main


func _free_main(main: Node) -> void:
	main.free()
	current_scene = null
	paused = false


func _pickups() -> Array[LootPickup]:
	var pickups: Array[LootPickup] = []
	for node in get_nodes_in_group(&"loot"):
		pickups.append(node as LootPickup)
	return pickups


func _step(pickup: LootPickup, seconds: float) -> void:
	for _frame in roundi(seconds / PHYSICS_STEP):
		pickup.step(PHYSICS_STEP)


## A stationary Hexcaller mid-cast on the hero, with the room's enemies removed.
func _casting_hexcaller(main: Node, position: Vector2) -> EnemyActor:
	var spawner := main.get_node("Enemies") as EnemySpawner
	spawner.clear_enemies()
	var caster: EnemyActor = HexcallerScene.instantiate()
	spawner.add_child(caster)
	caster.set_physics_process(false)
	caster.global_position = position
	_recast(caster, main.player)
	return caster


func _recast(caster: EnemyActor, target: Node2D) -> void:
	caster.health = caster.max_health
	caster.set("target", target)
	caster.call(&"_start_cast")


func _callouts(main: Node) -> Array[String]:
	var texts: Array[String] = []
	for child in main.get_children():
		if child is LootCallout and not child.is_queued_for_deletion():
			texts.append(child._label.text)
	return texts


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
