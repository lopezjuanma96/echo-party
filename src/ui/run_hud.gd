class_name RunHud
extends CanvasLayer
## Positions the live HUD only. Modal screens keep the design canvas and scale.

@onready var main := get_parent()
@onready var party: PartyStrip = $RunStatus/Content/PartyStrip
@onready var actions: ActionBar = $Weapon/Content/Actions
@onready var summary: Label = $Trial/Summary
@onready var hero: HeroActor = $"../Player"

const FADED := 0.45
const HERO_HALF_HEIGHT := 24.0
## The Trial panel and banner are 400 wide when there is room, never under this.
const STACK_WIDTH := 400.0
const STACK_MIN_WIDTH := 260.0
## Above this scale (Large is 1.14) the full readout, the run notice and the Trial report
## give up some width, so a 1.4 HUD still fits a 1280 px screen. Their text wraps instead.
const WIDE_SCALE := 1.15
const FULL_WIDTH := 358.0
const FULL_WIDTH_WIDE := 328.0
const NOTICE_TEXT_WIDTH := 456.0
const REPORT_TEXT_WIDTH := 296.0
const FADE_SPEED := 6.0

var settings := HudSettings.new()
var ui_scale := 1.0
var layout: HudLayout
var _compact_panel: StyleBoxFlat
var _health_at := Vector2.ZERO
var feedback := CombatFeedback.new()
var hints := FirstHints.new()


func setup() -> void:
	main.pause_menu.detail_requested.connect(toggle_detail)
	main.pause_menu.size_requested.connect(_cycle_size)
	main.pause_menu.casting_requested.connect(_toggle_casting)
	main.pause_menu.rumble_requested.connect(_toggle_rumble)
	main.pause_menu.shake_requested.connect(_toggle_shake)
	main.pause_menu.camera_requested.connect(_toggle_camera)
	CameraDistance.of(hero).changed.connect(_on_distance_changed)
	add_child(feedback)
	feedback.setup(hero)
	var cursor := AimCursor.new()
	cursor.main = main
	add_child(cursor)
	hints.theme = $RunNotice.theme
	add_child(hints)
	hints.setup(main, settings)
	hero.draw.connect(_draw_hero_health)
	hero.health_changed.connect(hero.queue_redraw.unbind(2))
	_compact_panel = $RunStatus.get_theme_stylebox(&"panel").duplicate()
	_compact_panel.content_margin_left = 7
	_compact_panel.content_margin_right = 7
	_compact_panel.content_margin_top = 4
	_compact_panel.content_margin_bottom = 5
	for slot in 2:
		var label: Label = main.echo_command_value if slot == 0 else main.echo_2_command_value
		label.draw.connect(_draw_strategy.bind(label, slot))
	_apply_settings()


func reset_party() -> void:
	party.reset()
	actions.spent = ""


func toggle_detail() -> void:
	settings.full = not settings.full
	_apply_settings()
	main._update_run_hud()
	main._update_ability_hud()
	main._update_trial_hud()
	refresh(0.0)
	settings.save()


func _cycle_size() -> void:
	settings.size_index = (settings.size_index + 1) % HudSettings.SIZES.size()
	_apply_settings()
	refresh(0.0)
	settings.save()


func _toggle_casting() -> void:
	settings.click_casting = not settings.click_casting
	_apply_settings()
	settings.save()


func _toggle_rumble() -> void:
	settings.rumble = not settings.rumble
	_apply_settings()
	settings.save()


func _toggle_shake() -> void:
	settings.shake = not settings.shake
	_apply_settings()
	settings.save()


func _toggle_camera() -> void:
	settings.camera_near = not settings.camera_near
	_apply_settings()
	settings.save()


## The zoom can change behind a paused menu or with the window: place the labels anew.
func _on_distance_changed() -> void:
	hero.queue_redraw()
	if layout != null:
		refresh(0.0)


func _apply_settings() -> void:
	main.pause_menu.show_preferences(settings)
	hero.click_casting = settings.click_casting
	hero.rumble_enabled = settings.rumble
	feedback.enabled = settings.shake
	CameraDistance.of(hero).near = settings.camera_near
	for control: Control in [$Health, main.run_value, $Weapon/Content/Equipped,
			$Weapon/Content/Dodge, main._loot_charm_label, $Trial/Content]:
		control.visible = settings.full
	# The fixed F slot already includes the spent state. Keep the long item
	# string available to inspection without drawing the empty slot twice.
	main._loot_item_label.hide()
	summary.visible = not settings.full
	$RunStatus.custom_minimum_size.x = _full_width() if settings.full else PartyStrip.WIDTH + 14
	$Weapon.custom_minimum_size.x = 284 if settings.full else 270
	$Trial.custom_minimum_size.x = 400 if settings.full else 0
	for panel: Control in [$RunStatus, $Weapon, $Trial]:
		if settings.full:
			panel.remove_theme_stylebox_override(&"panel")
		else:
			panel.add_theme_stylebox_override(&"panel", _compact_panel)
		panel.reset_size()


func _full_width() -> float:
	return FULL_WIDTH_WIDE if ui_scale > WIDE_SCALE else FULL_WIDTH


## Widths that depend on the scale: refit each refresh, resizing only on a change.
func _fit_widths(view: Vector2) -> void:
	var wide := ui_scale > WIDE_SCALE
	if settings.full:
		for panel: Control in [$Health, $RunStatus]:
			_set_width(panel, _full_width())
	var notice := minf(NOTICE_TEXT_WIDTH, maxf(160.0, 0.22 * view.x / ui_scale - 24.0)) if wide else NOTICE_TEXT_WIDTH
	_set_wrap(main.run_notice_text, notice, $RunNotice)
	var report := minf(REPORT_TEXT_WIDTH, maxf(200.0, 0.3 * view.x / ui_scale - 24.0)) if wide else REPORT_TEXT_WIDTH
	_set_wrap(main.trial_report_body, report, $TrialReport)


## The notice and the report are as wide as their wrapping text, so main's startup width
## for them is dropped and the label decides.
func _set_wrap(label: Label, width: float, panel: Control) -> void:
	panel.custom_minimum_size.x = 0.0
	if not is_equal_approx(label.custom_minimum_size.x, width):
		label.custom_minimum_size.x = width
		panel.reset_size()


func _set_width(panel: Control, width: float) -> void:
	if not is_equal_approx(panel.custom_minimum_size.x, width):
		panel.custom_minimum_size.x = width
		panel.reset_size()


func show_trial(needs: Array, covered: Dictionary) -> void:
	var director: EncounterDirector = main.encounter_director
	var in_trial := director.state in [EncounterDirector.STATE_WARNING, EncounterDirector.STATE_ACTIVE]
	var arena: bool = main.room_runner.room_id == RoomCatalog.ARENA_ROOM_ID
	var warning := director.state == EncounterDirector.STATE_WARNING
	$Trial.visible = (not arena or in_trial) and (settings.full or not warning)
	$TrialReport.visible = settings.full and main._trial_report_time_left > 0.0 and $Trial.visible
	if settings.full or not $Trial.visible:
		return
	var title := EncounterCatalog.get_display_name(director.encounter_id)
	if in_trial or director.state == EncounterDirector.STATE_CLEARED:
		summary.text = "%s  ·  %s" % [title, main.trial_status.text]
		if director.state == EncounterDirector.STATE_CLEARED and main._trial_report_time_left > 0:
			summary.text += "  ·  F10 report"
		return
	var level := EncounterCatalog.get_trigger_level(director.encounter_id)
	var parts: Array[String] = ["%s Lv %d · Recorded" % [title, level]]
	for need: StringName in needs:
		parts.append(("✓ " if covered.has(need) else "✗ ") + String(need).capitalize())
	summary.text = "  ".join(parts)


func refresh(delta: float) -> void:
	party.refresh(main, settings.full, delta)
	actions.refresh(hero, main.get_node("%DodgeBar").value)
	var viewport := get_viewport()
	ui_scale = settings.ui_scale(viewport.get_stretch_transform().get_scale().x)
	layout = HudLayout.new(viewport.get_visible_rect())
	_obstacles()
	if main.hub_enabled:
		hints.step(delta)
	_place_panels(delta)
	_place_world_labels()
	_place_loot()
	# Last, so the cards and the panels have what they need and it takes what is left.
	if $LevelUp.visible:
		main.place_level_indicator(layout)


func _obstacles() -> void:
	# Footprints are world sizes, seen at the camera's distance.
	var zoom := CameraDistance.zoom_of(self)
	# Preserve the actual pickup, even if an old report is still being inspected.
	for pickup: LootPickup in main._loot_pickups:
		var at := pickup.get_global_transform_with_canvas().origin
		layout.panels.append(Rect2(at - Vector2.ONE * 22 * zoom, Vector2.ONE * 44 * zoom))
	for enemy: EnemyActor in get_tree().get_nodes_in_group(&"enemies"):
		if not enemy.dealt_damage.is_connected(party.on_damage):
			enemy.dealt_damage.connect(party.on_damage)
		var at := enemy.get_global_transform_with_canvas().origin
		layout.actors.append(Rect2(at - Vector2(30, 35) * zoom, Vector2(60, 70) * zoom))
		var field := enemy.get_node_or_null("Telegraph") as Telegraph
		if field and field.active:
			var radius := Vector2.ONE * field.radius * zoom
			layout.actors.append(Rect2(field.get_global_transform_with_canvas().origin - radius, radius * 2))
	for actor: Node2D in get_tree().get_nodes_in_group(&"friendly_actors"):
		var at := actor.get_global_transform_with_canvas().origin
		layout.actors.append(Rect2(at - Vector2(36, 58) * zoom, Vector2(72, 110) * zoom))


## Panels never move out of the way: a readout is where the player last saw it. One
## that covers an actor turns see-through instead.
func _pin(panel: Control, at: Vector2, delta: float) -> void:
	# Text that just wrapped grows its panel only at the end of the frame: reserve that now.
	var extent := panel.size.max(panel.get_combined_minimum_size()) * ui_scale
	var rect := Rect2(at.round().clamp(layout.screen.position, layout.screen.end - extent), extent)
	panel.position = rect.position
	layout.panels.append(rect.grow(3))
	var covers := layout.actors.any(func(actor: Rect2) -> bool: return actor.intersects(rect))
	panel.modulate.a = move_toward(panel.modulate.a, FADED if covers else 1.0, delta * FADE_SPEED)


func _place_panels(delta: float) -> void:
	var view := layout.screen.size + Vector2.ONE * 8
	var party_panel: Control = $RunStatus
	var health: Control = $Health
	var weapon: Control = $Weapon
	var trial: Control = $Trial
	var report: Control = $TrialReport
	var notice: Control = $RunNotice
	# The two side columns always fit side by side. A scale that would not leave room
	# for them is the only thing that shrinks the HUD; the Trial panel never does.
	_fit_widths(view)
	var width := maxf(health.size.x if settings.full else 0, party_panel.size.x)
	ui_scale = minf(ui_scale, (view.x - 34) / (width + weapon.size.x))
	for panel: Control in main._hud_panels:
		panel.scale = Vector2.ONE * ui_scale
	var dy := health.size.y * ui_scale + 12.0 if settings.full else 0.0
	var left := Vector2(width * ui_scale, dy + party_panel.size.y * ui_scale)
	var right := weapon.size * ui_scale
	var x := view.x - right.x - 8
	if settings.full:
		_pin(health, Vector2(8, 8), delta)
	_pin(party_panel, Vector2(8, 8 + dy), delta)
	_pin(weapon, Vector2(x, 8), delta)
	_place_trial_stack(Vector2(left.x + 16, x - 8), Rect2(Vector2(x, 8) + Vector2(0, right.y + 8), right), delta)
	if notice.visible:
		var extent := notice.size * ui_scale
		var center := (view.x - extent.x) / 2
		_pin(notice, Vector2(center, view.y - extent.y - 8), delta)
	var report_size := report.size * ui_scale
	var top := weapon.get_global_rect().end.y + 8.0
	report.position = Vector2(view.x - report_size.x - 8, top)
	if report.visible:
		var band_left := left.x + 16.0
		report.position = layout.choose(report_size, [report.position,
			Vector2(clampf((view.x - report_size.x) / 2, band_left, maxf(band_left, x - 8 - report_size.x)), 8),
			Vector2(report.position.x, 8), Vector2(report.position.x, view.y - report_size.y - 8),
			Vector2(8, view.y - report_size.y - 8), Vector2(8, 8),
			Vector2((view.x - report_size.x) / 2, trial.get_global_rect().end.y + 8)]).position
	if hints.visible:
		hints.scale = Vector2.ONE * ui_scale
		var extent := hints.size * ui_scale
		var lift := notice.size.y * ui_scale + 8.0 if notice.visible else 0.0
		var hint_x := HubRules.BAND_LEFT if main.in_hub else (view.x - extent.x) / 2
		_pin(hints, Vector2(hint_x, view.y - extent.y - 56.0 - lift), delta)


## The Trial panel and the banner stack under each other. They sit in the free band at
## the top between the two side columns; when a large HUD leaves that band too narrow,
## they narrow to it, and when even that is not enough they stack under the weapon panel
## instead. `band` is the left and right edge of the free band, `column` the free space
## under the weapon panel.
func _place_trial_stack(band: Vector2, column: Rect2, delta: float) -> void:
	var stack: Array[Control] = []
	for panel: Control in [$Trial, $TrialBanner]:
		if panel.visible:
			stack.append(panel)
	if stack.is_empty():
		return
	var room := (band.y - band.x) / ui_scale
	# The narrowest each panel can be (its chips, its title); the band must hold the widest.
	var need := STACK_MIN_WIDTH
	for panel in stack:
		need = maxf(need, panel.get_minimum_size().x)
	var in_band := room >= need
	var span := room if in_band else column.size.x / ui_scale
	var y := 8.0 if in_band else column.position.y
	for panel in stack:
		_set_stack_width(panel, span, need)
		var extent := panel.size * ui_scale
		var center := clampf(get_viewport().get_visible_rect().size.x / 2.0, band.x + extent.x / 2.0,
			band.y - extent.x / 2.0) if in_band else column.get_center().x
		_pin(panel, Vector2(center - extent.x / 2.0, y), delta)
		y += extent.y + 16.0


## Sizes a stack panel inside `span` (unscaled), never under `need`. The Trial panel is
## 400 wide in Full; in Compact it is as wide as its one line, which wraps when the
## room runs out. The banner is 400 wide.
func _set_stack_width(panel: Control, span: float, need: float) -> void:
	var width := minf(span, STACK_WIDTH)
	if panel == $Trial and not settings.full:
		var font := summary.get_theme_default_font()
		var text_width := font.get_string_size(summary.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		width = minf(span, text_width + panel.get_theme_stylebox(&"panel").get_minimum_size().x + 2.0)
	width = maxf(width, need)
	if not is_equal_approx(panel.custom_minimum_size.x, width):
		panel.custom_minimum_size.x = width
		panel.reset_size()


func _place_world_labels() -> void:
	# Labels may sit within a field, but must clear the silhouettes and each other.
	layout.actors.clear()
	var zoom := CameraDistance.zoom_of(self)
	for actor: Node2D in get_tree().get_nodes_in_group(&"friendly_actors"):
		var at := actor.get_global_transform_with_canvas().origin
		# The drawn body, so a label under a neighbour is not sent away by a 1 px graze.
		layout.actors.append(Rect2(at - Vector2(18, 22) * zoom, Vector2(36, 44) * zoom))
	if hero.health <= hero.max_health * 0.3:
		var at := hero.get_global_transform_with_canvas().origin
		# The box sits 30 px over the head, or under the feet at the top of the screen.
		var head := HERO_HALF_HEIGHT * zoom
		var offset := Vector2(clampf(at.x, 34, layout.screen.end.x - 34) - at.x,
			2.0 * head + 38.0 if at.y < head + 34.0 else 0.0)
		if offset != _health_at:
			_health_at = offset
			hero.queue_redraw()
		layout.actors.append(Rect2(at + offset - Vector2(36, head + 30.0), Vector2(72, 26)))
	for echo: EchoActor in main.echoes:
		if is_instance_valid(echo):
			var overlay: EchoStatusOverlay = echo.get_node("StatusOverlay")
			overlay.place(layout, settings.full, party.recipient)


func _place_loot() -> void:
	var nearest: LootPickup
	var distance := LootPickup.INSPECT_RADIUS
	for pickup: LootPickup in main._loot_pickups:
		var d := hero.global_position.distance_to(pickup.global_position)
		if d <= distance:
			nearest = pickup
			distance = d
	for pickup: LootPickup in main._loot_pickups:
		pickup.place_card(layout, ui_scale, pickup == nearest)


func _draw_strategy(label: Label, slot: int) -> void:
	if slot < party.strategies.size():
		PartyStrip.draw_strategy(label, Vector2(label.size.x - 12, label.size.y / 2),
			party.strategies[slot], PartyStrip.GLASS)


func _draw_hero_health() -> void:
	if hero.health <= 0 or hero.health > hero.max_health * 0.3:
		return
	CameraDistance.draw_at(hero, Vector2(0, -HERO_HALF_HEIGHT) + _health_at * CameraDistance.readable(hero))
	hero.draw_rect(Rect2(-32, -30, 64, 23), Color("17172d"))
	hero.draw_rect(Rect2(-31, -11, 62 * hero.health / hero.max_health, 4), Color("e64345"))
	hero.draw_string(ThemeDB.fallback_font, Vector2(-32, -14), "%d HP" % ceili(hero.health),
		HORIZONTAL_ALIGNMENT_CENTER, 64, 15, Color("fff4d6"))
	hero.draw_set_transform(Vector2.ZERO)
