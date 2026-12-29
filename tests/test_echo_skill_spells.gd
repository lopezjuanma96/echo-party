extends SceneTree
## When an AI echo casts the six tree spells: each rule fires in its situation, stays
## quiet in the near misses, uses the echo's ranked numbers, and gives the same answer
## every time. The cast it chooses must also be one the echo can really make.

const EchoScene := preload("res://src/echo/echo.tscn")
const EnemyScene := preload("res://src/enemy/enemy.tscn")
const BruteScene := preload("res://src/enemy/brute.tscn")
const SlingerScene := preload("res://src/enemy/slinger.tscn")
const ShotScene := preload("res://src/enemy/enemy_shot.tscn")

var _failures: Array[String] = []
var _scene: Node2D
var _hero: HeroActor
var _echo: EchoActor
var _count := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_challenge()
	_test_bell_breaker()
	_test_ember_wall()
	_test_chain_spark()
	_test_blessing()
	_test_still_air()
	_test_never_while_evading_and_deterministic()
	if _failures.is_empty():
		print("Echo skill spell tests passed (7 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


## An echo of `job` whose record holds `skills` and who has replayed up to `level`.
func _begin(job: StringName, level: int, skills: Array[StringName], hero_job := &"mender") -> void:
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
	_hero.apply_job_loadout(hero_job)
	_echo = EchoScene.instantiate() as EchoActor
	_echo.set_physics_process(false)
	_scene.add_child(_echo)
	var build := HeroProgression.new()
	build.grant_experience(HeroProgression.xp_to_reach(level))
	for choice_level in range(2, level + 1):
		if choice_level == HeroProgression.ADVANCEMENT_LEVEL:
			build.apply_job_choice(choice_level, job)
		else:
			build.apply_attribute_choice(choice_level, HeroProgression.ATTRIBUTE_MIGHT)
	for skill_id in skills:
		build.learn_skill(skill_id)
	_echo.configure(HeroRecord.capture("echo-skill", "Echo", build), _hero)
	_echo.grant_shared_experience(HeroProgression.xp_to_reach(level))
	_echo.position = Vector2.ZERO
	_echo.invulnerability_time_left = 0.0
	_echo.attack_damage = 30.0


func _end() -> void:
	_scene.free()
	current_scene = null


func _enemy(at: Vector2, scene: PackedScene = EnemyScene) -> EnemyActor:
	var enemy := scene.instantiate() as EnemyActor
	enemy.set_physics_process(false)
	enemy.name = "Enemy%d" % _count
	enemy.stable_spawn_order = _count
	_count += 1
	_scene.add_child(enemy)
	enemy.position = at
	enemy.spawn_grace = 0.0
	enemy.max_health = 500.0
	enemy.health = 500.0
	return enemy


func _friend(label: String, job: StringName, at: Vector2) -> HeroActor:
	var friend := HeroActor.new()
	friend.name = label
	friend.set_physics_process(false)
	_scene.add_child(friend)
	friend.add_to_group(&"friendly_actors")
	friend.apply_job_loadout(job)
	friend.position = at
	return friend


func _choice() -> Dictionary:
	return EchoSpells.choose(_echo, false)


## The chosen cast really can be made: the echo's own cast_spell accepts it.
func _casts(choice: Dictionary) -> bool:
	return _echo.cast_spell(choice["spell"], choice["aim"])


func _test_challenge() -> void:
	_begin(&"vanguard", 7, [&"guard", &"challenge"])
	_hero.position = Vector2(500, 500)
	var healer := _friend("Healer", &"mender", Vector2(130, 0))
	var chaser := _enemy(Vector2(180, 0))
	_expect(_echo.get_spell_slots()[2] == &"challenge", "the echo knows Challenge from its record")
	var choice := _choice()
	_expect(choice.get("spell") == &"challenge" and choice.get("focus") == healer, "an enemy on a squishy friend, in reach: Challenge, focused on the friend")
	_expect(_casts(choice) and EnemyTargeting.nearest_friendly(chaser) == _echo, "and the cast pulls the enemy onto the echo")
	_expect(_choice().is_empty(), "once taunted, the chase is over and it holds its spell")
	_end()
	_begin(&"vanguard", 7, [&"guard", &"challenge"])
	_hero.position = Vector2(500, 500)
	var sturdy := _friend("Sturdy", &"vanguard", Vector2(130, 0))
	_enemy(Vector2(180, 0))
	_expect(_choice().is_empty(), "an enemy on a healthy frontliner is no reason")
	sturdy.health = sturdy.max_health * 0.3
	_expect(_choice().get("spell") == &"challenge", "but the same friend hurt is")
	_echo.health = _echo.max_health * 0.2
	_expect(_choice().is_empty(), "a nearly dead echo draws no crowd onto itself")
	_end()
	_begin(&"vanguard", 7, [&"guard", &"challenge"])
	_hero.position = Vector2(500, 500)
	_friend("Healer", &"mender", Vector2(420, 0))
	_enemy(Vector2(470, 0))
	_expect(_choice().is_empty(), "an enemy out of the circle is not Challenge's business")
	_end()
	_begin(&"vanguard", 9, [&"guard", &"challenge", &"challenge", &"challenge"])
	_hero.position = Vector2(500, 500)
	_friend("Healer", &"mender", Vector2(215, 0))
	_enemy(Vector2(235, 0))
	_expect(_choice().get("spell") == &"challenge", "rank three's wider circle (240) reaches an enemy that rank one's (200) would not")
	_end()


func _test_bell_breaker() -> void:
	_begin(&"vanguard", 7, [&"shield_bash", &"bell_breaker"])
	_hero.position = Vector2(500, 500)
	_enemy(Vector2(70, 0))
	_expect(_choice().is_empty(), "one enemy and a healthy echo: no Bell Breaker")
	_enemy(Vector2(0, 80))
	var choice := _choice()
	_expect(choice.get("spell") == &"bell_breaker" and _casts(choice), "two enemies in reach: Bell Breaker, and it casts")
	_end()
	_begin(&"vanguard", 7, [&"shield_bash", &"bell_breaker"])
	_hero.position = Vector2(500, 500)
	_enemy(Vector2(70, 0))
	_echo.health = _echo.max_health * 0.4
	_expect(_choice().get("spell") == &"bell_breaker", "one enemy on a hurt echo is enough")
	_end()


func _test_ember_wall() -> void:
	_begin(&"arcanist", 7, [&"frost_ring", &"ember_wall"])
	_echo.spell_cooldowns[&"meteor"] = 5.0
	for at: Vector2 in [Vector2(300, 0), Vector2(325, 25), Vector2(310, -25)]:
		_enemy(at)
	var choice := _choice()
	var aim: Vector2 = choice.get("aim", Vector2.ZERO)
	_expect(choice.get("spell") == &"ember_wall", "a pack of three still far from the party: Ember Wall")
	_expect(aim.x < 300.0 and aim.x > 150.0 and absf(aim.y) < 30.0, "the wall goes between the pack and the party: %s" % aim)
	_expect(_casts(choice), "and the echo can cast it there")
	_end()
	_begin(&"arcanist", 7, [&"frost_ring", &"ember_wall"])
	_echo.spell_cooldowns[&"meteor"] = 5.0
	for at: Vector2 in [Vector2(120, 0), Vector2(140, 25), Vector2(130, -25)]:
		_enemy(at)
	_expect(_choice().get("spell") != &"ember_wall", "a pack already on the party is for other spells")
	_end()
	_begin(&"arcanist", 7, [&"frost_ring", &"ember_wall"])
	_echo.spell_cooldowns[&"meteor"] = 5.0
	_enemy(Vector2(300, 0))
	_enemy(Vector2(325, 25))
	_expect(_choice().is_empty(), "two enemies are not a pack")
	_echo.set_strategy(EchoActor.STRATEGY_KEEP_BACK)
	_expect(_choice().get("spell") == &"ember_wall", "but they are for an echo keeping back")
	_end()


func _test_chain_spark() -> void:
	_begin(&"arcanist", 7, [&"meteor", &"chain_spark"])
	_echo.spell_cooldowns[&"meteor"] = 5.0
	_enemy(Vector2(300, 0))
	_expect(_choice().is_empty(), "a lone enemy is not worth a chain")
	var second := _enemy(Vector2(300, 110))
	var third := _enemy(Vector2(300, 220))
	var alone := _enemy(Vector2(-300, 0))
	var choice := _choice()
	_expect(choice.get("spell") == &"chain_spark", "enemies a leap apart: Chain Spark")
	_expect(SpellCasting.chain_targets(_echo, _echo.get_spell_definition(&"chain_spark"), choice["aim"]).size() == 3, "on the end that reaches all three")
	_expect(_casts(choice) and second.health < 500.0 and third.health < 500.0 and third.health > second.health and is_equal_approx(alone.health, 500.0), "the cast hurts the chain and no one else")
	_end()


func _test_blessing() -> void:
	_begin(&"mender", 6, [&"mend", &"blessing"])
	_enemy(Vector2(-200, 0))
	_enemy(Vector2(-200, 40))
	var choice := _choice()
	_expect(choice.get("spell") == &"blessing" and choice.get("aim") == _hero, "Blessing goes on the friend with enemies on it")
	_expect(_casts(choice) and BlessingBuff.get_on(_hero) != null, "and lands")
	_expect(_choice().is_empty(), "never again on someone already blessed")
	_end()
	_begin(&"mender", 6, [&"mend", &"blessing"])
	_expect(_choice().is_empty(), "with no fight there is nothing to bless")
	_end()
	_begin(&"mender", 6, [&"mend", &"blessing"])
	var fighter := _friend("Fighter", &"vanguard", Vector2(100, 0))
	fighter.attack_damage = 40.0
	_enemy(Vector2(160, 0))
	_enemy(Vector2(-110, 0))
	_expect(_choice().get("aim") == fighter, "with enemies equally near, the harder hitter is blessed")
	_end()


func _test_still_air() -> void:
	_begin(&"mender", 7, [&"sanctuary", &"still_air"])
	var slinger := _enemy(Vector2(400, 0), SlingerScene) as EnemyActor
	_expect(_choice().is_empty(), "a slinger that has not locked its aim threatens nothing yet")
	slinger.state = &"windup"
	slinger.state_time_left = 0.1
	slinger.aim_direction = Vector2.LEFT
	var choice := _choice()
	_expect(choice.get("spell") == &"still_air", "a locked aim along the party: Still Air")
	var point: Vector2 = choice.get("aim", Vector2(999, 999))
	_expect(point.x < 400.0 - 110.0 and _echo.global_position.distance_to(point) <= 300.0, "the circle is clear of the shooter and in reach: %s" % point)
	_expect(_casts(choice), "and it can be cast")
	_end()
	_begin(&"mender", 7, [&"sanctuary", &"still_air"])
	var shot := ShotScene.instantiate() as EnemyShot
	shot.set_physics_process(false)
	_scene.add_child(shot)
	shot.position = Vector2(250, 0)
	shot.travel_direction = Vector2.LEFT
	_expect(_choice().get("spell") == &"still_air", "a dart in flight at the party: Still Air")
	shot.travel_direction = Vector2.RIGHT
	_expect(_choice().is_empty(), "a dart flying away: nothing")
	shot.travel_direction = Vector2.UP
	shot.position = Vector2(250, 300)
	_expect(_choice().is_empty(), "a dart that misses everyone: nothing")
	_end()


func _test_never_while_evading_and_deterministic() -> void:
	_begin(&"vanguard", 7, [&"shield_bash", &"bell_breaker"])
	_hero.position = Vector2(500, 500)
	_enemy(Vector2(70, 0))
	_enemy(Vector2(0, 80))
	_expect(EchoSpells.choose(_echo, true).is_empty(), "nothing is cast while the echo sidesteps a threat")
	var first := _choice()
	var again := _choice()
	_expect(first == again and not first.is_empty(), "the same room gives the same answer")
	_echo.spell_cooldowns[&"bell_breaker"] = 3.0
	_expect(_choice().is_empty(), "a cooling spell is not chosen")
	_end()
