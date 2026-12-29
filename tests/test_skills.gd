extends SceneTree
## The six tree spells and the passives as rules: what each cast does and refuses,
## what ranks change, and that skills survive a save. Echo and sheet behaviour are in
## test_skill_sheets.gd and test_echo_skill_spells.gd.

const EnemyScene := preload("res://src/enemy/enemy.tscn")
const HexcallerScene := preload("res://src/enemy/hexcaller.tscn")
const ShotScene := preload("res://src/enemy/enemy_shot.tscn")
const DT := 1.0 / 60.0

var _failures: Array[String] = []
var _world: Node2D
var _count := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_catalog_matches_spell_files()
	_test_challenge()
	_test_bell_breaker()
	_test_ember_wall()
	_test_chain_spark()
	_test_blessing()
	_test_still_air()
	_test_ranks_change_the_cast()
	_test_brittle()
	_test_mend_spill()
	_test_defence_and_haste_passives()
	_test_hotbar_shows_tree_slots()
	_test_save_round_trip()
	if _failures.is_empty():
		print("Skill rule tests passed (13 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _begin() -> void:
	_world = Node2D.new()
	root.add_child(_world)
	current_scene = _world
	_count = 0


func _end() -> void:
	_world.free()
	current_scene = null


func _build(job: StringName, level: int, skills: Array[StringName] = []) -> HeroProgression:
	var build := HeroProgression.new()
	build.grant_experience(HeroProgression.xp_to_reach(level))
	for choice_level in range(2, level + 1):
		if choice_level == HeroProgression.ADVANCEMENT_LEVEL:
			build.apply_job_choice(choice_level, job)
		else:
			build.apply_attribute_choice(choice_level, &"might")
	for skill_id in skills:
		if not build.learn_skill(skill_id):
			push_error("test build cannot learn %s" % skill_id)
	return build


func _hero(build: HeroProgression, at := Vector2.ZERO, label := "Caster") -> HeroActor:
	var hero := HeroActor.new()
	hero.name = label
	_world.add_child(hero)
	hero.add_to_group(&"friendly_actors")
	hero.apply_progression(build, true)
	hero.global_position = at
	hero.attack_damage = 20.0
	return hero


func _enemy(at: Vector2, health := 500.0, scene: PackedScene = EnemyScene) -> EnemyActor:
	var enemy := scene.instantiate() as EnemyActor
	enemy.set_physics_process(false)
	enemy.name = "Enemy%d" % _count
	enemy.stable_spawn_order = _count
	_count += 1
	_world.add_child(enemy)
	enemy.spawn_grace = 0.0
	enemy.max_health = health
	enemy.health = health
	enemy.global_position = at
	return enemy


func _step(seconds: float) -> void:
	for _i in int(round(seconds / DT)):
		for node in _world.get_children():
			if node.is_queued_for_deletion():
				continue
			if node is HeroActor:
				node.tick_combat(DT)
				for child in node.get_children():
					if child is BlessingBuff:
						child._physics_process(DT)
			elif node is Taunt or node is EmberWallZone or node is StillAirZone:
				node._physics_process(DT)


func _test_catalog_matches_spell_files() -> void:
	for job in HeroProgression.JOB_IDS:
		for id in SkillCatalog.for_job(job):
			if SkillCatalog.is_spell(id):
				var spell := SpellCatalog.get_spell(id)
				_expect(spell != null and spell.id == id, "%s has a spell file under its own ID" % id)
				_expect(id in CourtIcon.SPELLS, "%s has an emblem" % id)
				for rank in range(1, SkillCatalog.get_max_rank(id) + 1):
					for property: String in SkillCatalog.get_rank_values(id, rank):
						_expect(property in spell, "%s rank %d overrides a real property (%s)" % [id, rank, property])
			else:
				_expect(id in CourtIcon.EMBLEMS, "%s has an emblem" % id)


func _test_challenge() -> void:
	_begin()
	var tank := _hero(_build(&"vanguard", 5, [&"guard", &"challenge"]))
	var friend := _hero(_build(&"mender", 4), Vector2(90, 0), "Friend")
	var near := _enemy(Vector2(140, 0))
	var far := _enemy(Vector2(600, 0))
	_expect(tank.get_spell_slots()[2] == &"challenge", "Challenge fills slot three once bought")
	_expect(EnemyTargeting.nearest_friendly(near) == friend, "before the cast the enemy picks the nearer friend")
	_expect(tank.cast_spell(&"challenge"), "Challenge casts with an enemy in reach")
	_expect(EnemyTargeting.nearest_friendly(near) == tank, "an enemy in the circle must target the caster")
	_expect(EnemyTargeting.weakest_friendly(near, 900.0) == tank, "weakest-target picks obey it too")
	_expect(EnemyTargeting.nearest_friendly(far) == friend, "an enemy outside the circle is not made to")
	_expect(not tank.can_cast_spell(&"challenge") and tank.get_spell_cooldown_left(&"challenge") > 0.0, "the cast starts its cooldown")
	_step(SpellCatalog.get_spell(&"challenge").duration + 0.5)
	_expect(tank.get_spell_definition(&"challenge").duration == 3.0, "rank one lasts 3 s")
	_expect(EnemyTargeting.nearest_friendly(near) == friend, "the taunt ends with its duration")
	tank.spell_cooldowns.clear()
	near.global_position = Vector2(900, 0)
	far.global_position = Vector2(900, 100)
	var before := tank.get_spell_cooldown_left(&"challenge")
	_expect(not tank.cast_spell(&"challenge") and tank.get_spell_cooldown_left(&"challenge") == before, "no enemy in the circle: nothing cast, nothing spent")
	near.global_position = Vector2(100, 0)
	tank.cast_spell(&"challenge")
	_expect(Taunt.holder(near) == tank, "the cast holds the enemy in a taunt")
	var gone := _enemy(Vector2(120, 0))
	tank.spell_cooldowns.clear()
	tank.cast_spell(&"challenge")
	gone.free()
	var taunt := near.get_meta(Taunt.META) as Taunt
	_expect(taunt.get_enemies().size() >= 1, "a freed enemy leaves the taunt list without an error")
	tank.take_damage(1000.0)
	_expect(EnemyTargeting.nearest_friendly(near) == friend, "a fallen caster releases the enemies")
	_end()


func _test_bell_breaker() -> void:
	_begin()
	var tank := _hero(_build(&"vanguard", 7, [&"shield_bash", &"bell_breaker"]))
	var a := _enemy(Vector2(80, 0))
	var b := _enemy(Vector2(0, 100))
	var out := _enemy(Vector2(400, 0))
	var caster := _enemy(Vector2(-90, 0), 500.0, HexcallerScene)
	caster.state = &"cast"
	caster.state_time_left = 2.0
	_expect(tank.get_spell_slots()[3] == &"bell_breaker", "Bell Breaker fills slot four")
	_expect(tank.cast_spell(&"bell_breaker"), "Bell Breaker casts")
	var damage := 20.0 * SpellCatalog.get_spell(&"bell_breaker").damage_multiplier
	_expect(is_equal_approx(a.health, 500.0 - damage) and is_equal_approx(b.health, 500.0 - damage), "every enemy in reach takes its damage")
	_expect(is_equal_approx(out.health, 500.0), "one outside takes none")
	_expect(a.global_position.x > 80.0 and b.global_position.y > 100.0, "they are pushed away from the caster")
	_expect(caster.state == &"cast", "it does not break a cast")
	_end()


func _test_ember_wall() -> void:
	_begin()
	var mage := _hero(_build(&"arcanist", 6, [&"frost_ring", &"ember_wall"]))
	var friend := _hero(_build(&"mender", 4), Vector2(250, 0), "Friend")
	var inside := _enemy(Vector2(250, 20))
	var outside := _enemy(Vector2(250, 300))
	_expect(mage.cast_spell(&"ember_wall", Vector2(250, 0)), "Ember Wall casts on the ground")
	var spell := mage.get_spell_definition(&"ember_wall")
	_step(spell.duration + 0.2)
	var burn := 20.0 * spell.damage_multiplier
	var ticks := int(spell.duration / spell.tick_interval)
	_expect(is_equal_approx(inside.health, 500.0 - burn * ticks), "an enemy inside burns every tick for the whole duration: %s" % inside.health)
	_expect(is_equal_approx(outside.health, 500.0), "one outside does not")
	_expect(is_equal_approx(friend.health, friend.max_health), "a friend inside is never hurt")
	_expect(_world.get_children().all(func(node: Node) -> bool: return not node is EmberWallZone or node.is_queued_for_deletion()), "the area ends")
	_end()


func _test_chain_spark() -> void:
	_begin()
	var mage := _hero(_build(&"arcanist", 7, [&"meteor", &"chain_spark"]))
	var first := _enemy(Vector2(200, 0))
	var second := _enemy(Vector2(200, 120))
	var third := _enemy(Vector2(200, 240))
	var far := _enemy(Vector2(200, 700))
	var spell := mage.get_spell_definition(&"chain_spark")
	var chain := SpellCasting.chain_targets(mage, spell, first)
	_expect(chain == [first, second, third], "it leaps to the nearest unhit enemy each time, and not beyond its reach")
	_expect(mage.cast_spell(&"chain_spark", first), "it casts on an enemy")
	var hit := 20.0 * spell.damage_multiplier
	var lost := [500.0 - first.health, 500.0 - second.health, 500.0 - third.health]
	_expect(is_equal_approx(lost[0], hit) and is_equal_approx(lost[1], hit * 0.75) and is_equal_approx(lost[2], hit * 0.5625), "each leap is weaker: %s" % [lost])
	_expect(is_equal_approx(far.health, 500.0), "an enemy out of reach is left alone")
	_end()


func _test_blessing() -> void:
	_begin()
	var healer := _hero(_build(&"mender", 5, [&"mend", &"blessing"]))
	var friend := _hero(_build(&"vanguard", 4), Vector2(100, 0), "Friend")
	friend.health = 40.0
	friend.attack_damage = 30.0
	_expect(healer.get_spell(2).id == &"blessing", "Blessing is the Mender's third spell")
	_expect(healer.cast_spell(&"blessing", friend), "Blessing casts on a friend")
	_expect(is_equal_approx(friend.attack_damage, 30.0 * 1.2), "the friend hits harder by the amount")
	_expect(is_equal_approx(friend.health, 40.0), "and is not healed")
	_step(10.5)
	_expect(is_equal_approx(friend.attack_damage, 30.0), "the bonus ends")
	var player := preload("res://src/echo/echo.tscn").instantiate() as EchoActor
	player.set_physics_process(false)
	_world.add_child(player)
	var base_speed: float = player.get_move_speed_scale()
	var weaker := SpellCatalog.get_spell(&"blessing")
	BlessingBuff.apply(player, weaker)
	_expect(is_equal_approx(player.get_move_speed_scale(), base_speed * 1.1), "it adds move speed too")
	BlessingBuff.apply(player, weaker)
	_expect(is_equal_approx(player.get_move_speed_scale(), base_speed * 1.1), "blessing again does not stack the speed")
	var lesser := weaker.duplicate() as SpellDefinition
	lesser.amount = 0.05
	BlessingBuff.apply(player, lesser)
	_expect(is_equal_approx(BlessingBuff.multiplier(player), 1.2), "a weaker blessing is ignored")
	player.get_node(NodePath(BlessingBuff.NODE_NAME)).free()
	_expect(is_equal_approx(player.get_move_speed_scale(), base_speed), "the speed returns when the blessing goes")
	_end()


func _test_still_air() -> void:
	_begin()
	var healer := _hero(_build(&"mender", 7, [&"sanctuary", &"still_air"]))
	_expect(healer.cast_spell(&"still_air", Vector2(200, 0)), "Still Air casts on the ground")
	var zone: StillAirZone
	for node in _world.get_children():
		if node is StillAirZone:
			zone = node
	var entering := ShotScene.instantiate() as EnemyShot
	entering.set_physics_process(false)
	_world.add_child(entering)
	entering.global_position = Vector2(400, 0)
	var native := ShotScene.instantiate() as EnemyShot
	native.set_physics_process(false)
	_world.add_child(native)
	native.global_position = Vector2(200, 0)
	zone._physics_process(DT)
	entering.global_position = Vector2(300, 0)
	native.global_position = Vector2(240, 0)
	zone._physics_process(DT)
	_expect(entering.is_queued_for_deletion(), "a shot that enters the circle is stopped")
	_expect(not native.is_queued_for_deletion(), "a shot made inside it flies on")
	_expect(zone.stopped == 1, "one stop is counted")
	_end()


func _test_ranks_change_the_cast() -> void:
	_begin()
	var low := _hero(_build(&"vanguard", 5, [&"guard", &"challenge"]), Vector2.ZERO, "Low")
	var high := _hero(_build(&"vanguard", 8, [&"guard", &"challenge", &"challenge", &"challenge"]), Vector2.ZERO, "High")
	_expect(low.get_spell_definition(&"challenge").radius == 200.0 and high.get_spell_definition(&"challenge").radius == 240.0, "rank sets the radius")
	_expect(high.get_spell_definition(&"challenge").cooldown == 10.0 and low.get_spell_definition(&"challenge").cooldown == 12.0, "and the cooldown")
	_expect(SpellCatalog.get_spell(&"challenge").radius == 200.0, "the shared file is untouched")
	_end()


func _test_brittle() -> void:
	_begin()
	var plain := _hero(_build(&"arcanist", 6, [&"frost_ring"]), Vector2.ZERO, "Plain")
	var brittle := _hero(_build(&"arcanist", 6, [&"brittle", &"brittle"]), Vector2(0, 500), "Brittle")
	var cold := _enemy(Vector2(400, 0))
	var warm := _enemy(Vector2(400, 100))
	cold.apply_freeze(5.0)
	for hero in [plain, brittle]:
		var target := cold
		var normal := _enemy(Vector2(400, 200))
		var direct := SkillEffects.damage_against(hero, target, 100.0)
		var plain_amount := SkillEffects.damage_against(hero, normal, 100.0)
		_expect(is_equal_approx(plain_amount, 100.0), "an unfrozen enemy takes the normal amount")
		_expect(is_equal_approx(direct, 100.0 * (1.24 if hero == brittle else 1.0)), "a frozen one takes the frozen bonus only with Brittle: %s" % direct)
	# Through the real hits: a swing at a frozen and a warm enemy.
	brittle.global_position = Vector2(340, 0)
	brittle.set_aim_direction(Vector2.RIGHT)
	var knight := _hero(_build(&"vanguard", 6), Vector2(0, -400), "Knight")
	var arc := _hero(_build(&"arcanist", 6, [&"brittle", &"brittle"]), Vector2(0, 700), "Arc")
	var bolt_scene := preload("res://src/combat/bolt.tscn")
	for target: EnemyActor in [warm, cold]:
		var bolt := bolt_scene.instantiate()
		_world.add_child(bolt)
		bolt.launch(target.global_position, Vector2.RIGHT, 100.0, 0.0, 10.0, Color.WHITE, false, 0.0, 0.6, &"wand", arc)
		bolt._on_body_entered(target)
	_expect(is_equal_approx(500.0 - cold.health, (500.0 - warm.health) * 1.24), "a bolt does more to the frozen one: %s vs %s" % [cold.health, warm.health])
	var frozen_target := _enemy(Vector2(-300, -400))
	var warm_target := _enemy(Vector2(-300, -440))
	frozen_target.apply_freeze(5.0)
	knight.global_position = Vector2(-340, -420)
	knight.set_aim_direction(Vector2.RIGHT)
	knight.attack_with(knight.weapon_loadout[0])
	_expect(is_equal_approx(500.0 - frozen_target.health, 500.0 - warm_target.health) and frozen_target.health < 500.0, "without Brittle a frozen enemy takes the normal amount")
	_end()


func _test_mend_spill() -> void:
	_begin()
	var healer := _hero(_build(&"mender", 6, [&"warm_light", &"warm_light"]))
	var patient := _hero(_build(&"vanguard", 4), Vector2(100, 0), "Patient")
	var other := _hero(_build(&"vanguard", 4), Vector2(0, 100), "Other")
	var third := _hero(_build(&"vanguard", 4), Vector2(-100, 0), "Third")
	patient.health = 20.0
	other.health = 50.0
	third.health = 80.0
	var amount := healer.get_spell_definition(&"mend").amount
	_expect(healer.cast_spell(&"mend", patient), "Mend casts")
	_expect(is_equal_approx(patient.health, 20.0 + amount), "the patient gets the full heal")
	_expect(is_equal_approx(other.health, 50.0 + amount * 0.35), "the next most wounded friend gets the share")
	_expect(is_equal_approx(third.health, 80.0), "nobody else does")
	_expect(is_equal_approx(healer.total_healing_done, amount + amount * 0.35), "healing done counts both")
	_end()
	_begin()
	var bare := _hero(_build(&"mender", 6))
	var hurt := _hero(_build(&"vanguard", 4), Vector2(100, 0), "Hurt")
	var spare := _hero(_build(&"vanguard", 4), Vector2(0, 100), "Spare")
	hurt.health = 20.0
	spare.health = 50.0
	bare.cast_spell(&"mend", hurt)
	_expect(is_equal_approx(spare.health, 50.0), "without Warm Light nothing spills")
	_end()


func _test_defence_and_haste_passives() -> void:
	_begin()
	var plain := _hero(_build(&"vanguard", 6), Vector2.ZERO, "Plain")
	var skilled := _hero(_build(&"vanguard", 6, [&"iron_hide", &"iron_hide", &"battle_rhythm"]), Vector2.ZERO, "Skilled")
	plain.health = 100.0
	skilled.health = 100.0
	plain.take_damage(50.0)
	skilled.take_damage(50.0)
	_expect(plain.health - skilled.health < 0.0 and is_equal_approx(100.0 - skilled.health, 50.0 * (1.0 - 0.28)), "Iron Hide takes more off every hit: %s" % skilled.health)
	var sword := WeaponCatalog.get_weapon(skilled.weapon_loadout[0])
	_expect(is_equal_approx(skilled.get_attack_cooldown(sword), sword.cooldown * 0.94), "Battle Rhythm shortens attack cooldowns")
	var quick := _hero(_build(&"arcanist", 6, [&"brittle", &"quick_study", &"quick_study"]), Vector2.ZERO, "Quick")
	_expect(is_equal_approx(quick.get_spell_definition(&"frost_ring").cooldown, 12.0 * 0.9), "Quick Study shortens spell cooldowns")
	var prayers := _hero(_build(&"mender", 6, [&"warm_light", &"swift_prayers"]), Vector2.ZERO, "Prayers")
	_expect(is_equal_approx(prayers.get_spell_definition(&"mend").cooldown, 6.0 * 0.95), "so do Swift Prayers")
	_end()


func _test_hotbar_shows_tree_slots() -> void:
	_begin()
	var tank := _hero(_build(&"vanguard", 5, [&"guard", &"challenge"]))
	var entries := tank.get_hotbar_entries()
	_expect(entries[2].state == &"ready" and entries[2].id == &"challenge" and entries[2].icon == &"challenge", "a learned tree spell shows on the hotbar")
	_expect(entries[3].state == &"tree" and entries[3].name == "Skill tree", "an unlearned slot says Skill tree, not a level")
	tank.spell_cooldowns[&"challenge"] = 4.0
	_expect(tank.get_hotbar_entries()[2].state == &"cooling", "and cools down like any spell")
	var novice := _hero(HeroProgression.new(), Vector2.ZERO, "Novice")
	_expect(novice.get_hotbar_entries().all(func(e: Dictionary) -> bool: return e.state == &"empty"), "a Novice has no tree slots")
	_end()


func _test_save_round_trip() -> void:
	var build := _build(&"arcanist", 8, [&"frost_ring", &"ember_wall", &"brittle"])
	var record := HeroRecord.capture("hero-1", "Hero 1", build)
	var restored := HeroRecord.from_dict(JSON.parse_string(JSON.stringify(record.to_dict())))
	_expect(restored != null and restored.replay_progression().get_skills() == build.get_skills(), "a skilled hero survives a save in order")
	_expect(restored.replay_progression().get_skill_points() == build.get_skill_points(), "with its unspent points")
	var document := SaveDocument.new()
	document.roster = Roster.new(1, RosterCapacity.BASE_MEMORIAL_SLOTS)
	document.roster.party.append(record)
	document.next_hero_number = 2
	var again := SaveDocument.from_dict(JSON.parse_string(JSON.stringify(document.to_dict())))
	_expect(again != null and again.roster.party[0].replay_progression().get_skills() == build.get_skills(), "and so does a whole save")
