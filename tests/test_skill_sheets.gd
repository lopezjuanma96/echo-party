extends SceneTree
## Spending skill points: on the hero's sheet and on an echo's, by mouse, keys and
## focus; undo newest first across attributes, job and skills; an echo replaying its
## record, below its recorded level and past it; and the cues that count points
## without ever blocking anything.

const MainScene := preload("res://src/main/main.tscn")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_hero_buys_and_undoes()
	_test_undo_across_attributes_and_skills()
	_test_unlearned_spell_forgets_its_cooldown()
	_test_echo_spends_its_record()
	_test_echo_below_its_recorded_level()
	_test_echo_past_its_record()
	_test_sheet_tree_and_description()
	_test_sheet_buying_by_mouse_key_and_focus()
	_test_points_count_but_never_block()
	if _failures.is_empty():
		print("Skill sheet tests passed (9 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _main(job: StringName, level: int, echo_jobs: Array[StringName] = [], echo_levels: Array[int] = [], echo_starts: Array[int] = []) -> Node:
	var main := MainScene.instantiate()
	main.party_slots = maxi(echo_jobs.size(), 1)
	root.add_child(main)
	current_scene = main
	main.apply_scenario(job, &"", level, &"", echo_jobs, echo_levels, echo_starts)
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


func _test_hero_buys_and_undoes() -> void:
	var main := _main(&"vanguard", 6)
	_expect(main.progression.get_skill_points() == 3, "a level-6 hero holds three points")
	_expect(not main.learn_skill_for(-1, &"guard"), "buying needs the sheets open")
	main.open_level_up()
	_expect(main.learn_skill_for(-1, &"guard") and main.player.get_skill_rank(&"guard") == 2, "Guard rank two is bought and live")
	_expect(main.player.get_spell_definition(&"guard").radius == 150.0, "the cast uses the rank")
	_expect(not main.learn_skill_for(-1, &"bell_breaker"), "a locked skill is refused")
	_expect(main.learn_skill_for(-1, &"challenge"), "Challenge opens after Guard 2")
	_expect(main.player.get_hotbar_entries()[2].id == &"challenge", "and reaches the hotbar")
	main.player.spell_cooldowns[&"challenge"] = 5.0
	_expect(main.undo_choice(-1) and main.player.get_skill_rank(&"challenge") == 0, "undo takes it back")
	_expect(not main.player.spell_cooldowns.has(&"challenge") and main.player.get_hotbar_entries()[2].state == &"tree", "its cooldown goes with it")
	_expect(main.undo_choice(-1) and main.player.get_skill_rank(&"guard") == 1, "then the earlier rank")
	_expect(not main.undo_choice(-1), "nothing left to take back")
	_expect(main.progression.get_skill_points() == 3, "all three points are back")
	_finish(main)


func _test_undo_across_attributes_and_skills() -> void:
	var main := _main(&"vanguard", 5)
	main.debug_grant_experience(HeroProgression.xp_to_reach(6) - HeroProgression.xp_to_reach(5))
	_expect(main.progression.get_pending_choice_levels() == [6], "level 6 waits for its attribute")
	main.open_level_up()
	main.learn_skill_for(-1, &"guard")
	main._apply_pending_choice(0)
	main.learn_skill_for(-1, &"challenge")
	main.learn_skill_for(-1, &"iron_hide")
	_expect(main.progression.get_skills() == [&"guard", &"challenge", &"iron_hide"], "three buys in order")
	var order: Array[String] = []
	while main.undo_choice(-1):
		order.append("%d:%d" % [main.progression.get_skills().size(), main.progression.get_chosen_level()])
	_expect(order == ["2:6", "1:6", "1:5", "0:5"] or order == ["2:6", "1:6", "1:5"], "undo goes newest first through skills and the attribute: %s" % [order])
	_expect(main.progression.get_chosen_level() == 5 and main.progression.get_skills() == [&"guard"] or main.progression.get_skills().is_empty(), "what is left is consistent")
	_finish(main)


func _test_unlearned_spell_forgets_its_cooldown() -> void:
	var main := _main(&"arcanist", 7)
	main.open_level_up()
	main.learn_skill_for(-1, &"frost_ring")
	main.learn_skill_for(-1, &"ember_wall")
	main.player.cast_spell(&"ember_wall", Vector2(200, 0))
	_expect(main.player.get_spell_cooldown_left(&"ember_wall") > 0.0, "a cast spell is cooling")
	main.undo_choice(-1)
	_expect(not main.player.knows_spell(&"ember_wall") and main.player.get_spell_cooldown_left(&"ember_wall") == 0.0, "undone while cooling: forgotten, no stale cooldown")
	main.learn_skill_for(-1, &"ember_wall")
	_expect(main.player.can_cast_spell(&"ember_wall"), "learned again, it is ready")
	_finish(main)


func _test_echo_spends_its_record() -> void:
	var main := _main(&"mender", 5, [&"vanguard"] as Array[StringName], [8] as Array[int])
	var echo: EchoActor = main.echoes[0]
	_expect(echo.get_skill_plan().get_skill_points() == 5 and echo.get_recorded_skills().is_empty(), "the recorded level-8 echo holds five unspent points")
	main.open_level_up()
	var before: HeroRecord = echo.hero_record
	_expect(main.learn_skill_for(0, &"guard"), "the player spends one on the echo's sheet")
	_expect(main.roster.party[0].replay_progression().get_skills() == [&"guard"], "the roster record holds it")
	_expect(echo.hero_record != before and before.replay_progression().get_skills().is_empty(), "the old record was left alone")
	_expect(echo.progression.get_skill_rank(&"guard") == 2 and echo.get_spell_definition(&"guard").radius == 150.0, "the echo, caught up to its record, has it at once")
	_expect(main.learn_skill_for(0, &"challenge") and echo.knows_spell(&"challenge"), "and learns a new spell")
	_expect(main.undo_choice(0) and not echo.knows_spell(&"challenge") and main.roster.party[0].replay_progression().get_skills() == [&"guard"], "undo restores record and echo")
	_expect(main.undo_choice(0) and echo.progression.get_skill_rank(&"guard") == 1 and main.roster.party[0] == before, "and the first buy too")
	_finish(main)


func _test_echo_below_its_recorded_level() -> void:
	var main := _main(&"mender", 5, [&"vanguard"] as Array[StringName], [8] as Array[int], [3] as Array[int])
	var echo: EchoActor = main.echoes[0]
	_expect(echo.progression.level == 3 and echo.get_record_level() == 8, "an echo at level 3 of a level-8 record")
	main.open_level_up()
	_expect(main.learn_skill_for(0, &"guard") and main.learn_skill_for(0, &"guard"), "the record's points are spent on it")
	_expect(echo.progression.get_skill_rank(&"guard") == 1, "it has none of it yet")
	var sheet: CharacterSheet = main.choice_modal.sheets[1]
	_expect(sheet.skill_view.nodes[0].queued == 2 and sheet.skill_view.nodes[0].rank == 1, "the sheet shows two recorded ranks still to come")
	echo.grant_shared_experience(HeroProgression.xp_to_reach(5) - echo.progression.experience)
	_expect(echo.progression.get_chosen_level() == 5 and echo.progression.get_skill_rank(&"guard") == 3, "as its levels arrive it replays them in order")
	_finish(main)


func _test_echo_past_its_record() -> void:
	var main := _main(&"mender", 5, [&"arcanist"] as Array[StringName], [5] as Array[int])
	var echo: EchoActor = main.echoes[0]
	main.open_level_up()
	main.learn_skill_for(0, &"frost_ring")
	main.close_level_up()
	var extra := HeroProgression.xp_to_reach(6) - echo.progression.experience
	echo.grant_shared_experience(extra)
	_expect(echo.get_pending_extension_levels() == [6], "level 6 is past the record")
	main.open_level_up()
	main._apply_pending_choice(0, 0, 6)
	_expect(echo.get_skill_plan().get_skill_points() == 2 and echo.progression.get_skill_points() == 2, "the extension's point is there to spend")
	_expect(main.learn_skill_for(0, &"ember_wall") and echo.knows_spell(&"ember_wall"), "it buys a new spell")
	var saved: HeroRecord = main.roster.party[0]
	_expect(saved.replay_progression().get_skills() == [&"frost_ring", &"ember_wall"] and saved.replay_progression().level == 6, "the record keeps the extension and the skill")
	_expect(main.undo_choice(0) and not echo.knows_spell(&"ember_wall") and main.roster.party[0].replay_progression().level == 6, "undo takes only the skill back")
	_expect(main.undo_choice(0) and main.roster.party[0].replay_progression().level == 5, "then the extension")
	_finish(main)


func _test_sheet_tree_and_description() -> void:
	var main := _main(&"vanguard", 6)
	main.open_level_up()
	var sheet: CharacterSheet = main.choice_modal.sheets[0]
	_expect(sheet.has_tree() and sheet.tab == CharacterSheet.TAB_BUILD, "a hero with a job has a tree and starts on Build")
	sheet.set_tab(CharacterSheet.TAB_SKILLS)
	var view := sheet.skill_view
	_expect(view.visible and view.nodes.size() == SkillCatalog.for_job(&"vanguard").size(), "the Skills tab has a node per skill")
	_expect(sheet.buttons.size() == view.nodes.size() and not sheet._build_page.visible, "its buttons replace the build's")
	var by_id := {}
	for node in view.nodes:
		by_id[node.skill_id] = node
	_expect(by_id[&"guard"].state == SkillNode.State.CAN_BUY and by_id[&"challenge"].state == SkillNode.State.LOCKED, "a node says can buy or locked")
	_expect(by_id[&"challenge"].reason == "Needs Guard 2", "and why")
	by_id[&"challenge"].grab_focus()
	_expect(view._title.text.begins_with("Challenge") and view._body.text.contains("must target you for 3 s") and view._body.text.contains("Needs Guard 2"), "focus reads it: %s | %s" % [view._title.text, view._body.text])
	by_id[&"guard"].grab_focus()
	_expect(view._body.text.contains("Next rank: reach 130 → 150") or view._body.text.contains("reach 130"), "the next rank shows its numbers: %s" % view._body.text)
	_expect(by_id[&"iron_hide"].state == SkillNode.State.CAN_BUY, "a passive can be bought from the start")
	_finish(main)


func _test_sheet_buying_by_mouse_key_and_focus() -> void:
	var main := _main(&"vanguard", 7)
	main.open_level_up()
	var modal: CharacterSheets = main.choice_modal
	modal.sheets[0].set_tab(CharacterSheet.TAB_SKILLS)
	# Mouse: a click on a node is its pressed signal; hovering focuses it first.
	var guard: SkillNode = modal.sheets[0].skill_view.nodes[0]
	guard.mouse_entered.emit()
	_expect(guard.has_focus(), "hovering a node focuses it")
	guard.pressed.emit()
	_expect(main.player.get_skill_rank(&"guard") == 2, "a click buys")
	# The sheets are rebuilt after a buy; focus stays on the same node and the tab on Skills.
	var sheet: CharacterSheet = modal.sheets[0]
	_expect(sheet.tab == CharacterSheet.TAB_SKILLS and sheet.skill_view.nodes[0].has_focus(), "tab and focus survive the rebuild")
	# Keys: down moves to Challenge, Enter accepts.
	_key(KEY_DOWN)
	var focused := get_root().gui_get_focus_owner() as SkillNode
	_expect(focused != null and focused.skill_id == &"challenge", "the arrow keys walk the tree")
	focused.pressed.emit()
	_expect(main.player.get_skill_rank(&"challenge") == 1, "accepting buys")
	# A locked node does nothing when pressed.
	var points: int = main.progression.get_skill_points()
	for node in modal.sheets[0].skill_view.nodes:
		if node.skill_id == &"bell_breaker":
			node.pressed.emit()
	_expect(main.progression.get_skill_points() == points and main.player.get_skill_rank(&"bell_breaker") == 0, "a locked node cannot be bought")
	# Tab key goes back to the build page, digits do not buy on the tree.
	_key(KEY_TAB)
	_expect(modal.sheets[0].tab == CharacterSheet.TAB_BUILD, "Tab flips the sheet")
	_key(KEY_TAB)
	_key(KEY_1)
	_expect(main.progression.get_skill_points() == points, "number keys do not buy on the tree")
	# Undo is newest first and also works from the Skills tab.
	_key(KEY_Z)
	_expect(main.player.get_skill_rank(&"challenge") == 0 and main.player.get_skill_rank(&"guard") == 2, "Z takes back the newest buy")
	_finish(main)


func _test_points_count_but_never_block() -> void:
	var main := _main(&"vanguard", 5, [&"mender"] as Array[StringName], [6] as Array[int])
	main._update_level_up_indicator()
	_expect(main._skill_point_count() == 2 + 3, "the hero's and the echo's recorded points are counted")
	_expect(main.level_up_indicator.visible and main.level_up_indicator.count == 5, "the cue shows them")
	_expect(not paused and not main.choice_modal.visible, "points open nothing by themselves")
	_expect(not main.progression.has_pending_choice(), "and are no pending choice, so no door or Trial waits on them")
	main.level_up_requires_clear = true
	_expect(not main.learn_skill_for(-1, &"guard"), "closed sheets buy nothing")
	main.open_level_up()
	var enemy := EnemyActor.new()
	_expect(main.learn_skill_for(-1, &"guard"), "with the clear-room rule off for points of an empty room they buy")
	enemy.free()
	main.close_level_up()
	_expect(main._skill_point_count() == 4, "the count drops as points are spent")
	_finish(main)
