extends SceneTree


const Builds := preload("res://tests/support/builds.gd")
const HeroProgressionScript := preload("res://src/domain/hero_progression.gd")
const EnemyScene := preload("res://src/enemy/enemy.tscn")
const PlayerScript := preload("res://src/player/player.gd")
const EnemySpawnerScript := preload("res://src/enemy/enemy_spawner.gd")

var _failures: Array[String] = []


func _init() -> void:
	_test_below_threshold()
	_test_xp_curve()
	_test_experience_rules()
	_test_crossing_threshold()
	_test_multi_level_grant()
	_test_attribute_stats_and_duplicate_rejection()
	_test_advancement_job_choice()
	_test_replay()
	_test_dictionary_and_json_round_trip()
	_test_invalid_documents()
	_test_enemy_rewards_once()
	_test_vitality_preserves_missing_health()
	_test_job_loadouts_and_selection()
	_test_weapon_properties()
	_test_deterministic_and_renewable_spawner()

	if _failures.is_empty():
		print("Progression, loadout, and spawner tests passed (15 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
	return


func _test_xp_curve() -> void:
	var early := [40, 45, 60, 65, 190, 250, 400]
	for index in early.size():
		_expect(HeroProgressionScript.xp_to_next(1 + index) == early[index], "level %d costs %d to leave" % [1 + index, early[index]])
	var totals := [40, 85, 145, 210, 400, 650, 1050, 1550]
	for index in totals.size():
		_expect(HeroProgressionScript.xp_to_reach(2 + index) == totals[index], "level %d is reached at %d XP" % [2 + index, totals[index]])
	var costs := [500, 725, 1000]
	for index in costs.size():
		_expect(HeroProgressionScript.xp_to_next(8 + index) == costs[index], "level %d costs %d to leave" % [8 + index, costs[index]])
	var previous := 0
	for from_level in range(1, 60):
		var cost: int = HeroProgressionScript.xp_to_next(from_level)
		_expect(cost >= previous, "the cost never falls (level %d)" % from_level)
		previous = cost
		var threshold: int = HeroProgressionScript.xp_to_reach(from_level + 1)
		_expect(HeroProgressionScript.level_for_experience(threshold - 1) == from_level, "one XP short of %d is still level %d" % [from_level + 1, from_level])
		_expect(HeroProgressionScript.level_for_experience(threshold) == from_level + 1, "the threshold itself reaches level %d" % [from_level + 1])
	var progression = HeroProgressionScript.new()
	progression.grant_experience(HeroProgressionScript.xp_to_reach(6) + 60)
	_expect(progression.level == 6 and progression.get_experience_into_level() == 60, "XP into a level is measured from its own threshold")
	_expect(progression.get_experience_to_next_level() == 250, "the bar's size is the cost of the current level")
	var chosen = HeroProgressionScript.new()
	chosen.grant_experience(HeroProgressionScript.xp_to_reach(7))
	for choice_level in range(2, 5):
		chosen.apply_attribute_choice(choice_level, &"might")
	var trimmed = chosen.chosen_only()
	_expect(
		trimmed.level == 4 and trimmed.experience == HeroProgressionScript.xp_to_reach(4),
		"chosen_only keeps exactly the levels that were chosen"
	)
	var record = HeroProgressionScript.new()
	record.grant_experience(HeroProgressionScript.xp_to_reach(9))
	Builds.choose_all(record, &"mender", [&"vitality"])
	var replayed = HeroProgressionScript.from_dict(JSON.parse_string(JSON.stringify(record.to_dict())))
	_expect(replayed != null and replayed.level == 9 and replayed.get_choices() == record.get_choices(), "a level-9 record survives a JSON round trip")
	_expect(
		HeroProgressionScript.from_dict({"level": 8, "experience": 700, "choices": [], "skills": []}) == null,
		"a stored level that disagrees with the curve is rejected"
	)


func _test_experience_rules() -> void:
	var rules := ExperienceRules
	_expect(rules.fade(1) == 1.0 and rules.fade(rules.FADE_START) == 1.0, "no fade up to level %d" % rules.FADE_START)
	_expect(is_equal_approx(rules.fade(14), 0.5), "halfway between the fade's ends is half")
	_expect(rules.fade(rules.FADE_END) == 0.0 and rules.fade(99) == 0.0, "no kill XP from level %d on" % rules.FADE_END)
	var last := 1.0
	for level in range(1, 30):
		_expect(rules.fade(level) <= last, "the fade never rises (level %d)" % level)
		last = rules.fade(level)
	_expect(rules.reward_for(50, 3, false) == 50, "the hero earns the whole reward before the fade")
	_expect(rules.reward_for(50, 3, true) == 25, "an echo earns ECHO_XP_RATE of it")
	_expect(rules.reward_for(10, 3, true) == 5, "even a Skitter's 10 XP halves exactly")
	_expect(rules.reward_for(50, 14, false) == 25, "a level-14 hero earns half")
	_expect(rules.reward_for(10, 19, false) == 1, "a small reward that still counts is never rounded away")
	_expect(rules.reward_for(50, 20, false) == 0 and rules.reward_for(50, 20, true) == 0, "level 20 earns nothing from kills")
	_expect(rules.reward_for(0, 3, false) == 0 and rules.reward_for(-5, 3, true) == 0, "no reward gives no XP")


func _test_below_threshold() -> void:
	var progression = HeroProgressionScript.new()
	_expect(progression.level == 1, "new hero starts at level 1")
	_expect(progression.experience == 0, "new hero starts at 0 XP")
	_expect(progression.grant_experience(39) == 0, "39 XP gains no levels")
	_expect(not progression.has_pending_choice(), "below threshold has no choice")


func _test_crossing_threshold() -> void:
	var progression = HeroProgressionScript.new()
	progression.grant_experience(20)
	_expect(progression.grant_experience(20) == 1, "crossing 40 XP gains one level")
	_expect(progression.level == 2, "40 XP reaches level 2")
	_expect(progression.get_pending_choice_levels() == [2], "level 2 choice is pending")


func _test_multi_level_grant() -> void:
	var progression = HeroProgressionScript.new()
	_expect(progression.grant_experience(100) == 2, "one grant can gain multiple levels")
	_expect(progression.level == 3, "100 XP reaches level 3")
	_expect(progression.get_pending_choice_levels() == [2, 3], "pending choices stay ordered")


func _test_attribute_stats_and_duplicate_rejection() -> void:
	var progression = HeroProgressionScript.new()
	progression.grant_experience(HeroProgressionScript.xp_to_reach(Builds.JOB_LEVEL + 1))
	_expect(progression.apply_attribute_choice(2, HeroProgressionScript.ATTRIBUTE_MIGHT), "Might applies at level 2")
	_expect(not progression.apply_attribute_choice(2, HeroProgressionScript.ATTRIBUTE_VITALITY), "resolved level cannot be chosen twice")
	for choice_level in range(3, Builds.JOB_LEVEL):
		progression.apply_attribute_choice(choice_level, HeroProgressionScript.ATTRIBUTE_QUICKNESS)
	_expect(not progression.apply_attribute_choice(Builds.JOB_LEVEL, HeroProgressionScript.ATTRIBUTE_VITALITY), "the job level rejects an attribute choice")
	_expect(progression.apply_job_choice(Builds.JOB_LEVEL, HeroProgressionScript.JOB_VANGUARD), "Vanguard applies at the job level")
	_expect(progression.apply_attribute_choice(Builds.JOB_LEVEL + 1, HeroProgressionScript.ATTRIBUTE_VITALITY), "attribute choices resume after it")
	_expect(progression.get_stats().might_power == 29.0, "Might adds 4 weapon damage")
	_expect(progression.get_max_health() == 120, "Vitality adds 20 max health")


func _test_advancement_job_choice() -> void:
	var progression = HeroProgressionScript.new()
	progression.grant_experience(HeroProgressionScript.xp_to_reach(Builds.JOB_LEVEL))
	_expect(progression.get_pending_choice_levels() == [2, 3, 4, 5], "210 total XP reaches the job choice")
	_expect(not progression.apply_job_choice(2, HeroProgressionScript.JOB_ARCANIST), "level 2 rejects a job choice")
	for choice_level in range(2, Builds.JOB_LEVEL):
		progression.apply_attribute_choice(choice_level, HeroProgressionScript.ATTRIBUTE_MIGHT)
	_expect(progression.apply_job_choice(Builds.JOB_LEVEL, HeroProgressionScript.JOB_ARCANIST), "level 5 accepts Arcanist")
	_expect(progression.get_job_id() == HeroProgressionScript.JOB_ARCANIST, "chosen job becomes current job")
	_expect(not progression.has_pending_choice(), "there is exactly one choice per gained level")


func _test_replay() -> void:
	var progression = Builds.at_level(Builds.JOB_LEVEL + 1, HeroProgressionScript.JOB_VANGUARD, [&"vitality", &"might", &"quickness", &"intellect"])
	var replayed = HeroProgressionScript.from_dict(progression.to_dict())
	_expect(replayed != null, "valid history replays")
	_expect(replayed.get_choices() == progression.get_choices(), "replay preserves choice order")
	_expect(replayed.get_stats().might_power == 29.0 and replayed.get_max_health() == 120, "replay derives identical stats")
	_expect(replayed.get_job_id() == HeroProgressionScript.JOB_VANGUARD, "replay restores job state")


func _test_dictionary_and_json_round_trip() -> void:
	var progression = HeroProgressionScript.new()
	progression.grant_experience(150)
	progression.apply_attribute_choice(2, HeroProgressionScript.ATTRIBUTE_MIGHT)
	var dictionary_copy = HeroProgressionScript.from_dict(progression.to_dict())
	_expect(dictionary_copy != null and dictionary_copy.to_dict() == progression.to_dict(), "dictionary round-trip is lossless")
	var parsed: Variant = JSON.parse_string(JSON.stringify(progression.to_dict()))
	var json_copy = HeroProgressionScript.from_dict(parsed)
	_expect(json_copy != null and json_copy.to_dict() == progression.to_dict(), "JSON round-trip is lossless")


func _test_invalid_documents() -> void:
	_expect(HeroProgressionScript.from_dict({}) == null, "malformed root is rejected")
	_expect(HeroProgressionScript.from_dict(_history(2, [_might(2)])) != null, "setup: a sound history loads")
	_expect(HeroProgressionScript.from_dict(_history(2, [{"level": 2, "attribute_id": "agility"}])) == null, "unknown attribute ID is rejected")
	_expect(HeroProgressionScript.from_dict(_history(3, [_might(2), _might(2)])) == null, "duplicate choice level is rejected")
	_expect(HeroProgressionScript.from_dict(_history(5, [_might(2), _might(3), _might(4), _might(5)])) == null, "attribute entry at job level is rejected")
	_expect(HeroProgressionScript.from_dict(_history(5, [_might(2), _might(3), _might(4), {"level": 5, "job_id": "vanguard", "attribute_id": "might"}])) == null, "mixed job and attribute entry is rejected")
	_expect(HeroProgressionScript.from_dict(_history(3, [_might(2), {"level": 3, "job_id": "vanguard"}])) == null, "job entry at attribute level is rejected")
	var inconsistent := _history(4, [])
	inconsistent["experience"] = 40
	_expect(HeroProgressionScript.from_dict(inconsistent) == null, "inconsistent level is rejected")


func _history(level: int, choices: Array) -> Dictionary:
	return {"level": level, "experience": HeroProgressionScript.xp_to_reach(level), "choices": choices, "skills": []}


func _might(level: int) -> Dictionary:
	return {"level": level, "attribute_id": "might"}


func _test_enemy_rewards_once() -> void:
	var enemy = EnemyScene.instantiate()
	var rewards: Array[int] = []
	enemy.defeated.connect(func(reward: int) -> void: rewards.append(reward))
	root.add_child(enemy)
	enemy.take_damage(enemy.max_health)
	enemy.take_damage(enemy.max_health)
	_expect(rewards == [50], "enemy defeat emits its XP reward exactly once")


func _test_vitality_preserves_missing_health() -> void:
	var player = PlayerScript.new()
	player.health = 50.0
	player.max_health = 100.0
	player.apply_stats(HeroStats.from_points(0, 1))
	_expect(player.health == 70.0, "Vitality adds health without fully healing")
	_expect(player.max_health == 120.0, "Vitality raises maximum health")
	player.free()


func _test_job_loadouts_and_selection() -> void:
	var player = PlayerScript.new()
	_expect(player.get_weapon_loadout() == [&"knife"], "Novice starts with Knife only")
	_expect(not player.attack_slot(1), "Novice has no right-click attack")
	_expect(player.apply_job_loadout(HeroProgressionScript.JOB_VANGUARD), "Vanguard loadout applies")
	_expect(player.get_weapon_loadout() == [&"sword", &"lance"], "Vanguard has Sword and Lance")
	_expect(player.get_selected_weapon_id() == &"sword", "job change holds the first loadout weapon")
	_expect(player.apply_job_loadout(HeroProgressionScript.JOB_ARCANIST), "Arcanist loadout applies")
	_expect(player.get_weapon_loadout() == [&"wand", &"staff"], "Arcanist has Wand and Staff")
	_expect(player.apply_job_loadout(HeroProgressionScript.JOB_MENDER), "Mender loadout applies")
	_expect(
		player.get_weapon_loadout() == [&"mace", &"sling"]
		and player.get_selected_weapon_id() == &"mace"
		and player.get_spell_slots() == [&"", &"", &"", &""],
		"Mender has Mace and Sling and no spell before the job level"
	)
	player.free()


func _test_weapon_properties() -> void:
	var knife := WeaponCatalog.get_weapon(&"knife")
	var sword := WeaponCatalog.get_weapon(&"sword")
	var lance := WeaponCatalog.get_weapon(&"lance")
	var wand := WeaponCatalog.get_weapon(&"wand")
	var staff := WeaponCatalog.get_weapon(&"staff")
	var mace := WeaponCatalog.get_weapon(&"mace")
	var sling := WeaponCatalog.get_weapon(&"sling")
	for job_id: StringName in WeaponCatalog.LOADOUTS:
		for weapon_id: StringName in WeaponCatalog.get_loadout(job_id):
			_expect(WeaponCatalog.get_weapon(weapon_id) != null, "%s loadout weapon resolves" % job_id)
	_expect(knife.attack_range < sword.attack_range and knife.cooldown < sword.cooldown, "Knife is shorter and quicker than Sword")
	_expect(lance.attack_range > sword.attack_range and lance.arc_degrees < sword.arc_degrees, "Lance is longer and narrower than Sword")
	_expect(wand.attack_range < staff.attack_range and wand.cooldown < staff.cooldown, "Wand is shorter and quicker than Staff")
	_expect(mace.cooldown == 0.5 and sling.cooldown == 0.5, "Mace and Sling use their defined cooldowns")
	_expect(
		knife.attack_kind == WeaponDefinition.AttackKind.MELEE
		and sword.attack_kind == WeaponDefinition.AttackKind.MELEE
		and lance.attack_kind == WeaponDefinition.AttackKind.MELEE
		and mace.attack_kind == WeaponDefinition.AttackKind.MELEE,
		"Knife, Sword, Lance, and Mace use melee attacks"
	)
	_expect(
		wand.attack_kind == WeaponDefinition.AttackKind.PROJECTILE
		and staff.attack_kind == WeaponDefinition.AttackKind.PROJECTILE
		and sling.attack_kind == WeaponDefinition.AttackKind.PROJECTILE,
		"Wand, Staff, and Sling use projectile attacks"
	)


func _test_deterministic_and_renewable_spawner() -> void:
	var player := Node2D.new()
	player.name = "Player"
	root.add_child(player)
	var first = EnemySpawnerScript.new()
	first.target_population = 3
	first.simulation_seed = 77
	root.add_child(first)
	# This suite exits from SceneTree._init(), before children receive _ready().
	first._ready()
	var first_positions := _enemy_positions(first)
	for spawn_position in first_positions:
		_expect(
			spawn_position.distance_to(player.position) >= first.minimum_player_distance,
			"spawns respect minimum player distance"
		)

	var second = EnemySpawnerScript.new()
	second.target_population = 3
	second.simulation_seed = 77
	root.add_child(second)
	second._ready()
	_expect(_enemy_positions(second) == first_positions, "equal spawner seeds produce equal positions")

	first.respawn_delay = 0.5
	var defeated_enemy: Node = first.get_child(0)
	defeated_enemy.take_damage(defeated_enemy.max_health)
	_expect(first.get_pending_respawn_count() == 1, "defeat schedules one replacement")
	first._process(0.49)
	_expect(_living_enemy_count(first) == 2, "replacement waits for its delay")
	first._process(0.02)
	_expect(_living_enemy_count(first) == 3, "spawner restores its target population")
	first.free()
	second.free()
	player.free()


func _enemy_positions(spawner: Node) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	for child in spawner.get_children():
		positions.append(child.position)
	return positions


func _living_enemy_count(spawner: Node) -> int:
	var count := 0
	for child in spawner.get_children():
		if not child.is_queued_for_deletion():
			count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
