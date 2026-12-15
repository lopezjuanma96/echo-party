class_name LootPickup
extends Node2D
## One offered item on the floor. Stand on it to take it. Placeholder drawing
## and panel: the visual designer can replace everything but the take rule.


signal taken(pickup: LootPickup)

const THEME := preload("res://assets/ui/echo_party_theme.tres")
const TAKE_RADIUS := 36.0
const TAKE_SECONDS := 0.75
const PANEL_WIDTH := 220.0
## Gap between the floor marker and the panel, clear of the hero standing on it.
const PANEL_GAP := 40.0
const MARKER_SIZE := 18.0
const MARKER_COLOR := Color("ffe376")
const MARKER_INK := Color("17172d")

var item: ItemDefinition
var hero: HeroActor
var progress_seconds := 0.0
## A pickup that appears under the hero waits until they step off.
var armed := false
var is_taken := false
var _replaces_label: Label
var _progress_bar: ProgressBar


func setup(item_id: StringName, active_hero: HeroActor) -> void:
	item = ItemCatalog.get_item(item_id)
	hero = active_hero


func _ready() -> void:
	add_to_group(&"loot")
	_build_panel()
	_refresh()
	queue_redraw()


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if is_taken or item == null or not is_instance_valid(hero) or get_tree().paused:
		return
	var standing := (
		not hero.is_defeated and hero.global_position.distance_to(global_position) <= TAKE_RADIUS
	)
	if not standing:
		armed = true
		progress_seconds = 0.0
	elif armed:
		progress_seconds += delta
	_refresh()
	# The tolerance keeps 45 steps of 1/60 s from falling just short.
	if progress_seconds >= TAKE_SECONDS - 0.0001:
		is_taken = true
		taken.emit(self)


## Removes the pickup at once, even from inside its own `taken` signal.
func dismiss() -> void:
	is_taken = true
	remove_from_group(&"loot")
	hide()
	queue_free()


func get_progress() -> float:
	return clampf(progress_seconds / TAKE_SECONDS, 0.0, 1.0)


## The name of the item this one would destroy, or empty.
func get_replaced_name() -> String:
	if not is_instance_valid(hero):
		return ""
	var held := (
		hero.run_loadout.charm_id
		if item.kind == ItemDefinition.Kind.CHARM
		else hero.run_loadout.item_id
	)
	return "" if held.is_empty() else ItemCatalog.get_display_name(held)


func get_kind_label() -> String:
	return "CHARM" if item.kind == ItemDefinition.Kind.CHARM else "ITEM"


func get_panel_text() -> String:
	var lines: Array[String] = [item.display_name, "%s · stand to take" % get_kind_label(), item.summary]
	if not get_replaced_name().is_empty():
		lines.append("Replaces %s" % get_replaced_name())
	return "\n".join(lines)


func _refresh() -> void:
	var replaced := get_replaced_name()
	_replaces_label.visible = not replaced.is_empty()
	_replaces_label.text = "Replaces %s" % replaced
	_progress_bar.value = get_progress()


func _build_panel() -> void:
	var panel := PanelContainer.new()
	panel.theme = THEME
	panel.theme_type_variation = &"HudPanel"
	panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	# Open toward the room's middle: an upper panel would sit under the HUD.
	var below := position.y < 0.0
	panel.grow_vertical = Control.GROW_DIRECTION_END if below else Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -PANEL_WIDTH / 2.0
	panel.offset_right = PANEL_WIDTH / 2.0
	panel.offset_top = PANEL_GAP if below else -PANEL_GAP
	panel.offset_bottom = panel.offset_top
	var content := VBoxContainer.new()
	content.add_theme_constant_override(&"separation", 1)
	panel.add_child(content)
	content.add_child(_make_label(item.display_name, &"Heading", 17))
	content.add_child(_make_label("%s · stand to take" % get_kind_label(), &"Caption", 14))
	content.add_child(_make_label(item.summary, &"", 14))
	_replaces_label = _make_label("", &"Missing", 14)
	content.add_child(_replaces_label)
	_progress_bar = ProgressBar.new()
	_progress_bar.max_value = 1.0
	_progress_bar.step = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0.0, 7.0)
	content.add_child(_progress_bar)
	add_child(panel)


func _make_label(text: String, variation: StringName, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.add_theme_font_size_override(&"font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = PANEL_WIDTH - 20.0
	return label


## A diamond for a charm, a square for a consumable, inked for the pale floor.
func _draw() -> void:
	if item == null:
		return
	var points := PackedVector2Array([
		Vector2(0, -MARKER_SIZE), Vector2(MARKER_SIZE, 0), Vector2(0, MARKER_SIZE), Vector2(-MARKER_SIZE, 0),
	])
	if item.kind == ItemDefinition.Kind.CONSUMABLE:
		var half := MARKER_SIZE * 0.75
		points = PackedVector2Array([
			Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half),
		])
	draw_colored_polygon(points, MARKER_COLOR)
	points.append(points[0])
	draw_polyline(points, MARKER_INK, 4.0)
