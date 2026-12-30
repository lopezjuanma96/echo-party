class_name ArmouryScreen
extends Control
## One paper doll per person. The chosen slot always has a list open, so Back
## leaves the screen. Only HubController acts on a request and saves it.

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

const Comparison := preload("res://src/hub/armoury_comparison.gd")
const DOLL := "res://assets/art/armoury.png"
const SHADOWS := {&"head": &"iron_helm", &"body": &"traveler_coat", &"feet": &"swift_boots", WEAPONS: &"greatsword"}

## One per person: {name, sub, job_id, build: HeroProgression, equipment: HeroEquipment}. `job_id` is empty
## for the hero who has not chosen a job, who is dressed for all three.
var people: Array[Dictionary] = []
var owned: Array[StringName] = []
## Optional `(person, set_id) -> Array[String]`: what a weapon set does to the Trial.
var coverage_probe := Callable()
var person := 0
var status := ""

var _tabs: Array[Button] = []
var _slots: Array[Button] = []
var _cards: Array[Card] = []
var _remove: Button
var _figure: Panel
var _tab_row: HBoxContainer
var _list: VBoxContainer
var _compare: Comparison
var _headline: Label
var _status_label: Label
var _guide: Label
var _close: Button
var _grid: Array = []
var _columns: Array[Dictionary] = []
var _selected := 0
var _prompt_revision := -1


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


## Empty sockets use the contour of the slot's emblem. CourtIcon supplies a
## letter fallback for missing pieces, and empty wells keep their slot labels.
static func draw_piece(canvas: Control, slot: StringName, id: StringName, at: Vector2, pixel: int) -> void:
	if not id.is_empty():
		CourtIcon.draw_spell(canvas, id, at, pixel)
		return
	if ResourceLoader.exists(CourtIcon.EMBLEM_SHEET):
		var sheet := load(CourtIcon.EMBLEM_SHEET) as Texture2D
		var source := Rect2(CourtIcon.EMBLEMS.find(SHADOWS[slot]) * 16, 0, 16, 16)
		var rect := Rect2(at - Vector2.ONE * 8 * pixel, Vector2.ONE * 16 * pixel)
		canvas.draw_texture_rect_region(sheet, rect, source, Color("050614"))
		rect.position.y -= 2
		canvas.draw_texture_rect_region(sheet, rect, source, Color("343451"))
	else:
		CourtIcon.draw_spell(canvas, SHADOWS[slot], at, pixel)


class Slot extends Button:
	var slot: StringName
	var item_id: StringName
	var title: String

	func _draw() -> void:
		var center := size.x * 0.5
		ArmouryScreen.draw_piece(self, slot, item_id, Vector2(center, 36), 4)
		draw_string(get_theme_font(&"font"), Vector2(0, 82), title, HORIZONTAL_ALIGNMENT_CENTER,
				size.x, 16, CREAM)


class Card extends Button:
	var slot: StringName
	var item_id: StringName
	var worn := false
	var locked := false
	var title_text := ""
	var tag := ""

	func _draw() -> void:
		var font := get_theme_font(&"font")
		if locked:
			ArmouryScreen.draw_piece(self, slot, &"", Vector2(34, 26), 2)
			draw_string(font, Vector2(70, 32), "Locked", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, MIST)
			draw_string(font, Vector2(size.x - 35, 32), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, MIST)
			return
		ArmouryScreen.draw_piece(self, slot, item_id, Vector2(42, 42), 4)
		draw_string(font, Vector2(84, 37), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, CREAM)
		draw_string(font, Vector2(84, 62), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, GOLD if worn else MIST)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = THEME
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.04, 0.045, 0.12, 0.88)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	# A fixed, even design rectangle leaves the art and every focus target
	# stationary across persons, locked lists, comparison changes and HUD sizes.
	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(1216, 644)
	center.add_child(panel)
	var title := _label(panel, Rect2(26, 14, 260, 64), 36, GOLD)
	title.theme_type_variation = &"DisplayHeading"
	title.text = "ARMOURY"
	_tab_row = HBoxContainer.new()
	_tab_row.alignment = BoxContainer.ALIGNMENT_END
	_tab_row.add_theme_constant_override(&"separation", 14)
	_place(panel, _tab_row, Rect2(292, 16, 902, 60))
	_figure = Panel.new()
	_figure.add_theme_stylebox_override(&"panel", card_style(false, true))
	_place(panel, _figure, Rect2(22, 94, 366, 458))
	_headline = _label(panel, Rect2(406, 94, 272, 38), 19, GOLD)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 12)
	_place(panel, _list, Rect2(406, 138, 272, 410))
	_compare = Comparison.new()
	_place(panel, _compare, Rect2(696, 94, 498, 458))
	_guide = _label(panel, Rect2(26, 565, 970, 30), 17, MINT)
	_status_label = _label(panel, Rect2(26, 596, 970, 28), 16, MIST)
	_close = Button.new()
	_close.pressed.connect(close)
	ring(_close)
	_place(panel, _close, Rect2(1024, 574, 170, 44))
	_refresh_prompts()


func _place(parent: Node, control: Control, rect: Rect2) -> void:
	parent.add_child(control)
	control.position = rect.position
	control.size = rect.size


func _label(parent: Node, rect: Rect2, pixels: int, color: Color) -> Label:
	var label := Label.new()
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", pixels)
	label.add_theme_color_override(&"font_color", color)
	_place(parent, label, rect)
	return label


func present(new_people: Array[Dictionary], new_owned: Array[StringName], start_person := 0) -> void:
	status = ""
	_selected = 0
	person = start_person
	show()
	people = new_people
	owned = new_owned
	_rebuild()


func refresh(new_people: Array[Dictionary], new_owned: Array[StringName]) -> void:
	people = new_people
	owned = new_owned
	_rebuild(true)


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func select_person(index: int) -> void:
	if index < 0 or index >= people.size() or index == person:
		return
	person = index
	status = ""
	_rebuild()


func _process(_delta: float) -> void:
	if visible and _prompt_revision != InputPrompt.revision:
		_refresh_prompts()


func _refresh_prompts() -> void:
	_prompt_revision = InputPrompt.revision
	_close.text = "Back %s" % InputPrompt.by_device("[Esc]", "(B)")
	_guide.text = InputPrompt.by_device(
			"Arrows to move     ·     Enter or click to choose a slot or piece     ·     Q / E switch person",
			"D-pad to move     ·     A to choose a slot or piece     ·     LB / RB switch person")
	_status_label.text = status if not status.is_empty() else "Changes apply and save at once."
	_compare.queue_redraw()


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
			"slot": WEAPONS, "title": JobCatalog.get_display_name(job),
			"items": EquipmentCatalog.weapon_sets_for_job(job),
			"worn": equipment.get_weapon_set(job), "removable": false,
		})
	return result


## Detach immediately, free only after the current pressed signal has returned.
func _clear(row: Control) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()


func _rebuild(after_change := false) -> void:
	person = clampi(person, 0, maxi(people.size() - 1, 0))
	_clear(_tab_row)
	_clear(_figure)
	_tabs.clear()
	_slots.clear()
	_columns = columns_for(person)
	for index in people.size():
		var who := people[index]
		var tab := Button.new()
		tab.text = "%s · %s" % [who["name"], who["sub"]]
		tab.custom_minimum_size.x = 290
		tab.clip_text = true
		tab.add_theme_font_size_override(&"font_size", 17)
		dress(tab, index == person, false)
		for state in ["normal", "pressed", "hover_pressed", "hover"]:
			tab.get_theme_stylebox(state).content_margin_left = 54
		tab.pressed.connect(select_person.bind(index))
		_tab_row.add_child(tab)
		_tabs.append(tab)
		var portrait := CourtIcon.new()
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(tab, portrait, Rect2(6, -2, 64, 64))
		portrait.present(HeroProgression.JOB_NOVICE if index == 0 else who["job_id"], index > 0)
	if _columns.is_empty():
		_headline.text = ""
		_close.focus_neighbor_top = NodePath()
		_clear(_list)
		_cards.clear()
		_compare.hide()
		_close.grab_focus()
		return
	_compare.show()
	_make_figure()
	_open_slot(mini(_selected, _columns.size() - 1), after_change)


func _make_figure() -> void:
	var weapons := _label(_figure, Rect2(6, 0, 116, 44), 17, MIST)
	weapons.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	weapons.text = "Weapons"
	var armour := _label(_figure, Rect2(138, 0, 194, 44), 17, MIST)
	armour.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	armour.text = "Armour"
	if ResourceLoader.exists(DOLL):
		var art := TextureRect.new()
		var cell := AtlasTexture.new()
		cell.atlas = load(DOLL)
		cell.region = Rect2(0 if person == 0 else 64, 0, 64, 64)
		art.texture = cell
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(_figure, art, Rect2(43, 50, 384, 384))
	else:
		var portrait := CourtIcon.new()
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(_figure, portrait, Rect2(75, 82, 320, 320))
		portrait.present(HeroProgression.JOB_NOVICE if person == 0 else people[person]["job_id"], person > 0)
	for index in _columns.size():
		var column := _columns[index]
		var button := Slot.new()
		button.slot = column.slot
		button.item_id = column.worn
		button.title = column.title
		var worn := "Empty" if button.item_id.is_empty() else EquipmentCatalog.get_display_name(button.item_id)
		button.accessibility_name = "%s, %s" % [button.title, worn]
		button.pressed.connect(_open_slot.bind(index))
		var weapon := button.slot == WEAPONS
		var row := index if not weapon else (index - 3 if _columns.size() > 4 else 1)
		_place(_figure, button, Rect2(12 if weapon else 187, 76 + row * 120, 104 if weapon else 96, 94))
		_slots.append(button)


func _open_slot(index: int, after_change := false) -> void:
	if not after_change:
		status = ""
	_selected = index
	for i in _slots.size():
		dress(_slots[i], index == i, false)
	_clear(_list)
	_cards.clear()
	_remove = null
	var column := _columns[index]
	_headline.text = column.title if column.slot != WEAPONS else "%s weapons" % column.title
	var worn := StringName(column.worn)
	var available: Array[StringName] = []
	var locked: Array[StringName] = []
	if not worn.is_empty():
		available.append(worn)
	for id: StringName in column.items:
		if id == worn:
			continue
		if owned.has(id):
			available.append(id)
		else:
			locked.append(id)
	for id in available:
		_add_piece(column, id, false)
	if column.removable and not worn.is_empty():
		_remove = Button.new()
		_remove.text = "Take off"
		_remove.custom_minimum_size.y = 44
		ring(_remove)
		_remove.pressed.connect(_ask.bind(column.slot, &""))
		_list.add_child(_remove)
		_preview_on_focus(_remove, &"", false)
	for id in locked:
		_add_piece(column, id, true)
	_link_focus()
	_refresh_prompts()
	# Show a real trade immediately if one is available. After a change,
	# follow the newly worn piece to its new position at the top of the list.
	var first := 1 if available.size() > 1 and not worn.is_empty() and not after_change else 0
	_cards[first].grab_focus()


func _add_piece(column: Dictionary, id: StringName, locked: bool) -> void:
	var card := Card.new()
	card.slot = column.slot
	card.item_id = id
	card.worn = column.worn == id
	card.locked = locked
	card.title_text = EquipmentCatalog.get_display_name(id)
	card.tag = "WORN ✓" if card.worn else ("LOCKED" if locked else "Owned")
	card.custom_minimum_size.y = 52 if locked else 86
	dress(card, card.worn, locked)
	card.accessibility_name = "Locked piece" if locked else "%s, %s" % [card.title_text, card.tag]
	card.pressed.connect(_pressed.bind(card))
	_list.add_child(card)
	_cards.append(card)
	_preview_on_focus(card, id, locked)


func _preview_on_focus(button: Button, id: StringName, locked: bool) -> void:
	button.focus_entered.connect(_describe.bind(id, locked))
	# Moving the pointer onto a piece moves the ring too. Ignore synthetic
	# mouse enters when buttons reorder under a stationary pointer.
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and not event.relative.is_zero_approx():
			button.grab_focus())


func _describe(id: StringName, locked: bool) -> void:
	var column := _columns[_selected]
	var coverage: Array[String] = []
	if column.slot == WEAPONS and not locked and id != column.worn and coverage_probe.is_valid():
		coverage.assign(coverage_probe.call(person, id))
	_compare.present(people[person], column.slot, column.worn, id, locked, coverage)


func _pressed(card: Card) -> void:
	if card.locked:
		status = "Locked. %s." % EquipmentText.EARNED_BY
	elif card.worn:
		status = "%s is already worn." % card.title_text
	else:
		_ask(card.slot, card.item_id)
		return
	_status_label.text = status


func _ask(slot: StringName, item_id: StringName) -> void:
	wear_requested.emit(person, slot, item_id)


## Across the doll from weapons to armour to pieces. Left from the list
## always returns to the slot that opened it.
func _link_focus() -> void:
	_grid = [_slots.slice(3), _slots.slice(0, 3), _list.get_children()]
	for index in _tabs.size():
		var tab := _tabs[index]
		tab.focus_neighbor_left = tab.get_path_to(_tabs[maxi(index - 1, 0)])
		tab.focus_neighbor_right = tab.get_path_to(_tabs[mini(index + 1, _tabs.size() - 1)])
		tab.focus_neighbor_top = tab.get_path_to(tab)
		tab.focus_neighbor_bottom = tab.get_path_to(_slots[_selected])
	for col in _grid.size():
		var cells: Array = _grid[col]
		for row in cells.size():
			var cell: Control = cells[row]
			cell.focus_neighbor_top = cell.get_path_to(cells[row - 1] if row > 0 else _tabs[person])
			cell.focus_neighbor_bottom = cell.get_path_to(cells[row + 1] if row < cells.size() - 1 else _close)
			var left: Control = cell
			var right: Control = cell
			match col:
				0:
					right = _slots[1 if cells.size() == 1 else row]
				1:
					left = _slots[3 if _slots.size() == 4 else 3 + row]
					right = _cards[0]
				2:
					left = _slots[_selected]
			cell.focus_neighbor_left = cell.get_path_to(left)
			cell.focus_neighbor_right = cell.get_path_to(right)
	_close.focus_neighbor_top = _close.get_path_to(_grid[2].back())
	_close.focus_neighbor_bottom = _close.get_path_to(_close)
	_close.focus_neighbor_left = _close.get_path_to(_close)
	_close.focus_neighbor_right = _close.get_path_to(_close)


func get_text() -> String:
	var lines: Array[String] = [_headline.text, _compare.get_text()]
	for card in _cards:
		lines.append("%s · %s" % [card.slot, card.accessibility_name])
	return "\n".join(lines)


func _mcp_state() -> Dictionary:
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return {
		"visible": visible,
		"person": person,
		"tabs": _tabs.map(func(tab: Button) -> String: return tab.text),
		"slots": _slots.map(func(button: Button) -> String: return button.accessibility_name),
		"cards": _cards.map(func(card: Card) -> String: return "%s:%s:%s" % [card.slot, card.item_id, card.tag]),
		"focus": focused.name if focused != null else "",
		"headline": _headline.text,
		"compare": _compare.get_text(),
	}
