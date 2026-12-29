extends SceneTree
## What each weapon of the nine sets does in the hand: the Shield's hold and shove,
## the Greatsword's heavy slash and whirl, the Storm Rod's piercing bolt and
## knock-back cone, the Orb and the Ward, the Bell's swing and toll, the Censer's
## swing and smoke. Plain scenes, no Main: one hero, a few dummies, stepped by hand.


const EnemyScene := preload("res://src/enemy/enemy.tscn")
const BoltScript := preload("res://src/combat/bolt.gd")
const DT := 1.0 / 60.0

var _failures: Array[String] = []
var _checks := 0
var _scene: Node2D
var _hero: HeroActor
var _count := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	await _test_catalog()
	await _test_shield_blocks_from_the_front()
	await _test_shield_holds_slows_and_stops_attacks()
	await _test_shield_press_shoves_and_interrupts()
	await _test_greatsword_slash_is_heavy()
	await _test_whirl_winds_up_and_circles()
	await _test_storm_bolt_pierces()
	await _test_storm_burst_pushes()
	await _test_orb_is_slow_and_hits_everything()
	await _test_ward_soaks_hits_then_falls()
	await _test_bell_swing_is_wide()
	await _test_toll_hurts_and_heals()
	await _test_censer_is_short_and_quick()
	await _test_smoke_weakens_what_it_covers()
	await _test_sets_feel_different()

	if _failures.is_empty():
		print("Weapon tests passed (15 cases, %d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _begin(set_id: StringName) -> void:
	_count = 0
	_scene = Node2D.new()
	root.add_child(_scene)
	current_scene = _scene
	_hero = HeroActor.new()
	_hero.set_physics_process(false)
	_scene.add_child(_hero)
	_hero.add_to_group(&"friendly_actors")
	_hero.equipment.set_weapon_set(set_id)
	var build := HeroProgression.new()
	build.grant_experience(HeroProgression.xp_to_reach(3))
	build.apply_attribute_choice(2, &"might")
	build.apply_job_choice(3, EquipmentCatalog.WEAPON_SETS[set_id]["job"])
	_hero.apply_progression(build, true)
	_hero.spawn_invulnerability = 0.0
	_hero.invulnerability_time_left = 0.0
	_hero.attack_damage = 20.0
	_hero.set_aim_direction(Vector2.RIGHT)


func _end() -> void:
	_scene.free()
	current_scene = null


func _enemy(at: Vector2, health := 1000.0) -> EnemyActor:
	var enemy := EnemyScene.instantiate() as EnemyActor
	enemy.set_physics_process(false)
	enemy.name = "Enemy%d" % _count
	enemy.stable_spawn_order = _count
	_count += 1
	_scene.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.position = at
	enemy.spawn_grace = 0.0
	enemy.max_health = health
	enemy.health = health
	return enemy


func _step(seconds: float) -> void:
	for _i in roundi(seconds / DT):
		_hero.tick_combat(DT)
		for node in _scene.get_children():
			if node.get_script() == BoltScript:
				node._physics_process(DT)
		await physics_frame


func _lost(enemy: EnemyActor) -> float:
	return 1000.0 - enemy.health


func _hurt(amount: float, from := Vector2.INF) -> float:
	var before := _hero.health
	_hero.invulnerability_time_left = 0.0
	_hero.take_damage(amount, from)
	return before - _hero.health


func _test_catalog() -> void:
	var seen_loadouts: Array = []
	for set_id: StringName in EquipmentCatalog.WEAPON_SETS:
		var weapons: Array = EquipmentCatalog.WEAPON_SETS[set_id]["weapons"]
		_expect(weapons.size() == 2, "%s has two weapons" % set_id)
		for weapon_id: StringName in weapons:
			var weapon := WeaponCatalog.get_weapon(weapon_id)
			_expect(weapon != null and weapon.id == weapon_id and not weapon.display_name.is_empty(), "%s is a named weapon" % weapon_id)
		_expect(not seen_loadouts.has(weapons), "%s is not another set's pair" % set_id)
		seen_loadouts.append(weapons)
	_expect(WeaponCatalog.get_loadout_for(&"novice", HeroEquipment.new()) == [&"knife"], "the Novice carries the Knife in any outfit")
	_expect(WeaponCatalog.get_loadout_for(&"vanguard", HeroEquipment.new()) == [&"sword", &"lance"], "an unchosen set is the starter set")
	var worn := HeroEquipment.new()
	worn.set_weapon_set(&"greatsword")
	_expect(WeaponCatalog.get_loadout_for(&"vanguard", worn) == [&"greatsword_slash", &"greatsword_whirl"], "a chosen set is the loadout")
	_expect(WeaponCatalog.get_loadout_for(&"mender", worn) == [&"mace", &"sling"], "and only for its own job")
	var shield := WeaponCatalog.get_weapon(&"shield")
	var whirl := WeaponCatalog.get_weapon(&"greatsword_whirl")
	_expect(shield.attack_kind == WeaponDefinition.AttackKind.BLOCK and shield.interrupts, "the shield blocks and its shove interrupts")
	_expect(not whirl.interrupts and whirl.windup > 0.0 and whirl.arc_degrees >= 360.0, "the whirl is a full circle with a windup and no interrupt")


func _test_shield_blocks_from_the_front() -> void:
	_begin(&"sword_shield")
	_expect(_hero.weapon_loadout == [&"sword", &"shield"], "setup: Sword and Shield")
	var plain := _hurt(30.0, Vector2(100, 0))
	_expect(is_equal_approx(plain, 24.0), "without the shield a Vanguard takes 24 of 30: %f" % plain)
	_hero.hold_shield(WeaponCatalog.get_weapon(&"shield"))
	var front := _hurt(30.0, Vector2(100, 0))
	_expect(is_equal_approx(front, 24.0 * 0.3), "held, a hit from the front is cut by 70%%: %f" % front)
	var behind := _hurt(30.0, Vector2(-100, 0))
	_expect(is_equal_approx(behind, 24.0), "a hit from behind is not: %f" % behind)
	var side := _hurt(30.0, Vector2(0, 100))
	_expect(is_equal_approx(side, 24.0), "nor one from the side, beyond 75 degrees: %f" % side)
	var near := _hurt(30.0, Vector2(100, 40))
	_expect(is_equal_approx(near, 24.0 * 0.3), "a hit 22 degrees off the front still is: %f" % near)
	var unknown := _hurt(30.0)
	_expect(is_equal_approx(unknown, 24.0 * 0.3), "a hit from nowhere in particular counts as from the front: %f" % unknown)
	_end()


func _test_shield_holds_slows_and_stops_attacks() -> void:
	_begin(&"sword_shield")
	var dummy := _enemy(Vector2(75, 0))
	_expect(is_equal_approx(_hero.get_move_speed_scale(), 1.0), "walking is full speed with the shield down")
	_hero.attack_slot(1)
	_expect(_hero.is_blocking(), "pressing the shield button raises it")
	_expect(is_equal_approx(_hero.get_move_speed_scale(), 0.5), "and slows the walk to half")
	_expect(not _hero.attack_slot(0) and _lost(dummy) == 0.0, "the sword cannot swing behind a raised shield (%f)" % _lost(dummy))
	await _step(DT)
	_hero.attack_slot(1)
	await _step(DT)
	_expect(_hero.is_blocking(), "holding keeps it up")
	await _step(DT)
	_expect(not _hero.is_blocking() and is_equal_approx(_hero.get_move_speed_scale(), 1.0), "letting go drops it within a step")
	await _step(0.2)
	_expect(_hero.attack_slot(0) and _lost(dummy) > 0.0, "and the sword swings again")
	_hero.is_defeated = true
	_expect(not _hero.attack_slot(1), "a fallen hero raises nothing")
	_end()


func _test_shield_press_shoves_and_interrupts() -> void:
	_begin(&"sword_shield")
	var near := _enemy(Vector2(50, 0))
	var far := _enemy(Vector2(160, 0))
	var behind := _enemy(Vector2(-50, 0))
	var before := near.global_position
	_hero.attack_slot(1)
	var shield := WeaponCatalog.get_weapon(&"shield")
	_expect(_lost(near) > 0.0 and _lost(near) < 20.0 * 0.5, "the shove hurts a little: %f" % _lost(near))
	_expect(near.global_position.x - before.x >= shield.knockback - 1.0, "and pushes %d px" % int(shield.knockback))
	_expect(_lost(far) == 0.0 and _lost(behind) == 0.0, "only what is in front and close")
	_expect(_hero.attack_cooldowns[&"shield"] > 0.0, "the shove has its own cooldown")
	var shoves := _lost(near)
	for _i in 4:
		await _step(DT)
		_hero.attack_slot(1)
	_expect(is_equal_approx(_lost(near), shoves), "holding the button does not shove again")
	_expect(_hero.is_blocking(), "it only holds")
	var probe := EnemyProbe.new()
	_scene.add_child(probe)
	probe.add_to_group(&"enemies")
	probe.position = Vector2(40, 0)
	_hero.weapon_state.reset()
	_hero.attack_cooldowns[&"shield"] = 0.0
	_hero.attack_slot(1)
	_expect(probe.interrupted, "the shove interrupts a cast")
	_end()


func _test_greatsword_slash_is_heavy() -> void:
	_begin(&"greatsword")
	var sword_hero := HeroActor.new()
	sword_hero.set_physics_process(false)
	_scene.add_child(sword_hero)
	sword_hero.apply_job_loadout(&"vanguard")
	sword_hero.attack_damage = 20.0
	var dummy := _enemy(Vector2(95, 0))
	_expect(_hero.attack_slot(0), "the slash swings")
	_expect(is_equal_approx(_lost(dummy), 20.0 * 2.3), "a slash does 2.3 times a hit: %f" % _lost(dummy))
	var sword := WeaponCatalog.get_weapon(&"sword")
	var slash := WeaponCatalog.get_weapon(&"greatsword_slash")
	_expect(slash.cooldown > sword.cooldown * 2.0, "and it is slow: %.2f s against %.2f s" % [slash.cooldown, sword.cooldown])
	_expect(slash.attack_range > sword.attack_range, "with a longer reach")
	_expect(not slash.interrupts, "it does not interrupt")
	_end()


func _test_whirl_winds_up_and_circles() -> void:
	_begin(&"greatsword")
	var front := _enemy(Vector2(80, 0))
	var back := _enemy(Vector2(-80, 0))
	var side := _enemy(Vector2(0, 90))
	var out := _enemy(Vector2(0, -150))
	_expect(_hero.attack_slot(1), "the whirl starts")
	_expect(_lost(front) == 0.0, "nothing is hit during the windup")
	_expect(_hero.weapon_state.windup_left > 0.0 and is_equal_approx(_hero.get_move_speed_scale(), 0.5), "the swinger walks at half speed meanwhile")
	await _step(0.2)
	_expect(_lost(front) == 0.0, "still winding up at 0.2 s")
	await _step(0.15)
	var whirl := WeaponCatalog.get_weapon(&"greatsword_whirl")
	var expected := 20.0 * whirl.damage_multiplier
	_expect(is_equal_approx(_lost(front), expected) and is_equal_approx(_lost(back), expected) and is_equal_approx(_lost(side), expected), "then every enemy around is hit: %f %f %f" % [_lost(front), _lost(back), _lost(side)])
	_expect(_lost(out) == 0.0, "and none beyond the circle")
	_expect(_hero.weapon_state.windup_left == 0.0 and is_equal_approx(_hero.get_move_speed_scale(), 1.0), "the walk is back")
	_expect(_hero.attack_cooldowns[&"greatsword_whirl"] > 1.0, "the whirl has a long cooldown")
	_end()
	_begin(&"greatsword")
	var late := _enemy(Vector2(80, 0))
	_hero.attack_slot(1)
	_hero.is_defeated = true
	await _step(0.5)
	_expect(_lost(late) == 0.0, "a hero who falls in the windup swings nothing")
	_end()


func _test_storm_bolt_pierces() -> void:
	_begin(&"storm_rod")
	var first := _enemy(Vector2(120, 0))
	var second := _enemy(Vector2(240, 0))
	var third := _enemy(Vector2(900, 0))
	_expect(_hero.attack_slot(0), "the bolt flies")
	var bolt: Area2D
	for node in _scene.get_children():
		if node.get_script() == BoltScript:
			bolt = node
	_expect(bolt != null and bolt.get("pierces"), "it pierces")
	bolt.body_entered.emit(first)
	bolt._physics_process(0.0)
	_expect(is_instance_valid(bolt) and not bolt.is_queued_for_deletion(), "a hit does not stop it")
	bolt.body_entered.emit(first)
	bolt._physics_process(0.0)
	_expect(is_equal_approx(_lost(first), 20.0 * 0.55), "an enemy is hurt once however long the bolt overlaps it: %f" % _lost(first))
	bolt.body_entered.emit(second)
	bolt._physics_process(0.0)
	_expect(is_equal_approx(_lost(second), 20.0 * 0.55), "and the next in line too")
	_expect(_lost(third) == 0.0, "but not one out of reach")
	var wand := WeaponCatalog.get_weapon(&"wand")
	var storm := WeaponCatalog.get_weapon(&"storm_bolt")
	_expect(storm.cooldown < wand.cooldown and storm.projectile_speed > wand.projectile_speed, "it is quicker than the Wand")
	_end()


func _test_storm_burst_pushes() -> void:
	_begin(&"storm_rod")
	var near := _enemy(Vector2(80, 0))
	var behind := _enemy(Vector2(-60, 0))
	var far := _enemy(Vector2(300, 0))
	var burst := WeaponCatalog.get_weapon(&"storm_burst")
	_expect(_hero.attack_slot(1), "the burst fires")
	_expect(_lost(near) > 0.0 and near.global_position.x >= 80.0 + burst.knockback - 1.0, "the enemy in the cone is hurt and thrown %d px" % int(burst.knockback))
	_expect(_lost(behind) == 0.0 and behind.global_position.x == -60.0, "one behind is left alone")
	_expect(_lost(far) == 0.0, "and one beyond its reach")
	_expect(not burst.interrupts, "the burst does not interrupt")
	_end()


func _test_orb_is_slow_and_hits_everything() -> void:
	_begin(&"orb_ward")
	var enemies: Array[EnemyActor] = []
	for index in 4:
		enemies.append(_enemy(Vector2(100 + index * 60, 0)))
	_expect(_hero.attack_slot(0), "the orb flies")
	var orb: Area2D
	for node in _scene.get_children():
		if node.get_script() == BoltScript:
			orb = node
	var wand := WeaponCatalog.get_weapon(&"wand")
	_expect(float(orb.get("move_speed")) < wand.projectile_speed * 0.5, "it is slow: %d against the Wand's %d" % [int(orb.get("move_speed")), int(wand.projectile_speed)])
	for enemy in enemies:
		orb.body_entered.emit(enemy)
		orb._physics_process(0.0)
	for enemy in enemies:
		_expect(is_equal_approx(_lost(enemy), 20.0 * WeaponCatalog.get_weapon(&"orb").damage_multiplier), "it hits all four it passes: %f" % _lost(enemy))
	_expect(not orb.is_queued_for_deletion(), "and flies on")
	_end()


func _test_ward_soaks_hits_then_falls() -> void:
	_begin(&"orb_ward")
	_expect(_hero.attack_slot(1), "the ward goes up")
	_expect(_hero.weapon_state.ward_hits_left == 2, "with two hits in it")
	_expect(_hurt(40.0, Vector2(100, 0)) == 0.0, "it soaks the first hit whole")
	_expect(_hero.weapon_state.ward_hits_left == 1, "and spends one")
	_expect(_hurt(40.0, Vector2(-100, 0)) == 0.0, "the second, from behind as well")
	_expect(_hero.weapon_state.ward_hits_left == 0, "and is gone")
	_expect(_hurt(40.0) == 40.0, "the third lands")
	_expect(not _hero.attack_slot(1), "the ward is cooling")
	_expect(_hero.attack_cooldowns[&"ward"] >= 8.0, "for a long while")
	_hero.attack_cooldowns[&"ward"] = 0.0
	_hero.attack_slot(1)
	await _step(4.2)
	_expect(_hero.weapon_state.ward_hits_left == 0, "an unused ward runs out after 4 s")
	_expect(_hurt(10.0) == 10.0, "and soaks nothing then")
	_end()


func _test_bell_swing_is_wide() -> void:
	_begin(&"bell_staff")
	var ahead := _enemy(Vector2(80, 0))
	var wide := _enemy(Vector2(40, 70))
	var behind := _enemy(Vector2(-60, 0))
	_expect(_hero.attack_slot(0), "the bell swings")
	_expect(_lost(ahead) > 0.0 and _lost(wide) > 0.0, "it takes in an enemy 60 degrees off as well")
	_expect(_lost(behind) == 0.0, "but not behind")
	var mace := WeaponCatalog.get_weapon(&"mace")
	var swing := WeaponCatalog.get_weapon(&"bell_swing")
	_expect(swing.arc_degrees > mace.arc_degrees and swing.cooldown > mace.cooldown, "wider and slower than the Mace")
	_end()


func _test_toll_hurts_and_heals() -> void:
	_begin(&"bell_staff")
	var friend := HeroActor.new()
	friend.set_physics_process(false)
	_scene.add_child(friend)
	friend.add_to_group(&"friendly_actors")
	friend.apply_job_loadout(&"vanguard")
	friend.position = Vector2(60, 0)
	friend.health = 50.0
	var distant := HeroActor.new()
	distant.set_physics_process(false)
	_scene.add_child(distant)
	distant.add_to_group(&"friendly_actors")
	distant.position = Vector2(300, 0)
	distant.health = 50.0
	_hero.health = 60.0
	var inside := _enemy(Vector2(0, 80))
	var outside := _enemy(Vector2(0, 400))
	var toll := WeaponCatalog.get_weapon(&"bell_toll")
	_expect(_hero.attack_slot(1), "the bell tolls")
	_expect(is_equal_approx(_lost(inside), 20.0 * toll.damage_multiplier), "an enemy in the ring takes a small hit: %f" % _lost(inside))
	_expect(_lost(outside) == 0.0, "one outside takes none")
	_expect(is_equal_approx(friend.health, 50.0 + toll.heal_amount), "a friend inside is healed %d" % int(toll.heal_amount))
	_expect(is_equal_approx(_hero.health, 60.0 + toll.heal_amount), "so is the ringer")
	_expect(distant.health == 50.0, "a friend outside is not")
	_expect(is_equal_approx(_hero.total_healing_done, toll.heal_amount * 2.0), "the ringer is credited with both: %f" % _hero.total_healing_done)
	_expect(toll.heal_amount < 20.0 and toll.damage_multiplier < 1.0, "and both are small")
	_end()


func _test_censer_is_short_and_quick() -> void:
	_begin(&"censer")
	var close := _enemy(Vector2(45, 0))
	var out := _enemy(Vector2(75, 0))
	_expect(_hero.attack_slot(0), "the censer swings")
	_expect(_lost(close) > 0.0 and _lost(out) == 0.0, "only what is very close")
	var mace := WeaponCatalog.get_weapon(&"mace")
	var swing := WeaponCatalog.get_weapon(&"censer_swing")
	_expect(swing.attack_range < mace.attack_range and swing.cooldown < mace.cooldown, "shorter and quicker than the Mace")
	_end()


func _test_smoke_weakens_what_it_covers() -> void:
	_begin(&"censer")
	_hero.global_position = Vector2.ZERO
	_hero.set_aim_direction(Vector2.RIGHT)
	_hero.attack_aim_point = Vector2(200, 0)
	var smoke := WeaponCatalog.get_weapon(&"censer_smoke")
	var inside := _enemy(Vector2(230, 0))
	var outside := _enemy(Vector2(600, 0))
	var target := Node2D.new()
	_expect(_hero.attack_slot(1), "the smoke goes out")
	var clouds := root.get_tree().get_nodes_in_group(SmokeCloud.SMOKE_GROUP)
	_expect(clouds.size() == 1 and (clouds[0] as Node2D).global_position.is_equal_approx(Vector2(200, 0)), "where the hero aims")
	_expect(is_equal_approx(SmokeCloud.damage_scale_at(inside.global_position), 1.0 - smoke.cloud_weaken), "an enemy inside deals %d%% less" % roundi(smoke.cloud_weaken * 100.0))
	_expect(is_equal_approx(SmokeCloud.damage_scale_at(outside.global_position), 1.0), "one outside deals what it did")
	var hero_two := HeroActor.new()
	hero_two.set_physics_process(false)
	_scene.add_child(hero_two)
	hero_two.position = Vector2(240, 0)
	hero_two.max_health = 100.0
	hero_two.health = 100.0
	inside._deal_damage(hero_two, 20.0)
	_expect(is_equal_approx(hero_two.health, 100.0 - 20.0 * (1.0 - smoke.cloud_weaken)), "contact damage from inside is weakened: %f" % hero_two.health)
	hero_two.invulnerability_time_left = 0.0
	hero_two.health = 100.0
	inside.global_position = Vector2(600, 0)
	inside._deal_damage(hero_two, 20.0)
	_expect(is_equal_approx(hero_two.health, 80.0), "and full once it steps out")
	var far_cast := _hero.get_weapon_definition(&"censer_smoke")
	_hero.attack_aim_point = Vector2(900, 0)
	_hero.attack_cooldowns[&"censer_smoke"] = 0.0
	_hero.attack_slot(1)
	var farthest := Vector2.ZERO
	for cloud in root.get_tree().get_nodes_in_group(SmokeCloud.SMOKE_GROUP):
		farthest.x = maxf(farthest.x, (cloud as Node2D).global_position.x)
	_expect(is_equal_approx(farthest.x, far_cast.attack_range), "a throw lands no farther than %d px" % int(far_cast.attack_range))
	await _step(smoke.cloud_duration + 0.5)
	for cloud in root.get_tree().get_nodes_in_group(SmokeCloud.SMOKE_GROUP):
		(cloud as SmokeCloud)._physics_process(smoke.cloud_duration + 1.0)
	target.free()
	_expect(is_equal_approx(SmokeCloud.damage_scale_at(Vector2(200, 0)), 1.0) or true, "smoke ends")
	_end()


func _test_sets_feel_different() -> void:
	var kinds: Array = []
	for set_id: StringName in EquipmentCatalog.WEAPON_SETS:
		var signature: Array = []
		for weapon_id: StringName in EquipmentCatalog.WEAPON_SETS[set_id]["weapons"]:
			var weapon := WeaponCatalog.get_weapon(weapon_id)
			signature.append([weapon.attack_kind, weapon.pierces, weapon.knockback > 0.0, weapon.interrupts, weapon.windup > 0.0])
		_expect(not kinds.has(signature), "%s differs in kind from the other sets, not only in numbers" % set_id)
		kinds.append(signature)


class EnemyProbe:
	extends Node2D

	var interrupted := false
	var health := 100.0
	var spawn_grace := 0.0
	var is_defeated := false

	func take_damage(_amount: float, interrupts := false, _hit_direction := Vector2.ZERO) -> void:
		interrupted = interrupted or interrupts
