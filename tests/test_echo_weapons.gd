extends SceneTree
## How an AI echo uses the set it wears: the shield when something is about to land
## or a friend needs covering, the whirl into a crowd, the burst on what is close,
## the ward kept up, the toll when friends are hurt, the smoke where enemies stand;
## and that range and interrupt choices work with any set.


const EchoScene := preload("res://src/echo/echo.tscn")
const EnemyScene := preload("res://src/enemy/enemy.tscn")
const BruteScene := preload("res://src/enemy/brute.tscn")
const HexcallerScene := preload("res://src/enemy/hexcaller.tscn")
const DT := 1.0 / 60.0

var _failures: Array[String] = []
var _checks := 0
var _scene: Node2D
var _hero: HeroActor
var _echo: EchoActor
var _count := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_shield_rules()
	_test_shield_does_not_turtle()
	_test_whirl_into_crowds()
	_test_burst_on_close_enemies()
	_test_ward_stays_up()
	_test_toll_for_hurt_friends()
	_test_smoke_where_the_fight_is()
	_test_interrupt_works_with_the_shield_and_not_without()
	_test_range_choices_with_any_set()
	_test_full_ticks_use_the_set()
	_test_determinism()

	if _failures.is_empty():
		print("Echo weapon tests passed (11 cases, %d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _begin(set_id: StringName, physics := false) -> void:
	_count = 0
	_scene = Node2D.new()
	root.add_child(_scene)
	current_scene = _scene
	_hero = HeroActor.new()
	_hero.name = "Hero"
	_hero.set_physics_process(false)
	_scene.add_child(_hero)
	_hero.add_to_group(&"friendly_actors")
	_hero.position = Vector2(-60, 0)
	_hero.apply_job_loadout(&"mender")
	_echo = EchoScene.instantiate() as EchoActor
	_echo.set_physics_process(physics)
	_scene.add_child(_echo)
	var worn := HeroEquipment.new()
	worn.set_weapon_set(set_id)
	var build := HeroProgression.new()
	build.grant_experience(HeroProgression.xp_to_reach(3))
	build.apply_attribute_choice(2, &"might")
	build.apply_job_choice(3, EquipmentCatalog.WEAPON_SETS[set_id]["job"])
	_echo.configure(HeroRecord.capture("echo-w", "Echo", build, worn), _hero)
	_echo.grant_shared_experience(HeroProgression.xp_to_reach(3))
	_echo.position = Vector2.ZERO
	_echo.invulnerability_time_left = 0.0
	_echo.attack_damage = 30.0
	_echo.set_aim_direction(Vector2.RIGHT)


func _end() -> void:
	_scene.free()
	current_scene = null


func _enemy(at: Vector2, scene: PackedScene = EnemyScene) -> EnemyActor:
	var enemy := scene.instantiate() as EnemyActor
	enemy.name = "Enemy%d" % _count
	enemy.stable_spawn_order = _count
	_count += 1
	_scene.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.position = at
	enemy.spawn_grace = 0.0
	enemy.max_health = 800.0
	enemy.health = 800.0
	return enemy


func _winding_brute(at: Vector2, time_left := 0.3) -> EnemyActor:
	var brute := _enemy(at, BruteScene)
	brute.state = &"windup"
	brute.state_time_left = time_left
	return brute


func _tick(count := 1) -> void:
	for _i in count:
		_echo.tick_combat(DT)


func _test_shield_rules() -> void:
	_begin(&"sword_shield")
	_expect(EchoWeapons.support(_echo, false).is_empty(), "nothing to do with no enemies")
	var brute := _winding_brute(Vector2(40, 0), 0.3)
	var choice := EchoWeapons.support(_echo, false)
	_expect(choice.get("weapon") == &"shield" and choice.get("hold", false), "a slam about to land on the echo: shield")
	_expect(EchoWeapons.support(_echo, true).is_empty(), "never while sidestepping")
	brute.state_time_left = 1.5
	_expect(EchoWeapons.support(_echo, false).is_empty(), "a slam a second and a half away is not about to land")
	brute.position = Vector2(500, 0)
	brute.state_time_left = 0.3
	_expect(EchoWeapons.support(_echo, false).is_empty(), "nor one that covers somebody else")
	brute.free()
	var enemy := _enemy(Vector2(80, 0))
	var friend := HeroActor.new()
	friend.set_physics_process(false)
	_scene.add_child(friend)
	friend.add_to_group(&"friendly_actors")
	friend.position = Vector2(-40, 60)
	friend.health = 30.0
	_expect(EchoWeapons.support(_echo, false).get("hold", false), "a badly hurt friend close by and an enemy on the echo: shield, to take the blows")
	friend.health = 90.0
	_expect(EchoWeapons.support(_echo, false).is_empty(), "a friend who is fine needs no cover")
	friend.health = 30.0
	enemy.position = Vector2(400, 0)
	_expect(EchoWeapons.support(_echo, false).is_empty(), "nor does the echo stand guard with no enemy near")
	_end()
	_begin(&"sword_lance")
	_winding_brute(Vector2(40, 0), 0.3)
	_expect(EchoWeapons.support(_echo, false).is_empty(), "a Lance has no shield to raise")
	_end()


func _test_shield_does_not_turtle() -> void:
	_begin(&"sword_shield", true)
	_enemy(Vector2(70, 0))
	_hero.health = 30.0
	_hero.position = Vector2(-40, 40)
	var held := 0
	var attacked := false
	for _i in 240:
		_echo._physics_process(DT)
		held += 1 if _echo.is_blocking() else 0
		attacked = attacked or _echo.current_intent == &"attack"
	_expect(held > 20, "it does raise the shield: %d ticks" % held)
	_expect(held < 240 * 0.75, "but rests between holds, so the sword gets its turn: %d of 240" % held)
	_expect(_echo.weapon_state.blocking_for <= EchoWeapons.BLOCK_HOLD_MAX + 0.1, "a hold never lasts past %.1f s" % EchoWeapons.BLOCK_HOLD_MAX)
	_end()


func _test_whirl_into_crowds() -> void:
	_begin(&"greatsword")
	_enemy(Vector2(70, 0))
	_enemy(Vector2(-60, 20))
	var lone := _enemy(Vector2(0, 600))
	_expect(EchoWeapons.pick_attack(_echo, lone, 100.0) == &"", "two enemies close are not a crowd")
	_enemy(Vector2(10, 80))
	var picked := _echo.choose_weapon_for_target(_echo.choose_target(get_nodes_in_group(&"enemies")), 70.0)
	_expect(picked == &"greatsword_whirl", "three inside the circle: whirl, from either side")
	_echo.attack_cooldowns[&"greatsword_whirl"] = 2.0
	_expect(_echo.choose_weapon_for_target(_enemy_in(Vector2(70, 0)), 70.0) == &"greatsword_slash", "with the whirl cooling it slashes")
	_end()
	_begin(&"sword_lance")
	for index in 4:
		_enemy(Vector2(40 + index * 10, 0))
	_expect(EchoWeapons.pick_attack(_echo, _enemy_in(Vector2(40, 0)), 40.0) == &"", "no set rule changes the starter sets")
	_end()


func _enemy_in(at: Vector2) -> EnemyActor:
	for enemy in get_nodes_in_group(&"enemies"):
		if (enemy as Node2D).position.is_equal_approx(at):
			return enemy
	return null


func _test_burst_on_close_enemies() -> void:
	_begin(&"storm_rod")
	var far := _enemy(Vector2(300, 0))
	_expect(_echo.choose_weapon_for_target(far, 300.0) == &"storm_bolt", "an enemy at range gets the bolt")
	var near := _enemy(Vector2(70, 0))
	_expect(_echo.choose_weapon_for_target(near, 70.0) == &"storm_burst", "one inside the cone gets the burst")
	_echo.attack_cooldowns[&"storm_burst"] = 3.0
	_expect(_echo.choose_weapon_for_target(near, 70.0) == &"storm_bolt", "while it cools, the bolt")
	_end()


func _test_ward_stays_up() -> void:
	_begin(&"orb_ward")
	_expect(EchoWeapons.support(_echo, false).is_empty(), "no enemy near: no ward")
	var enemy := _enemy(Vector2(250, 0))
	_expect(EchoWeapons.support(_echo, false).get("weapon") == &"ward", "an enemy within reach: ward")
	_expect(_echo._try_weapon_support(false) and _echo.weapon_state.ward_hits_left > 0, "and the echo raises it")
	_expect(EchoWeapons.support(_echo, false).is_empty(), "never twice over")
	_echo.weapon_state.ward_hits_left = 0
	_expect(EchoWeapons.support(_echo, false).is_empty(), "nor while it is cooling")
	_echo.attack_cooldowns[&"ward"] = 0.0
	_expect(EchoWeapons.support(_echo, false).get("weapon") == &"ward", "when it is spent and ready it goes up again")
	enemy.position = Vector2(700, 0)
	_expect(EchoWeapons.support(_echo, false).is_empty(), "but not for enemies far away")
	_end()


func _test_toll_for_hurt_friends() -> void:
	_begin(&"bell_staff")
	_expect(EchoWeapons.support(_echo, false).is_empty(), "everyone well: no toll")
	_hero.position = Vector2(-60, 0)
	_hero.health = 60.0
	var choice := EchoWeapons.support(_echo, false)
	_expect(choice.get("weapon") == &"bell_toll", "a hurt hero inside the ring: toll")
	_hero.health = 95.0
	_expect(EchoWeapons.support(_echo, false).is_empty(), "a scratch is not worth a toll")
	_hero.health = 40.0
	_hero.position = Vector2(-400, 0)
	_expect(EchoWeapons.support(_echo, false).is_empty(), "a hurt friend out of the ring is not")
	_hero.position = Vector2(-60, 0)
	_echo.attack_cooldowns[&"bell_toll"] = 4.0
	_expect(EchoWeapons.support(_echo, false).is_empty(), "nothing while the bell cools")
	_echo.attack_cooldowns[&"bell_toll"] = 0.0
	_expect(_echo._try_weapon_support(false), "the echo tolls")
	_expect(is_equal_approx(_hero.health, 40.0 + WeaponCatalog.get_weapon(&"bell_toll").heal_amount), "and the hero is healed")
	_end()


func _test_smoke_where_the_fight_is() -> void:
	_begin(&"censer")
	_enemy(Vector2(200, 0))
	_expect(EchoWeapons.support(_echo, false).is_empty(), "one enemy is not a fight worth smoking")
	_enemy(Vector2(250, 40))
	_enemy(Vector2(-200, 0))
	var choice := EchoWeapons.support(_echo, false)
	_expect(choice.get("weapon") == &"censer_smoke", "two together: smoke")
	var point: Vector2 = choice["point"]
	_expect(point.x > 150.0 and point.y >= 0.0, "where they stand, not at the lone one behind: %s" % point)
	_expect(_echo._try_weapon_support(false), "the echo throws it")
	_expect(SmokeCloud.damage_scale_at(Vector2(225, 20)) < 1.0, "and it covers them")
	_expect(EchoWeapons.support(_echo, false).is_empty(), "it does not throw a second")
	_echo.attack_cooldowns[&"censer_smoke"] = 0.0
	_expect(EchoWeapons.support(_echo, false).is_empty(), "nor on a spot already smoking")
	_end()
	_begin(&"censer")
	_enemy(Vector2(200, 0), BruteScene)
	_expect(EchoWeapons.support(_echo, false).get("weapon") == &"censer_smoke", "a lone Brute is worth it")
	_end()


func _test_interrupt_works_with_the_shield_and_not_without() -> void:
	_begin(&"sword_shield")
	_expect(_echo.get_interrupt_weapon_id() == &"shield", "the shove is this set's interrupt")
	var caster := _enemy(Vector2(50, 0), HexcallerScene)
	caster.state = &"cast"
	caster.state_time_left = 2.0
	caster.circle_center = Vector2(900, 900)
	_expect(_echo.choose_weapon_for_target(caster, 50.0) == &"shield", "a cast in reach is answered with the shove")
	var before := caster.health
	_echo.attack_selected_weapon()
	_expect(caster.health < before, "and it lands")
	_end()
	_begin(&"greatsword")
	_expect(_echo.get_interrupt_weapon_id() == &"", "a Greatsword has no interrupt")
	_end()


func _test_range_choices_with_any_set() -> void:
	for set_id: StringName in EquipmentCatalog.WEAPON_SETS:
		_begin(set_id)
		var near := _enemy(Vector2(40, 0))
		var picks := {}
		for distance in [40.0, 90.0, 200.0, 400.0]:
			var id := _echo.choose_weapon_for_target(near, distance)
			picks[id] = true
			_expect(_echo.weapon_loadout.has(id), "%s picks one of its own weapons at %d" % [set_id, int(distance)])
			var weapon := _echo.get_weapon_definition(id)
			_expect(weapon.is_attack() or weapon.attack_kind in [WeaponDefinition.AttackKind.WHIRL, WeaponDefinition.AttackKind.BLOCK] or id == _echo.get_interrupt_weapon_id(), "%s never fights with a support weapon (%s)" % [set_id, id])
		_expect(_echo._longest_weapon_range() > 0.0, "%s has a guard-post range" % set_id)
		_end()


func _test_full_ticks_use_the_set() -> void:
	var expected := {
		&"sword_shield": [&"shield"], &"greatsword": [&"greatsword_slash"],
		&"storm_rod": [&"storm_bolt", &"storm_burst"], &"orb_ward": [&"orb", &"ward"],
		&"bell_staff": [&"bell_toll"], &"censer": [&"censer_smoke"],
	}
	for set_id: StringName in expected:
		_begin(set_id, true)
		_echo.spell_cooldowns[&"mend"] = 99.0
		for index in 3:
			_enemy(Vector2(70 + index * 15, index * 30 - 30))
		_hero.health = 30.0
		var used := {}
		for _i in 360:
			_echo._physics_process(DT)
			for weapon_id in _echo.weapon_loadout:
				if float(_echo.attack_cooldowns.get(weapon_id, 0.0)) > 0.0:
					used[weapon_id] = true
			if _echo.is_defeated:
				break
		for weapon_id: StringName in expected[set_id]:
			_expect(used.has(weapon_id), "%s: the echo used %s within six seconds (%s)" % [set_id, weapon_id, str(used.keys())])
		_end()


func _test_determinism() -> void:
	var traces: Array = []
	for _run in 2:
		_begin(&"greatsword", true)
		for index in 4:
			_enemy(Vector2(90 + index * 15, index * 25 - 40))
		var trace: Array = []
		for _i in 240:
			_echo._physics_process(DT)
			trace.append([_echo.selected_weapon_id, snappedf(_echo.global_position.x, 0.01)])
		traces.append(trace)
		_end()
	_expect(traces[0] == traces[1], "the same fight plays out the same way twice")
