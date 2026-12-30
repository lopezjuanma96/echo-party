extends SceneTree

const MAIN := preload("res://src/main/main.tscn")
const CONFIG := "user://test_saves/hud.cfg"
const JOBS: Array[StringName] = [&"mender", &"arcanist"]
const NONE: Array[int] = []
const VIEW := Rect2(0, 0, 1280, 720)
## The middle of the court: the hero and what is fighting it. Compact keeps it free.
const COURT := Rect2(440, 270, 400, 180)
const MIN_TEXT := 13

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var main := MAIN.instantiate()
	main.party_slots = 2
	main.save_path = ""
	root.add_child(main)
	current_scene = main
	await _settings(main)
	await _party(main)
	await _trial(main)
	await _loot(main)
	await _matrix(main)
	await _weapons(main)
	main.free()
	if _failures.is_empty():
		print("HUD settings, party, hotbar, Trial and pickup layout passed.")
	else:
		for failure in _failures:
			push_error(failure)
	quit(0 if _failures.is_empty() else 1)


func _expect(ok: bool, description: String) -> void:
	if not ok:
		_failures.append(description)


## Headless frames are not paced, so several can pass without a physics step, and the
## panels then still have last step's sizes. Both kinds are waited for.
func _frames() -> void:
	for i in 2:
		await physics_frame
	for i in 4:
		await process_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _settings(main: Node) -> void:
	var hud: RunHud = main.hud
	await _frames()
	_expect(not hud.settings.full and hud.settings.size_index == 0 and hud.settings._path.is_empty(),
		"a headless run defaults to Compact and Auto in memory")
	_expect(hud.settings.ui_scale(0.736) > 1 and hud.settings.ui_scale(1.5) < 1,
		"Auto counteracts the real canvas magnification")
	_expect(hud.actions.spells[0].state == &"empty", "Novice has no spell")
	DirAccess.make_dir_recursive_absolute("user://test_saves")
	if FileAccess.file_exists(CONFIG):
		DirAccess.remove_absolute(CONFIG)
	hud.settings = HudSettings.new(CONFIG)
	var zoom: Vector2 = main.player.get_node("Camera2D").zoom
	_key(KEY_F10)
	_expect(hud.settings.full and main.experience_value.is_visible_in_tree(), "F10 expands the readout")
	main._pause_run()
	main.pause_menu.options_button.pressed.emit()
	_key(KEY_RIGHT)
	var restored := HudSettings.new(CONFIG)
	_expect(restored.full and restored.size_index == 1 and is_equal_approx(hud.ui_scale, 0.82)
		and main.player.get_node("Camera2D").zoom == zoom, "detail and size persist independently of camera")
	_key(KEY_DOWN)
	_key(KEY_LEFT)
	_expect(not HudSettings.new(CONFIG).full and paused, "menu detail changes persist without resuming")
	# Small, Normal, Large, Extra large, then round to Auto.
	_key(KEY_UP)
	for i in HudSettings.SIZES.size() - 1:
		_key(KEY_RIGHT)
	_expect(hud.settings.size_index == 0, "the HUD size row wraps from Extra large to Auto")
	main._resume_run()
	hud.settings = HudSettings.new("")
	DirAccess.remove_absolute(CONFIG)
	_expect(HudSettings.SIZES.back() == "Extra large" and is_equal_approx(HudSettings.SCALES.back(), 1.4)
		and HudSettings.SIZES.slice(0, 4) == ["Auto", "Small", "Normal", "Large"],
		"Extra large (1.4) comes after Large and the old names keep their places")
	var old := ConfigFile.new()
	old.set_value("hud", "size", "Large")
	old.save(CONFIG)
	_expect(HudSettings.new(CONFIG).size_index == 3, "a settings file from before Extra large still loads")
	old.set_value("hud", "size", "Extra large")
	old.save(CONFIG)
	_expect(HudSettings.new(CONFIG).size_index == 4, "and Extra large is kept by name")
	DirAccess.remove_absolute(CONFIG)


func _party(main: Node) -> void:
	main.apply_scenario(&"vanguard", &"", 5, &"", JOBS, NONE, NONE, &"gate_yard")
	await _frames()
	var area := 0.0
	for panel: Control in main._hud_panels:
		# The level-up cue is a notice, not the standing HUD, and now also counts skill points.
		if panel.visible and panel != main.level_up_indicator:
			area += panel.get_global_rect().get_area()
	print("Compact 2-echo room footprint: %.2f%%" % (100 * area / (1280 * 720)))
	_expect(area <= 0.09 * 1280 * 720, "the two-echo HUD stays near nine percent")
	var strip: PartyStrip = main.hud.party
	var one: EchoStatusOverlay = main.echoes[0].get_node("StatusOverlay")
	var two: EchoStatusOverlay = main.echoes[1].get_node("StatusOverlay")
	_expect(strip.recipient == -1 and one.addressed and two.addressed, "All marks both echoes")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	root.push_input(wheel)
	await _frames()
	_expect(strip.recipient == 1 and not one.addressed and two.addressed, "wheel marks only Echo 2")
	_key(KEY_Q)
	await _frames()
	_expect(strip.recipient == 1 and strip.acknowledgement == "2 holding"
		and strip.strategies == [&"follow", &"hold"] and not one.addressed and two.addressed,
		"the echo that took the order stays addressed")
	main.party_commander.step(PartyCommander.RETURN_SECONDS)
	await _frames()
	_expect(strip.recipient == -1 and strip.strategies == [&"follow", &"hold"] and one.addressed and two.addressed,
		"its stance survives the return to All")
	main.hud.refresh(2.0)
	_expect(strip.acknowledgement.is_empty(), "the acknowledgement expires")
	main.player.health = 12
	for actor: EchoActor in main.echoes:
		actor.position = main.player.position
	main.hud.refresh(0.0)
	var bounds := [one.badge_rect, one.track_rect, two.badge_rect, two.track_rect]
	for i in bounds.size():
		for j in i:
			_expect(not bounds[i].intersects(bounds[j]), "stacked world labels and bars separate")
	_expect(main.player.z_index > main.echo.z_index, "the active hero draws over echoes")
	var enemy := get_first_node_in_group(&"enemies") as EnemyActor
	main.echo.invulnerability_time_left = 0
	enemy._deal_damage(main.echo, 1000)
	_expect(strip.causes.get(0, "") == String(enemy.enemy_id).capitalize(), "defeated row retains the killing source")
	main.player.position = Vector2(-810, -470)
	main.player.get_node("Camera2D").reset_smoothing()
	await _frames()
	var hero_at: Vector2 = main.player.get_global_transform_with_canvas().origin
	var panel: Control = main.get_node("HUD/RunStatus")
	main.hud.refresh(1.0)
	_expect(panel.position.is_equal_approx(Vector2(8, 8)) and panel.get_global_rect().has_point(hero_at)
		and is_equal_approx(panel.modulate.a, RunHud.FADED), "a panel over the hero stays put and turns see-through")
	main.player.position = Vector2.ZERO
	main.player.get_node("Camera2D").reset_smoothing()
	for actor: Node2D in get_nodes_in_group(&"enemies") + get_nodes_in_group(&"friendly_actors"):
		if actor != main.player:
			actor.position = Vector2(100, 0)
	await _frames()
	main.hud.refresh(1.0)
	_expect(panel.position.is_equal_approx(Vector2(8, 8)) and panel.modulate.a == 1.0, "and solid again once clear")


func _trial(main: Node) -> void:
	main.apply_scenario(&"mender", &"", 5, &"", JOBS, NONE, NONE, &"trial_hall")
	await _frames()
	var hud: RunHud = main.hud
	_expect(not main.trial_panel.visible and main.trial_banner.visible and main.trial_banner_countdown.text.contains("Begins"),
		"the warning counts down")
	var spell: Dictionary = hud.actions.spells[0]
	_expect(spell.id == &"mend" and spell.state == &"ready", "the hero's live Mend fills slot one")
	_expect(hud.actions.spells[1].state == &"locked" and hud.actions.spells[2].state == &"tree",
		"Sanctuary shows locked until level 6 and slots 3 and 4 say Skill tree")
	main.player.spell_cooldowns[&"mend"] = 3.0
	hud.refresh(0)
	_expect(hud.actions.spells[0].state == &"cooling" and hud.actions.spells[0].cooldown_fraction > 0,
		"the spell sweep uses the actor's own cooldown")
	hud.actions.set_spells([spell, {"state": &"empty"}, {"state": &"locked"},
		{"id": &"future", "name": "Test", "state": &"targeting", "icon": &"meteor"}])
	_expect(hud.actions.spells.size() == 4 and hud.actions.spells[3].state == &"targeting",
		"the fourth spell can target independently")
	for i in 181:
		main.encounter_director._physics_process(1.0 / 60.0)
	main._update_trial_hud()
	_expect(hud.summary.text.contains("in progress") and not main.trial_banner.visible, "timer replaces warning")
	main.player.take_loot(&"rally_flask")
	main.player.health = 10
	_expect(main.player.use_item(), "Rally consumed")
	main.debug_clear_encounter()
	main.room_runner.step()
	main._update_trial_hud()
	_expect(not main.trial_report.visible and hud.summary.text.contains("F10"), "compact offers report inspection")
	_key(KEY_F10)
	_expect(main.trial_report.visible, "Full exposes the unexpired report")
	# The last Trial's second door leads to the open arena.
	main.room_runner.doors[0]["room"] = RoomCatalog.ARENA_ROOM_ID
	main.player.position = (main.room_runner.doors[0]["rect"] as Rect2).get_center()
	main._on_room_exit_reached()
	await _frames()
	_expect(not main.trial_panel.visible and not main.trial_report.visible
		and hud.actions.item_text == "Rally used", "arena clears Trial UI and keeps spent F")
	_key(KEY_F)
	_expect(main._loot_callout.get_child(0).text == "No item held", "empty F gives feedback")
	_key(KEY_F10)
	_expect(not main.trial_panel.visible, "toggling cannot resurrect the panel in the arena")


func _loot(main: Node) -> void:
	main.apply_scenario(&"arcanist", &"", 5, &"", JOBS, NONE, NONE, &"gate_yard")
	main.room_runner.debug_clear_room()
	main.player.take_loot(&"splinter_bead")
	main.player.position = Vector2(404, -128)
	main.player.get_node("Camera2D").reset_smoothing()
	main._on_trial_report_ready({"display_name": "Bell Court", "outcome": "failed", "time": 17})
	main.debug_grant_experience(HeroProgression.xp_to_next(5))
	for full in [false, true]:
		if full:
			_key(KEY_F10)
		for size_index in HudSettings.SIZES.size():
			main.hud.settings.size_index = size_index
			await _frames()
			var upper: LootPickup = main._loot_pickups[0]
			var lower: LootPickup = main._loot_pickups[1]
			_expect(upper.summary.visible and not lower.summary.visible and upper._replaces_label.visible
				and lower._replaces_label.visible, "only the near card expands, both warn about replacement")
			var cards: Array[Rect2] = []
			for pickup: LootPickup in main._loot_pickups:
				# As drawn: the card is scaled up inside a world the camera scales down.
				var rect := pickup.panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, pickup.panel.size)
				_expect(pickup.panel.visible and root.get_visible_rect().encloses(rect), "pickup card on screen")
				for other in cards:
					_expect(not rect.intersects(other), "pickup cards clear each other")
				for panel: Control in main._hud_panels:
					if panel.visible:
						_expect(not panel.get_global_rect().intersects(rect),
							"pickup %s clears %s in size %d, full=%s" % [rect, panel.name, size_index, full])
				cards.append(rect)
	# In the middle of the room both diamonds sit on the report's usual right edge.
	main.player.position = Vector2.ZERO
	main.player.get_node("Camera2D").reset_smoothing()
	await _frames()
	_expect(main.trial_report.visible, "the previous Trial remains inspectable")
	for pickup: LootPickup in main._loot_pickups:
		var marker := pickup.get_global_transform_with_canvas().origin
		_expect(not main.trial_report.get_global_rect().grow(20).has_point(marker),
			"previous Trial clears the actual floor marker")


func _use_device(pad: bool) -> void:
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD if pad else InputPrompt.Device.KEYBOARD_MOUSE)


## A rectangle on screen, scale included.
func _on_screen(panel: Control) -> Rect2:
	return panel.get_global_rect()


## Every string and mark a control reported: inside its room, at least MIN_TEXT tall,
## not cut short, and clear of the others.
func _check_ledger(ledger: HudLedger, who: String, size: Vector2) -> void:
	var entries := ledger.entries
	for entry in entries:
		var box: Rect2 = entry.box if (entry.box as Rect2).has_area() else Rect2(Vector2.ZERO, size)
		var rect: Rect2 = entry.rect
		if rect.size.x > 0.0 and rect.size.y > 0.0:
			_expect(box.grow(0.6).encloses(rect), "%s: '%s' %s leaves its box %s" % [who, entry.text, rect, box])
		if entry.pixels > 0:
			_expect(entry.pixels >= MIN_TEXT, "%s: '%s' is %d px" % [who, entry.text, entry.pixels])
			_expect(not entry.trimmed, "%s: '%s' lost its tail" % [who, entry.text])
	for i in entries.size():
		for j in i:
			var a: Dictionary = entries[i]
			var b: Dictionary = entries[j]
			if a.nested or b.nested or a.container != b.container:
				continue
			var overlap := (a.rect as Rect2).intersection(b.rect)
			_expect(overlap.get_area() < 1.0, "%s: '%s' %s touches '%s' %s" % [who, a.text, a.rect, b.text, b.rect])


## Every Label on screen draws at least MIN_TEXT px and fits its own box.
func _check_labels(root_node: Node, who: String) -> void:
	for node in root_node.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.text.is_empty():
			continue
		var pixels := label.get_theme_font_size(&"font_size")
		_expect(pixels >= MIN_TEXT, "%s: label '%s' is %d px" % [who, label.text.left(24), pixels])
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF and label.clip_text:
			continue
		var wide := label.get_theme_font(&"font").get_string_size(label.text.split("\n")[0], HORIZONTAL_ALIGNMENT_LEFT,
			-1, pixels).x
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			_expect(wide <= label.size.x + 1.0, "%s: label '%s' is wider (%d) than its box (%d)" % [
				who, label.text.left(24), wide, label.size.x])


## Every size, both detail levels, both devices: strings against boxes, panels against
## each other and the screen, and the middle of the court in Compact.
func _matrix(main: Node) -> void:
	main.apply_scenario(&"vanguard", &"", 5, &"", JOBS, NONE, NONE, &"trial_hall")
	main.hud.settings = HudSettings.new("")
	await _frames()
	_expect(main.trial_banner.visible, "the matrix starts in the Trial warning")
	# The countdown runs on real time; it is stepped by hand below so a slow machine
	# cannot start the Trial halfway through the warning pass.
	main.encounter_director.set_physics_process(false)
	main.player.take_loot(&"clapper_charm")
	main.player.take_loot(&"hush_powder")
	main.debug_grant_experience(HeroProgression.xp_to_next(5))
	for echo: EchoActor in main.echoes:
		echo.health = echo.max_health * 0.5
	# The longest strings the strip can be asked to hold.
	main.player.max_health = 999
	main.player.health = 999
	var enemy := EnemyCatalog.instantiate_group(&"shieldbearer")[0] as EnemyActor
	main.get_node("Enemies").add_child(enemy)
	enemy.position = Vector2(500, 300)
	main.echoes[0].focused_target = enemy
	main.hud.party.acknowledgement = "All keep back"
	main.hud.party._ack_left = 1000.0
	await _matrix_pass(main, "warning")
	for i in 181:
		main.encounter_director._physics_process(1.0 / 60.0)
	# The Full report and the active Trial together are the most that can be on screen.
	main._on_trial_report_ready({"display_name": "Bell Court", "outcome": "failed", "time": 17})
	await _matrix_pass(main, "active")
	_use_device(false)


func _matrix_pass(main: Node, stage: String) -> void:
	var hud: RunHud = main.hud
	for full in [false, true]:
		for pad in [false, true]:
			_use_device(pad)
			for size_index in HudSettings.SIZES.size():
				hud.settings.full = full
				hud.settings.size_index = size_index
				hud._apply_settings()
				main._update_run_hud()
				main._update_ability_hud()
				main._update_trial_hud()
				await _frames()
				hud.refresh(1.0)
				await _frames()
				var who := "%s %s %s (%s)" % [HudSettings.SIZES[size_index], "Full" if full else "Compact",
					"pad" if pad else "keys", stage]
				var wanted: float = 1.0 if size_index == 0 else HudSettings.SCALES[size_index]
				_expect(is_equal_approx(hud.ui_scale, wanted), "%s: scale is %.2f, not %.2f" % [who, hud.ui_scale, wanted])
				var shown: Array[Control] = []
				for panel: Control in main._hud_panels:
					if panel.visible:
						shown.append(panel)
				_expect(shown.has(main.level_up_indicator) and shown.has(hud.get_node("Weapon")), "%s: panels are up" % who)
				_expect(main.trial_banner.visible == (stage == "warning") and hud.get_node("Trial").visible == (full or stage == "active"),
					"%s: the Trial panels shown are the ones this stage needs" % who)
				for i in shown.size():
					var rect := _on_screen(shown[i])
					_expect(VIEW.encloses(rect), "%s: %s %s leaves the screen" % [who, shown[i].name, rect])
					if not full:
						_expect(not COURT.intersects(rect), "%s: %s %s covers the court" % [who, shown[i].name, rect])
					for j in i:
						_expect(not rect.intersects(_on_screen(shown[j])), "%s: %s %s overlaps %s %s" % [
							who, shown[i].name, rect, shown[j].name, _on_screen(shown[j])])
				_check_ledger(hud.actions.ledger, who + " action bar", hud.actions.size)
				_check_ledger(hud.party.ledger, who + " party strip", hud.party.size)
				_check_ledger(main.level_up_indicator.ledger, who + " level-up card", main.level_up_indicator.size)
				if size_index == 0 or size_index == 2:
					_check_labels(hud, who)


## Every weapon in each slot, with its marks showing, on both devices.
func _weapons(main: Node) -> void:
	var hud: RunHud = main.hud
	hud.settings.full = false
	hud.settings.size_index = 2
	hud._apply_settings()
	var ids: Array[StringName] = []
	for file in DirAccess.get_files_at("res://src/combat/weapons"):
		if file.ends_with(".tres"):
			ids.append(StringName(file.get_basename()))
	_expect(ids.size() > 10, "the weapon list was found")
	var seen_interrupt := false
	_expect(ActionBar._interrupt_frame() != null, "the roster sheet supplies the interrupt icon")
	for pad in [false, true]:
		_use_device(pad)
		for id in ids:
			for pair: Array in [[id, &"lance"], [&"ward", id], [id, &"shield"]]:
				if pair[0] == pair[1]:
					continue
				var loadout: Array[StringName] = [pair[0], pair[1]]
				main.player.weapon_loadout = loadout
				main.player.weapon_state.ward_hits_left = 2
				hud.actions.refresh(main.player, 1.0)
				hud.actions.queue_redraw()
				await _frames()
				_check_ledger(hud.actions.ledger, "%s + %s %s" % [pair[0], pair[1], "pad" if pad else "keys"], hud.actions.size)
				for entry in hud.actions.ledger.entries:
					seen_interrupt = seen_interrupt or entry.text == "interrupt icon"
	main.player.weapon_state.ward_hits_left = 0
	_expect(seen_interrupt, "the Lance shows the interrupt icon")
	_use_device(false)
