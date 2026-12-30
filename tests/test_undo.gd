extends SceneTree
## Undo on the character sheets: while they stay open, the newest choice per
## character can be taken back; closing them makes everything final.

const MainScene := preload("res://src/main/main.tscn")
const MIGHT := 0
const VITALITY := 1

var _failures: Array[String] = []
var _checks := 0


## Counts writes, so a test can prove undo saves nothing.
class CountingStore extends SaveStore:
	var saves := 0

	func save_document(document: SaveDocument) -> bool:
		saves += 1
		return super(document)


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	root.size = Vector2i(1280, 720)
	_test_progression_undo()
	_test_hero_attribute_undo_and_order()
	_test_vitality_cannot_be_farmed()
	_test_job_undo_restores_the_novice_loadout()
	_test_cooldowns_and_selection_survive_attribute_undo()
	_test_closing_makes_choices_final()
	_test_echo_undo_restores_the_roster_record()
	_test_echo_vitality_and_recorded_levels()
	_test_keys_and_buttons_act_on_the_active_character()
	_test_pending_owners_and_wording()
	_test_undo_writes_nothing()
	_test_rule_on_still_allows_undo()
	if _failures.is_empty():
		print("Sheet undo tests passed (12 cases, %d checks)." % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _main(hero_level := 1, echo_jobs: Array[StringName] = [], echo_levels: Array[int] = []) -> Node:
	var main := MainScene.instantiate()
	main.party_slots = maxi(echo_jobs.size(), 1)
	root.add_child(main)
	current_scene = main
	if hero_level > 1 or not echo_jobs.is_empty():
		main.apply_scenario(&"vanguard", &"", hero_level, &"", echo_jobs, echo_levels)
	(main.get_node("Enemies") as EnemySpawner).set_population(0)
	for enemy in get_nodes_in_group(&"enemies"):
		enemy.queue_free()
	return main


func _finish(main: Node) -> void:
	main.free()
	current_scene = null
	paused = false


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _pad(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.device = 2
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _undo_button(sheet: CharacterSheet) -> Button:
	for child in sheet.get_children():
		if child is Button and (child as Button).text.begins_with("Undo"):
			return child
	return null


func _test_progression_undo() -> void:
	var build := HeroProgression.new()
	_expect(build.undo_last_choice().is_empty(), "nothing to undo on a fresh build")
	build.grant_experience(xp(6))
	for level in [2, 3, 4]:
		build.apply_attribute_choice(level, HeroProgression.ATTRIBUTE_MIGHT)
	build.apply_job_choice(5, HeroProgression.JOB_MENDER)
	build.apply_attribute_choice(6, HeroProgression.ATTRIBUTE_VITALITY)
	_expect(build.get_max_health() == 120 and build.get_job_id() == HeroProgression.JOB_MENDER, "built up")
	var undone := build.undo_last_choice()
	_expect(undone.get("attribute_id") == "vitality" and build.get_max_health() == 100, "the newest choice leaves first and its stats go with it")
	_expect(build.get_pending_choice_levels() == [6], "its level is pending again")
	build.undo_last_choice()
	_expect(build.get_job_id() == HeroProgression.JOB_NOVICE and build.get_pending_choice_levels() == [5, 6], "undoing the job returns the Novice")
	_expect(build.level == 6 and build.experience == xp(6), "XP and level never move")
	_expect(HeroProgression.from_dict(build.to_dict()) != null, "the shorter list is still a valid history")


func xp(target_level: int) -> int:
	return HeroProgression.xp_to_reach(target_level)


func _test_hero_attribute_undo_and_order() -> void:
	var main := _main()
	main.debug_grant_experience(xp(6))
	main.open_level_up()
	var start_attack: float = main.player.attack_damage
	_expect(main.choice_modal.sheets[0].can_undo == false and _undo_button(main.choice_modal.sheets[0]) == null, "no Undo control with nothing to undo")
	_expect(not main.undo_choice(-1), "an undo with nothing chosen does nothing")
	for _level in 3:
		main._apply_pending_choice(MIGHT)
	main._apply_pending_choice(0)
	main._apply_pending_choice(VITALITY)
	var hero: CharacterSheet = main.choice_modal.sheets[0]
	_expect(main.progression.get_choices().size() == 5 and main.progression.get_job_id() == &"vanguard", "five picks made")
	_expect(hero.can_undo and _undo_button(hero) != null, "the sheet offers Undo")
	_expect(main.undo_choice(-1) and main.progression.get_pending_choice_levels() == [6], "the last pick is taken back first")
	_expect(main.player.max_health == 100.0 and main.player.job_id == &"vanguard", "level 6 reverts, the job stays")
	_expect(main.undo_choice(-1) and main.progression.get_job_id() == HeroProgression.JOB_NOVICE, "then the job")
	_expect(main.player.job_id == HeroProgression.JOB_NOVICE and main.player.weapon_loadout == [&"knife"], "loadout recomputed to the Novice's")
	_expect(main.player.get_spell_slots() == [&"", &"", &"", &""] and main.player.spell_cooldowns.is_empty(), "no spells")
	_expect(main.progression.get_pending_choice_levels() == [5, 6] and main.choice_modal.sheets[0].choosable, "levels 5 and 6 wait again and the sheet is live")
	main.undo_choice(-1)
	main.undo_choice(-1)
	_expect(main.undo_choice(-1) and main.player.attack_damage == start_attack, "the last undo restores the first pick's stats")
	_expect(main.progression.get_choices().is_empty() and not main.undo_choice(-1), "nothing left to undo")
	_expect(not main.choice_modal.sheets[0].can_undo and _undo_button(main.choice_modal.sheets[0]) == null, "the control is gone")
	_finish(main)


func _test_vitality_cannot_be_farmed() -> void:
	var main := _main()
	main.debug_grant_experience(xp(2))
	main.open_level_up()
	var player: HeroActor = main.player
	for round_index in 6:
		main._apply_pending_choice(VITALITY)
		_expect(player.max_health == 120.0 and player.health == 120.0, "Vitality raises current and max by 20")
		main.undo_choice(-1)
		_expect(player.max_health == 100.0 and player.health == 100.0, "undo lowers both again (round %d)" % round_index)
	player.health = 40.0
	main._apply_pending_choice(VITALITY)
	_expect(player.health == 60.0 and player.max_health == 120.0, "a hurt hero gains the 20")
	main.undo_choice(-1)
	_expect(player.health == 40.0 and player.max_health == 100.0, "and loses exactly 20")
	main._apply_pending_choice(VITALITY)
	player.health = 5.0
	main.undo_choice(-1)
	_expect(player.health == 1.0, "never below 1: %s" % player.health)
	main._apply_pending_choice(VITALITY)
	player.health = 0.5
	main.undo_choice(-1)
	_expect(player.health == 0.5, "a sliver of health is not raised to 1: %s" % player.health)
	main._apply_pending_choice(VITALITY)
	player.health = player.max_health
	main.undo_choice(-1)
	_expect(player.health == 100.0, "a healed hero ends at the lower maximum")
	var start: float = 77.0
	player.health = start
	for _i in 20:
		main._apply_pending_choice(VITALITY)
		main.undo_choice(-1)
	_expect(player.health <= start, "twenty pick/undo rounds never leave more health than the start: %s" % player.health)
	_finish(main)


func _test_job_undo_restores_the_novice_loadout() -> void:
	var main := _main()
	main.debug_grant_experience(xp(5))
	main.open_level_up()
	for _level in 3:
		main._apply_pending_choice(MIGHT)
	var player: HeroActor = main.player
	player.attack_cooldowns[&"knife"] = 0.3
	main._apply_pending_choice(HeroProgression.JOB_IDS.find(HeroProgression.JOB_MENDER))
	_expect(player.job_id == HeroProgression.JOB_MENDER and player.get_spell_slots()[0] == &"mend", "the Mender is chosen")
	player.spell_cooldowns[&"mend"] = 2.0
	_expect(main.undo_choice(-1), "the job is undone")
	_expect(player.job_id == HeroProgression.JOB_NOVICE and player.weapon_loadout == [&"knife"] and player.selected_weapon_id == &"knife", "Novice, Knife selected")
	_expect(player.get_spell_slots() == [&"", &"", &"", &""] and player.spell_cooldowns.is_empty(), "no spell or cooldown left")
	_expect(is_equal_approx(float(player.attack_cooldowns[&"knife"]), 0.3), "the Knife's cooldown is not reset by the job round trip")
	_expect(main.choice_modal.sheets[0].advancing, "the three jobs are offered again")
	main._apply_pending_choice(HeroProgression.JOB_IDS.find(HeroProgression.JOB_ARCANIST))
	_expect(player.job_id == HeroProgression.JOB_ARCANIST and main.progression.get_job_id() == HeroProgression.JOB_ARCANIST, "another job can be chosen instead")
	_finish(main)


func _test_cooldowns_and_selection_survive_attribute_undo() -> void:
	var main := _main(5)
	main.debug_grant_experience(xp(6) - main.progression.experience)
	main.open_level_up()
	var player: HeroActor = main.player
	var second := player.weapon_loadout[1]
	player.select_weapon(second)
	player.attack_cooldowns[second] = 1.25
	player.attack_cooldowns[player.weapon_loadout[0]] = 0.5
	player.spell_cooldowns[&"mend"] = 3.0
	main._apply_pending_choice(MIGHT)
	main.undo_choice(-1)
	_expect(player.selected_weapon_id == second, "the selected weapon stays")
	_expect(
		is_equal_approx(float(player.attack_cooldowns[second]), 1.25)
		and is_equal_approx(float(player.attack_cooldowns[player.weapon_loadout[0]]), 0.5)
		and is_equal_approx(player.get_spell_cooldown_left(&"mend"), 3.0),
		"weapon and spell cooldowns are exactly as they were, not reset and not refunded"
	)
	_expect(player.attack_damage == main.progression.get_stats().might_power, "attack follows the shorter list")
	_finish(main)


func _test_closing_makes_choices_final() -> void:
	var main := _main()
	main.debug_grant_experience(xp(3))
	main.open_level_up()
	main._apply_pending_choice(MIGHT)
	_expect(main.choice_modal.sheets[0].can_undo, "undo is offered while open")
	main.close_level_up()
	_expect(not main.undo_choice(-1), "closing the sheets refuses an undo")
	main.open_level_up()
	_expect(not main.choice_modal.sheets[0].can_undo and _undo_button(main.choice_modal.sheets[0]) == null, "reopened sheets offer nothing")
	_key(KEY_Z)
	_expect(main.progression.get_choices().size() == 1, "Z does nothing on a final choice")
	main._apply_pending_choice(0, -1, 3)
	main.close_level_up()
	_expect(main.progression.get_choices().size() == 2, "later picks are kept too")
	_finish(main)


func _echo_main() -> Node:
	# Record level 6, so the echo's levels 7 and 8 are authored here.
	var main := _main(6, [&"mender"] as Array[StringName], [6] as Array[int])
	main.debug_grant_experience(xp(8) - main.echoes[0].progression.experience)
	return main


func _test_echo_undo_restores_the_roster_record() -> void:
	var main := _echo_main()
	var echo: EchoActor = main.echoes[0]
	var original: HeroRecord = main.roster.party[0]
	var original_data := original.to_dict()
	_expect(echo.get_pending_extension_levels() == [7, 8], "the echo has two extension levels")
	main.open_level_up()
	var sheet: CharacterSheet = main.choice_modal.sheets[1]
	_expect(sheet.slot == 0 and not sheet.can_undo, "nothing to undo on the echo yet")
	main.choice_modal.sheets[1].focus_option(0)
	main._apply_pending_choice(MIGHT, 0, 7)
	var first_record: HeroRecord = main.roster.party[0]
	var first_data := first_record.to_dict()
	main._apply_pending_choice(MIGHT, 0, 8)
	_expect(first_record != main.roster.party[0] and echo.hero_record == main.roster.party[0], "each pick replaced the roster record")
	_expect(main.choice_modal.sheets[1].can_undo, "the echo's sheet offers Undo")
	_expect(main.undo_choice(0), "the newest extension is undone")
	_expect(main.roster.party[0].to_dict() == first_data and echo.hero_record == main.roster.party[0], "the roster holds the record from after the first pick")
	_expect(echo.get_pending_extension_levels() == [8] and echo.progression.get_choices().size() == 6, "level 8 is pending again")
	_expect(main.undo_choice(0), "then the first")
	_expect(main.roster.party[0].to_dict() == original_data and main.roster.party[0] == original, "the roster record is exactly the original")
	_expect(echo.get_pending_extension_levels() == [7, 8] and echo.hero_record == original, "both levels wait again")
	_expect(not main.undo_choice(0) and echo.progression.get_choices().size() == 5, "recorded choices are never undone")
	_expect(not main.choice_modal.sheets[1].can_undo, "the control is gone")
	_finish(main)


func _test_echo_vitality_and_recorded_levels() -> void:
	var main := _echo_main()
	var echo: EchoActor = main.echoes[0]
	main.open_level_up()
	var start := echo.health
	var max_start := echo.max_health
	for _i in 8:
		main._apply_pending_choice(VITALITY, 0, 7)
		_expect(echo.max_health == max_start + 20.0, "the echo's Vitality raised its max")
		main.undo_choice(0)
	_expect(echo.health <= start and echo.max_health == max_start, "echo pick/undo cannot add health: %s of %s" % [echo.health, echo.max_health])
	echo.health = 30.0
	main._apply_pending_choice(VITALITY, 0, 7)
	echo.health = 10.0
	main.undo_choice(0)
	_expect(echo.health == 1.0, "an echo is not taken below 1 either")
	var cooldown: float = 2.0
	echo.spell_cooldowns[&"mend"] = cooldown
	main._apply_pending_choice(MIGHT, 0, 7)
	main.undo_choice(0)
	_expect(is_equal_approx(echo.get_spell_cooldown_left(&"mend"), cooldown), "an echo's Mend cooldown is untouched")
	_finish(main)


func _test_keys_and_buttons_act_on_the_active_character() -> void:
	var main := _echo_main()
	var echo: EchoActor = main.echoes[0]
	main.open_level_up()
	var panel: CharacterSheets = main.choice_modal
	panel.sheets[0].focus_option(0)
	_expect(panel.active.slot == -1, "the hero sheet is active")
	main._apply_pending_choice(MIGHT, -1, 7)
	main._apply_pending_choice(MIGHT, 0, 7)
	_expect(panel.sheets[0].can_undo and panel.sheets[1].can_undo, "both characters can undo")
	var hero_choices: int = main.progression.get_choices().size()
	panel.sheets[0].focus_option(0)
	_key(KEY_Z)
	_expect(main.progression.get_choices().size() == hero_choices - 1 and echo.progression.get_choices().size() == 6, "Z undid only the hero's pick")
	_expect(not panel.sheets[0].can_undo and panel.sheets[1].can_undo, "the hero's control left, the echo's stays")
	_key(KEY_Z)
	_expect(main.progression.get_choices().size() == hero_choices - 1 and echo.progression.get_choices().size() == 6, "Z on a sheet with nothing to undo changes nothing")
	panel.sheets[1].focus_option(0)
	_pad(JOY_BUTTON_X)
	_expect(echo.progression.get_choices().size() == 5, "controller X undoes the active echo's pick")
	_expect(panel.visible and panel.active.slot == 0, "the sheets stay open and focus stays on the echo")
	main._apply_pending_choice(VITALITY, 0, 7)
	var button := _undo_button(panel.sheets[1])
	_expect(button != null, "a button is shown")
	button.pressed.emit()
	_expect(echo.progression.get_choices().size() == 5, "the Undo button works too")
	_finish(main)


func _test_pending_owners_and_wording() -> void:
	var main := _echo_main()
	main.open_level_up()
	var summary: String = main.choice_modal.get_node("Summary").text
	_expect(summary.contains("Player ×") and summary.contains("Echo 1 ×2"), "the summary names who owns waiting choices: %s" % summary)
	main.close_level_up()
	var solo := _main(1)
	solo.debug_grant_experience(xp(2))
	solo.open_level_up()
	_expect(not solo.choice_modal.get_node("Summary").text.contains("×"), "one owner needs no names")
	solo._apply_pending_choice(MIGHT)
	var texts := PackedStringArray()
	for child in solo.choice_modal.sheets[0]._build_page.get_children():
		if child is Label:
			texts.append((child as Label).text)
	_expect(not "Choices apply immediately." in texts, "the old wording is gone")
	_expect("Final once you close the sheets." in texts, "the sheet says closing makes it final")
	_expect(solo.choice_modal.title.text.ends_with("No choices pending"), "with no point earned either, the footer says nothing is left: %s" % solo.choice_modal.title.text)
	_expect(solo.choice_modal.get_node("Hint").text.contains("Z / X   Undo"), "the hint lists the key")
	solo.undo_choice(-1)
	var again := PackedStringArray()
	for child in solo.choice_modal.sheets[0]._build_page.get_children():
		if child is Label:
			again.append((child as Label).text)
	_expect("Applies now · Undo until you close." in again, "pending choices say they apply now and can be undone")
	_expect(solo.choice_modal.title.text == "LEVEL 2 — CHOOSE AN ATTRIBUTE", "undo brings the attribute back into the footer: %s" % solo.choice_modal.title.text)
	_expect(not solo.choice_modal.get_node("Hint").text.contains("Undo"), "no Undo in the hint with nothing to undo")
	_finish(solo)
	_finish(main)


func _test_undo_writes_nothing() -> void:
	var main := _echo_main()
	var store := CountingStore.new("")
	main.roster_store = store
	var roster_before: Dictionary = main.roster.to_dict()
	main.open_level_up()
	main._apply_pending_choice(MIGHT, -1, 7)
	main._apply_pending_choice(VITALITY, 0, 7)
	main.undo_choice(0)
	main.undo_choice(-1)
	main.close_level_up()
	_expect(store.saves == 0, "picking and undoing wrote no save (%d)" % store.saves)
	_expect(main.roster.to_dict() == roster_before, "the roster is exactly what it was")
	_finish(main)


func _test_rule_on_still_allows_undo() -> void:
	var main := _main()
	main.debug_grant_experience(xp(3))
	main.open_level_up()
	main._apply_pending_choice(MIGHT)
	main.level_up_requires_clear = true
	var enemy := (load("res://src/enemy/enemy.tscn") as PackedScene).instantiate() as EnemyActor
	enemy.position = Vector2(400.0, 0.0)
	main.get_node("Enemies").add_child(enemy)
	main._present_sheets()
	_expect(not main.choice_modal.sheets[0].choosable and main.choice_modal.sheets[0].can_undo, "spending waits for a clear room but the earlier pick can be taken back")
	_expect(main.undo_choice(-1) and main.progression.get_choices().is_empty(), "undo works")
	_finish(main)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
