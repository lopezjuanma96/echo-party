class_name HubController
extends Node2D
## The hub between runs, in the same `Main` scene as the rooms. It builds the hub
## room, its stations and figures, opens the screens they lead to, and hands the
## hero to the Gate. The game's rules stay where they were: the Echo Stones are the
## existing `ResolutionScreen`, saving is `Main._save_progress`, a run begins with
## `Main._begin_run`. `Main.hub_enabled` is off by default, so tests and scenarios
## that start a run directly never see any of this.

const DummyScene := preload("res://src/hub/training_dummy.tscn")
const FADE_SECONDS := 0.5
const MOVE_DISMISS_SPEED := 20.0
const INTERACT_ACTION := &"interact"
## The hub messages said on the short line at the foot of the screen.
const LINE_MESSAGES: Array[StringName] = [HubRules.MSG_NOTICE, HubRules.MSG_NEXT_STEP]

var main: Node2D
var active := false
var world: HubWorld
var spots: Array[HubSpot] = []
var dummy: TrainingDummy
## The latest run's account, kept for the board while this session lasts.
var summary: RunSummary
var run_seconds := 0.0
## {job_id, level} while the pedestal lends a job; empty otherwise.
var lent := {}
var prompt: HubPrompt
var summary_panel: RunSummaryPanel
var armoury: ArmouryScreen
var pedestal: PedestalPanel
var near: HubSpot

## True while the hero reads the run board: asking for the summary at its station.
var _reading_board := false
var _ui: CanvasLayer
var _fade: ColorRect
var _hint: HubLine
var _hint_revision := -1
var _lent_label: Label
var _candidate_note := ""
var _pending_summary: RunSummary
var _limits := {}
var _echo_stats := {}
var _baseline_unlocks: Array[StringName] = []
var _baseline_owned: Array[StringName] = []
var _baseline_clears := 0
var _flash := ""
var _flash_left := 0.0


func setup(new_main: Node2D) -> void:
	main = new_main
	name = "Hub"
	_ensure_interact_action()
	_ui = CanvasLayer.new()
	_ui.name = "HubUI"
	_ui.layer = 3
	add_child(_ui)
	prompt = HubPrompt.new()
	_ui.add_child(prompt)
	summary_panel = RunSummaryPanel.new()
	_ui.add_child(summary_panel)
	_hint = HubLine.new()
	_ui.add_child(_hint)
	_lent_label = _make_banner(Control.PRESET_CENTER_TOP, 44.0)
	pedestal = PedestalPanel.new()
	_ui.add_child(pedestal)
	armoury = ArmouryScreen.new()
	_ui.add_child(armoury)
	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.035, 0.09, 0.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui.add_child(_fade)
	armoury.wear_requested.connect(_on_wear_requested)
	armoury.closed.connect(_on_screen_closed)
	armoury.coverage_probe = _coverage_probe
	pedestal.lend_requested.connect(lend_job)
	pedestal.return_requested.connect(end_lend)
	pedestal.closed.connect(_on_screen_closed)
	summary_panel.dismissed.connect(_on_summary_dismissed)
	main.resolution_screen.closed.connect(_on_stones_closed)
	_take_baseline()


func _make_banner(preset: int, top: float) -> Label:
	var label := Label.new()
	label.theme = ArmouryScreen.THEME
	label.theme_type_variation = &"Caption"
	label.add_theme_font_size_override(&"font_size", 16)
	label.add_theme_color_override(&"font_color", Color("fff4d6"))
	label.add_theme_color_override(&"font_outline_color", Color("101226"))
	label.add_theme_constant_override(&"outline_size", 6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(preset)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.offset_top = top
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.visible = false
	_ui.add_child(label)
	return label


func _ensure_interact_action() -> void:
	if not InputMap.has_action(INTERACT_ACTION):
		InputMap.add_action(INTERACT_ACTION)
	if not InputMap.action_get_events(INTERACT_ACTION).is_empty():
		return
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	InputMap.action_add_event(INTERACT_ACTION, key)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	InputMap.action_add_event(INTERACT_ACTION, pad)


## The interact control of the device in use, as bound now.
func key_hint() -> String:
	return InputPrompt.label(INTERACT_ACTION)


# --- Arriving and leaving ---


## Wakes the new hero in the hub: from the title, or after a run ended. `arrival` is
## the run just finished, shown as a panel; the title passes none.
func enter(arrival: RunSummary = null) -> void:
	var tree := main.get_tree()
	active = true
	main.in_hub = true
	main._defeat_transition_pending = false
	tree.paused = false
	main.progression = HeroProgression.new()
	main._clear_loot()
	main.field_drops.clear()
	main._clear_transient_combat()
	main._defeated_echo_slots.clear()
	main.hud.reset_party()
	main.party_commander.address = PartyCommander.ADDRESS_ALL
	main.room_runner.reset()
	var player: CharacterBody2D = main.player
	player.reset_for_new_run(HubWorld.SPAWN)
	player.equipment = main.document.hero_equipment.duplicate()
	player.apply_progression(main.progression, true)
	player.suppress_combat_input_until_released()
	_end_lend_state()
	_hold_camera()
	_build_world()
	_refresh_spots()
	main._on_player_health_changed(player.health, player.max_health)
	main._on_player_weapon_changed(player.get_selected_weapon_id())
	main._update_progression_hud()
	main._update_ability_hud()
	main._update_run_hud()
	main._update_trial_hud()
	if arrival != null:
		summary = arrival
		_show_summary()
		_refresh_spots()
	_fade.color.a = 1.0
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_fade, "color:a", 0.0, FADE_SECONDS)


## The hub ends because a run begins, or the scene is about to go.
func leave() -> void:
	if not active:
		return
	_end_lend_state()
	active = false
	main.hub_notice = ""
	main.in_hub = false
	near = null
	main.player.interact_in_reach = false
	prompt.clear()
	summary_panel.hide()
	_reading_board = false
	_hint.hide()
	_lent_label.hide()
	_release_camera()
	_free_world()
	main.get_node("HUD/RunStatus").show()
	_fade.color.a = 0.0


## The pause menu's "Quit to title" in the hub: nothing is lost, so save and go.
func leave_for_title() -> void:
	end_lend()
	save()
	leave()


func _hold_camera() -> void:
	var camera := main.player.get_node("Camera2D") as Camera2D
	if _limits.is_empty():
		_limits = {"left": camera.limit_left, "top": camera.limit_top, "right": camera.limit_right, "bottom": camera.limit_bottom}
	camera.limit_left = int(HubWorld.VIEW.position.x)
	camera.limit_top = int(HubWorld.VIEW.position.y)
	camera.limit_right = int(HubWorld.VIEW.end.x)
	camera.limit_bottom = int(HubWorld.VIEW.end.y)
	camera.reset_smoothing()


func _release_camera() -> void:
	if _limits.is_empty():
		return
	var camera := main.player.get_node("Camera2D") as Camera2D
	camera.limit_left = _limits["left"]
	camera.limit_top = _limits["top"]
	camera.limit_right = _limits["right"]
	camera.limit_bottom = _limits["bottom"]
	_limits = {}


func _build_world() -> void:
	_free_world()
	world = HubWorld.new()
	world.name = "HubWorld"
	add_child(world)
	dummy = DummyScene.instantiate() as TrainingDummy
	dummy.position = HubWorld.POSITIONS[&"dummy"] + Vector2(0.0, -6.0)
	dummy.name = "TrainingDummy"
	world.add_child(dummy)


func _free_world() -> void:
	for spot in spots:
		if is_instance_valid(spot):
			spot.free()
	spots.clear()
	if is_instance_valid(world):
		world.free()
	world = null
	dummy = null


## Rebuilds everything that stands in the hub from the roster and the save: the
## stations that exist now, the party's echoes, the memorial statues, the fallen.
func _refresh_spots() -> void:
	if not active or world == null:
		return
	for spot in spots:
		spot.free()
	spots.clear()
	var roster: Roster = main.roster
	for id in HubRules.stations(roster, summary != null and not summary_panel.visible):
		_add_station(id)
	for index in mini(roster.party.size(), HubWorld.PARTY_POSITIONS.size()):
		var record := roster.party[index]
		var spot := _add_spot(HubSpot.KIND_ECHO, StringName("echo:%s" % record.runtime_id), HubWorld.PARTY_POSITIONS[index], 70.0,
			"Echo %d · %s" % [index + 1, record.display_name], _short_label(record))
		spot.record = record
		spot.show_figure("echo_" + String(record.replay_progression().get_job_id()), Color(1, 1, 1, 0.92))
	for index in mini(roster.memorial.size(), HubWorld.MEMORIAL_POSITIONS.size()):
		var record := roster.memorial[index]
		var spot := _add_spot(HubSpot.KIND_STATUE, StringName("statue:%s" % record.runtime_id), HubWorld.MEMORIAL_POSITIONS[index], 70.0,
			"%s — remembered" % record.display_name, _short_label(record))
		spot.record = record
		spot.show_figure("echo_" + String(record.replay_progression().get_job_id()), Color(0.62, 0.6, 0.78, 1.0))
	if roster.candidate != null:
		var record := roster.candidate
		var spot := _add_spot(HubSpot.KIND_FALLEN, &"fallen", HubWorld.FALLEN_POSITION, 80.0,
			"%s — fallen" % record.display_name, "%s · waiting" % record.display_name)
		spot.record = record
		spot.show_figure("echo_" + String(record.replay_progression().get_job_id()), HubSpot.PALE)
	var info := gate_info()
	# One mark at a time: the Echo Stones while someone waits for a place, else the Gate.
	var target := HubRules.next_target(roster)
	world.guide_gate = bool(info["open"]) and target == HubRules.STATION_GATE
	world.guide_stones = target == HubRules.STATION_STONES
	for spot in spots:
		if spot.kind == HubSpot.KIND_GATE:
			spot.open = bool(info["open"])
	_update_banners()


func _short_label(record: HeroRecord) -> String:
	var build: HeroProgression = record.replay_progression()
	return "%s · %s %d" % [record.display_name, JobCatalog.get_display_name(build.get_job_id()), build.level]


func _add_station(id: StringName) -> void:
	var names := {
		HubSpot.KIND_GATE: ["The Gate", "GATE"],
		HubSpot.KIND_STONES: ["Echo Stones", "ECHO STONES"],
		HubSpot.KIND_ARMOURY: ["Armoury", "ARMOURY"],
		HubSpot.KIND_DUMMY: ["Training Dummy", "TRAINING DUMMY"],
		HubSpot.KIND_PEDESTAL: ["Lending Pedestal", "LENDING PEDESTAL"],
		HubSpot.KIND_BOARD: ["Run Board", "LAST RUN"],
	}
	var radii := {HubSpot.KIND_GATE: 120.0, HubSpot.KIND_STONES: 118.0, HubSpot.KIND_ARMOURY: 100.0,
		HubSpot.KIND_DUMMY: 96.0, HubSpot.KIND_PEDESTAL: 84.0, HubSpot.KIND_BOARD: 84.0}
	var entry: Array = names[id]
	_add_spot(id, id, HubWorld.POSITIONS[id], float(radii[id]), entry[0], entry[1])


func _add_spot(kind: StringName, id: StringName, at: Vector2, radius: float, title: String, label_text: String) -> HubSpot:
	var spot := HubSpot.new()
	spot.position = at
	spot.radius = radius
	world.add_child(spot)
	spot.setup(kind, id, title, label_text)
	spots.append(spot)
	return spot


func get_spot(id: StringName) -> HubSpot:
	for spot in spots:
		if spot.spot_id == id:
			return spot
	return null


# --- Each frame ---


func _process(delta: float) -> void:
	if not active:
		_track_run(delta)
		return
	_flash_left = maxf(_flash_left - delta, 0.0)
	if screen_open():
		prompt.clear()
		_hint.show_line(false)
		return
	if summary_panel.visible and main.player.velocity.length() > MOVE_DISMISS_SPEED:
		summary_panel.input_seen()
	_update_near()
	if _hint_revision != InputPrompt.revision:
		_update_banners()


func _input(event: InputEvent) -> void:
	if not active or not summary_panel.visible:
		return
	if (event is InputEventKey and event.pressed and not event.echo) \
			or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventJoypadButton and event.pressed):
		summary_panel.input_seen()


func _update_near() -> void:
	var best: HubSpot
	var best_distance := INF
	var at: Vector2 = main.player.global_position
	for spot in spots:
		var distance := at.distance_to(spot.global_position)
		if distance <= spot.radius and distance < best_distance:
			best = spot
			best_distance = distance
	# A station's prompt outranks the summary, so walking up to one puts the summary
	# away (the board keeps it). The spots are rebuilt then, so look again next frame.
	if best != null and summary_panel.visible and not _reading_board:
		near = null
		summary_panel.dismiss()
		return
	near = best
	main.player.interact_in_reach = near != null and near.interactive
	var shown := current_message()
	_hint.show_line(shown in LINE_MESSAGES)
	if near == null or shown != HubRules.MSG_STATION:
		prompt.clear()
		return
	var text := describe(near)
	if _flash_left > 0.0:
		text["body"] = "%s\n%s" % [_flash, text["body"]]
	prompt.present(text["title"], text["body"], text["action"], key_hint())


## What the prompt says for a spot: {title, body, action}.
func describe(spot: HubSpot) -> Dictionary:
	match spot.kind:
		HubSpot.KIND_GATE:
			var info := gate_info()
			return {"title": "The Gate", "body": HubRules.gate_text(info), "action": "Begin the run" if info["open"] else ""}
		HubSpot.KIND_STONES:
			var roster: Roster = main.roster
			var body := "Choose who comes along. Swap your party and the memorial any time."
			if roster.candidate != null:
				body = "%s has fallen and waits for a place. The Gate stays shut until they have one." % roster.candidate.display_name
			return {"title": "Echo Stones", "body": body, "action": "Open the Echo Stones"}
		HubSpot.KIND_ARMOURY:
			return {"title": "Armoury", "body": "Headwear, bodywear, footwear and weapons for you and each echo. Changes apply at once.", "action": "Open the Armoury"}
		HubSpot.KIND_DUMMY:
			return {"title": "Training Dummy", "body": "Strike it freely: attacks and spells work here. It never falls and gives nothing.\n%.0f damage per second · %d hits" % [dummy.get_dps(), dummy.hit_count] if dummy != null else "", "action": "Reset the counter"}
		HubSpot.KIND_PEDESTAL:
			var body := "Try a job at a level until you walk out of the hub. Nothing is saved."
			if not lent.is_empty():
				body = "Lent now: %s, level %d. %s" % [JobCatalog.get_display_name(lent["job_id"]), int(lent["level"]), body]
			return {"title": "Lending Pedestal", "body": body, "action": "Choose a job"}
		HubSpot.KIND_BOARD:
			return {"title": "Run Board", "body": summary.text() if summary != null else "No run yet.", "action": "Read it again"}
		_:
			return {"title": spot.title, "body": hero_card(spot.record, spot.kind), "action": "Open the Echo Stones"}


## Who a figure was, in a few lines: job and level, what they chose, what they wear.
func hero_card(record: HeroRecord, kind: StringName = &"") -> String:
	if record == null:
		return ""
	var build: HeroProgression = record.replay_progression()
	var counts := {}
	for choice in build.get_choices():
		if choice.has("attribute_id"):
			counts[choice["attribute_id"]] = int(counts.get(choice["attribute_id"], 0)) + 1
	var parts: Array[String] = []
	for attribute: String in counts:
		parts.append("%s ×%d" % [attribute.capitalize(), counts[attribute]])
	var lines: Array[String] = ["%s, level %d · %s" % [JobCatalog.get_display_name(build.get_job_id()), build.level, ", ".join(parts) if not parts.is_empty() else "no attributes chosen"]]
	var skills: Array[String] = []
	for skill_id in build.get_skills():
		skills.append(SkillCatalog.get_display_name(skill_id))
	if not skills.is_empty():
		lines.append("Skills: %s" % ", ".join(skills))
	lines.append("Wears: %s" % _worn_names(record.get_equipment(), build.get_job_id()))
	if kind == HubSpot.KIND_FALLEN:
		lines.append("Waiting for a place. Take them to the Echo Stones.")
	elif kind == HubSpot.KIND_STATUE:
		lines.append("Remembered. The Echo Stones can bring them back to the party.")
	return "\n".join(lines)


func _worn_names(equipment: HeroEquipment, job_id: StringName) -> String:
	var names: Array[String] = []
	for slot in EquipmentCatalog.ARMOUR_SLOTS:
		var item_id := equipment.get_armour(slot)
		names.append(EquipmentCatalog.get_display_name(item_id) if not item_id.is_empty() else "no %s piece" % EquipmentText.SLOT_NAMES[slot].to_lower())
	var set_id := equipment.get_weapon_set(job_id)
	if not set_id.is_empty():
		names.append(EquipmentCatalog.get_display_name(set_id))
	return ", ".join(names)


## The one hub message on screen now. A station's prompt comes first, then the run
## summary, then the next step, and a tip only when none of them has the floor. Every
## other piece of the hub asks here instead of deciding for itself.
func current_message() -> StringName:
	return HubRules.message(near != null and not _reading_board, summary_panel.visible, not main.hub_notice.is_empty(), _next_step_shows(), true)


## Whether a tip may show: tips ask for their turn through this.
func tip_may_show() -> bool:
	return current_message() == HubRules.MSG_TIP


func _next_step_shows() -> bool:
	return not next_step_line().is_empty() and not _tip_carries_next_step()


## The first-fall tip ends with the same next step, so while it is due or showing it
## stands in for the line instead of sitting beside it.
func _tip_carries_next_step() -> bool:
	return main.hud != null and main.hud.hints.wants(&"premise")


func next_step_line() -> String:
	return HubRules.next_step_line(main.roster, InputPrompt.for_action(INTERACT_ACTION))


func _update_banners() -> void:
	_hint_revision = InputPrompt.revision
	_hint.text = main.hub_notice if not main.hub_notice.is_empty() else next_step_line()
	_hint.show_line(active and not screen_open() and current_message() in LINE_MESSAGES)
	_lent_label.visible = not lent.is_empty()
	if not lent.is_empty():
		_lent_label.text = "Lent: %s, level %d · until you walk out of the hub" % [JobCatalog.get_display_name(lent["job_id"]), int(lent["level"])]
		_lent_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 44)


# --- Input from Main ---


func screen_open() -> bool:
	return (
		armoury.visible or pedestal.visible or main.resolution_screen.visible
		or main.choice_modal.visible or main.pause_menu.visible
	)


## Pausing is Main's, but Esc belongs to an open screen first.
func blocks_pause() -> bool:
	return armoury.visible or pedestal.visible


## True when the hub consumed the event: the interact key, and every echo command,
## which does nothing here.
func handle_input(event: InputEvent) -> bool:
	if not active:
		return false
	if event.is_action_pressed(INTERACT_ACTION) and not event.is_echo():
		if not screen_open() and not main.get_tree().paused:
			interact()
		return true
	for action in [&"address_previous", &"address_next", &"echo_focus", &"echo_regroup", &"echo_hold", &"echo_strategy"]:
		if event.is_action_pressed(action):
			return true
	return false


## Uses the station the hero stands at. False when there is none or it cannot be used.
func interact() -> bool:
	if not active or near == null or not near.interactive:
		return false
	match near.kind:
		HubSpot.KIND_GATE:
			return enter_gate()
		# The figures stand around the stones, so using one is asking for the same screen.
		HubSpot.KIND_STONES, HubSpot.KIND_ECHO, HubSpot.KIND_STATUE, HubSpot.KIND_FALLEN:
			open_stones()
		HubSpot.KIND_ARMOURY:
			open_armoury()
		HubSpot.KIND_DUMMY:
			dummy.reset_counter()
		HubSpot.KIND_PEDESTAL:
			open_pedestal()
		HubSpot.KIND_BOARD:
			if summary != null:
				_reading_board = true
				prompt.clear()
				_show_summary()
		_:
			return false
	return true


# --- Stations ---


func gate_info() -> Dictionary:
	return HubRules.gate(main.roster, main.encounter_director.encounter_id)


## Through the Gate: the run begins. A fallen hero without a place keeps it shut.
func enter_gate() -> bool:
	var info := gate_info()
	if not bool(info["open"]):
		_say("Still shut.")
		return false
	end_lend()
	_candidate_note = ""
	main._save_progress(false)
	main._begin_run()
	return true


## A screen is about to pause the game, so nothing else would take these away.
func _clear_floor() -> void:
	summary_panel.hide()
	_reading_board = false
	prompt.clear()
	_hint.show_line(false)


func open_stones() -> void:
	_clear_floor()
	var roster: Roster = main.roster
	var waiting: HeroRecord = roster.candidate
	main.resolution_screen.present(roster, {
		"hub": true,
		"title": "ECHO STONES",
		"summary": "Choose who comes along: swap your party and the memorial.",
		"waiting_summary": "%s has fallen and waits for a place." % waiting.display_name if waiting != null else "",
		"candidate_note": _candidate_note if waiting != null else "",
		"anchors": main.run_anchors,
		"encounter_id": main.encounter_director.encounter_id,
		"unlocks": main.unlocks,
		"trial_clears": main._total_trial_clears(),
	})
	main.get_tree().paused = true


## The summary opens with the hero's next step as its last line, only while someone
## really waits.
func _show_summary() -> void:
	var step := HubRules.needs_place(main.roster.candidate.display_name) if main.roster.candidate != null else ""
	summary_panel.show_summary(summary, step)


func _on_summary_dismissed() -> void:
	_reading_board = false
	_refresh_spots()


func _on_stones_closed() -> void:
	main.run_anchors = main.resolution_screen.anchors
	save()
	_resume_play()
	_refresh_spots()


func open_armoury() -> void:
	_clear_floor()
	armoury.present(armoury_people(), main.document.owned_equipment.duplicate())
	main.get_tree().paused = true


func open_pedestal() -> void:
	_clear_floor()
	pedestal.present(not lent.is_empty())
	main.get_tree().paused = true


func _on_screen_closed() -> void:
	_resume_play()
	_refresh_spots()


func _resume_play() -> void:
	main.get_tree().paused = false
	main.player.suppress_combat_input_until_released()


## One entry per person the Armoury dresses: the next hero, then each party echo.
func armoury_people() -> Array[Dictionary]:
	var people: Array[Dictionary] = [{
		"name": "You", "sub": "next hero", "job_id": &"",
		"equipment": main.document.hero_equipment.duplicate(),
	}]
	for record: HeroRecord in main.roster.party:
		var build: HeroProgression = record.replay_progression()
		people.append({
			"name": record.display_name,
			"sub": "%s Lv %d" % [JobCatalog.get_display_name(build.get_job_id()), build.level],
			"job_id": build.get_job_id(),
			"equipment": record.get_equipment(),
		})
	return people


## Puts a piece on `person` (0 is the hero), or takes the slot's armour off, and
## saves at once. False when the piece is not owned or does not fit.
func wear(person: int, slot: StringName, item_id: StringName) -> bool:
	var owned: Array[StringName] = main.document.owned_equipment
	if not item_id.is_empty() and not owned.has(item_id):
		return false
	if person == 0:
		var equipment: HeroEquipment = main.document.hero_equipment
		if not _apply_piece(equipment, slot, item_id):
			return false
		main.player.set_equipment(equipment.duplicate())
	else:
		if person - 1 >= main.roster.party.size():
			return false
		var record: HeroRecord = main.roster.party[person - 1]
		var equipment := record.get_equipment()
		if not _apply_piece(equipment, slot, item_id) or not main.roster.replace_record(record.runtime_id, record.with_equipment(equipment)):
			return false
	save()
	return true


func _apply_piece(equipment: HeroEquipment, slot: StringName, item_id: StringName) -> bool:
	if slot == ArmouryScreen.WEAPONS:
		return not item_id.is_empty() and equipment.set_weapon_set(item_id)
	return equipment.set_armour(slot, item_id)


func _on_wear_requested(person: int, slot: StringName, item_id: StringName) -> void:
	var worn := wear(person, slot, item_id)
	armoury.status = "Now wearing %s." % EquipmentCatalog.get_display_name(item_id) if worn and not item_id.is_empty() \
		else ("Taken off." if worn else "That cannot be worn.")
	armoury.refresh(armoury_people(), main.document.owned_equipment.duplicate())


## What a weapon set does to this run's Trial for an echo, in words.
func _coverage_probe(person: int, set_id: StringName) -> Array[String]:
	var lines: Array[String] = []
	if person <= 0 or person - 1 >= main.roster.party.size():
		return lines
	var needs := EncounterCatalog.get_needs(main.encounter_director.encounter_id)
	var party: Array[HeroRecord] = []
	party.assign(main.roster.party)
	var before: Dictionary = HubRules.party_coverage(party, needs)["covered"]
	var equipment := party[person - 1].get_equipment()
	equipment.set_weapon_set(set_id)
	party[person - 1] = party[person - 1].with_equipment(equipment)
	var after: Dictionary = HubRules.party_coverage(party, needs)["covered"]
	for need_value: Variant in needs:
		var need := StringName(need_value)
		if before.has(need) and not after.has(need):
			lines.append("✗ This run's Trial needs %s, and nobody would cover it." % EquipmentText.need_name(need))
		elif after.has(need) and not before.has(need):
			lines.append("✓ Covers the Trial need %s." % EquipmentText.need_name(need))
	return lines


## Persists the roster, equipment and anchors as they stand. A hero waiting for a
## place keeps the pending flag, exactly as the death save set it.
func save() -> bool:
	return main._save_progress(main.roster.candidate != null)


# --- Lending ---


## Fights as `job_id` at `level` until the hub is left. The saved hero, the roster
## and the save are not touched.
func lend_job(job_id: StringName, level: int) -> bool:
	var build: HeroProgression = main._build_scenario_progression(job_id, level)
	if build == null:
		return false
	var player: CharacterBody2D = main.player
	player.reset_for_new_run(player.global_position)
	player.apply_progression(build, true)
	lent = {"job_id": job_id, "level": level}
	_show_lent_hud(build)
	_update_banners()
	return true


## Puts the hero back as the new level-1 hero.
func end_lend() -> void:
	if lent.is_empty():
		return
	var player: CharacterBody2D = main.player
	_end_lend_state()
	player.reset_for_new_run(player.global_position)
	player.equipment = main.document.hero_equipment.duplicate()
	player.apply_progression(main.progression, true)
	main._update_progression_hud()
	main._on_player_weapon_changed(player.get_selected_weapon_id())
	main._on_player_health_changed(player.health, player.max_health)
	_update_banners()


func _end_lend_state() -> void:
	lent = {}


func _show_lent_hud(build: HeroProgression) -> void:
	var player: CharacterBody2D = main.player
	main.get_node("%Portrait").present(build.get_job_id())
	main.level_value.text = "Level %d" % build.level
	main.job_value.text = JobCatalog.get_display_name(build.get_job_id())
	main._on_player_weapon_changed(player.get_selected_weapon_id())
	main._on_player_health_changed(player.health, player.max_health)


# --- The run's account ---


func _take_baseline() -> void:
	_baseline_unlocks = main.unlocks.duplicate()
	_baseline_owned = main.document.owned_equipment.duplicate()
	_baseline_clears = main._total_trial_clears()


## A run is starting: reset the clock and start counting what each echo does.
func run_started() -> void:
	run_seconds = 0.0
	_echo_stats.clear()
	_take_baseline()
	for slot in main.echoes.size():
		var echo: EchoActor = main.echoes[slot]
		if not is_instance_valid(echo):
			continue
		_echo_stats[slot] = {"healing": 0.0, "casts": 0, "level": echo.progression.level}
		echo.spell_cast.connect(_on_echo_cast.bind(slot))


func _on_echo_cast(_spell_id: StringName, _resolution: Dictionary, slot: int) -> void:
	if _echo_stats.has(slot):
		_echo_stats[slot]["casts"] += 1


func _track_run(delta: float) -> void:
	if main._defeat_transition_pending:
		return
	run_seconds += delta
	for slot: int in _echo_stats:
		var echo: EchoActor = main.echoes[slot] if slot < main.echoes.size() else null
		if is_instance_valid(echo) and not echo.is_defeated:
			_echo_stats[slot]["healing"] = echo.total_healing_done
			_echo_stats[slot]["level"] = echo.progression.level


## Called as a run ends, before the party is freed: notes how it went. `outcome` is
## `RunSummary.OUTCOME_DEATH` or `OUTCOME_VICTORY`.
func snapshot_run(outcome: StringName, cause: String) -> void:
	var report := RunSummary.new()
	report.outcome = outcome
	report.hero_name = "Hero %d" % main.run_number
	var job_id: StringName = main.progression.get_job_id()
	report.job_name = JobCatalog.get_display_name(job_id) if job_id != HeroProgression.JOB_NOVICE else ""
	report.level = main.progression.level
	report.cause = cause
	report.room_count = RunPlan.total()
	report.room_number = clampi(main.room_runner.index + 1, 0, maxi(report.room_count, 1))
	report.seconds = run_seconds
	for slot in main.roster.party.size():
		var record: HeroRecord = main.roster.party[slot]
		var stats: Dictionary = _echo_stats.get(slot, {"healing": 0.0, "casts": 0, "level": record.replay_progression().level})
		var echo: EchoActor = main.echoes[slot] if slot < main.echoes.size() else null
		if is_instance_valid(echo) and not echo.is_defeated:
			stats["healing"] = echo.total_healing_done
			stats["level"] = echo.progression.level
		report.echoes.append({
			"name": record.display_name,
			"job": JobCatalog.get_display_name(record.replay_progression().get_job_id()),
			"level": int(stats["level"]),
			"survived": is_instance_valid(echo) and not echo.is_defeated and not main._defeated_echo_slots.has(slot),
			"healing": float(stats["healing"]),
			"casts": int(stats["casts"]),
		})
	report.unlocked = _unlocked_since_start()
	_pending_summary = report


func take_summary() -> RunSummary:
	var report := _pending_summary
	_pending_summary = null
	return report


func set_candidate_note(note: String) -> void:
	_candidate_note = note


func _unlocked_since_start() -> Array[String]:
	var gained: Array[String] = []
	for unlock_id: StringName in main.unlocks:
		if not _baseline_unlocks.has(unlock_id):
			gained.append(main._unlock_label(unlock_id))
	for item_id: StringName in main.document.owned_equipment:
		if not _baseline_owned.has(item_id):
			gained.append(EquipmentCatalog.get_display_name(item_id))
	if main._total_trial_clears() > _baseline_clears:
		gained.append("a Trial clear")
	return gained


func _say(text: String) -> void:
	_flash = text
	_flash_left = 2.5


## Run-only panels have nothing to show between runs.
func hide_run_panels() -> void:
	main.trial_panel.hide()
	main.trial_banner.hide()
	main.trial_report.hide()
	main.get_node("HUD/RunStatus").hide()


func _mcp_state() -> Dictionary:
	return {
		"active": active,
		"spots": spots.map(func(spot: HubSpot) -> String: return String(spot.spot_id)),
		"near": String(near.spot_id) if near != null else "",
		"prompt": prompt.get_text() if prompt.visible else "",
		"message": String(current_message()),
		"summary_visible": summary_panel.visible,
		"summary": summary.text() if summary != null else "",
		"lent": lent.duplicate(),
		"gate_open": bool(gate_info()["open"]),
		"armoury": armoury._mcp_state(),
		"dummy": dummy._mcp_state() if dummy != null else {},
		"run_seconds": run_seconds,
	}
