extends SceneTree
## The six M5 enemies, the elite modifiers, and the echo rules for them. Enemies are
## stepped by hand, so every result is exact.


const PHYSICS_STEP := 1.0 / 60.0

var _failures: Array[String] = []
var _enemy_deaths := 0
var _xp: Array[int] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_shieldbearer_guard()
	_test_shieldbearer_bash_and_interrupt()
	_test_cinderling_burst()
	await _test_bellringer()
	_test_chanter_link()
	await _test_burrower()
	await _test_twin_wisp()
	await _test_modifiers()
	_test_echo_rules()
	await _test_adoption_counts_as_alive()
	await _test_adopted_enemies_stay_inside_the_walls()
	_test_trials_and_threat_evasion()
	if _failures.is_empty():
		print("New enemy, elite modifier and echo rule tests passed (12 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


# --- helpers ---


func _friendly(at: Vector2, name_text := "Hero") -> HeroActor:
	var actor := HeroActor.new()
	actor.name = name_text
	actor.position = at
	actor.max_health = 1000.0
	actor.health = 1000.0
	actor.damage_invulnerability = 0.0
	actor.spawn_invulnerability = 0.0
	actor.set_physics_process(false)
	root.add_child(actor)
	actor.add_to_group(&"friendly_actors")
	return actor


func _enemy(enemy_id: StringName, at: Vector2, order := 1) -> EnemyActor:
	var enemy := EnemyCatalog.instantiate(enemy_id)
	enemy.position = at
	enemy.spawn_grace = 0.0
	enemy.stable_spawn_order = order
	enemy.name = "E%d" % order
	enemy.set_physics_process(false)
	enemy.defeated.connect(func(xp: int) -> void: _xp.append(xp))
	root.add_child(enemy)
	return enemy


func _host() -> EnemySpawner:
	var spawner := EnemySpawner.new()
	spawner.target_population = 0
	spawner.set_physics_process(false)
	spawner.child_entered_tree.connect(func(node: Node) -> void: node.set_physics_process(false))
	root.add_child(spawner)
	return spawner


func _step(enemies: Array, seconds: float) -> void:
	for _frame in roundi(seconds / PHYSICS_STEP):
		for enemy: Variant in enemies:
			if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
				enemy._physics_process(PHYSICS_STEP)


func _cleanup(nodes: Array) -> void:
	for node: Variant in nodes:
		if is_instance_valid(node):
			node.free()


# --- shieldbearer ---


func _test_shieldbearer_guard() -> void:
	var bearer := _enemy(&"shieldbearer", Vector2.ZERO)
	bearer.facing = Vector2.RIGHT
	var health := bearer.health
	bearer.take_damage(100.0, false, Vector2.LEFT)
	_expect(is_equal_approx(health - bearer.health, 15.0), "A hit from the front takes 15% through the guard")
	health = bearer.health
	bearer.take_damage(100.0, false, Vector2.RIGHT)
	_expect(is_equal_approx(health - bearer.health, 100.0), "A hit from behind takes full damage")
	health = bearer.health
	bearer.take_damage(100.0, false, Vector2.DOWN)
	_expect(is_equal_approx(health - bearer.health, 100.0), "A hit from the side takes full damage")
	health = bearer.health
	bearer.take_damage(100.0)
	_expect(is_equal_approx(health - bearer.health, 100.0), "Area damage with no line ignores the guard")
	health = bearer.health
	bearer.take_damage(10.0, true, Vector2.LEFT)
	_expect(
		not bearer.is_guard_up() and is_equal_approx(bearer.guard_broken_left, 3.0),
		"An interrupting hit breaks the guard for three seconds"
	)
	health = bearer.health
	bearer.take_damage(100.0, false, Vector2.LEFT)
	_expect(is_equal_approx(health - bearer.health, 100.0), "A broken guard lets a frontal hit through")
	_step([bearer], 3.1)
	_expect(bearer.is_guard_up(), "The guard comes back after three seconds")
	# It turns slowly.
	var hero := _friendly(Vector2(0.0, 200.0))
	bearer.facing = Vector2.RIGHT
	bearer.state = &"chase"
	bearer.state_time_left = 0.0
	_step([bearer], 0.5)
	var turned := absf(Vector2.RIGHT.angle_to(bearer.facing))
	_expect(turned > 0.5 and turned <= 1.2 * 0.5 + 0.01, "It turns at about 1.2 radians a second (%.2f)" % turned)
	_cleanup([bearer, hero])


func _test_shieldbearer_bash_and_interrupt() -> void:
	var hero := _friendly(Vector2(50.0, 0.0), "Front")
	var behind := _friendly(Vector2(-70.0, 0.0), "Behind")
	var bearer := _enemy(&"shieldbearer", Vector2.ZERO)
	bearer.facing = Vector2.RIGHT
	_step([bearer], PHYSICS_STEP)
	_expect(bearer.state == &"windup" and bearer.is_casting(), "It starts a bash when its target is in front, and the bash is interruptible")
	var threat := bearer.get_threat()
	_expect(
		not threat.is_empty() and bool(threat["interruptible"]) and float(threat["time_left"]) >= 0.6,
		"The bash threat is visible for at least 0.6 s and flagged interruptible"
	)
	_step([bearer], 1.0)
	_expect(is_equal_approx(hero.health, 950.0) and is_equal_approx(behind.health, 1000.0), "The bash hits in front for 50 and leaves the back alone")
	# An interrupt during the next windup cancels it.
	bearer.state = &"chase"
	bearer.state_time_left = 0.0
	hero.health = 1000.0
	var broken := [0]
	bearer.cast_interrupted.connect(func() -> void: broken[0] += 1)
	_step([bearer], PHYSICS_STEP)
	_expect(bearer.state == &"windup", "Setup: a second bash winds up")
	bearer.take_damage(5.0, true, Vector2.RIGHT)
	_expect(bearer.state == &"stagger" and broken[0] == 1 and not bearer.is_guard_up(), "An interrupt cancels the bash and breaks the guard")
	_step([bearer], 0.9)
	_expect(is_equal_approx(hero.health, 1000.0), "A cancelled bash deals nothing")
	# Freeze holds the windup.
	var frozen_bearer := _enemy(&"shieldbearer", Vector2(500.0, 500.0), 2)
	frozen_bearer.facing = Vector2.RIGHT
	hero.position = Vector2(550.0, 500.0)
	behind.position = Vector2(-9000.0, 0.0)
	_step([frozen_bearer], PHYSICS_STEP)
	var left: float = frozen_bearer.state_time_left
	frozen_bearer.apply_freeze(1.0)
	_step([frozen_bearer], 0.5)
	_expect(is_equal_approx(frozen_bearer.state_time_left, left), "A frozen bearer's windup does not advance")
	_cleanup([bearer, frozen_bearer, hero, behind])


# --- cinderling ---


func _test_cinderling_burst() -> void:
	var hero := _friendly(Vector2(40.0, 0.0))
	var brute := _enemy(&"brute", Vector2(-60.0, 0.0), 2)
	var far_brute := _enemy(&"brute", Vector2(-300.0, 0.0), 3)
	var cinder := _enemy(&"cinderling", Vector2.ZERO, 1)
	var killed := [0]
	cinder.killed.connect(func(_at: Vector2) -> void: killed[0] += 1)
	_step([cinder], PHYSICS_STEP)
	_expect(cinder.state == &"fuse", "It lights its fuse within 60 px of a friendly")
	var threat := cinder.get_threat()
	_expect(float(threat["time_left"]) >= 0.6 and float(threat["radius"]) == 96.0, "The fuse is visible for at least 0.6 s over a radius-96 circle")
	_step([cinder], 1.0)
	_expect(not is_instance_valid(cinder) or cinder.is_queued_for_deletion(), "It is gone after the burst")
	_expect(is_equal_approx(hero.health, 955.0), "The burst hurts a friendly in the circle for 45")
	_expect(is_equal_approx(brute.health, 540.0), "The burst hurts another enemy in the circle for 60")
	_expect(is_equal_approx(far_brute.health, 600.0), "The burst leaves enemies outside the circle alone")
	_expect(killed[0] == 0 and _xp.is_empty(), "A burst is not a kill: no XP and no drop")
	# Killed early: no burst.
	hero.health = 1000.0
	var early := _enemy(&"cinderling", Vector2.ZERO, 4)
	_step([early], 0.3)
	early.take_damage(1000.0)
	_step([early], 1.0)
	_expect(is_equal_approx(hero.health, 1000.0) and _xp == [12], "A cinderling killed during its fuse never bursts, and pays 12 XP")
	_xp.clear()
	_cleanup([hero, brute, far_brute])


# --- bellringer ---


func _test_bellringer() -> void:
	var hero := _friendly(Vector2(0.0, 200.0))
	var host := _host()
	var ringer := host.spawn_authored(&"bellringer", Vector2.ZERO, 5, 0.0)
	ringer.set_physics_process(false)
	_step([ringer], 1.1)
	_expect(ringer.state == &"ring" and ringer.is_casting(), "It starts ringing after its first delay, and the ring is interruptible")
	_expect(ringer.get_cast_progress() >= 0.0, "The ring has a progress bar value")
	_step([ringer], 1.9)
	await process_frame
	_expect(host.get_child_count() == 4, "A finished ring calls three Skitters (children: %d)" % host.get_child_count())
	var skitters := 0
	for child in host.get_children():
		if child.enemy_id == &"skitter":
			skitters += 1
			_expect(child.experience_reward == 0, "A called Skitter pays no XP")
			_expect(child.spawn_grace > 0.0, "A called Skitter spawns with grace")
	_expect(skitters == 3, "All called enemies are Skitters")
	# Interrupt.
	ringer.ring_cooldown_left = 0.0
	_step([ringer], PHYSICS_STEP)
	_expect(ringer.state == &"ring", "Setup: a second ring")
	ringer.take_damage(1.0, true)
	_expect(ringer.state == &"stunned", "An interrupting hit breaks the ring and stuns the ringer")
	_step([ringer], 2.0)
	await process_frame
	_expect(host.get_child_count() == 4, "A broken ring calls nobody")
	# Cumulative damage breaks it too.
	ringer.state = &"kite"
	ringer.ring_cooldown_left = 0.0
	_step([ringer], PHYSICS_STEP)
	ringer.take_damage(30.0)
	_expect(ringer.state == &"ring", "30 damage does not break the ring")
	ringer.take_damage(30.0)
	_expect(ringer.state == &"stunned", "55 cumulative damage breaks the ring")
	# The cap.
	var capped := host.spawn_authored(&"bellringer", Vector2(300.0, 0.0), 6, 0.0)
	capped.set_physics_process(false)
	for index in 8:
		var filler := EnemyCatalog.instantiate(&"skitter")
		capped._called.append(filler)
	capped.ring_cooldown_left = 0.0
	_step([capped], 0.2)
	_expect(capped.state == &"kite", "A ringer with eight called Skitters alive rings no more")
	for filler in capped._called:
		filler.free()
	capped._called.clear()
	_cleanup([hero, host])


# --- chanter ---


func _test_chanter_link() -> void:
	var hero := _friendly(Vector2(0.0, 600.0))
	var chanter := _enemy(&"chanter", Vector2.ZERO, 1)
	var wards: Array[EnemyActor] = []
	for index in 5:
		wards.append(_enemy(&"brute", Vector2(60.0 + 40.0 * index, 0.0), 2 + index))
	var far := _enemy(&"brute", Vector2(900.0, 0.0), 9)
	_step([chanter], PHYSICS_STEP)
	_expect(chanter.linked.size() == 4, "A Chanter links four enemies at most")
	_expect(not chanter.linked.has(wards[4]) and not chanter.linked.has(far), "It links the four nearest, within 300 px")
	var before := wards[0].health
	wards[0].take_damage(100.0)
	_expect(is_equal_approx(before - wards[0].health, 40.0), "A linked enemy takes 40% of a hit")
	before = wards[4].health
	wards[4].take_damage(100.0)
	_expect(is_equal_approx(before - wards[4].health, 100.0), "An unlinked enemy takes full damage")
	chanter.apply_freeze(1.0)
	before = wards[1].health
	wards[1].take_damage(100.0)
	_expect(is_equal_approx(before - wards[1].health, 100.0), "A frozen Chanter's link is down")
	chanter._freeze_left = 0.0
	chanter.take_damage(1000.0)
	await process_frame
	before = wards[2].health
	wards[2].take_damage(100.0)
	_expect(is_equal_approx(before - wards[2].health, 100.0), "Killing the Chanter ends the ward")
	_cleanup([hero, far] + wards)


# --- burrower ---


func _test_burrower() -> void:
	var hero := _friendly(Vector2(200.0, 0.0))
	var burrower := _enemy(&"burrower", Vector2.ZERO)
	_step([burrower], 1.5)
	_expect(burrower.state == &"dive", "It dives after surfacing for 1.4 s")
	_step([burrower], 0.6)
	_expect(burrower.state == &"burrowed" and burrower.is_untargetable(), "It is burrowed after the dive")
	_expect(not burrower.is_in_group(&"enemies") and burrower.is_in_group(&"hidden_enemies"), "Burrowed, it leaves the enemies group")
	var health := burrower.health
	burrower.take_damage(100.0)
	_expect(is_equal_approx(burrower.health, health), "It cannot be damaged while burrowed")
	_expect(not burrower.get_threat().is_empty() and EchoFoes.hidden_threats(self).size() == 1, "Echoes can see where it will come up")
	var before := burrower.global_position.x
	_step([burrower], 0.2)
	_expect(burrower.global_position.x > before + 30.0, "The mound travels toward its target")
	var guard := 0
	while burrower.state != &"erupt" and guard < 240:
		_step([burrower], PHYSICS_STEP)
		guard += 1
	_expect(burrower.state == &"erupt", "It locks an eruption under the target")
	var threat := burrower.get_threat()
	_expect(float(threat["time_left"]) >= 0.6 and not bool(threat["interruptible"]), "The eruption telegraph lasts at least 0.6 s")
	hero.position = Vector2(2000.0, 0.0)
	_step([burrower], 1.0)
	_expect(is_equal_approx(hero.health, 1000.0), "A friendly who moved off the circle takes nothing")
	_expect(burrower.state == &"exposed" and burrower.is_in_group(&"enemies"), "It comes up exposed and hittable")
	# Standing still gets hit.
	var still := _friendly(Vector2.ZERO, "Still")
	burrower.global_position = Vector2(-300.0, 0.0)
	burrower.state = &"surface"
	burrower.state_time_left = 0.0
	_step([burrower], 0.1)
	hero.position = Vector2(5000.0, 0.0)
	still.position = Vector2(-340.0, 0.0)
	burrower.target = still
	_step([burrower], 4.0)
	_expect(still.health < 1000.0 or burrower.state != &"erupt", "Setup: the burrower went down and came up")
	_expect(is_equal_approx(still.health, 945.0), "A friendly standing still takes the eruption for 55 (%.0f)" % still.health)
	# Frost forces it up.
	burrower.state = &"burrowed"
	burrower.remove_from_group(&"enemies")
	burrower.add_to_group(&"hidden_enemies")
	burrower.collision_layer = 0
	burrower.apply_freeze(1.0)
	_expect(burrower.is_in_group(&"enemies") and not burrower.is_untargetable() and burrower.is_frozen(), "A freeze pulls a burrowed enemy out, frozen")
	_cleanup([hero, still, burrower])


# --- twin wisps ---


func _test_twin_wisp() -> void:
	var hero := _friendly(Vector2(0.0, 700.0))
	var host := _host()
	_xp.clear()
	var first := host.spawn_authored(&"twin_wisp", Vector2.ZERO, 3, 0.0)
	_expect(host.get_child_count() == 2, "Spawning one twin_wisp yields the pair")
	var other: EnemyActor = null
	for child in host.get_children():
		if child != first:
			other = child
	_expect(other != null and first.partner == other and other.partner == first, "The pair is linked both ways")
	first.defeated.connect(func(xp: int) -> void: _xp.append(xp))
	other.defeated.connect(func(xp: int) -> void: _xp.append(xp))
	first.take_damage(1000.0)
	_expect(other.is_mourning(), "When one dies the other mourns")
	_step([other], 3.9)
	await process_frame
	_expect(host.get_child_count() == 1 or other.is_mourning(), "The revival has not happened before four seconds")
	_step([other], 0.2)
	await process_frame
	var revived: EnemyActor = null
	for child in host.get_children():
		if child != other and not child.is_queued_for_deletion():
			revived = child
	_expect(revived != null and is_equal_approx(revived.health, revived.max_health * 0.5), "After four seconds the dead wisp returns at half health")
	_expect(revived != null and revived.experience_reward == 0 and not other.is_mourning(), "A revived wisp pays no XP")
	# Killing the survivor during the mourning prevents it.
	revived.free()
	other.partner = null
	other._partner_died()
	other.take_damage(1000.0)
	_step([other], 5.0)
	await process_frame
	var live := 0
	for child in host.get_children():
		if not child.is_queued_for_deletion():
			live += 1
	_expect(live == 0, "A wisp that dies while mourning does not revive anyone")
	_expect(_xp == [45, 45], "A pair pays 45 per body, nothing for the revival: %s" % [_xp])
	_cleanup([hero, host])


# --- modifiers ---


func _test_modifiers() -> void:
	var hero := _friendly(Vector2(0.0, 900.0))
	var host := _host()
	var plain := host.spawn_authored(&"brute", Vector2.ZERO, 1, 0.0)
	var swift := host.spawn_authored(&"brute", Vector2(100.0, 0.0), 1, 0.0, &"swift")
	_expect(is_equal_approx(swift.max_health, plain.max_health * 1.5), "Swift: 1.5 times the health")
	_expect(is_equal_approx(swift.move_speed, plain.move_speed * 1.5), "Swift: 1.5 times the speed")
	_expect(swift.experience_reward == plain.experience_reward * 2, "An elite pays double XP")
	_expect(swift.get_display_name() == "Swift Brute", "The elite's name is shown")
	_expect(swift.get_node_or_null("EliteMarker") != null, "An elite carries its marker")
	var armoured := host.spawn_authored(&"brute", Vector2(200.0, 0.0), 1, 0.0, &"armoured")
	var health := armoured.health
	armoured.take_damage(100.0)
	_expect(is_equal_approx(health - armoured.health, 60.0), "Armoured: hits do 60%")
	var warding := host.spawn_authored(&"brute", Vector2(300.0, 0.0), 1, 0.0, &"warding")
	health = warding.health
	warding.take_damage(100.0)
	_expect(is_equal_approx(warding.health, health), "Warding: the first hit is ignored")
	warding.take_damage(100.0)
	_expect(is_equal_approx(health - warding.health, 100.0), "Warding: the next hit lands")
	_step([warding], 3.1)
	health = warding.health
	warding.take_damage(100.0)
	_expect(is_equal_approx(warding.health, health), "Warding: the ward is back after three seconds")
	_expect(not warding.apply_modifier(&"swift"), "An enemy takes one modifier only")
	var splitting := host.spawn_authored(&"skitter", Vector2(400.0, 0.0), 1, 0.0, &"splitting")
	_xp.clear()
	splitting.defeated.connect(func(xp: int) -> void: _xp.append(xp))
	var base_health := splitting.max_health / 1.5
	splitting.take_damage(10000.0)
	await process_frame
	var shards: Array[EnemyActor] = []
	for child in host.get_children():
		if child.enemy_id == &"skitter" and child != splitting and not child.is_queued_for_deletion() and child.elite_id.is_empty():
			shards.append(child)
	_expect(shards.size() == 2, "Splitting: two shards remain (%d)" % shards.size())
	_expect(shards.size() == 2 and is_equal_approx(shards[0].max_health, base_health * 0.3) and shards[0].experience_reward == 0, "Splitting: shards have 30% health and pay nothing")
	_expect(_xp == [20], "Splitting: only the parent pays, doubled")
	_expect(not EnemyModifiers.has_modifier(&"nothing") and EnemyModifiers.ids().size() == 4, "Four modifiers exist")
	_cleanup([hero, host])


# --- echo rules ---


func _test_echo_rules() -> void:
	var echo := EchoActor.new()
	echo.name = "Echo"
	echo.set_physics_process(false)
	root.add_child(echo)
	echo.job_id = &"vanguard"
	echo.weapon_loadout = WeaponCatalog.get_loadout(&"vanguard")
	echo.selected_weapon_id = echo.weapon_loadout[0]
	for weapon_id in echo.weapon_loadout:
		echo.attack_cooldowns[weapon_id] = 0.0
	echo.position = Vector2(100.0, 0.0)
	var brute := _enemy(&"brute", Vector2(150.0, 0.0), 1)
	var chanter := _enemy(&"chanter", Vector2(300.0, 0.0), 2)
	var ringer := _enemy(&"bellringer", Vector2(-300.0, 0.0), 3)
	var ward := _enemy(&"brute", Vector2(330.0, 0.0), 4)
	var pool: Array[Node2D] = [brute, chanter, ringer, ward]
	_expect(EchoFoes.prefer(echo, pool) == [ringer], "An unlinked Chanter is not a priority, a Bellringer in reach is")
	chanter._relink()
	_expect(EchoFoes.prefer(echo, pool) == [chanter], "A Chanter that shields something comes first")
	ringer.position = Vector2(-2000.0, 0.0)
	chanter.position = Vector2(2000.0, 0.0)
	_expect(EchoFoes.prefer(echo, pool).size() == 4, "Priority targets out of reach change nothing")
	# Flanking a guarded bearer.
	var bearer := _enemy(&"shieldbearer", Vector2.ZERO, 5)
	bearer.facing = Vector2.RIGHT
	echo.position = Vector2(80.0, 0.0)
	echo.weapon_loadout = [&"knife"] as Array[StringName]
	var step := EchoFoes.guard_step(echo, bearer, 80.0)
	_expect(step.has("direction") and absf(Vector2(step["direction"]).y) > 0.5, "An echo in front of a guard walks around it")
	echo.position = Vector2(-80.0, 0.0)
	_expect(EchoFoes.guard_step(echo, bearer, 80.0).is_empty(), "An echo behind a guard just attacks")
	echo.position = Vector2(0.0, 80.0)
	_expect(EchoFoes.guard_step(echo, bearer, 80.0).is_empty(), "An echo at the side just attacks")
	echo.position = Vector2(80.0, 0.0)
	echo.weapon_loadout = WeaponCatalog.get_loadout(&"vanguard")
	var lance := echo.get_interrupt_weapon_id()
	step = EchoFoes.guard_step(echo, bearer, 80.0)
	_expect(lance != &"" and step.get("weapon") == lance, "An echo with a ready interrupt breaks the guard")
	echo.attack_cooldowns[lance] = 1.0
	_expect(EchoFoes.guard_step(echo, bearer, 80.0).has("direction"), "With the interrupt cooling it flanks")
	# Burrowed enemies are not targets.
	var burrower := _enemy(&"burrower", Vector2(120.0, 0.0), 6)
	burrower._go_under()
	_expect(not burrower.is_in_group(&"enemies"), "A burrowed enemy is outside the group echoes choose from")
	_cleanup([echo, brute, chanter, ringer, ward, bearer, burrower])


func _test_adoption_counts_as_alive() -> void:
	var director := EncounterDirector.new()
	root.add_child(director)
	var skitter := EnemyCatalog.instantiate(&"skitter")
	director.adopt_enemy(skitter)
	_expect(director.get_alive_enemy_count() == 1, "An adopted enemy counts as alive before it enters the tree")
	await process_frame
	_expect(skitter.get_parent() == director and director.get_alive_enemy_count() == 1, "It joins the encounter next frame")
	director.free()


func _test_trials_and_threat_evasion() -> void:
	_expect(EncounterCatalog.has_encounter(&"drowned_choir") and EncounterCatalog.has_encounter(&"foundry_heart"), "Both new Trials exist")
	_expect(
		EncounterCatalog.get_needs(&"drowned_choir") == [&"interrupt", &"sustain", &"range"]
		and EncounterCatalog.get_needs(&"foundry_heart") == [&"area", &"interrupt", &"sustain"],
		"The new Trials name their needs"
	)
	var rotation: Array[StringName] = []
	for hero_number in range(1, 9):
		rotation.append(EncounterCatalog.trial_for_hero(hero_number))
	_expect(
		rotation.count(&"bell_court") == 4 and rotation.count(&"slinger_gallery") == 4 and rotation.size() == 8,
		"Hero rotation still alternates only Bell Court and Slinger Gallery"
	)
	for trial_id: StringName in [&"drowned_choir", &"foundry_heart"]:
		var data := EncounterCatalog.get_encounter(trial_id)
		for wave: Dictionary in data["waves"]:
			for spawn: Dictionary in wave["spawns"]:
				_expect(EnemyCatalog.get_scene(spawn["enemy_id"]) != null, "%s only uses known enemies" % trial_id)
				_expect(
					not spawn.has("modifier") or EnemyModifiers.has_modifier(spawn["modifier"]),
					"%s only uses known modifiers" % trial_id
				)
	# Echoes leave a lit cinderling's circle and a locked eruption through get_threat.
	var cinder := _enemy(&"cinderling", Vector2.ZERO)
	var friend := _friendly(Vector2(30.0, 0.0))
	_step([cinder], PHYSICS_STEP)
	var threat := cinder.get_threat()
	var tactics := EchoTactics.new()
	var plan := {}
	for _frame in 30:
		plan = tactics.evade({
			"position": Vector2(30.0, 0.0), "speed": 220.0,
			"bounds": Rect2(-900.0, -550.0, 1800.0, 1100.0), "obstacles": [] as Array[Rect2],
			"threats": [threat], "enemies": [Vector2.ZERO], "hero_position": Vector2(30.0, 0.0),
		}, PHYSICS_STEP)
	_expect(bool(plan["active"]) and plan["kind"] == &"circle", "An echo evades a lit fuse through the plain threat data")
	_cleanup([cinder, friend])


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


## A wisp revived by a partner standing at a wall once appeared behind it, where
## nobody could reach it, and the room never cleared.
func _test_adopted_enemies_stay_inside_the_walls() -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(40.0, 400.0)
	collider.shape = shape
	wall.add_child(collider)
	wall.position = Vector2(60.0, 0.0)
	root.add_child(wall)
	var host := _host()
	var at_wall := host.spawn_authored(&"skitter", Vector2(20.0, 0.0), 3, 0.0)
	await physics_frame
	await physics_frame
	var beyond := EnemyCatalog.instantiate(&"skitter")
	var beside := EnemyCatalog.instantiate(&"skitter")
	_expect(at_wall.spawn_adopted(beyond, at_wall.position + Vector2(90.0, 0.0)) and beyond.position.x < 40.0, "an enemy called beyond a wall stays on this side: %.0f" % beyond.position.x)
	_expect(at_wall.spawn_adopted(beside, at_wall.position + Vector2(-90.0, 0.0)) and is_equal_approx(beside.position.x, at_wall.position.x - 90.0), "with no wall in the way it lands where it was called")
	_cleanup([host, wall])
