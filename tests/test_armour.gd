extends SceneTree
## Vanguard armour: the job trait, for heroes and echoes, and what enemies report.


const EchoScene := preload("res://src/echo/echo.tscn")

var _failures: Array[String] = []
var _checks := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_catalog()
	_test_vanguard_armour_for_hero_and_echo()
	_test_enemy_reports_the_reduced_hit()

	if _failures.is_empty():
		print("Armour tests passed (3 cases, %d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _test_catalog() -> void:
	_expect(
		is_equal_approx(JobCatalog.get_damage_reduction(&"vanguard"), 0.2)
		and JobCatalog.get_damage_reduction(&"novice") == 0.0
		and JobCatalog.get_damage_reduction(&"arcanist") == 0.0
		and JobCatalog.get_damage_reduction(&"mender") == 0.0
		and JobCatalog.get_damage_reduction(&"nobody") == 0.0,
		"only the Vanguard has armour, 20%"
	)


func _test_vanguard_armour_for_hero_and_echo() -> void:
	var hero := HeroActor.new()
	root.add_child(hero)
	hero.apply_progression(_build(3, &"vanguard", [&"might"]), true)
	hero.invulnerability_time_left = 0.0
	hero.take_damage(50.0)
	_expect(is_equal_approx(hero.health, 100.0 - 40.0), "a Vanguard hero takes 20% less: 50 becomes 40")
	hero.invulnerability_time_left = 0.0
	hero.take_damage(10.0)
	_expect(is_equal_approx(hero.health, 52.0), "and a small hit is 8: %f" % hero.health)
	hero.invulnerability_time_left = 0.0
	hero.take_damage(0.0)
	_expect(is_equal_approx(hero.health, 52.0), "a zero hit still does nothing")
	hero.invulnerability_time_left = 0.0
	hero.take_damage(1000.0)
	_expect(hero.health == 0.0 and hero.is_defeated, "armour never stops a lethal hit")
	hero.free()

	for job: StringName in [&"novice", &"arcanist", &"mender"]:
		var other := HeroActor.new()
		root.add_child(other)
		if job != &"novice":
			other.apply_progression(_build(3, job, [&"might"]), true)
		other.invulnerability_time_left = 0.0
		other.take_damage(50.0)
		_expect(is_equal_approx(other.health, 50.0), "%s takes full damage" % job)
		other.free()

	var active := Node2D.new()
	root.add_child(active)
	var echo := EchoScene.instantiate() as EchoActor
	root.add_child(echo)
	echo.configure(HeroRecord.capture("hero-7", "Hero 7", _build(4, &"vanguard", [&"might", &"vitality"])), active)
	echo.grant_shared_experience(HeroProgression.xp_to_reach(4))
	_expect(echo.job_id == &"vanguard", "the echo replayed its Vanguard job")
	echo.invulnerability_time_left = 0.0
	echo.take_damage(50.0)
	_expect(
		is_equal_approx(echo.health, echo.max_health - 40.0),
		"a Vanguard echo takes 20%% less too: %f of %f" % [echo.health, echo.max_health]
	)
	echo.free()
	active.free()


func _test_enemy_reports_the_reduced_hit() -> void:
	var enemy := (load("res://src/enemy/enemy.tscn") as PackedScene).instantiate() as EnemyActor
	root.add_child(enemy)
	var hero := HeroActor.new()
	root.add_child(hero)
	hero.apply_progression(_build(3, &"vanguard", [&"might"]), true)
	hero.invulnerability_time_left = 0.0
	var reports: Array[float] = []
	enemy.dealt_damage.connect(func(_id: StringName, _target: Node, applied: float) -> void: reports.append(applied))
	enemy._deal_damage(hero, 25.0)
	enemy._deal_damage(hero, 25.0)
	_expect(
		reports.size() == 2 and is_equal_approx(reports[0], 20.0) and is_equal_approx(reports[1], 0.0),
		"dealt_damage reports the armoured 20, then 0 inside the invulnerability window: %s" % [reports]
	)
	enemy.free()
	hero.free()


## Level 2 gets `attributes[0]`, level 3 the job, then the rest in order.
func _build(level: int, job: StringName, attributes: Array) -> HeroProgression:
	var progression := HeroProgression.new()
	progression.grant_experience(HeroProgression.xp_to_reach(level))
	var next := 0
	for choice_level in range(2, level + 1):
		if choice_level == HeroProgression.ADVANCEMENT_LEVEL:
			progression.apply_job_choice(choice_level, job)
		else:
			var attribute: StringName = attributes[next] if next < attributes.size() else &"might"
			progression.apply_attribute_choice(choice_level, attribute)
			next += 1
	return progression


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
