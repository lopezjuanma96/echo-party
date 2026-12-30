extends SceneTree
## The four attributes: what a point is worth, which weapons and spells it reaches,
## which classes have a use for it, and what the sheet says before a class is taken.

const Builds := preload("res://tests/support/builds.gd")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_numbers()
	_test_picks_derive_from_the_ordered_choices()
	_test_each_weapon_and_spell_takes_its_own()
	_test_quickness_shortens_every_cooldown()
	_test_who_uses_what()
	_test_picks_are_counted_per_class()
	if _failures.is_empty():
		print("Attribute tests passed (6 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error("FAILED: %s" % failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _hero(job: StringName, might := 0, vitality := 0, intellect := 0, quickness := 0) -> HeroActor:
	var hero := HeroActor.new()
	root.add_child(hero)
	hero.apply_job_loadout(job)
	hero.spell_level = 12
	hero.apply_stats(HeroStats.from_points(might, vitality, intellect, quickness))
	return hero


func _test_numbers() -> void:
	var stats := HeroStats.from_points(2, 3, 4, 5)
	_expect(stats.might_power == 33.0 and stats.magic_power == 41.0, "each point of Might or Intellect is 4 damage")
	_expect(stats.max_health == 160.0, "each point of Vitality is 20 HP")
	_expect(is_equal_approx(stats.intellect_factor, 1.0) and is_equal_approx(stats.vitality_factor, 0.95), "spell effects start at 0.8 and climb 0.05 a point")
	_expect(is_equal_approx(stats.get_cooldown_scale(), 1.0 / 1.5), "5 points of Quickness make everything come round half again as often")
	_expect(stats.get_power(HeroStats.HIGHER) == 41.0, "the Knife takes the higher of the two")
	_expect(stats.get_power(HeroStats.NONE) == 0.0 and stats.get_effect_factor(HeroStats.NONE) == 1.0, "what nothing raises stays as it is")


func _test_picks_derive_from_the_ordered_choices() -> void:
	_expect(HeroProgression.ATTRIBUTE_IDS == [&"might", &"vitality", &"intellect", &"quickness"], "the stable IDs, with Might and Vitality first as before")
	var picks: Array = [&"intellect", &"quickness", &"intellect", &"vitality"]
	var build := Builds.at_level(Builds.JOB_LEVEL + 2, HeroProgression.JOB_ARCANIST, picks)
	_expect(build.get_attribute_points(&"intellect") == 2 and build.get_attribute_points(&"quickness") == 1, "points come from the choices")
	var replayed := HeroProgression.from_dict(build.to_dict())
	_expect(replayed != null and replayed.get_stats().magic_power == 33.0 and is_equal_approx(replayed.get_stats().haste, 0.1), "and a saved history gives the same stats")


func _test_each_weapon_and_spell_takes_its_own() -> void:
	var mender := _hero(HeroProgression.JOB_MENDER, 0, 0, 6)
	var plain := _hero(HeroProgression.JOB_MENDER)
	_expect(is_equal_approx(mender.get_spell_definition(&"mend").amount, 50.0 * 1.1), "Intellect raises what Mend heals")
	_expect(is_equal_approx(plain.get_spell_definition(&"mend").amount, 50.0 * 0.8), "which starts below the card's number")
	_expect(mender.get_power(&"might") == plain.get_power(&"might"), "and leaves weapon damage alone")
	mender.equipment.set_weapon_set(&"bell_staff")
	mender.apply_stats(HeroStats.from_points(2, 0, 6, 0))
	var toll := mender.get_weapon_definition(&"bell_toll")
	_expect(is_equal_approx(toll.heal_amount, 14.0 * 1.1), "the Toll heals by Intellect")
	_expect(mender.get_power(toll.scaling) == 33.0, "and hurts by Might")
	var arcanist := _hero(HeroProgression.JOB_ARCANIST, 0, 0, 4)
	_expect(is_equal_approx(arcanist.get_spell_definition(&"frost_ring").duration, 1.5), "Intellect holds Frost Ring longer")
	_expect(arcanist.get_power(SpellCatalog.get_spell(&"meteor").scaling) == 41.0, "and Meteor hits with magic damage")
	var vanguard := _hero(HeroProgression.JOB_VANGUARD, 0, 4)
	var frail := _hero(HeroProgression.JOB_VANGUARD)
	_expect(is_equal_approx(vanguard.get_spell_definition(&"guard").duration, 2.5) and is_equal_approx(frail.get_spell_definition(&"guard").duration, 2.0), "Vitality holds Guard longer")
	for hero: HeroActor in [mender, plain, arcanist, vanguard, frail]:
		hero.free()


func _test_quickness_shortens_every_cooldown() -> void:
	var quick := _hero(HeroProgression.JOB_VANGUARD, 0, 0, 0, 5)
	var slow := _hero(HeroProgression.JOB_VANGUARD)
	var sword := WeaponCatalog.get_weapon(&"sword")
	_expect(is_equal_approx(quick.get_attack_cooldown(sword), slow.get_attack_cooldown(sword) / 1.5), "attacks")
	_expect(is_equal_approx(quick.get_spell_definition(&"guard").cooldown, slow.get_spell_definition(&"guard").cooldown / 1.5), "and spells")
	quick.free()
	slow.free()


func _test_who_uses_what() -> void:
	_expect(AttributeInfo.used_by_line(&"might") == "Used by Vanguard, Mender", AttributeInfo.used_by_line(&"might"))
	_expect(AttributeInfo.used_by_line(&"intellect") == "Used by Arcanist, Mender", AttributeInfo.used_by_line(&"intellect"))
	for universal: StringName in [&"vitality", &"quickness"]:
		_expect(AttributeInfo.used_by_line(universal) == "Used by all", "%s serves every class" % universal)
	_expect(AttributeInfo.not_used_line(&"vanguard") == "Not used by a Vanguard", AttributeInfo.not_used_line(&"vanguard"))
	_expect(AttributeInfo.not_used_line(&"arcanist") == "Not used by an Arcanist", AttributeInfo.not_used_line(&"arcanist"))
	for attribute in HeroProgression.ATTRIBUTE_IDS:
		_expect(not AttributeInfo.card_line(attribute).is_empty(), "%s has a card text" % attribute)


func _test_picks_are_counted_per_class() -> void:
	var none := Builds.at_level(1, &"")
	_expect(AttributeInfo.picks_line(none, &"vanguard").is_empty(), "nothing to count before the first pick")
	var level := Builds.JOB_LEVEL + 2
	# One Might and one Intellect; every other pick is Vitality, which all classes use.
	var build := Builds.at_level(level, HeroProgression.JOB_MENDER, [&"might", &"intellect", &"vitality"])
	var made := level - 2
	_expect(AttributeInfo.picks_line(build, &"vanguard") == "Uses %d of your %d picks" % [made - 1, made], AttributeInfo.picks_line(build, &"vanguard"))
	_expect(AttributeInfo.picks_line(build, &"arcanist") == "Uses %d of your %d picks" % [made - 1, made], AttributeInfo.picks_line(build, &"arcanist"))
	_expect(AttributeInfo.picks_line(build, &"mender") == "Uses %d of your %d picks" % [made, made], AttributeInfo.picks_line(build, &"mender"))
	_expect(AttributeInfo.picks_summary(build).begins_with("Might 1"), AttributeInfo.picks_summary(build))
	var one := Builds.at_level(2, &"")
	_expect(AttributeInfo.picks_line(one, &"arcanist") == "Uses 0 of your 1 pick", AttributeInfo.picks_line(one, &"arcanist"))
