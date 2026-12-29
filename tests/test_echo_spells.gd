extends SceneTree
## How an AI echo uses its spells: each policy casts when it should and stays quiet
## when it should not, never while sidestepping, never on a stale target, the same way
## every time, and only at the level the spell opens.


const EchoScene := preload("res://src/echo/echo.tscn")
const EnemyScene := preload("res://src/enemy/enemy.tscn")
const BruteScene := preload("res://src/enemy/brute.tscn")
const HexcallerScene := preload("res://src/enemy/hexcaller.tscn")
const SlingerScene := preload("res://src/enemy/slinger.tscn")
const DT := 1.0 / 60.0

var _failures: Array[String] = []
var _scene: Node2D
var _hero: HeroActor
var _echo: EchoActor
var _enemy_count := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_levels_gate_spells()
	_test_sanctuary_policy()
	_test_guard_policy()
	_test_shield_bash_policy()
	_test_frost_ring_policy()
	_test_meteor_policy()
	_test_no_cast_while_evading()
	_test_stale_and_invalid_targets()
	_test_intent_feedback()
	_test_determinism()

	if _failures.is_empty():
		print("Echo spell policy tests passed (10 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _begin(job_id: StringName, level: int, echo_at := Vector2.ZERO, hero_at := Vector2(-60, 0)) -> void:
	_enemy_count = 0
	_scene = Node2D.new()
	root.add_child(_scene)
	current_scene = _scene
	_hero = HeroActor.new()
	_hero.name = "Hero"
	_hero.set_physics_process(false)
	_scene.add_child(_hero)
	_hero.add_to_group(&"friendly_actors")
	_hero.position = hero_at
	_hero.apply_job_loadout(&"mender")
	_echo = EchoScene.instantiate() as EchoActor
	_echo.set_physics_process(false)
	_scene.add_child(_echo)
	var progression := HeroProgression.new()
	progression.grant_experience(200)
	progression.apply_attribute_choice(2, HeroProgression.ATTRIBUTE_MIGHT)
	progression.apply_job_choice(3, job_id)
	_echo.configure(HeroRecord.capture("echo-spells", "Echo", progression), _hero)
	_echo.grant_shared_experience(HeroProgression.xp_to_reach(level))
	_echo.position = echo_at
	_echo.invulnerability_time_left = 0.0
	_echo.attack_damage = 30.0


func _end() -> void:
	_scene.free()
	current_scene = null


func _enemy(at: Vector2, scene: PackedScene = EnemyScene) -> EnemyActor:
	var enemy := scene.instantiate() as EnemyActor
	enemy.set_physics_process(false)
	enemy.name = "Enemy%d" % _enemy_count
	enemy.stable_spawn_order = _enemy_count
	_enemy_count += 1
	_scene.add_child(enemy)
	enemy.position = at
	enemy.spawn_grace = 0.0
	enemy.max_health = 500.0
	enemy.health = 500.0
	return enemy


func _friend(label: String, job_id: StringName, at: Vector2, health_fraction := 1.0) -> HeroActor:
	var friend := HeroActor.new()
	friend.name = label
	friend.set_physics_process(false)
	_scene.add_child(friend)
	friend.add_to_group(&"friendly_actors")
	friend.apply_job_loadout(job_id)
	friend.position = at
	friend.health = friend.max_health * health_fraction
	return friend


func _choice() -> Dictionary:
	return EchoSpells.choose(_echo, false)


func _casting_hexcaller(at: Vector2) -> EnemyActor:
	var hexcaller := _enemy(at, HexcallerScene)
	hexcaller.state = &"cast"
	hexcaller.state_time_left = 2.0
	hexcaller.circle_center = Vector2(900, 900)
	return hexcaller


func _winding_brute(at: Vector2, time_left := 0.9) -> EnemyActor:
	var brute := _enemy(at, BruteScene)
	brute.state = &"windup"
	brute.state_time_left = time_left
	return brute


func _test_levels_gate_spells() -> void:
	_begin(&"arcanist", 5)
	for index in 3:
		_enemy(Vector2(300 + index * 20, 0))
	_expect(_echo.get_spell_slots() == [&"frost_ring", &"", &"", &""], "a level-5 Arcanist echo knows only Frost Ring")
	_expect(_choice().is_empty(), "so it does not Meteor a cluster it cannot cast on")
	_echo.grant_shared_experience(HeroProgression.xp_to_reach(6) - HeroProgression.xp_to_reach(5))
	_expect(_echo.get_spell_level() == 6 and _echo.get_spell_slots()[1] == &"meteor", "reaching level 6 teaches Meteor from the echo's live level")
	_expect(_choice().get("spell") == &"meteor", "and the policy then uses it")
	_end()
	_begin(&"vanguard", 2)
	_expect(_echo.get_spell_slots() == [&"", &"", &"", &""], "an echo below level 3 casts nothing")
	_end()


func _test_sanctuary_policy() -> void:
	_begin(&"mender", 6)
	_hero.health = 70.0
	var close := _friend("Close", &"vanguard", Vector2(60, 40), 0.7)
	var far := _friend("Far", &"vanguard", Vector2(-300, 0), 0.7)
	_echo.spell_cooldowns[&"mend"] = 3.0
	_expect(_choice().get("spell") == &"sanctuary", "two friendlies below 75% near one spot: Sanctuary")
	var aim: Vector2 = _choice().get("aim")
	_expect(
		aim.distance_to(_hero.global_position) <= 100.0 and aim.distance_to(close.global_position) <= 100.0,
		"placed to cover the two together, not the straggler: %s" % aim
	)
	_expect(aim.distance_to(far.global_position) > 100.0, "the far one is outside the circle")
	close.health = close.max_health * 0.9
	far.health = far.max_health
	_expect(_choice().is_empty(), "one wounded friend (hero at 70%) is not enough on its own")
	_hero.health = 40.0
	_expect(_choice().get("spell") == &"sanctuary", "the hero below 50% with Mend cooling gets Sanctuary")
	_expect((_choice().get("aim") as Vector2).distance_to(_hero.global_position) <= 100.0, "centred to cover the hero")
	_echo.spell_cooldowns.erase(&"mend")
	_expect(_choice().is_empty(), "with Mend ready the hero is Mend's to heal, not Sanctuary's")
	_echo.spell_cooldowns[&"mend"] = 3.0
	_hero.global_position = Vector2(-700, 0)
	_expect(_choice().is_empty(), "a hero beyond the 320 px cast range cannot be covered")
	_hero.global_position = Vector2(-60, 0)
	_echo.spell_cooldowns[&"sanctuary"] = 5.0
	_expect(_choice().is_empty(), "nothing while Sanctuary is cooling")
	_end()


func _test_guard_policy() -> void:
	_begin(&"vanguard", 3)
	var brute := _winding_brute(Vector2(40, 0), 0.4)
	_expect(_choice().get("spell") == &"guard", "a slam about to land on a friendly in reach: Guard")
	brute.state_time_left = 1.5
	_expect(_choice().is_empty(), "a slam still a second and a half away is not yet imminent")
	brute.state_time_left = 0.4
	brute.apply_freeze(2.0)
	_expect(_choice().is_empty(), "a frozen slam cannot land before the thaw, so Guard is saved")
	brute._freeze_left = 0.0
	brute.position = Vector2(500, 0)
	_expect(_choice().is_empty(), "a slam that covers nobody does nothing")
	brute.free()

	var slinger := _enemy(Vector2(-200, 0), SlingerScene)
	slinger.state = &"windup"
	slinger.state_time_left = 0.1
	slinger.aim_direction = Vector2.RIGHT
	slinger.aim_length = 640.0
	slinger.position = Vector2(-200, 0)
	_expect(not slinger.get_threat().is_empty(), "setup: a Slinger dart is on course")
	var aimed_at_hero := _choice()
	_expect(aimed_at_hero.get("spell") == &"guard", "a dart on course for a friendly in reach: Guard")
	slinger.aim_direction = Vector2.UP
	_expect(_choice().is_empty(), "a dart on course for nobody does nothing")
	slinger.free()

	var adjacent := _enemy(Vector2(-110, 0))
	_hero.health = 40.0
	_expect(_choice().get("spell") == &"guard", "the hero below 50% with an enemy on them: Guard")
	_hero.health = 80.0
	_expect(_choice().is_empty(), "a healthy hero with the same enemy on them does not")
	_hero.health = 40.0
	adjacent.position = Vector2(300, 0)
	_expect(_choice().is_empty(), "a hurt hero with nobody adjacent does not")
	adjacent.position = Vector2(-110, 0)
	_hero.global_position = Vector2(-200, 0)
	adjacent.position = Vector2(-250, 0)
	_expect(_choice().is_empty(), "a hurt hero out of Guard's 130 px cannot be covered")
	_end()


func _test_shield_bash_policy() -> void:
	_begin(&"vanguard", 6)
	var caster := _casting_hexcaller(Vector2(60, 0))
	_echo.set_aim_direction(Vector2.RIGHT)
	_expect(_echo.can_attack_with(&"lance"), "setup: the Lance is ready and pointed at it")
	_echo.spell_cooldowns[&"guard"] = 10.0
	_expect(_choice().is_empty(), "the Lance can break this cast itself, so the Bash is saved")
	_echo.attack_cooldowns[&"lance"] = 0.4
	var choice := _choice()
	_expect(choice.get("spell") == &"shield_bash" and choice.get("aim") == caster, "with the Lance cooling, Shield Bash goes on the casting enemy")
	_echo.attack_cooldowns[&"lance"] = 0.0
	_echo.set_aim_direction(Vector2.DOWN)
	_expect(_choice().get("spell") == &"shield_bash", "out of position (pointing away) also counts")
	caster.position = Vector2(200, 0)
	_expect(_choice().is_empty(), "a caster beyond Shield Bash's 90 px is out of reach")
	caster.free()

	var brute := _winding_brute(Vector2(60, 0), 0.7)
	_expect(_choice().is_empty(), "a Brute winding up next to only the armoured echo and a healthy hero is left to Guard")
	_friend("Squishy", &"arcanist", Vector2(100, 20), 1.0)
	_echo.spell_cooldowns.erase(&"guard")
	_echo.spell_cooldowns[&"guard"] = 10.0
	var brute_choice := _choice()
	_expect(brute_choice.get("spell") == &"shield_bash" and brute_choice.get("aim") == brute, "a Brute windup next to a squishy friend is bashed away")
	brute.position = Vector2(300, 0)
	_expect(_choice().is_empty(), "a distant Brute is not bashed")
	_end()


func _test_frost_ring_policy() -> void:
	_begin(&"arcanist", 3)
	_enemy(Vector2(100, 0))
	_expect(_choice().is_empty(), "one ordinary enemy close by is not enough")
	var second := _enemy(Vector2(0, 120))
	_expect(_choice().get("spell") == &"frost_ring", "two enemies within 130 px: Frost Ring")
	second.position = Vector2(0, 200)
	_expect(_choice().is_empty(), "one at 100 px and one at 200 px is not")
	second.free()
	var brute := _enemy(Vector2(120, 0), BruteScene)
	_expect(_choice().get("spell") == &"frost_ring", "one Brute within 130 px is enough")
	brute.position = Vector2(180, 0)
	_expect(_choice().is_empty(), "a Brute at 180 px is not close yet")
	brute.free()
	_echo.set_strategy(&"keep_back")
	_expect(_choice().get("spell") == &"frost_ring", "keep_back buys space from a single enemy")
	_echo.set_strategy(&"follow")
	_expect(_choice().is_empty(), "follow does not")
	var graced := _enemy(Vector2(0, -50))
	graced.spawn_grace = 1.0
	_expect(_choice().is_empty(), "enemies still spawning in do not count")
	_end()


func _test_meteor_policy() -> void:
	_begin(&"arcanist", 6)
	_echo.spell_cooldowns[&"frost_ring"] = 12.0
	_enemy(Vector2(300, 0))
	_enemy(Vector2(340, 40))
	_expect(_choice().is_empty(), "two enemies are not a cluster")
	_enemy(Vector2(320, -40))
	var choice := _choice()
	_expect(choice.get("spell") == &"meteor", "three enemies close together within 480 px: Meteor")
	var aim: Vector2 = choice.get("aim")
	_expect(aim.distance_to(Vector2(320, 0)) < 60.0, "at the cluster, not at a lone enemy: %s" % aim)
	_scene.get_child(_scene.get_child_count() - 1).position = Vector2(300, 400)
	_expect(_choice().is_empty(), "a third enemy outside the 110 px circle breaks the cluster")
	_end()

	_begin(&"arcanist", 6)
	_echo.spell_cooldowns[&"frost_ring"] = 12.0
	var caster := _casting_hexcaller(Vector2(400, 0))
	var choice2 := _choice()
	_expect(choice2.get("spell") == &"meteor" and (choice2.get("aim") as Vector2).is_equal_approx(caster.global_position), "a stationary casting enemy is hit where it stands, with no lead")
	caster.position = Vector2(700, 0)
	_expect(_choice().is_empty(), "a caster beyond 480 px is not")
	_end()


func _test_no_cast_while_evading() -> void:
	_begin(&"vanguard", 3)
	var brute := _winding_brute(Vector2(0, 0), 0.9)
	_expect(EchoSpells.choose(_echo, false).is_empty(), "setup: a slam 0.9 s away is not imminent")
	brute.state_time_left = 0.4
	_expect(not EchoSpells.choose(_echo, false).is_empty(), "the same slam at 0.4 s is")
	_expect(EchoSpells.choose(_echo, true).is_empty(), "but the policy returns nothing while the echo is evading")
	brute.state_time_left = 0.9
	# A real run: standing in the slam past the reaction delay makes the echo sidestep.
	for _step in 20:
		_echo._physics_process(DT)
	_expect(_echo.current_intent == &"evade", "setup: the echo is sidestepping the slam (%s)" % _echo.current_intent)
	brute.state_time_left = 0.4
	for _step in 3:
		_echo._physics_process(DT)
	_expect(
		_echo.get_spell_cooldown_left(&"guard") == 0.0 and _echo.current_intent == &"evade",
		"an imminent slam while it is sidestepping does not stop it to cast Guard"
	)
	_end()


func _test_stale_and_invalid_targets() -> void:
	_begin(&"vanguard", 6)
	var caster := _casting_hexcaller(Vector2(60, 0))
	_echo.attack_cooldowns[&"lance"] = 1.0
	_echo.spell_cooldowns[&"guard"] = 10.0
	var choice := _choice()
	_expect(choice.get("spell") == &"shield_bash", "setup: a Bash is chosen")
	caster.position = Vector2(500, 0)
	_expect(not _echo.cast_spell(&"shield_bash", choice["aim"]), "the target moved out of reach before the cast: invalid")
	_expect(_echo.get_spell_cooldown_left(&"shield_bash") == 0.0, "and nothing was spent")
	caster.free()
	_expect(_choice().is_empty(), "a freed target is never chosen")
	var arcanist_failures := 0
	_end()
	_begin(&"arcanist", 6)
	_expect(not _echo.cast_spell(&"frost_ring") and _echo.spell_cooldowns.is_empty(), "Frost Ring with nobody near spends nothing")
	arcanist_failures += 1
	_end()


func _test_intent_feedback() -> void:
	_begin(&"arcanist", 3)
	_enemy(Vector2(100, 0))
	_enemy(Vector2(0, 100))
	_echo._physics_process(DT)
	_expect(_echo.current_intent == &"cast" and _echo.get_spell_cooldown_left(&"frost_ring") > 11.0, "the echo casts and its intent says so")
	for _i in 5:
		_echo._physics_process(DT)
	_expect(_echo.get_display_intent() == &"cast", "the cast stays visible after the single tick it took")
	_expect(_echo.get_intent_summary().begins_with("Frost Ring"), "and names the spell: %s" % _echo.get_intent_summary())
	_expect(EchoStatusOverlay.INTENT_STYLES.has(&"cast") and EchoActor.INTENT_LABELS.has(&"cast"), "the glyph and label exist")
	_expect(_echo.get_cooldown_summary().contains("Frost Ring 1"), "the cooldown line lists the spell cooling: %s" % _echo.get_cooldown_summary())
	_end()


func _scripted() -> Array:
	_begin(&"vanguard", 6)
	_echo.attack_damage = 30.0
	var log: Array = []
	_casting_hexcaller(Vector2(70, 0))
	_winding_brute(Vector2(-40, 20), 0.5)
	_enemy(Vector2(120, 60))
	_friend("Ally", &"arcanist", Vector2(40, 60), 0.4)
	for step in 120:
		_echo._physics_process(DT)
		log.append([snappedf(_echo.global_position.x, 0.01), snappedf(_echo.global_position.y, 0.01), String(_echo.current_intent), _echo.spell_cooldowns.duplicate()])
	_end()
	return log


func _test_determinism() -> void:
	var first := _scripted()
	var second := _scripted()
	_expect(first == second, "two identical runs choose and cast identically")
