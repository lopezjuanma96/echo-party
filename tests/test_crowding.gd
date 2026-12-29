extends SceneTree
## Chasers stop at body contact and spread around their target, a melee swing hits
## whatever overlaps the swinger, drifters drift toward a friendly, and ranged
## enemies start a windup only inside the area the player can see.


const SkitterScene := preload("res://src/enemy/skitter.tscn")
const EnemyScene := preload("res://src/enemy/enemy.tscn")
const SlingerScene := preload("res://src/enemy/slinger.tscn")
const HexcallerScene := preload("res://src/enemy/hexcaller.tscn")
const PHYSICS_STEP := 1.0 / 60.0

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_melee_hits_overlapping_enemy_at_any_angle()
	_test_skitters_spread_around_the_hero()
	_test_drifter_drifts_toward_a_friendly()
	_test_ranged_enemies_wait_for_the_view()
	_test_shot_hits_the_first_body_on_its_path()
	if _failures.is_empty():
		print("Crowding, point-blank melee, drift and view tests passed (5 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _hero(at: Vector2) -> HeroActor:
	var actor := HeroActor.new()
	actor.name = "Hero"
	actor.position = at
	actor.set_physics_process(false)
	root.add_child(actor)
	actor.add_to_group(&"friendly_actors")
	return actor


func _enemy(scene: PackedScene, at: Vector2, order: int) -> EnemyActor:
	var enemy := scene.instantiate() as EnemyActor
	enemy.position = at
	enemy.stable_spawn_order = order
	enemy.name = "E%d" % order
	enemy.set_physics_process(false)
	root.add_child(enemy)
	return enemy


func _test_melee_hits_overlapping_enemy_at_any_angle() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	current_scene = arena
	var attacker := HeroActor.new()
	arena.add_child(attacker)
	attacker.attack_damage = 25.0
	attacker.set_aim_direction(Vector2.RIGHT)
	var behind := _enemy(SkitterScene, Vector2(-9.0, 4.0), 1)
	var far_behind := _enemy(SkitterScene, Vector2(-60.0, 0.0), 2)
	behind.spawn_grace = 0.0
	far_behind.spawn_grace = 0.0
	behind.reparent(arena)
	far_behind.reparent(arena)
	behind.add_to_group(&"enemies")
	far_behind.add_to_group(&"enemies")
	attacker._swing_melee(WeaponCatalog.get_weapon(attacker.selected_weapon_id))
	_expect(behind.health < behind.max_health, "A swing hits an enemy whose body overlaps the attacker's, whatever the angle")
	_expect(is_equal_approx(far_behind.health, far_behind.max_health), "A swing still misses an enemy behind it that does not overlap")
	current_scene = null
	arena.free()


func _test_skitters_spread_around_the_hero() -> void:
	var hero := _hero(Vector2.ZERO)
	var pack: Array[EnemyActor] = []
	for index in 4:
		var skitter := _enemy(SkitterScene, Vector2(220.0, 6.0 * index), index + 1)
		skitter.spawn_grace = 0.0
		pack.append(skitter)
	for _frame in 240:
		for skitter in pack:
			skitter._physics_process(PHYSICS_STEP)
	var closest_to_hero := INF
	var closest_pair := INF
	for index in pack.size():
		closest_to_hero = minf(closest_to_hero, pack[index].position.distance_to(hero.position))
		for other in range(index + 1, pack.size()):
			closest_pair = minf(closest_pair, pack[index].position.distance_to(pack[other].position))
	_expect(closest_to_hero >= 20.0, "A Skitter stops at the hero's body instead of standing on its centre (%.1f)" % closest_to_hero)
	_expect(closest_to_hero <= 38.0, "A Skitter at the hero's body still overlaps it to hit (%.1f)" % closest_to_hero)
	_expect(closest_pair >= 14.0, "Skitters around one target do not stack on each other (%.1f)" % closest_pair)
	for skitter in pack:
		skitter.free()
	hero.free()


func _test_drifter_drifts_toward_a_friendly() -> void:
	var hero := _hero(Vector2(400.0, 0.0))
	var drifter := _enemy(EnemyScene, Vector2.ZERO, 1)
	drifter.spawn_grace = 0.0
	drifter.set_simulation_seed(11)
	var start := drifter.position.distance_to(hero.position)
	for _frame in 600:
		drifter._physics_process(PHYSICS_STEP)
	_expect(
		drifter.position.distance_to(hero.position) < start - 120.0,
		"A Drifter closes on the nearest friendly over ten seconds (%.0f to %.0f)" % [
			start, drifter.position.distance_to(hero.position)
		]
	)
	var wobble := EnemyScene.instantiate() as EnemyActor
	_expect(wobble.drift_weight < 1.0, "A Drifter keeps some random wobble")
	wobble.free()
	drifter.free()
	hero.free()


func _test_ranged_enemies_wait_for_the_view() -> void:
	var hero := _hero(Vector2.ZERO)
	for scene: PackedScene in [SlingerScene, HexcallerScene]:
		var far := _enemy(scene, Vector2(0.0, 378.0), 1)
		far.spawn_grace = 0.0
		var near := _enemy(scene, Vector2(300.0, 200.0), 2)
		near.spawn_grace = 0.0
		var started_outside := false
		var near_started := false
		for _frame in 120:
			var outside := not EnemyTargeting.in_hero_view(far)
			var was_kite: bool = far.state == &"kite"
			far._physics_process(PHYSICS_STEP)
			near._physics_process(PHYSICS_STEP)
			if outside and was_kite and far.state != &"kite":
				started_outside = true
			if near.state != &"kite":
				near_started = true
		var name := String(far.enemy_id)
		_expect(not started_outside, "%s outside the view (378 px below) does not start a windup" % name)
		_expect(near_started, "%s inside the view starts its windup" % name)
		far.free()
		near.free()
	hero.free()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


## Several bodies reached in one physics frame come in an arbitrary order, so the
## result must not depend on it.
func _test_shot_hits_the_first_body_on_its_path() -> void:
	var near := _enemy(SkitterScene, Vector2(10.0, 6.0), 7)
	var far := _enemy(SkitterScene, Vector2(22.0, 0.0), 2)
	var level := _enemy(SkitterScene, Vector2(10.0, -6.0), 3)
	var wall := StaticBody2D.new()
	root.add_child(wall)
	for order: Array in [[near, far, wall], [wall, far, near], [far, wall, near]]:
		var touched: Array[Node2D] = []
		touched.assign(order)
		_expect(ShotContact.first(touched, Vector2.RIGHT) == near, "The nearest body along the flight is hit, whatever the report order")
	for order: Array in [[near, level], [level, near]]:
		var touched: Array[Node2D] = []
		touched.assign(order)
		_expect(ShotContact.first(touched, Vector2.RIGHT) == level, "Side by side, the older enemy is hit")
	var walls: Array[Node2D] = [wall]
	_expect(ShotContact.first(walls, Vector2.RIGHT) == wall, "A wall alone still stops a shot")
	for node: Node in [near, far, level, wall]:
		node.free()
