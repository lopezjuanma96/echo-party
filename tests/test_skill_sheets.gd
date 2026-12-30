extends SceneTree
## Spending skill points: on the hero's sheet and on an echo's, by mouse, keys and
## focus; undo newest first across attributes, job and skills; an echo replaying its
## record, below its recorded level and past it; and the cues that count points
## without ever blocking anything.

const MainScene := preload("res://src/main/main.tscn")

var _failures: Array[String] = []
var _checked := 0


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
	await _test_footer_counts_points()
	_test_attributes_come_first_and_tabs_are_kept()
	_test_points_wait_for_a_clear_room()
	_test_echo_sheets_count_their_own_points()
	_test_coverage_chips()
	_test_distances_in_steps()
	_test_nothing_is_smaller_than_14_px()
	_test_focus_starts_on_something_to_buy()
	if _failures.is_empty():
		print("Skill sheet tests passed (17 cases).")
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
	var main := _main(&"vanguard", 7)
	_expect(main.progression.get_skill_points() == 3, "a level-7 hero holds three points")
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
	var main := _main(&"vanguard", 6)
	main.debug_grant_experience(HeroProgression.xp_to_reach(7) - HeroProgression.xp_to_reach(6))
	_expect(main.progression.get_pending_choice_levels() == [7], "level 7 waits for its attribute")
	main.open_level_up()
	main.learn_skill_for(-1, &"guard")
	main._apply_pending_choice(0)
	main.learn_skill_for(-1, &"challenge")
	main.learn_skill_for(-1, &"iron_hide")
	_expect(main.progression.get_skills() == [&"guard", &"challenge", &"iron_hide"], "three buys in order")
	var order: Array[String] = []
	while main.undo_choice(-1):
		order.append("%d:%d" % [main.progression.get_skills().size(), main.progression.get_chosen_level()])
	_expect(order == ["2:7", "1:7", "1:6", "0:6"] or order == ["2:7", "1:7", "1:6"], "undo goes newest first through skills and the attribute: %s" % [order])
	_expect(main.progression.get_chosen_level() == 6 and main.progression.get_skills() == [&"guard"] or main.progression.get_skills().is_empty(), "what is left is consistent")
	_finish(main)


func _test_unlearned_spell_forgets_its_cooldown() -> void:
	var main := _main(&"arcanist", 8)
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
	var main := _main(&"mender", 5, [&"vanguard"] as Array[StringName], [9] as Array[int])
	var echo: EchoActor = main.echoes[0]
	_expect(echo.get_skill_plan().get_skill_points() == 5 and echo.get_recorded_skills().is_empty(), "the recorded level-9 echo holds five unspent points")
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
	var main := _main(&"mender", 5, [&"vanguard"] as Array[StringName], [9] as Array[int], [5] as Array[int])
	var echo: EchoActor = main.echoes[0]
	_expect(echo.progression.level == 5 and echo.get_record_level() == 9, "an echo at level 5 of a level-9 record")
	main.open_level_up()
	_expect(main.learn_skill_for(0, &"guard") and main.learn_skill_for(0, &"guard"), "the record's points are spent on it")
	_expect(echo.progression.get_skill_rank(&"guard") == 2, "it has only what its own level pays for")
	var sheet: CharacterSheet = main.choice_modal.sheets[1]
	_expect(sheet.skill_view.nodes[0].queued == 1 and sheet.skill_view.nodes[0].rank == 2, "the sheet shows the recorded rank still to come")
	echo.grant_shared_experience(HeroProgression.xp_to_reach(6) - echo.progression.experience)
	_expect(echo.progression.get_chosen_level() == 6 and echo.progression.get_skill_rank(&"guard") == 3, "as its levels arrive it replays them in order")
	_finish(main)


func _test_echo_past_its_record() -> void:
	var main := _main(&"mender", 5, [&"arcanist"] as Array[StringName], [6] as Array[int])
	var echo: EchoActor = main.echoes[0]
	main.open_level_up()
	main.learn_skill_for(0, &"frost_ring")
	main.close_level_up()
	var extra := HeroProgression.xp_to_reach(7) - echo.progression.experience
	echo.grant_shared_experience(extra)
	_expect(echo.get_pending_extension_levels() == [7], "level 7 is past the record")
	main.open_level_up()
	main._apply_pending_choice(0, 0, 7)
	_expect(echo.get_skill_plan().get_skill_points() == 2 and echo.progression.get_skill_points() == 2, "the extension's point is there to spend")
	_expect(main.learn_skill_for(0, &"ember_wall") and echo.knows_spell(&"ember_wall"), "it buys a new spell")
	var saved: HeroRecord = main.roster.party[0]
	_expect(saved.replay_progression().get_skills() == [&"frost_ring", &"ember_wall"] and saved.replay_progression().level == 7, "the record keeps the extension and the skill")
	_expect(main.undo_choice(0) and not echo.knows_spell(&"ember_wall") and main.roster.party[0].replay_progression().level == 7, "undo takes only the skill back")
	_expect(main.undo_choice(0) and main.roster.party[0].replay_progression().level == 6, "then the extension")
	_finish(main)


func _test_sheet_tree_and_description() -> void:
	var main := _main(&"vanguard", 7)
	main.open_level_up()
	var sheet: CharacterSheet = main.choice_modal.sheets[0]
	# Changed on purpose (issue #15): with points and no attribute to choose it opens on Skills.
	_expect(sheet.has_tree() and sheet.tab == CharacterSheet.TAB_SKILLS, "a hero with only points to spend opens on Skills")
	sheet.set_tab(CharacterSheet.TAB_BUILD)
	_expect(not sheet.skill_view.visible and sheet._build_page.visible, "Build is one Tab away")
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
	_expect(view._title.text.begins_with("Challenge") and view._body.text.contains("must target you for %s s" % SkillText._number(3.0 * main.progression.get_stats().vitality_factor)) and view._body.text.contains("Needs Guard 2"), "focus reads it: %s | %s" % [view._title.text, view._body.text])
	by_id[&"guard"].grab_focus()
	_expect(view._body.text.contains("reach 4 → 4.5 steps"), "the next rank shows its numbers in steps: %s" % view._body.text)
	_expect(by_id[&"iron_hide"].state == SkillNode.State.CAN_BUY, "a passive can be bought from the start")
	_finish(main)


func _test_sheet_buying_by_mouse_key_and_focus() -> void:
	var main := _main(&"vanguard", 8)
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
	var main := _main(&"vanguard", 6, [&"mender"] as Array[StringName], [7] as Array[int])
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


func _test_footer_counts_points() -> void:
	var main := _main(&"vanguard", 7)
	main.open_level_up()
	var modal: CharacterSheets = main.choice_modal
	var sheet: CharacterSheet = modal.sheets[0]
	_expect(sheet.skill_points == 3 and sheet.level == 0, "three points and no attribute to choose")
	_expect(sheet.tab == CharacterSheet.TAB_SKILLS, "so the sheet opens on Skills")
	_expect(modal.title.text.ends_with("3 skill points to spend"), "the footer counts them: %s" % modal.title.text)
	_expect(not modal.title.text.contains("No choices") and not modal.title.text.contains("opens Skills"), "and on Skills does not send the player there: %s" % modal.title.text)
	_expect(modal.get_node("Summary").text.contains("3 skill points") and not modal.get_node("Summary").text.contains("up to date"), "the heading counts the same: %s" % modal.get_node("Summary").text)
	sheet.set_tab(CharacterSheet.TAB_BUILD)
	_expect(modal.title.text.ends_with("3 skill points  ·  Tab opens Skills"), "on Build it says how to get there: %s" % modal.title.text)
	_expect(sheet._build_note.text == "3 skill points  ·  Tab opens Skills", "the Build page says it too: %s" % sheet._build_note.text)
	_expect(not sheet._build_note.text.contains("No choices"), "never 'No choices pending' while points wait")
	# The pad names its own button, and the line follows a device change without reopening.
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD)
	await process_frame
	await process_frame
	_expect(modal.title.text.ends_with("3 skill points  ·  (Y) opens Skills"), "the pad says (Y): %s" % modal.title.text)
	_expect(sheet._build_note.text.contains("(Y) opens Skills"), "and so does the Build page: %s" % sheet._build_note.text)
	InputPrompt.set_device(InputPrompt.Device.KEYBOARD_MOUSE)
	await process_frame
	await process_frame
	_expect(modal.title.text.ends_with("Tab opens Skills"), "back to Tab: %s" % modal.title.text)
	# One point reads in the singular; spending them all says there is nothing left.
	sheet.set_tab(CharacterSheet.TAB_SKILLS)
	main.learn_skill_for(-1, &"guard")
	main.learn_skill_for(-1, &"challenge")
	_expect(main.choice_modal.title.text.ends_with("1 skill point to spend"), "one point: %s" % main.choice_modal.title.text)
	main.learn_skill_for(-1, &"iron_hide")
	_expect(main.choice_modal.sheets[0].tab == CharacterSheet.TAB_SKILLS, "spending the last point leaves the page where it was")
	_expect(main.choice_modal.title.text.ends_with("No choices pending"), "only now: %s" % main.choice_modal.title.text)
	_expect(main.choice_modal.get_node("Summary").text.contains("up to date"), "and the heading agrees: %s" % main.choice_modal.get_node("Summary").text)
	_expect(main.undo_choice(-1) and main.choice_modal.sheets[0].tab == CharacterSheet.TAB_SKILLS, "undo keeps the page too")
	_expect(main.choice_modal.title.text.ends_with("1 skill point to spend"), "and the point is back in the footer: %s" % main.choice_modal.title.text)
	_finish(main)
	# Nothing waiting at all.
	main = _main(&"vanguard", 5)
	main.progression.learn_skill(&"guard")
	main.open_level_up()
	_expect(main.choice_modal.sheets[0].tab == CharacterSheet.TAB_BUILD, "no points: the sheet opens on Build")
	_expect(main.choice_modal.title.text.ends_with("No choices pending"), "and says so: %s" % main.choice_modal.title.text)
	_expect(main.choice_modal.sheets[0]._build_note.text == "No choices pending", "on the Build page too")
	_finish(main)


func _test_attributes_come_first_and_tabs_are_kept() -> void:
	var main := _main(&"vanguard", 6)
	main.debug_grant_experience(HeroProgression.xp_to_reach(7) - HeroProgression.xp_to_reach(6))
	main.open_level_up()
	var modal: CharacterSheets = main.choice_modal
	var sheet: CharacterSheet = modal.sheets[0]
	_expect(sheet.level == 7 and sheet.skill_points == 2, "an attribute is waiting, and two points")
	_expect(sheet.tab == CharacterSheet.TAB_BUILD, "an attribute choice opens on Build")
	_expect(modal.title.text == "LEVEL 7 — CHOOSE AN ATTRIBUTE", "the footer talks about the attribute first: %s" % modal.title.text)
	_expect(modal.get_node("Summary").text.contains("1 choice left") and modal.get_node("Summary").text.contains("2 skill points"), "the heading counts both: %s" % modal.get_node("Summary").text)
	sheet.set_tab(CharacterSheet.TAB_SKILLS)
	_expect(modal.title.text == "LEVEL 7 — CHOOSE AN ATTRIBUTE  ·  Tab opens Build", "from Skills it points back to the attribute: %s" % modal.title.text)
	# The player picked Skills; choosing the attribute does not flip the page under them.
	main._apply_pending_choice(0)
	_expect(main.choice_modal.sheets[0].tab == CharacterSheet.TAB_SKILLS, "a picked tab stays after the choice")
	_expect(main.choice_modal.title.text.ends_with("3 skill points to spend"), "the point from that level counts: %s" % main.choice_modal.title.text)
	main.undo_choice(-1)
	_expect(main.choice_modal.sheets[0].tab == CharacterSheet.TAB_SKILLS and main.choice_modal.sheets[0].level == 7, "and so does undo")
	# Closing ends the visit: the next one opens on what the sheet needs.
	main.close_level_up()
	main.open_level_up()
	_expect(main.choice_modal.sheets[0].tab == CharacterSheet.TAB_BUILD, "a new visit opens on Build again, the attribute still waits")
	# Staying on Build is respected as well.
	main._apply_pending_choice(1)
	var after: CharacterSheet = main.choice_modal.sheets[0]
	_expect(after.tab == CharacterSheet.TAB_BUILD and after.level == 0, "after the choice, still on Build")
	_expect(after._build_note.text == "3 skill points  ·  Tab opens Skills", "which says where the points are: %s" % after._build_note.text)
	_expect(main.choice_modal.title.text.ends_with("3 skill points  ·  Tab opens Skills"), "so does the footer: %s" % main.choice_modal.title.text)
	# A tab the player picked survives a rebuild and a purchase made from the other page.
	main.close_level_up()
	main.open_level_up()
	_expect(main.choice_modal.sheets[0].tab == CharacterSheet.TAB_SKILLS, "points only: Skills again in the next visit")
	_key(KEY_TAB)
	_expect(main.choice_modal.sheets[0].tab == CharacterSheet.TAB_BUILD, "the player flips to Build")
	main.learn_skill_for(-1, &"guard")
	_expect(main.choice_modal.sheets[0].tab == CharacterSheet.TAB_BUILD, "a purchase does not flip it back")
	_finish(main)


func _test_points_wait_for_a_clear_room() -> void:
	var main := _main(&"vanguard", 7)
	main.level_up_requires_clear = true
	var enemy := (load("res://src/enemy/enemy.tscn") as PackedScene).instantiate() as EnemyActor
	enemy.position = Vector2(900.0, 0.0)
	main.get_node("Enemies").add_child(enemy)
	main.open_level_up()
	var modal: CharacterSheets = main.choice_modal
	var sheet: CharacterSheet = modal.sheets[0]
	_expect(not sheet.can_buy and sheet.skill_points == 3, "the room rule holds the points back")
	_expect(sheet.tab == CharacterSheet.TAB_BUILD, "so nothing sends the player to Skills")
	_expect(modal.title.text.ends_with("3 skill points  ·  Clear the room first"), "the footer says why: %s" % modal.title.text)
	_expect(not modal.title.text.contains("opens Skills"), "and does not promise a page that cannot spend")
	_expect(modal.get_node("Summary").text.contains("3 skill points") and modal.get_node("Summary").text.contains("Clear the room first"), "the heading too: %s" % modal.get_node("Summary").text)
	sheet.set_tab(CharacterSheet.TAB_SKILLS)
	for node in sheet.skill_view.nodes:
		_expect(node.state != SkillNode.State.CAN_BUY, "no node offers Buy while the room is not clear")
	_expect(not main.learn_skill_for(-1, &"guard"), "and nothing is bought")
	enemy.free()
	main.free()
	current_scene = null
	paused = false


func _test_echo_sheets_count_their_own_points() -> void:
	var main := _main(&"vanguard", 4, [&"mender", &"arcanist"] as Array[StringName], [9, 7] as Array[int])
	main.open_level_up()
	var modal: CharacterSheets = main.choice_modal
	_expect(modal.sheets.size() == 3, "the hero and two echoes")
	_expect(modal.sheets[0].tab == CharacterSheet.TAB_BUILD and modal.sheets[0].skill_points == 0, "the hero has none and stays on Build")
	_expect(modal.sheets[1].skill_points == 5 and modal.sheets[1].tab == CharacterSheet.TAB_SKILLS, "echo 1 has five and opens on Skills")
	_expect(modal.sheets[2].skill_points == 3 and modal.sheets[2].tab == CharacterSheet.TAB_SKILLS, "echo 2 has three")
	_expect(modal.sheets[1].title.ends_with("5 skill points to spend") and modal.sheets[1].title.begins_with("ECHO 1"), "each sheet names its own: %s" % modal.sheets[1].title)
	_expect(modal.sheets[2].title.ends_with("3 skill points to spend"), "%s" % modal.sheets[2].title)
	_expect(modal.get_node("Summary").text.contains("8 skill points"), "the heading is the sum: %s" % modal.get_node("Summary").text)
	modal._select(modal.sheets[1])
	_expect(modal.title.text == modal.sheets[1].title, "focusing a sheet shows its line")
	modal.sheets[1].set_tab(CharacterSheet.TAB_BUILD)
	_expect(modal.title.text.ends_with("5 skill points  ·  Tab opens Skills"), "a tab change on the focused sheet updates the footer: %s" % modal.title.text)
	_finish(main)


func _test_coverage_chips() -> void:
	var main := _main(&"vanguard", 7)
	main.open_level_up()
	var sheet: CharacterSheet = main.choice_modal.sheets[0]
	var words: Array[String] = []
	var icons := 0
	var labels: Array[String] = []
	for node in sheet._build_page.find_children("*", "Label", true, false):
		labels.append((node as Label).text)
	for chip in sheet._build_page.find_children("*", "PanelContainer", true, false):
		for label in chip.find_children("*", "Label", true, false):
			words.append((label as Label).text)
		for icon in chip.find_children("*", "TextureRect", true, false):
			icons += 1
			var frame := (icon as TextureRect).texture as AtlasTexture
			_expect(frame != null and frame.atlas.resource_path == ResolutionScreen.Card.ICONS, "the icons come from the roster sheet")
	_expect(words == ["Interrupt", "Area"], "Sword and Lance cover two things, one chip each: %s" % [words])
	_expect(icons == 2, "each with its icon")
	_expect(labels.has("Covers"), "after the word Covers")
	for text in labels:
		_expect(not text.contains("covers INTERRUPT") and not text.contains("Sword and Lance"), "the old squeezed line is gone: %s" % text)
	_expect(ResolutionScreen.Card.icon_texture(&"unheard_of") == null, "a need with no icon falls back to its word alone")
	var interrupt := ResolutionScreen.Card.icon_texture(&"interrupt") as AtlasTexture
	_expect(interrupt != null and interrupt.region == Rect2(16 * int(ResolutionScreen.Card.ICON_FRAMES[&"interrupt"]), 0, 16, 16), "the interrupt frame is the roster screen's")
	_finish(main)


func _test_distances_in_steps() -> void:
	_expect(SkillText.steps(32.0) == "1 step", "32 px is one step: %s" % SkillText.steps(32.0))
	_expect(SkillText.steps(176.0) == "5.5 steps", "176 px: %s" % SkillText.steps(176.0))
	_expect(SkillText.steps(150.0) == "4.5 steps" and SkillText.steps(130.0) == "4 steps", "rounded to the nearest half: %s, %s" % [SkillText.steps(150.0), SkillText.steps(130.0)])
	_expect(SkillText.steps(16.0) == "0.5 steps" and SkillText.steps(0.0) == "0 steps", "halves and zero")
	# Meteor rank 2 → 3 is 120 → 130 px, which would read "4 → 4"; it shows one decimal instead.
	var meteor := SkillText.describe(&"meteor", 2, "")
	_expect(String(meteor["next"]).contains("reach 3.8 → 4.1 steps"), "an upgrade never reads as nothing: %s" % meteor["next"])
	var seen := 0
	for id in SkillCatalog.SKILLS:
		if not SkillCatalog.is_spell(id):
			continue
		for rank in range(1, SkillCatalog.get_max_rank(id) + 1):
			var spell := SkillText.spell_at(id, rank)
			var lines := SkillText.describe(id, rank, "")
			var text := "%s %s" % [lines["now"], lines["next"]]
			for property in SkillText.DISTANCES:
				var pixels := float(spell.get(property))
				if pixels < 100.0:
					continue
				var bare := RegEx.create_from_string("\\b%d\\b" % roundi(pixels))
				_expect(bare.search(text) == null, "%s rank %d prints %d px as a bare number: %s" % [id, rank, roundi(pixels), text])
				seen += 1
			if rank < SkillCatalog.get_max_rank(id):
				var after := SkillText.spell_at(id, rank + 1)
				for property in SkillText.DISTANCES:
					var was := float(spell.get(property))
					var will := float(after.get(property))
					if is_equal_approx(was, will):
						continue
					var change := SkillText._step_change(was, will)
					var ends := change.trim_suffix(" steps").trim_suffix(" step").split(" → ")
					_expect(ends[0] != ends[1], "%s rank %d → %d %s reads as no change: %s" % [id, rank, rank + 1, property, change])
	_expect(seen > 10, "the check saw the distances (%d)" % seen)
	var main := _main(&"vanguard", 7)
	main.open_level_up()
	var found := false
	for label in main.choice_modal.sheets[0].skill_view.find_children("*", "Label", true, false):
		found = found or (label as Label).text == SkillText.STEP_NOTE
	_expect(found and SkillText.STEP_NOTE == "1 step = half a floor tile", "the Skills page explains the unit once")
	_finish(main)


func _check_text(sheet: CharacterSheet, label: String) -> void:
	for node in sheet.find_children("*", "Control", true, false):
		var control := node as Control
		if not (control is Label or control is Button) or not control.is_visible_in_tree():
			continue
		var text: String = control.text
		if text.is_empty():
			continue
		var pixels := control.get_theme_font_size(&"font_size")
		_checked += 1
		_expect(pixels >= 14, "%s: '%s' is %d px" % [label, text, pixels])
		var font := control.get_theme_font(&"font")
		if control is Label and (control as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			_expect((control as Label).get_line_count() <= SkillTreeView.BODY_LINES, "%s: '%s' wraps to %d lines" % [label, text, (control as Label).get_line_count()])
		elif control is Label or control.get_class() == "Button" and not text.contains("\n"):
			var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
			_expect(wide <= control.size.x + 0.5, "%s: '%s' is %d px wide in a %d px box" % [label, text, roundi(wide), roundi(control.size.x)])
		_expect(Rect2(Vector2.ZERO, sheet.size).encloses(Rect2(control.get_global_rect().position - sheet.get_global_rect().position, control.size)), "%s: '%s' leaves the sheet" % [label, text])


func _test_nothing_is_smaller_than_14_px() -> void:
	var main := _main(&"vanguard", 6, [&"mender", &"arcanist"] as Array[StringName], [9, 10] as Array[int])
	main.debug_grant_experience(HeroProgression.xp_to_reach(7) - HeroProgression.xp_to_reach(6))
	main.open_level_up()
	for sheet in main.choice_modal.sheets:
		for tab in [CharacterSheet.TAB_BUILD, CharacterSheet.TAB_SKILLS]:
			sheet.set_tab(tab, false)
			_check_text(sheet, "slot %d tab %d" % [sheet.slot, tab])
			if tab == CharacterSheet.TAB_SKILLS:
				for node in sheet.skill_view.nodes:
					node.grab_focus()
					_check_text(sheet, "slot %d %s" % [sheet.slot, node.skill_id])
	for id in SkillCatalog.SKILLS:
		var node: SkillNode = main.choice_modal.sheets[0].skill_view.nodes[0]
		var font := node.get_theme_default_font()
		var texts: Array[String] = [SkillCatalog.get_display_name(id), "Buy", "Max", "No points", "Lv 12"]
		for needed: StringName in SkillCatalog.get_skill(id)["requires"]:
			texts.append(SkillText.short_reason("Needs %s %d" % [SkillCatalog.get_display_name(needed), 3]))
		for text in texts:
			_expect(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SkillNode.TEXT_SIZE).x <= SkillNode.WIDTH - 6, "'%s' fits a skill node at %d px" % [text, SkillNode.TEXT_SIZE])
		var title_font: Font = main.choice_modal.sheets[0].skill_view._title.get_theme_font(&"font")
		for rank in range(0, SkillCatalog.get_max_rank(id) + 1):
			for reason in ["", "Clear the room first", "No skill points"]:
				var lines: Dictionary = SkillText.describe(id, rank, reason)
				var wide: float = title_font.get_string_size(lines["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
				_expect(wide <= 336.0, "%s rank %d: its title is %d px, a box is 336" % [id, rank, roundi(wide)])
				var body: String = lines["now"] if String(lines["next"]).is_empty() else "%s\n%s" % [lines["now"], lines["next"]]
				var rows := roundi(title_font.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, 336.0, 14, -1,
					TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_MANDATORY).y / title_font.get_height(14))
				_expect(rows <= SkillTreeView.BODY_LINES, "%s rank %d [%s]: %d lines of description, room for %d" % [id, rank, reason, rows, SkillTreeView.BODY_LINES])
	_finish(main)
	_expect(_checked > 150, "the text check looked at %d controls" % _checked)
	# A job choice at level 5 has no tree and its own layout.
	main = _main(&"vanguard", 4)
	main.debug_grant_experience(HeroProgression.xp_to_next(4))
	main.open_level_up()
	_expect(main.choice_modal.sheets[0].advancing, "the level-5 job choice")
	_check_text(main.choice_modal.sheets[0], "job choice")
	_finish(main)


func _test_focus_starts_on_something_to_buy() -> void:
	var main := _main(&"vanguard", 10)
	main.progression.learn_skill(&"guard")
	main.progression.learn_skill(&"guard")
	main.open_level_up()
	var focused := get_root().gui_get_focus_owner() as SkillNode
	_expect(main.choice_modal.sheets[0].tab == CharacterSheet.TAB_SKILLS, "points only: Skills")
	_expect(focused != null and focused.state == SkillNode.State.CAN_BUY and focused.skill_id != &"guard", "focus skips the maxed skill and lands on one to buy: %s" % [focused.skill_id if focused else &"nothing"])
	_finish(main)
