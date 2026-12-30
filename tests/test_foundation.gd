extends SceneTree
## Skill points, equipment and zones as plain data: buying, replaying, saving and
## migrating them. What a skill or a piece does in a fight is tested elsewhere.

const Builds := preload("res://tests/support/builds.gd")

var _failures := 0


func _init() -> void:
	_test_catalog_is_consistent()
	_test_everything_names_its_attribute()
	_test_points_arrive_with_choices()
	_test_learning_rules()
	_test_undo_order()
	_test_replay_waits_for_levels()
	_test_progression_round_trip()
	_test_equipment()
	_test_record_carries_both()
	_test_document_round_trip()
	_test_v2_save_migrates()
	_test_hero_combines_ranks_and_equipment()
	print("Foundation tests: %s" % ("PASS" if _failures == 0 else "%d FAILED" % _failures))
	quit(1 if _failures > 0 else 0)


func _build(job: StringName, level: int) -> HeroProgression:
	return Builds.at_level(level, job)


func _test_catalog_is_consistent() -> void:
	for job in HeroProgression.JOB_IDS:
		var slots: Array[int] = []
		var cells: Array[Vector2i] = []
		for id in SkillCatalog.for_job(job):
			var skill := SkillCatalog.get_skill(id)
			_expect(SkillCatalog.get_max_rank(id) >= 1, "%s has ranks" % id)
			_expect(not cells.has(skill["cell"]), "%s has its own cell" % id)
			cells.append(skill["cell"])
			if SkillCatalog.is_spell(id):
				_expect(not slots.has(SkillCatalog.get_slot(id)), "%s has its own slot" % id)
				slots.append(SkillCatalog.get_slot(id))
			for needed: StringName in skill["requires"]:
				_expect(SkillCatalog.get_skill(needed).get("job") == job, "%s requires a skill of its job" % id)
				_expect(int(skill["requires"][needed]) <= SkillCatalog.get_max_rank(needed), "%s has a reachable requirement" % id)
		slots.sort()
		_expect(slots == [0, 1, 2, 3], "%s fills the four spell slots" % job)
		_expect(EquipmentCatalog.default_weapon_set(job) != &"", "%s has a starter weapon set" % job)


## A weapon or spell that forgot its attribute would deal nothing or never grow.
func _test_everything_names_its_attribute() -> void:
	var seen: Array[StringName] = []
	for set_id: StringName in EquipmentCatalog.WEAPON_SETS:
		seen.append_array(EquipmentCatalog.WEAPON_SETS[set_id]["weapons"])
	seen.append(&"knife")
	for id in seen:
		var weapon := WeaponCatalog.get_weapon(id)
		var deals := weapon.is_attack() or weapon.attack_kind in [WeaponDefinition.AttackKind.BLOCK, WeaponDefinition.AttackKind.TOLL]
		_expect(deals == (weapon.scaling != HeroStats.NONE), "%s scales exactly when it deals damage" % id)
		_expect((weapon.heal_amount > 0.0) == (weapon.heal_scaling != HeroStats.NONE), "%s scales its healing exactly when it heals" % id)
	for skill_id: StringName in SkillCatalog.SKILLS:
		if not SkillCatalog.is_spell(skill_id):
			continue
		var spell := SpellCatalog.get_spell(skill_id)
		_expect(spell.scaling != HeroStats.NONE, "%s names an attribute" % skill_id)
		_expect((spell.damage_multiplier > 0.0) == spell.factor_property.is_empty(), "%s raises its damage or one other number" % skill_id)


func _test_points_arrive_with_choices() -> void:
	_expect(_build(&"mender", 3).get_skill_points() == 0, "no point at level 3")
	_expect(_build(&"mender", 4).get_skill_points() == 1, "one point at level 4")
	_expect(_build(&"mender", 10).get_skill_points() == 7, "seven points at level 10")
	var waiting := _build(&"mender", 5)
	waiting.grant_experience(HeroProgression.xp_to_reach(9))
	_expect(waiting.level >= 9 and waiting.get_skill_points() == 2, "an unchosen level gives no point yet")


func _test_learning_rules() -> void:
	var build := _build(&"mender", 5)
	_expect(build.get_skill_rank(&"mend") == 1, "the job spell starts at rank 1")
	_expect(build.get_skill_rank(&"sanctuary") == 0, "a later job spell is not known yet")
	_expect(build.get_skill_block(&"sanctuary") == "Opens at level 6", "and says when it opens")
	_expect(build.get_skill_block(&"blessing") == "Needs Mend 2", "a requirement is named")
	_expect(not build.learn_skill(&"guard"), "another job's skill is refused")
	_expect(build.learn_skill(&"mend") and build.get_skill_rank(&"mend") == 2, "a point raises a rank")
	_expect(build.learn_skill(&"blessing"), "the requirement opens the next skill")
	_expect(build.get_skill_block(&"mend") == "No skill points", "points run out")
	var rich := _build(&"mender", 12)
	rich.learn_skill(&"mend")
	rich.learn_skill(&"mend")
	_expect(rich.get_skill_block(&"mend") == "Highest rank", "ranks are capped, the free one included")


func _test_undo_order() -> void:
	var build := _build(&"vanguard", 5)
	build.learn_skill(&"guard")
	build.learn_skill(&"challenge")
	_expect(build.undo_last_choice().is_empty(), "a level whose point is spent cannot be undone first")
	_expect(build.undo_last_skill() == &"challenge", "the newest skill goes first")
	_expect(not build.undo_last_choice().is_empty(), "then its level")
	_expect(build.get_skill_points() == 0 and build.get_skills() == [&"guard"], "the older skill stays paid for")


func _test_replay_waits_for_levels() -> void:
	var recorded := _build(&"vanguard", 8)
	recorded.learn_skill(&"shield_bash")
	recorded.learn_skill(&"guard")
	var echo := _build(&"vanguard", 5)
	_expect(echo.replay_skills(recorded.get_skills()) == 0, "a skill that opens later holds the order")
	echo = _build(&"vanguard", 6)
	_expect(echo.replay_skills(recorded.get_skills()) == 2, "both arrive once the first one opens")
	_expect(echo.replay_skills(recorded.get_skills()) == 0, "replaying again changes nothing")


func _test_progression_round_trip() -> void:
	var build := _build(&"arcanist", 7)
	build.learn_skill(&"frost_ring")
	build.learn_skill(&"ember_wall")
	var data := build.to_dict()
	var copy := HeroProgression.from_dict(JSON.parse_string(JSON.stringify(data)))
	_expect(copy != null and copy.get_skills() == build.get_skills(), "skills survive JSON in order")
	for broken: Array in [["ember_wall"], ["guard"], ["nonsense"], [5], ["brittle", "brittle", "brittle", "brittle"]]:
		var bad := data.duplicate(true)
		bad["skills"] = broken
		_expect(HeroProgression.from_dict(bad) == null, "illegal skills %s are rejected" % [broken])


func _test_equipment() -> void:
	var worn := HeroEquipment.new()
	_expect(worn.get_weapon_set(&"vanguard") == &"sword_lance", "a job defaults to its starter set")
	_expect(worn.get_weapon_set(&"novice") == &"", "a Novice has no set")
	_expect(worn.set_armour(&"head", &"iron_helm") and not worn.set_armour(&"head", &"swift_boots"), "a piece fits only its slot")
	worn.set_armour(&"feet", &"swift_boots")
	_expect(is_equal_approx(worn.get_max_health_bonus(), 5.0), "health bonuses add up")
	_expect(is_equal_approx(worn.get_multiplier(&"move_speed"), 1.1), "multipliers combine")
	worn.set_weapon_set(&"greatsword")
	var copy := HeroEquipment.from_dict(JSON.parse_string(JSON.stringify(worn.to_dict())))
	_expect(copy != null and copy.to_dict() == worn.to_dict(), "equipment survives JSON")
	var bad := worn.to_dict()
	bad["weapons"] = {"mender": "greatsword"}
	_expect(HeroEquipment.from_dict(bad) == null, "a set of another job is rejected")
	worn.set_armour(&"head", &"")
	_expect(worn.get_armour(&"head") == &"", "a piece comes off")


func _test_record_carries_both() -> void:
	var worn := HeroEquipment.new()
	worn.set_armour(&"body", &"plate_coat")
	var record := HeroRecord.capture("hero-1", "Hero 1", _build(&"mender", 6), worn)
	var richer := record.with_skill(&"mend")
	_expect(record.replay_progression().get_skills().is_empty(), "the source record is untouched")
	_expect(richer.replay_progression().get_skill_rank(&"mend") == 2, "with_skill spends the record's point")
	_expect(richer.get_equipment().get_armour(&"body") == &"plate_coat", "and keeps its equipment")
	_expect(record.with_skill(&"still_air") == null, "an illegal skill gives no record")
	var grown := _build(&"mender", 8)
	_expect(richer.extended_with(grown) == null, "an extension may not drop a recorded skill")
	grown.learn_skill(&"mend")
	_expect(richer.extended_with(grown) != null, "one that keeps it is accepted")


func _test_document_round_trip() -> void:
	var document := SaveDocument.new_default()
	document.next_hero_number = 2
	document.zone_clears = {"old_court": 2}
	document.owned_equipment.append(&"greatsword")
	document.hero_equipment.set_armour(&"feet", &"swift_boots")
	var copy := SaveDocument.from_dict(JSON.parse_string(JSON.stringify(document.to_dict())))
	_expect(copy != null and copy.to_dict() == document.to_dict(), "zones and equipment survive the save")
	for change: Array in [["zone_clears", {"nowhere": 1}], ["owned_equipment", ["nothing"]], ["hero_equipment", {}]]:
		var bad := document.to_dict()
		bad[change[0]] = change[1]
		_expect(SaveDocument.from_dict(bad) == null, "a bad %s is rejected" % change[0])


func _test_v2_save_migrates() -> void:
	var source: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/save_v2.json"))
	var result := SaveMigrations.migrate(source)
	_expect(result["status"] == &"migrated" and result["from_version"] == 2, "a v2 save migrates")
	var document := SaveDocument.from_dict(result["data"])
	_expect(document != null, "and validates")
	if document == null:
		return
	var candidate := document.roster.candidate.replay_progression()
	_expect(candidate.level == 5 and candidate.get_skill_points() == 2, "its heroes keep their level and gain the points it earned")
	_expect(document.owned_equipment == EquipmentCatalog.starter_ids(), "the party owns the starter equipment")


func _test_hero_combines_ranks_and_equipment() -> void:
	var hero := HeroActor.new()
	var build := _build(&"mender", 8)
	hero.apply_progression(build)
	Builds.cast_at_face_value(hero)
	var base := SpellCatalog.get_spell(&"mend")
	_expect(is_equal_approx(hero.get_spell(0).amount, base.amount), "rank 1 is the spell as shipped")
	build.learn_skill(&"mend")
	_expect(is_equal_approx(hero.get_spell(0).amount, 60.0), "a bought rank changes the hero's spell at once")
	_expect(is_equal_approx(base.amount, 50.0), "and never the shared resource")
	build.learn_skill(&"warm_light")
	build.learn_skill(&"swift_prayers")
	hero.equipment.set_armour(&"head", &"bell_crown")
	_expect(is_equal_approx(hero.get_spell(0).cooldown, base.cooldown * 0.95 * 0.88), "passives and equipment multiply")
	_expect(hero.get_spell_slots() == [&"mend", &"sanctuary", &"", &""], "tree spells stay empty until learned")
	hero.free()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAILED: %s" % message)
