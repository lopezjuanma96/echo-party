class_name ArmouryScreen
extends Control
## The Armoury: what the hero and each echo wear. A tab per person; per person three
## armour columns and the weapon sets. Owned pieces show their effects in plain
## words, the focused one shows what changes against what is worn, and locked ones
## are silhouettes that say how they are earned. A choice applies at once: this
## screen only asks (`wear_requested`); `HubController` changes and saves.
## Mouse, keyboard and controller all land on the same buttons.

signal closed
## `item_id` is a piece or weapon set; empty takes the slot's armour off.
signal wear_requested(person: int, slot: StringName, item_id: StringName)

const THEME := preload("res://assets/ui/echo_party_theme.tres")
const CARD_SIZE := Vector2(190.0, 100.0)
## Room between neighbours for the focus ring (`RING_OFFSET` out, `RING_WIDTH` thick),
## so a card's ring is never hidden by the card beside it.
const GAP := 10
const ROW_GAP := 6
const RING_OFFSET := 5.0
const RING_WIDTH := 3
const GOLD := Color("ffe376")
const CYAN := Color("4ce2dc")
const MIST := Color("adc7dc")
const INK := Color("101226")
const CREAM := Color("fff4d6")
const MINT := Color("c0ffef")
const GOOD := Color("78e6a3")
const BAD := Color("ff9a89")
const WEAPONS := &"weapons"

## One per person: {name, sub, job_id, equipment: HeroEquipment}. `job_id` is empty
## for the hero who has not chosen a job, who is dressed for all three.
var people: Array[Dictionary] = []
var owned: Array[StringName] = []
## Optional `(person, set_id) -> Array[String]`: what a weapon set does to the Trial.
var coverage_probe := Callable()
var person := 0
var status := ""

var _tabs: Array[Button] = []
var _cards: Array[Card] = []
var _removers: Dictionary = {}
var _body: HBoxContainer
var _tab_row: HBoxContainer
var _compare: Label
var _headline: Label
var _status_label: Label
var _close: Button
var _focus_key := ""
var _grid: Array = []
var _prompt_revision := -1
## What the text below the grid last described, so a device change can say it again.
var _shown := Callable()


## A flat card style: `worn` is the gold-edged one, `locked` the dim one.
static func card_style(worn: bool, locked: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("3a2a30") if worn else (Color("0f1030") if locked else Color("24254a"))
	style.border_color = GOLD if worn else (Color("2a2c52") if locked else Color("50587a"))
	style.set_border_width_all(3)
	style.border_width_bottom = 5
	return style


## Focus: an ivory ring with a gap, outside the control, like the skill tree's. Gold
## belongs to worn and chosen, cyan to hover, so each mark means one thing.
static func ring_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = CREAM
	style.set_border_width_all(RING_WIDTH)
	style.set_expand_margin_all(RING_OFFSET)
	return style


## Gives a button the focus ring, and keeps its text from turning gold when focused.
static func ring(button: Button) -> void:
	button.add_theme_stylebox_override("focus", ring_style())
	button.add_theme_color_override("font_focus_color", MINT)


## Keeps a centred panel on whole pixels: an odd width or height puts its text on half
## pixels, where this pixel font smears. The panel is held to the even size at or above
## what its content needs.
static func keep_even(panel: Control, content: Control) -> void:
	var snap := func() -> void:
		var need := content.get_combined_minimum_size() + panel.get_theme_stylebox(&"panel").get_minimum_size()
		panel.custom_minimum_size = Vector2(ceilf(need.x / 2.0) * 2.0, ceilf(need.y / 2.0) * 2.0)
	content.minimum_size_changed.connect(snap.call_deferred)
	snap.call_deferred()


## Gives a button the card look for its state, hover included, and the focus ring.
static func dress(button: Button, worn: bool, locked: bool) -> void:
	for state in ["normal", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, card_style(worn, locked))
	var over := card_style(worn, locked)
	over.border_color = CYAN
	button.add_theme_stylebox_override("hover", over)
	ring(button)


class Card extends Button:
	var slot: StringName
	var item_id: StringName
	var worn := false
	var locked := false
	var title_text := ""
	var lines: Array[String] = []
	var tag := ""

	func _draw() -> void:
		var font := get_theme_font(&"font")
		var ink := Color("fff4d6") if not locked else Color("8a93b4")
		_icon(Vector2(10, 10))
		var name_text := "Unknown piece" if locked else title_text
		draw_string(font, Vector2(58, 30), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size_for(font, name_text, size.x - 66.0, 16), ink)
		if not tag.is_empty():
			draw_string(font, Vector2(58, 46), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ffe376") if worn else Color("adc7dc"))
		var y := 61.0
		for line in lines:
			var tint := Color("adc7dc")
			if line.begins_with("▲"):
				tint = Color("78e6a3")
			elif line.begins_with("▼"):
				tint = Color("ff9a89")
			if locked:
				tint = Color("8a93b4")
			var line_size := _size_for(font, line, size.x - 18.0, 13)
			draw_string(font, Vector2(10, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, line_size, tint)
			y += 15.0

	func _size_for(font: Font, text: String, width: float, base: int) -> int:
		var fitted := base
		while fitted > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > width:
			fitted -= 1
		return fitted

	## A shape per slot, dark when locked and gold when worn, so neither state
	## depends on colour alone.
	func _icon(at: Vector2) -> void:
		if not locked and item_id in CourtIcon.EMBLEMS and ResourceLoader.exists(CourtIcon.EMBLEM_SHEET):
			CourtIcon.draw_spell(self, item_id, at + Vector2(20, 20), 2.0)
			return
		var fill := Color("0b0c1c") if locked else (Color("ffe376") if worn else Color("c9d3e8"))
		var edge := Color("8a93b4") if locked else Color("101226")
		var shape: PackedVector2Array
		match slot:
			&"head":
				shape = PackedVector2Array([Vector2(2, 34), Vector2(2, 16), Vector2(10, 4), Vector2(28, 4), Vector2(36, 16), Vector2(36, 34), Vector2(26, 34), Vector2(26, 22), Vector2(12, 22), Vector2(12, 34)])
			&"body":
				shape = PackedVector2Array([Vector2(8, 4), Vector2(30, 4), Vector2(38, 14), Vector2(32, 20), Vector2(30, 14), Vector2(30, 36), Vector2(8, 36), Vector2(8, 14), Vector2(6, 20), Vector2(0, 14)])
			&"feet":
				shape = PackedVector2Array([Vector2(8, 4), Vector2(22, 4), Vector2(22, 22), Vector2(36, 28), Vector2(36, 36), Vector2(6, 36), Vector2(6, 20)])
			_:
				shape = PackedVector2Array([Vector2(18, 2), Vector2(24, 8), Vector2(24, 26), Vector2(30, 28), Vector2(30, 32), Vector2(24, 32), Vector2(24, 38), Vector2(14, 38), Vector2(14, 32), Vector2(8, 32), Vector2(8, 28), Vector2(14, 26), Vector2(14, 8)])
		var moved := PackedVector2Array()
		for point in shape:
			moved.append(point + at)
		draw_colored_polygon(moved, fill)
		moved.append(moved[0])
		draw_polyline(moved, edge, 2.0)
		if locked:
			draw_string(get_theme_font(&"font"), at + Vector2(13, 28), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("8a93b4"))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = THEME
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.04, 0.045, 0.12, 0.92)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	keep_even(panel, margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	margin.add_child(column)
	var title := Label.new()
	title.text = "ARMOURY"
	title.theme_type_variation = &"DisplayHeading"
	title.add_theme_font_size_override(&"font_size", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_tab_row = HBoxContainer.new()
	_tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tab_row.add_theme_constant_override(&"separation", GAP)
	column.add_child(_tab_row)
	_body = HBoxContainer.new()
	_body.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_theme_constant_override(&"separation", GAP)
	_body.custom_minimum_size.y = 380.0
	column.add_child(_body)
	_headline = Label.new()
	_headline.theme_type_variation = &"Heading"
	_headline.add_theme_font_size_override(&"font_size", 18)
	column.add_child(_headline)
	_compare = Label.new()
	_compare.theme_type_variation = &"GuideText"
	_compare.add_theme_font_size_override(&"font_size", 15)
	_compare.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_compare.custom_minimum_size = Vector2(1100.0, 66.0)
	column.add_child(_compare)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_status_label = Label.new()
	_status_label.theme_type_variation = &"Caption"
	_status_label.add_theme_font_size_override(&"font_size", 14)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_status_label)
	_close = Button.new()
	_close.custom_minimum_size = Vector2(150.0, 40.0)
	_close.pressed.connect(close)
	ring(_close)
	footer.add_child(_close)
	_refresh_prompts()


## Opens on `start_person` with the party and what is owned. Focus lands on a piece
## of the first column so a controller can act at once.
func present(new_people: Array[Dictionary], new_owned: Array[StringName], start_person := 0) -> void:
	people = new_people
	owned = new_owned
	person = clampi(start_person, 0, maxi(people.size() - 1, 0))
	status = ""
	_focus_key = ""
	show()
	_rebuild()


## Re-reads the people after a change, keeping the focus on the same thing.
func refresh(new_people: Array[Dictionary], new_owned: Array[StringName]) -> void:
	people = new_people
	owned = new_owned
	person = clampi(person, 0, maxi(people.size() - 1, 0))
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused is Card:
		_focus_key = "%s:%s" % [(focused as Card).slot, (focused as Card).item_id]
	_rebuild()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func select_person(index: int) -> void:
	if index < 0 or index >= people.size() or index == person:
		return
	person = index
	_focus_key = ""
	_rebuild()


func _process(_delta: float) -> void:
	if visible and _prompt_revision != InputPrompt.revision:
		_refresh_prompts()


## Every prompt names the device used last. Nothing is rebuilt, so the focus, the person
## on show, the comparison and a status message all stay as they are.
func _refresh_prompts() -> void:
	_prompt_revision = InputPrompt.revision
	_close.text = "Back %s" % InputPrompt.by_device("[Esc]", "(B)")
	if status.is_empty():
		_status_label.text = "%s Changes apply and save at once." % InputPrompt.by_device(
			"Enter or click wears · Q / E switch person · Esc back.", "A wears · LB / RB switch person · B back.")
	for card in _cards:
		card.lines.assign(_card_lines(card))
		card.queue_redraw()
	if _shown.is_valid():
		_shown.call()


func _card_lines(card: Card) -> Array[String]:
	return EquipmentText.item_lines(card.item_id) if not card.locked else ["Found through", "doors, goals, Trials"]


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var pad_button := -1
	var pad := event as InputEventJoypadButton
	if pad != null and pad.pressed:
		pad_button = pad.button_index
	var key_code := KEY_NONE
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		key_code = key.physical_keycode
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or pad_button == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		close()
	elif key_code == KEY_Q or pad_button == JOY_BUTTON_LEFT_SHOULDER:
		get_viewport().set_input_as_handled()
		select_person(person - 1)
	elif key_code == KEY_E or pad_button == JOY_BUTTON_RIGHT_SHOULDER:
		get_viewport().set_input_as_handled()
		select_person(person + 1)


## Columns for the person on show: {slot, title, items, worn, removable}.
func columns_for(index: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if index < 0 or index >= people.size():
		return result
	var who := people[index]
	var equipment: HeroEquipment = who["equipment"]
	for slot in EquipmentCatalog.ARMOUR_SLOTS:
		result.append({
			"slot": slot, "title": EquipmentText.SLOT_NAMES[slot],
			"items": EquipmentCatalog.armour_for_slot(slot),
			"worn": equipment.get_armour(slot), "removable": true,
		})
	var job_id := StringName(who.get("job_id", &""))
	var jobs: Array[StringName] = []
	if job_id.is_empty():
		jobs.assign(HeroProgression.JOB_IDS)
	else:
		jobs.append(job_id)
	for job in jobs:
		result.append({
			"slot": WEAPONS, "title": "Weapons" if jobs.size() == 1 else JobCatalog.get_display_name(job),
			"items": EquipmentCatalog.weapon_sets_for_job(job),
			"worn": equipment.get_weapon_set(job), "removable": false,
		})
	return result


func _rebuild() -> void:
	# A tab, a card or "Take off" gets here from its own `pressed`, and Godot refuses to
	# free a button that is still emitting: take it out now, free it when the frame ends.
	for row: Control in [_tab_row, _body]:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	_tabs.clear()
	_cards.clear()
	_removers.clear()
	_grid.clear()
	_shown = Callable()
	for index in people.size():
		var tab := Button.new()
		tab.text = "%s · %s" % [people[index]["name"], people[index]["sub"]]
		dress(tab, index == person, false)
		tab.add_theme_font_size_override(&"font_size", 15)
		tab.custom_minimum_size = Vector2(250.0, 36.0)
		tab.clip_text = true
		tab.pressed.connect(select_person.bind(index))
		_tab_row.add_child(tab)
		_tabs.append(tab)
	for column in columns_for(person):
		_body.add_child(_make_column(column))
	_link_focus()
	_headline.text = "Wearing: %s" % EquipmentText.worn_summary(people[person]["equipment"]) if not people.is_empty() else ""
	_compare.text = "Move to a piece to see what changes."
	_status_label.text = status
	_refresh_prompts()
	_restore_focus.call_deferred()


func _make_column(column: Dictionary) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", ROW_GAP)
	var heading := Label.new()
	heading.text = String(column["title"]).to_upper()
	heading.theme_type_variation = &"Heading"
	heading.add_theme_font_size_override(&"font_size", 17)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	var cells: Array[Control] = []
	for item_id: StringName in column["items"]:
		var card := _make_card(column, item_id)
		box.add_child(card)
		cells.append(card)
		_cards.append(card)
	var slot: StringName = column["slot"]
	if bool(column["removable"]):
		var remove := Button.new()
		remove.text = "Take off"
		remove.custom_minimum_size = Vector2(CARD_SIZE.x, 30.0)
		ring(remove)
		var bare := StringName(column["worn"]).is_empty()
		remove.disabled = bare
		remove.focus_mode = Control.FOCUS_NONE if bare else Control.FOCUS_ALL
		remove.pressed.connect(_ask.bind(slot, &""))
		remove.focus_entered.connect(_describe_remove.bind(column))
		remove.mouse_entered.connect(_describe_remove.bind(column))
		box.add_child(remove)
		_removers[slot] = remove
		if not bare:
			cells.append(remove)
	_grid.append(cells)
	return box


func _make_card(column: Dictionary, item_id: StringName) -> Card:
	var card := Card.new()
	card.slot = column["slot"]
	card.item_id = item_id
	card.custom_minimum_size = CARD_SIZE
	card.worn = StringName(column["worn"]) == item_id
	card.locked = not owned.has(item_id)
	card.title_text = EquipmentCatalog.get_display_name(item_id)
	card.lines.assign(_card_lines(card))
	card.tag = "WORN ✓" if card.worn else ("LOCKED" if card.locked else "Owned")
	dress(card, card.worn, card.locked)
	card.accessibility_name = "%s, %s" % [card.title_text if not card.locked else "Locked piece", card.tag]
	card.focus_entered.connect(_describe.bind(card, column))
	card.mouse_entered.connect(_describe.bind(card, column))
	card.pressed.connect(_pressed.bind(card))
	return card


func _pressed(card: Card) -> void:
	if card.locked:
		status = "Locked. %s." % EquipmentText.EARNED_BY
		_status_label.text = status
		return
	if card.worn:
		status = "%s is already worn." % card.title_text
		_status_label.text = status
		return
	_ask(card.slot, card.item_id)


func _ask(slot: StringName, item_id: StringName) -> void:
	wear_requested.emit(person, slot, item_id)


## Controller-friendly focus: neighbours are explicit, so arrows and the D-pad walk
## the grid the way it looks, from the tabs at the top to Back at the bottom.
func _link_focus() -> void:
	_close.focus_neighbor_top = _close.get_path_to(_grid[0][_grid[0].size() - 1]) if not _grid.is_empty() else NodePath()
	for index in _tabs.size():
		var tab := _tabs[index]
		tab.focus_neighbor_left = tab.get_path_to(_tabs[maxi(index - 1, 0)])
		tab.focus_neighbor_right = tab.get_path_to(_tabs[mini(index + 1, _tabs.size() - 1)])
		tab.focus_neighbor_top = tab.get_path_to(tab)
		if not _grid.is_empty():
			tab.focus_neighbor_bottom = tab.get_path_to(_grid[mini(index, _grid.size() - 1)][0])
	for col in _grid.size():
		var cells: Array = _grid[col]
		for row in cells.size():
			var cell: Control = cells[row]
			cell.focus_neighbor_top = cell.get_path_to(cells[row - 1]) if row > 0 else (cell.get_path_to(_tabs[person]) if not _tabs.is_empty() else NodePath())
			cell.focus_neighbor_bottom = cell.get_path_to(cells[row + 1]) if row < cells.size() - 1 else cell.get_path_to(_close)
			var left: Array = _grid[maxi(col - 1, 0)]
			var right: Array = _grid[mini(col + 1, _grid.size() - 1)]
			cell.focus_neighbor_left = cell.get_path_to(left[mini(row, left.size() - 1)])
			cell.focus_neighbor_right = cell.get_path_to(right[mini(row, right.size() - 1)])
	_close.focus_neighbor_bottom = _close.get_path_to(_close)
	_close.focus_neighbor_left = _close.get_path_to(_close)
	_close.focus_neighbor_right = _close.get_path_to(_close)


func _restore_focus() -> void:
	if not visible or _cards.is_empty():
		if visible:
			_close.grab_focus()
		return
	for card in _cards:
		if "%s:%s" % [card.slot, card.item_id] == _focus_key and not _focus_key.is_empty():
			card.grab_focus()
			return
	# A fresh screen starts on the first piece worn, else the first piece owned.
	for card in _cards:
		if card.worn:
			card.grab_focus()
			return
	_cards[0].grab_focus()


func _describe(card: Card, column: Dictionary) -> void:
	_shown = _describe.bind(card, column)
	var worn_id := StringName(column["worn"])
	var lines: Array[String] = []
	if card.locked:
		_headline.text = "A piece not yet found"
		lines.append("Found through: %s." % EquipmentText.EARNED_BY)
	elif card.worn:
		_headline.text = "%s — worn now" % card.title_text
		lines.append_array(EquipmentText.item_lines(card.item_id))
	else:
		var instead := EquipmentCatalog.get_display_name(worn_id) if not worn_id.is_empty() else "nothing"
		_headline.text = "%s instead of %s" % [card.title_text, instead]
		var changes := EquipmentText.change_lines(worn_id, card.item_id)
		lines.append_array(changes if not changes.is_empty() else ["No change."])
		if card.slot == WEAPONS and coverage_probe.is_valid():
			lines.append_array(coverage_probe.call(person, card.item_id))
	_compare.text = "   ".join(lines)


func _describe_remove(column: Dictionary) -> void:
	_shown = _describe_remove.bind(column)
	var worn_id := StringName(column["worn"])
	if worn_id.is_empty():
		_headline.text = "Nothing worn on your %s" % String(column["title"]).to_lower()
		_compare.text = "Nothing to take off."
		return
	_headline.text = "Take off %s" % EquipmentCatalog.get_display_name(worn_id)
	var lines := EquipmentText.change_lines(worn_id, &"")
	_compare.text = "   ".join(lines if not lines.is_empty() else ["No change."])


func get_text() -> String:
	var lines: Array[String] = [_headline.text, _compare.text]
	for card in _cards:
		lines.append("%s · %s · %s" % [card.slot, card.accessibility_name, " / ".join(card.lines)])
	return "\n".join(lines)


func _mcp_state() -> Dictionary:
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return {
		"visible": visible,
		"person": person,
		"tabs": _tabs.map(func(tab: Button) -> String: return tab.text),
		"cards": _cards.map(func(card: Card) -> String: return "%s:%s:%s" % [card.slot, card.item_id, card.tag]),
		"focus": focused.name if focused != null else "",
		"headline": _headline.text,
		"compare": _compare.text,
	}
