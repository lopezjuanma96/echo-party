extends SceneTree
## Echo strategies: follow, press, keep_back and hold; the E cycle command; how each
## changes targeting, evasion, spacing and firing. Scene cases step actors by hand.


const EchoScene := preload("res://src/echo/echo.tscn")
const EnemyScene := preload("res://src/enemy/enemy.tscn")
const MainScript := preload("res://src/main/main.gd")

const DT := 1.0 / 60.0
const BOUNDS := Rect2(-900.0, -550.0, 1800.0, 1100.0)

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_strategy_api()
	_test_commander_cycle()
	_test_key_binding()
	_test_press_ignores_darts_but_not_circles()
	_test_press_stays_on_target_and_backs_off_late()
	_test_keep_back_vanguard_guards_hero()
	_test_keep_back_stands_behind_hero()
	_test_keep_back_flees_when_hurt()
	_test_keep_back_shoots_only_when_safe()

	if _failures.is_empty():
		print("Echo strategy tests passed (9 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


class World:
	extends RefCounted
	var scene: Node2D
	var hero: Node2D
	var echo: EchoActor
	var enemies: Array[EnemyActor] = []

	func free_all() -> void:
		scene.free()


func _world(job_id: StringName, echo_position: Vector2, hero_position := Vector2.ZERO) -> World:
	var world := World.new()
	world.scene = Node2D.new()
	root.add_child(world.scene)
	current_scene = world.scene
	world.hero = Node2D.new()
	world.hero.position = hero_position
	world.scene.add_child(world.hero)
	world.echo = EchoScene.instantiate() as EchoActor
	world.scene.add_child(world.echo)
	var progression := HeroProgression.new()
	progression.grant_experience(200)
	progression.apply_attribute_choice(2, HeroProgression.ATTRIBUTE_VITALITY)
	progression.apply_job_choice(3, job_id)
	world.echo.configure(HeroRecord.capture("hero-s", "Hero S", progression), world.hero)
	world.echo.grant_shared_experience(200)
	world.echo.position = echo_position
	world.echo.invulnerability_time_left = 0.0
	world.echo.set_physics_process(false)
	return world


func _enemy(world: World, position: Vector2) -> EnemyActor:
	var enemy := EnemyScene.instantiate() as EnemyActor
	enemy.position = position
	enemy.move_speed = 0.0
	enemy.stable_spawn_order = world.enemies.size()
	enemy.name = "Enemy%d" % world.enemies.size()
	world.scene.add_child(enemy)
	enemy.set_physics_process(false)
	world.enemies.append(enemy)
	return enemy


func _step(world: World, seconds: float) -> void:
	for _tick in int(round(seconds / DT)):
		world.echo._physics_process(DT)


func _test_strategy_api() -> void:
	var world := _world(&"arcanist", Vector2(92.0, 0.0))
	var echo := world.echo
	_expect(
		echo.get_command_status() == &"follow" and echo.get_strategy() == &"follow",
		"an echo starts on follow"
	)
	_expect(
		echo.next_strategy() == &"press" and echo.set_strategy(&"press")
		and echo.get_command_status() == &"press"
		and echo.set_strategy(&"keep_back")
		and echo.get_command_status() == &"keep_back"
		and echo.next_strategy() == &"follow",
		"strategies cycle follow → press → keep_back → follow and read back as the command status"
	)
	_expect(not echo.set_strategy(&"charge"), "an unknown strategy is refused")
	_expect(
		echo.toggle_hold_position()
		and echo.get_strategy() == &"hold"
		and echo.get_command_status() == &"hold"
		and echo.chosen_strategy == &"keep_back",
		"hold is a strategy of its own that remembers the one before it"
	)
	_expect(
		not echo.toggle_hold_position()
		and echo.get_strategy() == &"keep_back"
		and echo.get_command_status() == &"keep_back",
		"leaving hold returns to the previously chosen strategy"
	)
	echo.command_regroup()
	_expect(
		echo.get_command_status() == &"regroup" and echo.chosen_strategy == &"keep_back",
		"regroup keeps the strategy"
	)
	echo.is_regrouping = false
	echo.set_strategy(&"hold")
	_expect(echo.is_holding_position and echo.set_strategy(&"press") and not echo.is_holding_position, "choosing a strategy ends hold")
	var label := echo.get_node("EchoLabel") as Label
	echo._update_label()
	_expect(label.text.contains("PRESS"), "the world label names a non-default strategy")
	world.free_all()


func _test_commander_cycle() -> void:
	var commander := PartyCommander.new()
	var first := EchoActor.new()
	var second := EchoActor.new()
	first.slot_index = 0
	second.slot_index = 1
	var echoes: Array[EchoActor] = [first, second]
	_expect(commander.cycle_strategy(echoes) == &"press", "E on All moves every echo from follow to press")
	_expect(
		first.chosen_strategy == &"press"
		and second.chosen_strategy == &"press"
		and commander.address == PartyCommander.ADDRESS_ALL
		and commander.last_command.get("verb") == "strategy"
		and commander.last_command.get("target") == "press",
		"all addressed echoes take the same strategy and the command is recorded"
	)
	second.set_strategy(&"keep_back")
	commander.cycle_strategy(echoes)
	_expect(
		first.chosen_strategy == &"keep_back" and second.chosen_strategy == &"keep_back",
		"a mixed party converges on the strategy after the first echo's"
	)
	commander.cycle_address(1, 2)
	commander.cycle_address(1, 2)
	commander.cycle_strategy(echoes)
	_expect(
		first.chosen_strategy == &"keep_back" and second.chosen_strategy == &"follow",
		"E on one addressed echo changes only that echo"
	)
	second.set_strategy(&"hold")
	commander.cycle_address(1, 2)
	commander.cycle_address(1, 2)
	commander.cycle_strategy(echoes)
	_expect(
		not second.is_holding_position and second.chosen_strategy == &"press",
		"E on a holding echo ends hold and moves on from the strategy it had"
	)
	_expect(commander.cycle_strategy([]) == &"", "E with no echo to address does nothing")
	first.free()
	second.free()


func _test_key_binding() -> void:
	_expect(
		MainScript.DEFAULT_KEY_BINDINGS.get(&"echo_strategy") == [KEY_E]
		and MainScript.DEFAULT_KEY_BINDINGS.get(&"echo_hold") == [KEY_Q],
		"E cycles strategies and Q still toggles hold"
	)


func _test_press_ignores_darts_but_not_circles() -> void:
	var dart := {
		"kind": &"line", "id": 9, "origin": Vector2(-300.0, 0.0), "direction": Vector2.RIGHT,
		"length": 640.0, "speed": 420.0, "delay": 0.0, "radius": 6.0, "damage": 14.0,
	}
	var slam := {
		"kind": &"circle", "id": 3, "center": Vector2(10.0, 0.0), "radius": 88.0,
		"time_left": 0.9, "damage": 50.0, "interruptible": false,
	}
	var obstacles: Array[Rect2] = []
	var enemies: Array[Vector2] = []
	var tactics := EchoTactics.new()
	var dodged := false
	var left_circle := false
	var position := Vector2.ZERO
	for _tick in 50:
		var threats: Array[Dictionary] = [dart, slam]
		var context := {
			"position": position, "speed": 220.0, "bounds": BOUNDS, "obstacles": obstacles,
			"threats": threats, "enemies": enemies, "hero_position": Vector2(-200.0, 0.0),
			"dodge_lines": false,
		}
		var plan := tactics.evade(context, DT)
		if bool(plan["active"]):
			position += Vector2(plan["direction"]) * 220.0 * DT
			left_circle = left_circle or position.distance_to(slam["center"]) > 88.0
		slam["time_left"] = maxf(float(slam["time_left"]) - DT, 0.0)
	var darts_only := EchoTactics.new()
	var threats: Array[Dictionary] = [dart]
	for _tick in 40:
		var context := {
			"position": Vector2.ZERO, "speed": 220.0, "bounds": BOUNDS, "obstacles": obstacles,
			"threats": threats, "enemies": enemies, "hero_position": Vector2.ZERO,
			"dodge_lines": false,
		}
		dodged = dodged or bool(darts_only.evade(context, DT)["active"])
	_expect(not dodged, "press does not sidestep a dart")
	_expect(left_circle, "press still leaves a telegraphed circle")


func _test_press_stays_on_target_and_backs_off_late() -> void:
	var world := _world(&"vanguard", Vector2(0.0, 0.0), Vector2(0.0, 0.0))
	var far := _enemy(world, Vector2(300.0, 0.0))
	var near := _enemy(world, Vector2(-120.0, 0.0))
	var candidates: Array[Node] = [far, near]
	world.echo.current_target = far
	_expect(world.echo.choose_target(candidates) == near, "follow takes the nearest enemy")
	world.echo.set_strategy(&"press")
	_expect(world.echo.choose_target(candidates) == far, "press stays on its current target")
	far.is_defeated = true
	far.queue_free()
	var left: Array[Node] = [near]
	_expect(world.echo.choose_target(left) == near, "press picks a new target once the old one is gone")
	world.free_all()

	var ranged := _world(&"arcanist", Vector2(0.0, 0.0), Vector2(-100.0, 0.0))
	_enemy(ranged, Vector2(120.0, 0.0))
	_step(ranged, 0.5)
	var follow_x := ranged.echo.position.x
	ranged.free_all()
	var pressing := _world(&"arcanist", Vector2(0.0, 0.0), Vector2(-100.0, 0.0))
	pressing.echo.set_strategy(&"press")
	_enemy(pressing, Vector2(120.0, 0.0))
	_step(pressing, 0.5)
	_expect(
		pressing.echo.position.x > follow_x + 20.0,
		"a pressing ranged echo backs off later than a following one (%.0f vs %.0f)" % [pressing.echo.position.x, follow_x]
	)
	pressing.free_all()


func _test_keep_back_vanguard_guards_hero() -> void:
	var world := _world(&"vanguard", Vector2(92.0, 0.0), Vector2(0.0, 0.0))
	var near_hero := _enemy(world, Vector2(0.0, 200.0))
	var distant := _enemy(world, Vector2(500.0, 0.0))
	var candidates: Array[Node] = [near_hero, distant]
	world.echo.set_strategy(&"keep_back")
	_expect(world.echo.choose_target(candidates) == near_hero, "a keep_back Vanguard engages an enemy near the hero")
	var only_far: Array[Node] = [distant]
	_expect(world.echo.choose_target(only_far) == null, "it ignores enemies that are not near the hero")
	world.echo.set_strategy(&"follow")
	_expect(world.echo.choose_target(only_far) == distant, "follow still engages them")
	world.free_all()


func _test_keep_back_stands_behind_hero() -> void:
	var world := _world(&"arcanist", Vector2(92.0, 0.0), Vector2(0.0, 0.0))
	world.echo.set_strategy(&"keep_back")
	_enemy(world, Vector2(400.0, 0.0))
	var fired := false
	var approached := false
	for _tick in 240:
		_step(world, DT)
		approached = approached or world.echo.current_intent == &"approach"
		fired = fired or float(world.echo.attack_cooldowns[world.echo.selected_weapon_id]) > 0.0
	_expect(
		world.echo.position.x < -15.0 and world.echo.position.x > -260.0,
		"keep_back stands behind the hero, away from the enemy (x %.0f)" % world.echo.position.x
	)
	_expect(not approached, "keep_back never walks up to the enemy")
	_expect(fired, "from behind the hero it still shoots what is in range")
	world.free_all()


func _test_keep_back_flees_when_hurt() -> void:
	var world := _world(&"arcanist", Vector2(-60.0, 0.0), Vector2(0.0, 0.0))
	world.echo.set_strategy(&"keep_back")
	_enemy(world, Vector2(280.0, 0.0))
	world.echo.health = world.echo.max_health * 0.30
	var fired := false
	for _tick in 90:
		_step(world, DT)
		fired = fired or float(world.echo.attack_cooldowns[world.echo.selected_weapon_id]) > 0.0
	_expect(not fired, "a keep_back echo below 35% health stops attacking")
	world.echo.health = world.echo.max_health * 0.40
	_step(world, DT)
	_expect(
		float(world.echo.attack_cooldowns[world.echo.selected_weapon_id]) <= 0.0,
		"it keeps running until it has recovered past the gap (40%)"
	)
	world.echo.health = world.echo.max_health * 0.60
	for _tick in 90:
		_step(world, DT)
		fired = fired or float(world.echo.attack_cooldowns[world.echo.selected_weapon_id]) > 0.0
	_expect(fired, "once healed it fights again")
	world.free_all()


func _test_keep_back_shoots_only_when_safe() -> void:
	var world := _world(&"arcanist", Vector2(-80.0, 0.0), Vector2(0.0, 0.0))
	world.echo.set_strategy(&"keep_back")
	var enemy := _enemy(world, Vector2(300.0, 0.0))
	_expect(world.echo._may_fire(), "keep_back fires when nobody is close and nothing is incoming")
	enemy.position = Vector2(-80.0 + 60.0, 0.0)
	_expect(not world.echo._may_fire(), "keep_back holds fire with an enemy on top of it")
	enemy.position = Vector2(300.0, 0.0)
	world.echo.set_strategy(&"follow")
	enemy.position = Vector2(-80.0 + 60.0, 0.0)
	_expect(world.echo._may_fire(), "follow fires regardless")
	world.free_all()
