extends SceneTree
## Armour and sets in play: every stat for the hero and for echoes, health bonuses
## with Vitality and undo, the record that carries a set, the Trial needs a set
## covers, the words for each piece, and the save that keeps them.


const MainScene := preload("res://src/main/main.tscn")
const EchoScene := preload("res://src/echo/echo.tscn")
const EnemyScene := preload("res://src/enemy/enemy.tscn")

var _failures: Array[String] = []
var _checks := 0


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_words()
	_test_health_bonus()
	_test_undo_with_bonus()
	_test_hero_stats()
	_test_attack_range()
	_test_echo_wears_its_record()
	_test_echo_stats()
	_test_record_capture_and_replay()
	_test_run_wears_document_and_capture()
	_test_coverage_follows_the_worn_set()
	_test_save_keeps_equipment()

	if _failures.is_empty():
		print("Equipment tests passed (11 cases, %d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _wearing(items: Array) -> HeroEquipment:
	var worn := HeroEquipment.new()
	for item_id: StringName in items:
		if EquipmentCatalog.WEAPON_SETS.has(item_id):
			worn.set_weapon_set(item_id)
		else:
			worn.set_armour(EquipmentCatalog.ARMOUR[item_id]["slot"], item_id)
	return worn


func _build(job: StringName, level: int, attribute := &"might") -> HeroProgression:
	var build := HeroProgression.new()
	build.grant_experience(HeroProgression.xp_to_reach(level))
	for choice_level in range(2, level + 1):
		if choice_level == HeroProgression.ADVANCEMENT_LEVEL:
			build.apply_job_choice(choice_level, job)
		else:
			build.apply_attribute_choice(choice_level, attribute)
	return build


func _hero(items: Array, job := &"novice", level := 1) -> HeroActor:
	var hero := HeroActor.new()
	hero.set_physics_process(false)
	root.add_child(hero)
	hero.equipment = _wearing(items)
	hero.apply_progression(_build(job, level), true)
	return hero


func _test_words() -> void:
	_expect(EquipmentInfo.summary(&"swift_boots") == "+10% move speed · -10 HP", "boots read '+10%% move speed · -10 HP': %s" % EquipmentInfo.summary(&"swift_boots"))
	_expect(EquipmentInfo.summary(&"plate_coat") == "-14% damage taken · -7% move speed", "plate: %s" % EquipmentInfo.summary(&"plate_coat"))
	_expect(EquipmentInfo.summary(&"iron_helm") == "+15 HP · -8% cast range", "helm: %s" % EquipmentInfo.summary(&"iron_helm"))
	_expect(EquipmentInfo.summary(&"tumbler_boots") == "+30% dodge distance · +10% dodge cooldown", "tumbler: %s" % EquipmentInfo.summary(&"tumbler_boots"))
	_expect(EquipmentInfo.summary(&"sword_shield") == "Sword · Shield", "a set reads as its two weapons")
	for item_id in EquipmentCatalog.all_ids():
		_expect(not EquipmentInfo.summary(item_id).is_empty(), "%s has a summary" % item_id)
	for set_id: StringName in EquipmentCatalog.WEAPON_SETS:
		for weapon_id: StringName in EquipmentCatalog.WEAPON_SETS[set_id]["weapons"]:
			_expect(not EquipmentInfo.weapon_text(WeaponCatalog.get_weapon(weapon_id)).is_empty(), "%s has a description" % weapon_id)
	_expect(EquipmentInfo.has_dodge_stat(&"tumbler_boots") and not EquipmentInfo.has_dodge_stat(&"swift_boots"), "dodge pieces are named so the Armoury can say what they do for echoes")
	_expect(EquipmentInfo.set_line(&"vanguard", _wearing([&"greatsword"])) == "Greatsword · covers AREA", "the sheet names the set and its needs")
	_expect(EquipmentInfo.set_line(&"novice", HeroEquipment.new()) == "Knife", "the Novice has the Knife")


func _test_health_bonus() -> void:
	var bare := _hero([])
	_expect(is_equal_approx(bare.max_health, 100.0), "bare: 100 HP")
	bare.free()
	var helm := _hero([&"iron_helm"])
	_expect(is_equal_approx(helm.max_health, 115.0) and is_equal_approx(helm.health, 115.0), "an Iron Helm adds 15 and the hero starts full")
	helm.free()
	var many := _hero([&"iron_helm", &"traveler_coat", &"anchor_greaves"])
	_expect(is_equal_approx(many.max_health, 130.0), "pieces add up: 100+15-5+20 = %f" % many.max_health)
	many.free()
	var light := _hero([&"bell_crown", &"swift_boots", &"traveler_coat"])
	_expect(is_equal_approx(light.max_health, 75.0), "and take away: 75 = %f" % light.max_health)
	var vitality := _hero([&"iron_helm"], &"novice", 2)
	vitality.free()
	var strong := HeroActor.new()
	strong.set_physics_process(false)
	root.add_child(strong)
	strong.equipment = _wearing([&"iron_helm"])
	var build := _build(&"novice", 2, &"vitality")
	strong.apply_progression(build, true)
	_expect(is_equal_approx(strong.max_health, 135.0), "Vitality stacks with the helm: 100+20+15 = %f" % strong.max_health)
	strong.health = 100.0
	strong.set_equipment(_wearing([]))
	_expect(is_equal_approx(strong.max_health, 120.0) and is_equal_approx(strong.health, 100.0), "taking the helm off lowers the maximum and keeps health: %f/%f" % [strong.health, strong.max_health])
	strong.set_equipment(_wearing([&"iron_helm"]))
	_expect(is_equal_approx(strong.max_health, 135.0) and is_equal_approx(strong.health, 115.0), "putting it on again adds 15 to both: %f/%f" % [strong.health, strong.max_health])
	var tiny := _hero([&"bell_crown"])
	tiny.equipment = _wearing([&"bell_crown", &"swift_boots", &"traveler_coat"])
	tiny.apply_progression_stats(1.0, 25.0)
	_expect(tiny.max_health >= 1.0, "the maximum never falls below 1")
	tiny.free()
	strong.free()


func _test_undo_with_bonus() -> void:
	var hero := HeroActor.new()
	hero.set_physics_process(false)
	root.add_child(hero)
	hero.equipment = _wearing([&"iron_helm"])
	var build := _build(&"novice", 2, &"might")
	hero.apply_progression(build, true)
	_expect(is_equal_approx(hero.max_health, 115.0), "setup: 115")
	build.undo_last_choice()
	build.grant_experience(0)
	var vit := _build(&"novice", 2, &"vitality")
	hero.apply_progression_stats(vit.get_max_health(), vit.get_attack_damage())
	_expect(is_equal_approx(hero.max_health, 135.0) and is_equal_approx(hero.health, 135.0), "Vitality adds 20 to both: %f/%f" % [hero.health, hero.max_health])
	hero.health = 60.0
	hero.revert_progression_stats(_build(&"novice", 1))
	_expect(is_equal_approx(hero.max_health, 115.0) and is_equal_approx(hero.health, 40.0), "undoing it takes the same 20 off a wounded hero, bonus kept: %f/%f" % [hero.health, hero.max_health])
	hero.health = 115.0
	hero.apply_progression_stats(vit.get_max_health(), vit.get_attack_damage())
	hero.revert_progression_stats(_build(&"novice", 1))
	_expect(is_equal_approx(hero.max_health, 115.0) and is_equal_approx(hero.health, 115.0), "pick and undo at full health heals nothing")
	hero.health = 1.0
	hero.apply_progression_stats(vit.get_max_health(), vit.get_attack_damage())
	hero.revert_progression_stats(_build(&"novice", 1))
	_expect(hero.health >= 1.0, "and never kills")
	hero.free()


func _main() -> Node:
	var main := MainScene.instantiate()
	root.add_child(main)
	current_scene = main
	main.apply_scenario(&"vanguard", &"mender", 5, &"")
	main.player.set_physics_process(false)
	for enemy in main.get_node("Enemies").get_children():
		enemy.set_physics_process(false)
	return main


func _test_hero_stats() -> void:
	var main := _main()
	var player: HeroActor = main.player
	player.set_equipment(_wearing([&"swift_boots", &"iron_helm"]))
	_expect(is_equal_approx(player.get_move_speed_scale(), 1.1), "Swift Boots: 1.1 times the walk")
	player.set_equipment(_wearing([&"swift_boots", &"plate_coat"]))
	_expect(is_equal_approx(player.get_move_speed_scale(), 1.1 * 0.93), "boots and plate multiply")
	_expect(is_equal_approx(float(player.get_stat_multiplier(&"damage_taken")), 0.86), "plate takes 14% off every hit")
	player.invulnerability_time_left = 0.0
	var before: float = player.health
	player.take_damage(50.0)
	_expect(is_equal_approx(before - player.health, 50.0 * 0.8 * 0.86), "a Vanguard in plate takes 50 as %f" % (before - player.health))
	player.set_equipment(_wearing([&"tumbler_boots", &"traveler_coat"]))
	_expect(is_equal_approx(player.get_dodge_speed(), 720.0 * 1.3), "Tumbler Boots roll 30%% farther: %f" % player.get_dodge_speed())
	_expect(is_equal_approx(player.get_dodge_cooldown(), 0.55 * 1.1 * 0.8), "and the coat shortens the wait: %f" % player.get_dodge_cooldown())
	player._start_dodge(Vector2.RIGHT)
	_expect(is_equal_approx(player.dodge_cooldown_left, player.get_dodge_cooldown()) and is_equal_approx(player.velocity.x, 720.0 * 1.3), "a roll uses both")
	player.set_equipment(_wearing([&"anchor_greaves"]))
	_expect(is_equal_approx(player.get_dodge_speed(), 720.0 * 0.85), "Anchor Greaves roll shorter")
	player.set_equipment(_wearing([]))
	_expect(is_equal_approx(player.get_dodge_speed(), 720.0) and is_equal_approx(player.get_dodge_cooldown(), 0.55), "bare is today's roll")
	player.set_equipment(_wearing([&"bell_crown", &"woven_robe"]))
	_expect(is_equal_approx(player.get_stat_multiplier(&"spell_cooldown"), 0.88) and is_equal_approx(player.get_stat_multiplier(&"spell_area"), 1.15), "spell stats still reach the hero")
	_expect(player.get_weapon_definition(&"sword") == WeaponCatalog.get_weapon(&"sword"), "with no reach change the catalog's weapon is used as it is")
	main.free()
	current_scene = null


func _test_attack_range() -> void:
	var hero := _hero([&"scout_hood"], &"vanguard", 3)
	var sword := hero.get_weapon_definition(&"sword")
	_expect(is_equal_approx(sword.attack_range, 82.0 * 1.12), "a Scout Hood stretches the Sword to %f" % sword.attack_range)
	_expect(is_equal_approx(WeaponCatalog.get_weapon(&"sword").attack_range, 82.0), "the catalog's Sword is untouched")
	var scene := Node2D.new()
	root.add_child(scene)
	hero.reparent(scene)
	current_scene = scene
	var enemy := EnemyScene.instantiate() as EnemyActor
	scene.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.spawn_grace = 0.0
	enemy.position = Vector2(88, 0)
	hero.attack_damage = 20.0
	hero.set_aim_direction(Vector2.RIGHT)
	hero.attack_slot(0)
	_expect(enemy.health < enemy.max_health, "so it reaches an enemy 88 px away")
	enemy.health = enemy.max_health
	hero.equipment = _wearing([])
	hero._weapon_cache.clear()
	hero.attack_cooldowns[&"sword"] = 0.0
	hero.attack_slot(0)
	_expect(enemy.health == enemy.max_health, "and a bare hero does not")
	var staff_hero := _hero([&"scout_hood"], &"arcanist", 3)
	_expect(is_equal_approx(staff_hero.get_weapon_definition(&"wand").attack_range, 430.0 * 1.12), "bolts fly farther too")
	staff_hero.free()
	scene.free()
	current_scene = null


func _echo(items: Array, job: StringName, level := 5) -> EchoActor:
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	var hero := HeroActor.new()
	hero.set_physics_process(false)
	scene.add_child(hero)
	hero.add_to_group(&"friendly_actors")
	var echo := EchoScene.instantiate() as EchoActor
	echo.set_physics_process(false)
	scene.add_child(echo)
	var record := HeroRecord.capture("echo-eq", "Echo", _build(job, level), _wearing(items))
	echo.configure(record, hero)
	echo.grant_shared_experience(HeroProgression.xp_to_reach(level))
	return echo


func _test_echo_wears_its_record() -> void:
	var echo := _echo([&"iron_helm", &"swift_boots", &"greatsword"], &"vanguard")
	_expect(echo.equipment.get_armour(&"head") == &"iron_helm" and echo.equipment.get_weapon_set(&"vanguard") == &"greatsword", "an echo wears what its record says")
	_expect(echo.weapon_loadout == [&"greatsword_slash", &"greatsword_whirl"], "its hands hold the set's weapons")
	_expect(is_equal_approx(echo.max_health, 100.0 + 15.0 - 10.0), "its health has the bonus: %f" % echo.max_health)
	_expect(echo.hero_record.get_equipment().get_armour(&"feet") == &"swift_boots", "and the record is unchanged")
	var worn_before := echo.equipment.to_dict()
	echo.hero_record.get_equipment().set_armour(&"head", &"")
	_expect(echo.equipment.to_dict() == worn_before, "changing a copy of the record's gear changes nothing")
	var extended := echo.extension_record()
	_expect(extended == null or extended.get_equipment().to_dict() == worn_before, "an extended record keeps the set")
	current_scene.free()
	current_scene = null
	var novice := _echo([&"iron_helm"], &"novice", 1)
	_expect(novice.weapon_loadout == [&"knife"], "a Novice echo keeps the Knife")
	current_scene.free()
	current_scene = null


func _test_echo_stats() -> void:
	var echo := _echo([&"swift_boots", &"traveler_coat", &"scout_hood"], &"vanguard")
	_expect(is_equal_approx(echo.get_move_speed_scale(), 1.1), "an echo in boots walks faster")
	var context := echo._tactics_context()
	_expect(is_equal_approx(float(context["speed"]), echo.move_speed * 1.1), "and plans its sidesteps with that speed")
	_expect(is_equal_approx(float(context["dart_cooldown"]), EchoTactics.DART_COOLDOWN * 0.8), "a Traveler Coat shortens the wait between its sidesteps: %f" % float(context["dart_cooldown"]))
	_expect(is_equal_approx(echo.get_weapon_definition(&"lance").attack_range, 132.0 * 1.12), "a Scout Hood reaches farther for echoes too")
	_expect(is_equal_approx(echo._longest_weapon_range(), 132.0 * 1.12), "and so does its guard post")
	var plan := {"active": true, "direction": Vector2.RIGHT, "kind": &"dart", "wait": false}
	echo._apply_tactics(plan)
	_expect(is_equal_approx(echo.velocity.x, echo.move_speed), "an ordinary sidestep runs at walking speed")
	current_scene.free()
	current_scene = null
	var roller := _echo([&"tumbler_boots"], &"vanguard")
	roller._apply_tactics({"active": true, "direction": Vector2.RIGHT, "kind": &"dart", "wait": false})
	_expect(is_equal_approx(roller.velocity.x, roller.move_speed * 1.3), "Tumbler Boots make an echo's sidestep 30%% faster: %f" % roller.velocity.x)
	_expect(is_equal_approx(float(roller._tactics_context()["dart_cooldown"]), EchoTactics.DART_COOLDOWN * 1.1), "and slower to repeat")
	current_scene.free()
	current_scene = null


func _test_record_capture_and_replay() -> void:
	var worn := _wearing([&"plate_coat", &"anchor_greaves", &"storm_rod"])
	var record := HeroRecord.capture("hero-9", "Hero 9", _build(&"arcanist", 4), worn)
	_expect(record.get_equipment().to_dict() == worn.to_dict(), "capture keeps what was worn")
	worn.set_armour(&"body", &"")
	_expect(record.get_equipment().get_armour(&"body") == &"plate_coat", "and not by reference")
	var again := HeroRecord.from_dict(record.to_dict())
	_expect(again != null and again.get_equipment().get_weapon_set(&"arcanist") == &"storm_rod", "a saved record replays its set")
	var plain := HeroRecord.capture("hero-10", "Hero 10", _build(&"arcanist", 4))
	_expect(plain.get_equipment().get_weapon_set(&"arcanist") == &"wand_staff", "a record with no outfit wears the starter set")
	var swapped := record.with_equipment(_wearing([&"orb_ward"]))
	_expect(swapped.get_equipment().get_weapon_set(&"arcanist") == &"orb_ward" and record.get_equipment().get_weapon_set(&"arcanist") == &"storm_rod", "changing a stored record's gear gives a new record")


func _test_run_wears_document_and_capture() -> void:
	var main := _main()
	main.document.hero_equipment = _wearing([&"iron_helm", &"swift_boots", &"greatsword"])
	main.player.is_defeated = false
	main._begin_run()
	_expect(main.player.equipment.get_armour(&"feet") == &"swift_boots" and main.player.equipment.get_armour(&"head") == &"iron_helm", "a new run wears the stored outfit")
	_expect(is_equal_approx(main.player.max_health, 100.0 + 15.0 - 10.0) and is_equal_approx(main.player.health, main.player.max_health), "with its health bonus, at full health")
	_expect(main.player.weapon_loadout == [&"knife"], "a Novice still holds the Knife")
	main.progression = _build(&"vanguard", 3)
	main.player.apply_progression(main.progression, true)
	_expect(main.player.weapon_loadout == [&"greatsword_slash", &"greatsword_whirl"], "choosing Vanguard takes the stored set")
	main.player.equipment.set_armour(&"head", &"scout_hood")
	main.roster.party.clear()
	main.roster.candidate = null
	main.player.take_damage(10000.0)
	main._start_next_run()
	var candidate: HeroRecord = main.roster.candidate
	_expect(candidate != null and candidate.get_equipment().get_weapon_set(&"vanguard") == &"greatsword", "the fallen hero's record captures the set")
	_expect(candidate != null and candidate.get_equipment().get_armour(&"head") == &"scout_hood", "and the armour")
	main.free()
	current_scene = null


func _test_coverage_follows_the_worn_set() -> void:
	var needs: Array = [&"interrupt", &"area", &"sustain"]
	var lance := PartyNeeds.provider_id(&"vanguard", HeroEquipment.new())
	_expect(lance == &"vanguard", "a job in its starter set is counted as the job")
	var greatsword := PartyNeeds.provider_id(&"vanguard", _wearing([&"greatsword"]))
	_expect(greatsword == &"greatsword", "in another set, as the set")
	_expect(PartyNeeds.provider_id(&"novice", _wearing([&"greatsword"])) == &"novice", "the Novice has no set")
	_expect(PartyNeeds.uncovered([lance, &"mender"], needs).is_empty(), "Sword and Lance with a Mender covers all three")
	_expect(PartyNeeds.uncovered([greatsword, &"mender"], needs) == [&"interrupt"], "a party that gave up its Lance misses INTERRUPT")
	_expect(PartyNeeds.uncovered([PartyNeeds.provider_id(&"vanguard", _wearing([&"sword_shield"])), &"mender"], needs) == [&"area"], "the Shield keeps INTERRUPT but gives up AREA")
	var shield_party: Array = [&"sword_shield", &"arcanist", &"mender"]
	_expect(PartyNeeds.uncovered(shield_party, needs).is_empty(), "an Arcanist brings AREA back")
	_expect(PartyNeeds.covered([&"bell_staff"], [&"sustain", &"area"]).size() == 2, "the Bell Staff covers both sustain and area")
	_expect(PartyNeeds.uncovered([&"orb_ward", &"censer"], [&"range", &"area"]) == [&"area"], "Orb and Ward covers RANGE only")
	_expect(PartyNeeds.member_label(&"greatsword") == "Greatsword" and PartyNeeds.member_label(&"vanguard") == "Vanguard", "the panel names a set or a job")
	var line := PartyNeeds.missing_line(&"interrupt", [&"greatsword", &"mender"])
	_expect(line.begins_with("Missing: INTERRUPT → Vanguard provides INTERRUPT") and line.contains("Greatsword does not") and line.contains("Sword and Lance or Sword and Shield"), "the report says which set gave it up: %s" % line)
	_expect(PartyNeeds.missing_line(&"sustain", [&"greatsword"]) == "Missing: SUSTAIN → Mender provides SUSTAIN", "and says nothing extra when a set was not at fault")
	_expect(PartyNeeds.fill_annotation(&"vanguard", [&"interrupt"], _wearing([&"greatsword"])).is_empty(), "the job advice does not promise an interrupt to a Greatsword hero")
	_expect(PartyNeeds.fill_annotation(&"vanguard", [&"interrupt"], _wearing([&"sword_shield"])) == "Fills Trial need: INTERRUPT ★", "but does to a Shield hero")
	_expect(PartyNeeds.fill_annotation(&"vanguard", [&"interrupt"]) == "Fills Trial need: INTERRUPT ★", "and as before with no outfit given")

	var roster := Roster.new(2, 1)
	roster.party.append(HeroRecord.capture("hero-1", "Hero 1", _build(&"vanguard", 4), _wearing([&"greatsword"])))
	roster.party.append(HeroRecord.capture("hero-2", "Hero 2", _build(&"mender", 4)))
	_expect(roster.party_provider_ids() == [&"greatsword", &"mender"], "the roster counts what its records wear")
	_expect(roster.party_job_ids() == [&"vanguard", &"mender"], "and still lists their jobs")

	var main := _main()
	main.player.equipment = _wearing([&"sword_shield"])
	var ids: Array = main._party_job_ids()
	_expect(ids.has(&"sword_shield") and ids.has(&"mender"), "the HUD counts the hero's worn set: %s" % str(ids))
	var encounter: EncounterDirector = main.get_node("EncounterDirector")
	encounter.reset_for_new_run()
	_expect(encounter.start_encounter(ids, &"bell_court"), "a Trial starts with them")
	_expect(encounter.build_report()["party_jobs"].has("sword_shield"), "and the report keeps who covered what")
	main.free()
	current_scene = null


func _test_save_keeps_equipment() -> void:
	var document := SaveDocument.new()
	document.roster = Roster.new(2, 1)
	document.next_hero_number = 2
	document.hero_equipment = _wearing([&"iron_helm", &"tumbler_boots", &"bell_staff", &"storm_rod"])
	document.owned_equipment = EquipmentCatalog.all_ids()
	document.roster.party.append(HeroRecord.capture("hero-1", "Hero 1", _build(&"vanguard", 4), _wearing([&"plate_coat", &"greatsword"])))
	var loaded := SaveDocument.from_dict(JSON.parse_string(JSON.stringify(document.to_dict())))
	_expect(loaded != null, "the document loads back")
	if loaded == null:
		return
	_expect(loaded.hero_equipment.to_dict() == document.hero_equipment.to_dict(), "the hero's outfit survives a save")
	_expect(loaded.hero_equipment.get_weapon_set(&"mender") == &"bell_staff" and loaded.hero_equipment.get_weapon_set(&"arcanist") == &"storm_rod", "one set per job")
	_expect(loaded.owned_equipment.size() == EquipmentCatalog.all_ids().size(), "and everything owned")
	_expect(loaded.roster.party[0].get_equipment().get_weapon_set(&"vanguard") == &"greatsword", "a stored hero keeps their set")
	var bad := document.to_dict()
	bad["hero_equipment"]["weapons"] = {"mender": "greatsword"}
	_expect(SaveDocument.from_dict(bad) == null, "a set under the wrong job is refused")
