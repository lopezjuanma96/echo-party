extends SceneTree
## Echo tactics: threat data from enemies, the pure movement helper, and the echo's
## evade, spacing, hold and interrupt behaviour. Scene cases step actors by hand
## (`_physics_process(1/60)`) so they are exact and independent of real time.


const EchoScene := preload("res://src/echo/echo.tscn")
const BruteScene := preload("res://src/enemy/brute.tscn")
const HexcallerScene := preload("res://src/enemy/hexcaller.tscn")
const SlingerScene := preload("res://src/enemy/slinger.tscn")
const ShotScene := preload("res://src/enemy/enemy_shot.tscn")
const ArenaScript := preload("res://src/main/arena.gd")

const DT := 1.0 / 60.0
const SPEED := 220.0
const BOUNDS := Rect2(-900.0, -550.0, 1800.0, 1100.0)

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_enemy_threat_data()
	_test_exits_slam_in_time()
	_test_exits_hex_not_into_another()
	_test_sidesteps_dart_with_cooldown()
	_test_cornered_ranged_gets_out()
	_test_blocked_exit_uses_open_side()
	_test_spacing_uses_all_enemies()
	_test_interrupter_stays_or_leaves()
	_test_evading_echo_still_fires()
	_test_hold_steps_out_and_returns()
	_test_vanguard_leaves_and_returns()
	_test_interrupter_in_scene()
	_test_determinism()
	_test_evade_intent_style()

	if _failures.is_empty():
		print("Echo tactics tests passed (14 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


# --- helpers ---------------------------------------------------------------------


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _context(position: Vector2, threats: Array, enemies: Array = []) -> Dictionary:
	var enemy_positions: Array[Vector2] = []
	enemy_positions.assign(enemies)
	var obstacles: Array[Rect2] = []
	var typed_threats: Array[Dictionary] = []
	typed_threats.assign(threats)
	return {
		"position": position,
		"speed": SPEED,
		"bounds": BOUNDS,
		"obstacles": obstacles,
		"threats": typed_threats,
		"enemies": enemy_positions,
		"hero_position": Vector2(-200.0, 0.0),
	}


func _circle(id: int, center: Vector2, radius: float, time_left: float, interruptible := false) -> Dictionary:
	return {
		"kind": &"circle", "id": id, "center": center, "radius": radius,
		"time_left": time_left, "damage": 50.0, "interruptible": interruptible,
	}


func _dart(origin: Vector2, length: float, delay := 0.0) -> Dictionary:
	return {
		"kind": &"line", "id": 9, "origin": origin, "direction": Vector2.RIGHT,
		"length": length, "speed": 420.0, "delay": delay, "radius": 6.0, "damage": 14.0,
	}


## Walks a dart along +x past `lane_x` and returns the closest approach to a body
## that follows `echo_position` (a Callable returning the live position).
func _fly_dart(tactics: EchoTactics, start_x: float, y: float, echo: Array) -> Dictionary:
	var x := start_x
	var closest := INF
	var moved := false
	for _tick in 200:
		if x > echo[0].x + 80.0:
			break
		var length := maxf(640.0 - (x - start_x), 0.0)
		var threats := [_dart(Vector2(x, y), length)]
		var plan := tactics.evade(_context(echo[0], threats), DT)
		if bool(plan["active"]):
			moved = true
			echo[0] += Vector2(plan["direction"]) * SPEED * DT
		x += 420.0 * DT
		if absf(x - echo[0].x) < 28.0:
			closest = minf(closest, absf(echo[0].y - y))
	return {"closest": closest, "moved": moved}


func _progression(job_id: StringName) -> HeroProgression:
	var progression := HeroProgression.new()
	progression.grant_experience(200)
	progression.apply_attribute_choice(2, HeroProgression.ATTRIBUTE_VITALITY)
	progression.apply_job_choice(3, job_id)
	return progression


class World:
	extends RefCounted
	var scene: Node2D
	var hero: Node2D
	var echo: EchoActor
	var enemies: Array[EnemyActor] = []

	func free_all() -> void:
		scene.free()


func _world(job_id: StringName, echo_position: Vector2, hero_position := Vector2(-80.0, 0.0)) -> World:
	var world := World.new()
	world.scene = Node2D.new()
	root.add_child(world.scene)
	current_scene = world.scene
	world.hero = Node2D.new()
	world.hero.position = hero_position
	world.scene.add_child(world.hero)
	world.echo = EchoScene.instantiate() as EchoActor
	world.scene.add_child(world.echo)
	world.echo.configure(
		HeroRecord.capture("hero-t", "Hero T", _progression(job_id)), world.hero
	)
	world.echo.grant_shared_experience(200)
	world.echo.position = echo_position
	world.echo.invulnerability_time_left = 0.0
	world.echo.set_physics_process(false)
	return world


func _add_enemy(world: World, scene: PackedScene, position: Vector2) -> EnemyActor:
	var enemy := scene.instantiate() as EnemyActor
	enemy.position = position
	enemy.stable_spawn_order = world.enemies.size()
	world.scene.add_child(enemy)
	enemy.set_physics_process(false)
	world.enemies.append(enemy)
	return enemy


func _step(world: World, seconds: float) -> void:
	for _tick in int(round(seconds / DT)):
		for enemy in world.enemies:
			if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
				enemy._physics_process(DT)
		world.echo._physics_process(DT)


# --- threat data -----------------------------------------------------------------


func _test_enemy_threat_data() -> void:
	var world := _world(&"vanguard", Vector2(900.0, 900.0))
	var brute := _add_enemy(world, BruteScene, Vector2(0.0, 0.0))
	var hexcaller := _add_enemy(world, HexcallerScene, Vector2(400.0, 0.0))
	var slinger := _add_enemy(world, SlingerScene, Vector2(-400.0, 0.0))
	_expect(
		brute.get_threat().is_empty()
		and hexcaller.get_threat().is_empty()
		and slinger.get_threat().is_empty(),
		"idle enemies threaten nothing"
	)
	brute._start_windup()
	var slam := brute.get_threat()
	_expect(
		slam["kind"] == &"circle"
		and slam["radius"] == 88.0
		and slam["center"] == brute.global_position
		and is_equal_approx(float(slam["time_left"]), 0.9)
		and slam["id"] == brute.get_instance_id(),
		"Brute reports its slam circle with the real radius and the time left"
	)
	hexcaller.target = world.echo
	world.echo.position = Vector2(300.0, 40.0)
	hexcaller._start_cast()
	var hex := hexcaller.get_threat()
	_expect(
		hex["kind"] == &"circle"
		and hex["radius"] == 110.0
		and hex["center"] == Vector2(300.0, 40.0)
		and bool(hex["interruptible"])
		and is_equal_approx(float(hex["time_left"]), 2.0),
		"Hexcaller reports its locked circle where the cast started"
	)
	world.echo.position = Vector2(300.0, 40.0)
	hexcaller.global_position = Vector2(900.0, 900.0)
	hexcaller.position = Vector2(900.0, 900.0)
	_expect(
		hexcaller.get_threat()["center"] == Vector2(300.0, 40.0),
		"the hex circle stays where it was locked when the caster moves"
	)
	slinger.target = world.echo
	slinger._start_windup(world.echo)
	_expect(slinger.get_threat().is_empty(), "a Slinger's aim line is no threat while it still tracks")
	slinger._physics_process(0.5)
	var aim := slinger.get_threat()
	_expect(
		aim["kind"] == &"line"
		and aim["length"] == 640.0
		and aim["speed"] == 420.0
		and aim["radius"] == 6.0
		and is_equal_approx(float(aim["delay"]), 0.1)
		and (aim["direction"] as Vector2).is_equal_approx(slinger.aim_direction),
		"a locked aim line reports the dart's real path and the time until it fires"
	)
	var shot := ShotScene.instantiate() as EnemyShot
	world.scene.add_child(shot)
	shot.launch(Vector2.ZERO, Vector2.DOWN, 14.0, 420.0, 640.0)
	shot.distance_traveled = 100.0
	var flight := shot.get_threat()
	_expect(
		shot.is_in_group(EnemyShot.SHOT_GROUP)
		and flight["length"] == 540.0
		and (flight["direction"] as Vector2).is_equal_approx(Vector2.DOWN)
		and flight["delay"] == 0.0,
		"a live dart is in the shot group and reports the rest of its flight"
	)
	world.free_all()


# --- pure helper -----------------------------------------------------------------


func _test_exits_slam_in_time() -> void:
	var tactics := EchoTactics.new()
	var position := Vector2(20.0, 0.0)
	var time_left := 0.9
	var elapsed := 0.0
	var first_move := -1.0
	while time_left > 0.0:
		var slam := _circle(1, Vector2.ZERO, 88.0, time_left)
		var plan := tactics.evade(_context(position, [slam], [Vector2.ZERO]), DT)
		if bool(plan["active"]):
			if first_move < 0.0:
				first_move = elapsed
			position += Vector2(plan["direction"]) * SPEED * DT
		time_left -= DT
		elapsed += DT
	_expect(
		position.length() > 88.0,
		"an echo at the slam's centre is outside the circle when it resolves (at %.0f px)" % position.length()
	)
	_expect(
		first_move >= EchoTactics.REACTION_DELAY - DT and first_move <= EchoTactics.REACTION_DELAY + 2.0 * DT,
		"the echo reacts after about 0.25 s, not instantly (%.2f s)" % first_move
	)
	var late := EchoTactics.new()
	var plan_far := late.evade(_context(Vector2(20.0, 0.0), [_circle(2, Vector2.ZERO, 88.0, 0.2)]), 0.3)
	_expect(
		not bool(plan_far["active"]),
		"an echo with no time left to get out does not start a pointless run"
	)


func _test_exits_hex_not_into_another() -> void:
	var tactics := EchoTactics.new()
	var position := Vector2(60.0, 0.0)
	var hex := _circle(3, Vector2.ZERO, 110.0, 2.0, true)
	var other := _circle(4, Vector2(230.0, 0.0), 110.0, 1.0)
	var time_left := 2.0
	while time_left > 0.0:
		hex["time_left"] = time_left
		other["time_left"] = time_left - 1.0
		var plan := tactics.evade(_context(position, [hex, other]), DT)
		if bool(plan["active"]):
			position += Vector2(plan["direction"]) * SPEED * DT
		time_left -= DT
	_expect(
		position.distance_to(Vector2.ZERO) > 110.0 and position.distance_to(other["center"]) > 110.0,
		"an echo leaves a hex by the side that is not inside the next circle (%s)" % str(position)
	)


func _test_sidesteps_dart_with_cooldown() -> void:
	var tactics := EchoTactics.new()
	var echo := [Vector2.ZERO]
	var first := _fly_dart(tactics, -300.0, 0.0, echo)
	_expect(bool(first["moved"]) and first["closest"] > 34.0, "the first dart is sidestepped (%.0f px)" % first["closest"])
	var second_echo := [Vector2.ZERO]
	var second := _fly_dart(tactics, -300.0, 0.0, second_echo)
	_expect(
		not bool(second["moved"]) and second["closest"] < 12.0,
		"a second dart inside the cooldown is not dodged and lands"
	)
	for _tick in int(EchoTactics.DART_COOLDOWN / DT) + 1:
		tactics.evade(_context(Vector2(0.0, 300.0), []), DT)
	var third := _fly_dart(tactics, -300.0, 0.0, [Vector2.ZERO])
	_expect(bool(third["moved"]) and third["closest"] > 34.0, "after the cooldown the next dart is dodged again")
	var aim_only := EchoTactics.new()
	var locked := _dart(Vector2(-200.0, 0.0), 640.0, 0.5)
	var moved_for_aim := false
	var at := Vector2.ZERO
	for _tick in 30:
		locked["delay"] = maxf(0.5 - float(_tick) * DT, 0.0)
		var plan := aim_only.evade(_context(at, [locked]), DT)
		if bool(plan["active"]):
			moved_for_aim = true
			at += Vector2(plan["direction"]) * SPEED * DT
	_expect(moved_for_aim and absf(at.y) > 30.0, "a locked aim line is stepped out of before it fires")


func _test_cornered_ranged_gets_out() -> void:
	var tactics := EchoTactics.new()
	var position := Vector2(872.0, 522.0)
	var corner := Vector2(900.0, 550.0)
	var enemies: Array = [Vector2(790.0, 460.0), Vector2(800.0, 500.0)]
	var obstacles: Array[Rect2] = []
	var trace: Array[float] = []
	for tick in 150:
		var context := _context(position, [], enemies)
		var nearest := 99999.0
		for enemy: Vector2 in enemies:
			nearest = minf(nearest, position.distance_to(enemy))
		if tactics.should_space(nearest, 180.0):
			var spacing := tactics.spacing(context, 270.0, Vector2(-200.0, 0.0) - position, 0.45)
			var direction: Vector2 = spacing["direction"]
			var step := minf(SPEED * DT, EchoTactics.free_distance(position, direction, SPEED * DT, BOUNDS, obstacles))
			position += direction * step
		if tick % 30 == 29:
			trace.append(position.distance_to(corner))
	_expect(
		position.distance_to(corner) > 220.0,
		"a cornered ranged echo works its way out of the corner (%.0f px away)" % position.distance_to(corner)
	)
	_expect(
		BOUNDS.grow(-14.0).has_point(position),
		"the way out stays inside the room instead of pressing into the wall"
	)
	_expect(
		trace[-1] > trace[0] + 50.0,
		"it keeps making progress instead of sitting at the wall"
	)


func _test_blocked_exit_uses_open_side() -> void:
	# A pillar sits right of the echo and the slam centre is to the left: the usual
	# "straight away" exit is blocked, so the echo must go around the pillar.
	var obstacles: Array[Rect2] = [Rect2(Vector2(60.0, -32.0), Vector2(64.0, 64.0))]
	var tactics := EchoTactics.new()
	var position := Vector2(30.0, 0.0)
	var slam := _circle(5, Vector2(-20.0, 0.0), 88.0, 0.9)
	var time_left := 0.9
	var stuck_ticks := 0
	while time_left > 0.0:
		slam["time_left"] = time_left
		var context := _context(position, [slam])
		context["obstacles"] = obstacles
		var plan := tactics.evade(context, DT)
		if bool(plan["active"]):
			var direction: Vector2 = plan["direction"]
			var step := minf(
				SPEED * DT,
				EchoTactics.free_distance(position, direction, SPEED * DT, BOUNDS, obstacles)
			)
			if step < 0.5:
				stuck_ticks += 1
			position += direction * step
		time_left -= DT
	_expect(
		position.distance_to(slam["center"]) > 88.0 and stuck_ticks == 0,
		"with a pillar in the way the echo goes around it and still leaves the circle (stuck %d ticks, at %s)" % [stuck_ticks, str(position)]
	)
	# Boxed in on every side: nothing to do is better than pushing into the walls.
	var boxed: Array[Rect2] = [
		Rect2(Vector2(-60.0, -120.0), Vector2(120.0, 64.0)),
		Rect2(Vector2(-60.0, 56.0), Vector2(120.0, 64.0)),
		Rect2(Vector2(60.0, -60.0), Vector2(64.0, 120.0)),
		Rect2(Vector2(-124.0, -60.0), Vector2(64.0, 120.0)),
	]
	var pinned := EchoTactics.new()
	var trapped := false
	for tick in 60:
		var context := _context(Vector2.ZERO, [_circle(6, Vector2(0.0, 0.0), 88.0, 0.9)])
		context["obstacles"] = boxed
		var plan := pinned.evade(context, DT)
		trapped = trapped or bool(plan["active"])
	_expect(not trapped, "an echo sealed inside the circle does not push into the walls")


func _test_spacing_uses_all_enemies() -> void:
	var tactics := EchoTactics.new()
	var position := Vector2.ZERO
	# The target is on the right; a second enemy is above. Away from both is down-left.
	var enemies: Array = [Vector2(120.0, 0.0), Vector2(0.0, -110.0)]
	var spacing := tactics.spacing(_context(position, [], enemies), 270.0, Vector2.ZERO, 0.0)
	var direction: Vector2 = spacing["direction"]
	_expect(
		direction.x < -0.1 and direction.y > 0.1,
		"spacing moves away from the sum of all nearby enemies, not only the target (%s)" % str(direction)
	)
	var calm := tactics.spacing(_context(position, [], [Vector2(900.0, 0.0)]), 270.0, Vector2.ZERO, 0.0)
	_expect(float(calm["pressure"]) == 0.0, "enemies outside the radius add no pressure")
	var far_tactics := EchoTactics.new()
	var pulled := far_tactics.spacing(
		_context(position, [], [Vector2(120.0, 0.0)]), 270.0, Vector2(0.0, 300.0), 0.8
	)
	_expect(
		(pulled["direction"] as Vector2).y > 0.3,
		"a pull toward the hero bends the retreat to the hero's side"
	)


func _test_interrupter_stays_or_leaves() -> void:
	var ready := EchoTactics.new()
	var hex := _circle(11, Vector2.ZERO, 110.0, 1.4, true)
	var context := _context(Vector2(10.0, 0.0), [hex])
	context["interrupt_id"] = 11
	context["interrupt_eta"] = 0.8
	var stays := true
	for _tick in 40:
		var plan := ready.evade(context, DT)
		stays = stays and not bool(plan["active"]) and bool(plan["wait"])
	_expect(stays, "an interrupter that can land its hit before the cast ends stays in the circle")
	var late := EchoTactics.new()
	context["interrupt_eta"] = 1.6
	var left := false
	for _tick in 40:
		left = left or bool(late.evade(context, DT)["active"])
	_expect(left, "an interrupter that would be too late leaves the circle")


# --- scene behaviour -------------------------------------------------------------


func _test_evading_echo_still_fires() -> void:
	var world := _world(&"vanguard", Vector2(0.0, 0.0), Vector2(-100.0, 0.0))
	var brute := _add_enemy(world, BruteScene, Vector2(40.0, 0.0))
	brute.move_speed = 0.0
	brute.target = world.echo
	brute._start_windup()
	var evaded := false
	var fired_while_evading := false
	for _tick in 50:
		_step(world, DT)
		if world.echo.current_intent == &"evade":
			evaded = true
			if float(world.echo.attack_cooldowns[world.echo.selected_weapon_id]) > 0.0:
				fired_while_evading = true
	_expect(evaded, "an echo caught in a slam shows the evade intent")
	_expect(fired_while_evading, "an evading echo keeps firing while its target is in range")
	_step(world, 0.2)
	_expect(world.echo.health == world.echo.max_health, "the evading echo was not hit by the slam")
	world.free_all()


func _test_hold_steps_out_and_returns() -> void:
	var world := _world(&"arcanist", Vector2(100.0, 0.0), Vector2(0.0, 0.0))
	world.echo.toggle_hold_position()
	var post := world.echo.hold_point
	var hexcaller := _add_enemy(world, HexcallerScene, Vector2(400.0, 0.0))
	hexcaller.move_speed = 0.0
	hexcaller.target = world.echo
	hexcaller._start_cast()
	var furthest := 0.0
	var damaged := false
	for _tick in 125:
		_step(world, DT)
		furthest = maxf(furthest, world.echo.global_position.distance_to(post))
		damaged = damaged or world.echo.health < world.echo.max_health
	_expect(
		furthest > 110.0 and not damaged,
		"a holding echo steps out of a hex circle and is not hit (%.0f px out)" % furthest
	)
	_expect(world.echo.is_holding_position, "the hold stance survives the sidestep")
	hexcaller.cast_cooldown_left = 99.0
	_step(world, 1.5)
	_expect(
		world.echo.global_position.distance_to(post) <= EchoTactics.GUARD_ARRIVE + 2.0
		and world.echo.get_command_status() == &"hold",
		"after the hex the holding echo returns to its post (%.0f px away)" % world.echo.global_position.distance_to(post)
	)
	var chased := Vector2(100.0, 0.0)
	var other_world := _world(&"arcanist", chased, Vector2(0.0, 0.0))
	other_world.echo.toggle_hold_position()
	var far_enemy := _add_enemy(other_world, HexcallerScene, Vector2(560.0, 0.0))
	far_enemy.move_speed = 0.0
	far_enemy.cast_cooldown_left = 99.0
	_step(other_world, 1.0)
	_expect(
		other_world.echo.global_position.is_equal_approx(chased),
		"a holding echo does not chase an enemy beyond its range"
	)
	other_world.free_all()
	var crowded := _world(&"arcanist", Vector2(100.0, 0.0), Vector2(0.0, 0.0))
	crowded.echo.toggle_hold_position()
	var skitter := _add_enemy(crowded, preload("res://src/enemy/skitter.tscn"), Vector2(140.0, 0.0))
	skitter.move_speed = 0.0
	_step(crowded, 1.0)
	_expect(
		crowded.echo.global_position.distance_to(skitter.global_position) >= EchoActor.HOLD_CONTACT_DISTANCE - 4.0
		and crowded.echo.global_position.distance_to(crowded.echo.hold_point) <= EchoTactics.GUARD_LEASH,
		"a holding ranged echo steps off an enemy on top of it, within its leash, without flickering"
	)
	crowded.free_all()
	world.free_all()


func _test_vanguard_leaves_and_returns() -> void:
	var world := _world(&"vanguard", Vector2(20.0, 0.0), Vector2(-100.0, 0.0))
	var brute := _add_enemy(world, BruteScene, Vector2(60.0, 0.0))
	brute.target = world.echo
	brute._start_windup()
	var most_distant := 0.0
	for _tick in 54:
		_step(world, DT)
		most_distant = maxf(most_distant, world.echo.global_position.distance_to(brute.global_position))
	_expect(
		most_distant > 88.0 and world.echo.health == world.echo.max_health,
		"a Vanguard steps out of the slam and is not hit (%.0f px out)" % most_distant
	)
	_step(world, 1.2)
	_expect(
		world.echo.global_position.distance_to(brute.global_position) < 110.0,
		"the Vanguard goes back in once the slam has landed"
	)
	world.free_all()


func _test_interrupter_in_scene() -> void:
	var world := _world(&"vanguard", Vector2(0.0, 0.0), Vector2(-100.0, 0.0))
	var hexcaller := _add_enemy(world, HexcallerScene, Vector2(240.0, 0.0))
	hexcaller.move_speed = 0.0
	hexcaller.target = world.echo
	hexcaller._start_cast()
	_step(world, 1.2)
	_expect(
		hexcaller.state == &"stunned" and world.echo.health == world.echo.max_health,
		"a Vanguard that can reach the caster stays in the hex and interrupts it"
	)
	world.free_all()

	var slow_world := _world(&"vanguard", Vector2(0.0, 0.0), Vector2(-100.0, 0.0))
	var slow_caster := _add_enemy(slow_world, HexcallerScene, Vector2(240.0, 0.0))
	slow_caster.move_speed = 0.0
	slow_caster.target = slow_world.echo
	slow_caster._start_cast()
	for weapon_id: StringName in slow_world.echo.attack_cooldowns:
		slow_world.echo.attack_cooldowns[weapon_id] = 5.0
	_step(slow_world, 2.1)
	_expect(
		slow_caster.state != &"stunned" and slow_world.echo.health == slow_world.echo.max_health,
		"a Vanguard that cannot interrupt in time leaves the hex instead"
	)
	slow_world.free_all()


func _trace(seed_value: int) -> Array[Vector2]:
	var world := _world(&"arcanist", Vector2(0.0, 0.0), Vector2(-120.0, 0.0))
	var brute := _add_enemy(world, BruteScene, Vector2(180.0, 40.0))
	var hexcaller := _add_enemy(world, HexcallerScene, Vector2(380.0, -60.0))
	var slinger := _add_enemy(world, SlingerScene, Vector2(300.0, 160.0))
	brute.set_simulation_seed(seed_value)
	hexcaller.set_simulation_seed(seed_value + 1)
	slinger.set_simulation_seed(seed_value + 2)
	var trace: Array[Vector2] = []
	for _tick in 600:
		_step(world, DT)
		trace.append(world.echo.global_position)
		for shot_node in get_nodes_in_group(EnemyShot.SHOT_GROUP):
			(shot_node as Node).call(&"_physics_process", DT)
	world.free_all()
	return trace


func _test_determinism() -> void:
	var first := _trace(7)
	var second := _trace(7)
	var identical := first.size() == second.size()
	for index in mini(first.size(), second.size()):
		identical = identical and first[index] == second[index]
	_expect(identical, "the same seed gives the same echo trace")
	var moved := 0.0
	for index in range(1, first.size()):
		moved += first[index].distance_to(first[index - 1])
	_expect(moved > 100.0, "the traced echo actually moved (%.0f px)" % moved)
	# Hysteresis: no direction reversal inside a quarter second while moving.
	var flips := 0
	for index in range(2, first.size()):
		var previous := first[index - 1] - first[index - 2]
		var current := first[index] - first[index - 1]
		if previous.length() > 1.0 and current.length() > 1.0 and previous.dot(current) < 0.0:
			flips += 1
	_expect(flips <= 4, "the echo does not jitter back and forth (%d reversals in 10 s)" % flips)


func _test_evade_intent_style() -> void:
	var style: Dictionary = EchoStatusOverlay.INTENT_STYLES.get(&"evade", {})
	var glyphs: Dictionary = {}
	var colours: Dictionary = {}
	for intent: StringName in EchoStatusOverlay.INTENT_STYLES:
		if intent == &"evade":
			continue
		glyphs[EchoStatusOverlay.INTENT_STYLES[intent]["glyph"]] = true
		colours[EchoStatusOverlay.INTENT_STYLES[intent]["color"]] = true
	_expect(
		not style.is_empty()
		and not glyphs.has(style["glyph"])
		and not colours.has(style["color"])
		and EchoActor.INTENT_LABELS.get(&"evade", "") == "Evade",
		"evade has its own label, glyph shape and colour"
	)
