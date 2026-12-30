class_name CharacterSheets
extends Control
## Slot -1 is the player. Keep each actor in place until the panel closes so a
## second click cannot land on a different echo after spending its last point.

signal chosen(option: int, slot: int, level: int)
signal close_requested
## The newest choice made on this sheet during this visit, by slot (-1 is the hero).
signal undo_requested(slot: int)
## A skill node was bought on the sheet of `slot` (-1 is the hero).
signal skill_requested(slot: int, skill_id: StringName)

const PER_PAGE := 2
const STEP := CharacterSheet.WIDTH + 16

@onready var title: Label = $Title
@onready var pages: HBoxContainer = $Pages

var sheets: Array[CharacterSheet] = []
var active: CharacterSheet
var page := 0
var _page_count := 1
## The tab each sheet shows, by slot, for this visit: what it opened on, then what the
## player picked. A rebuild keeps it, so nothing flips a page under the player.
var _tabs: Dictionary = {}
var _hint_choose := false
var _hint_undo := false
var _hint_tabs := false
var _prompt_revision := -1


func _ready() -> void:
	$Close.pressed.connect(close_requested.emit)
	$Pages/Previous.pressed.connect(turn_page.bind(-1))
	$Pages/Next.pressed.connect(turn_page.bind(1))


func _process(_delta: float) -> void:
	if visible and _prompt_revision != InputPrompt.revision:
		_refresh_hint()


## The footer and the Close button name the controls of the device used last.
func _refresh_hint() -> void:
	_prompt_revision = InputPrompt.revision
	var pad := InputPrompt.device == InputPrompt.Device.GAMEPAD
	var parts: Array[String] = ["D-pad   Move" if pad else "Arrows   Move"]
	if _hint_choose:
		parts.append("(A)   Choose" if pad else "1 / 2 / 3 / Enter   Choose")
	parts.append("(B)   Close" if pad else "Esc   Close")
	if _hint_tabs:
		parts.append("(Y)   Build or Skills" if pad else "Tab   Build or Skills")
	if pages.visible:
		parts.append("(LB) (RB)   Echo pages" if pad else "PgUp / PgDn   Echo pages")
	if _hint_undo:
		parts.append("(X)   Undo" if pad else "Z / X   Undo")
	$Hint.text = "      ·      ".join(PackedStringArray(parts))
	$Close.text = "Close   %s" % InputPrompt.for_action(&"level_up")
	for sheet in sheets:
		sheet.refresh_prompts()
	if active != null:
		title.text = active.title


func present(
	player: HeroActor, build: HeroProgression, hero_name: String, echoes: Array[EchoActor],
	needs: Array[StringName], total: int, next_slot: int, can_choose := true,
	undoable: Array[int] = [], skill_views := {}
) -> void:
	var order: Array[int] = []
	var preferred := next_slot
	var row := -1
	if visible and active != null:
		for sheet in sheets:
			if sheet.slot >= 0:
				order.append(sheet.slot)
		preferred = active.slot
		row = _focused_row()
	else:
		page = 0
		_tabs.clear()
		var replaying: Array[int] = []
		for i in echoes.size():
			if not is_instance_valid(echoes[i]) or echoes[i].is_defeated:
				continue
			if echoes[i].get_pending_extension_levels().is_empty():
				replaying.append(i)
			else:
				order.append(i)
		order.append_array(replaying)
	for sheet in sheets:
		sheet.hide()
		sheet.queue_free()
	sheets.clear()
	active = null
	var hero_pending := build.get_pending_choice_levels()
	_add_sheet().present(player, build, hero_name, -1, hero_pending, needs,
		can_choose, undoable.has(-1), skill_views.get(-1, {}), _start_tab(-1, hero_pending, skill_views))
	for slot in order:
		var echo := echoes[slot]
		if is_instance_valid(echo) and not echo.is_defeated:
			var echo_pending := echo.get_pending_extension_levels()
			_add_sheet().present(echo, echo.progression, echo.hero_record.display_name,
				slot, echo_pending, needs, can_choose, undoable.has(slot),
				skill_views.get(slot, {}), _start_tab(slot, echo_pending, skill_views))
	_page_count = maxi(1, ceili(float(sheets.size() - 1) / PER_PAGE))
	pages.visible = _page_count > 1
	var noun := "choice" if total == 1 else "choices"
	var points := 0
	for view: Dictionary in skill_views.values():
		points += SkillPoints.spendable(view["plan"])
	var point_text := "" if points == 0 else "   ·   %d skill %s" % [points, "point" if points == 1 else "points"]
	if total == 0:
		var blocked := points > 0 and not skill_views.is_empty() and not bool(skill_views[-1]["can_buy"])
		var waiting := "   ·   Clear the room first" if blocked else ""
		$Summary.text = "Paused   ·   %s%s" % ["Everyone is up to date" if points == 0 else point_text.trim_prefix("   ·   "), waiting]
	elif can_choose:
		$Summary.text = "Paused   ·   %d %s left%s%s" % [total, noun, _owners(), point_text]
	else:
		$Summary.text = "Paused   ·   %d %s waiting%s   ·   Clear the room first" % [total, noun, _owners()]
	_hint_choose = total > 0 and can_choose
	_hint_undo = not undoable.is_empty()
	_hint_tabs = not skill_views.is_empty()
	_refresh_hint()
	var target := 0
	for i in sheets.size():
		if sheets[i].slot == next_slot:
			target = i
		if sheets[i].slot == preferred and sheets[i].level > 0:
			target = i
			break
	if target > 0:
		page = floori(float(target - 1) / PER_PAGE)
	show()
	_layout()
	sheets[target].focus_option(row if sheets[target].slot == preferred else -1)


## The page a sheet shows: what the player picked this visit, else what it opens on.
func _start_tab(for_slot: int, pending: Array[int], skill_views: Dictionary) -> int:
	if not _tabs.has(for_slot):
		_tabs[for_slot] = CharacterSheet.default_tab(pending, skill_views.get(for_slot, {}))
	return _tabs[for_slot]


## Who holds the waiting choices, only when more than one character does.
func _owners() -> String:
	var owners: Array[String] = []
	for sheet in sheets:
		if sheet.level > 0:
			owners.append("%s ×%d" % [sheet.owner_name, sheet.pending_count])
	return "   ·   %s" % "   ".join(PackedStringArray(owners)) if owners.size() > 1 else ""


func _add_sheet() -> CharacterSheet:
	var sheet := CharacterSheet.new()
	$Columns.add_child(sheet)
	sheet.chosen.connect(chosen.emit)
	sheet.undo_requested.connect(undo_requested.emit)
	sheet.skill_requested.connect(skill_requested.emit)
	sheet.tab_changed.connect(func(for_slot: int, value: int) -> void: _tabs[for_slot] = value)
	sheet.retitled.connect(func(changed: CharacterSheet) -> void:
		if changed == active:
			title.text = changed.title)
	sheet.selected.connect(_select)
	sheets.append(sheet)
	return sheet


func _layout() -> void:
	page = clampi(page, 0, _page_count - 1)
	$Pages/Page.text = "Echoes  %d / %d" % [page + 1, _page_count]
	var start := (size.x - CharacterSheet.WIDTH - STEP * mini(PER_PAGE, sheets.size() - 1)) * 0.5
	for i in sheets.size():
		var column := i - page * PER_PAGE
		sheets[i].visible = i == 0 or (column > 0 and column <= PER_PAGE)
		sheets[i].position.x = start + (0 if i == 0 else STEP * column)


func turn_page(direction: int) -> void:
	if _page_count < 2:
		return
	page = posmod(page + direction, _page_count)
	_layout()
	sheets[page * PER_PAGE + 1].focus_option()


func _select(sheet: CharacterSheet) -> void:
	active = sheet
	title.text = active.title
	for other in sheets:
		other.set_active(other == sheet)


func _focused_row() -> int:
	var button := get_viewport().gui_get_focus_owner() as Button
	return active.buttons.find(button) if button else -1


func _move_column(direction: int) -> void:
	var index := sheets.find(active)
	var first := page * PER_PAGE + 1
	var last := mini(first + PER_PAGE - 1, sheets.size() - 1)
	var row := _focused_row()
	if direction > 0 and index == last and page + 1 < _page_count:
		turn_page(1)
	elif direction < 0 and index == first and page > 0:
		turn_page(-1)
	elif index == 0:
		sheets[first if direction > 0 and last > 0 else last].focus_option(row)
	else:
		var next := index + direction
		sheets[next if next >= first and next <= last else 0].focus_option(row)


func _input(event: InputEvent) -> void:
	if not visible or not active or not event.is_pressed() or event.is_echo():
		return
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var code := key.physical_keycode if key else KEY_NONE
	if key and code == KEY_NONE:
		code = key.keycode
	var joy := pad.button_index if pad else JOY_BUTTON_INVALID
	var row := _focused_row()
	if code == KEY_PAGEUP or joy == JOY_BUTTON_LEFT_SHOULDER:
		turn_page(-1)
	elif code == KEY_PAGEDOWN or joy == JOY_BUTTON_RIGHT_SHOULDER:
		turn_page(1)
	elif code == KEY_TAB or joy == JOY_BUTTON_Y:
		if not active.has_tree():
			return
		active.toggle_tab()
	elif event.is_action_pressed(&"ui_left") or joy == JOY_BUTTON_DPAD_LEFT:
		if not (active.tab == CharacterSheet.TAB_SKILLS and active.skill_view.navigate(Vector2i(-1, 0))):
			_move_column(-1)
	elif event.is_action_pressed(&"ui_right") or joy == JOY_BUTTON_DPAD_RIGHT:
		if not (active.tab == CharacterSheet.TAB_SKILLS and active.skill_view.navigate(Vector2i(1, 0))):
			_move_column(1)
	elif event.is_action_pressed(&"ui_up") or joy == JOY_BUTTON_DPAD_UP:
		if active.tab == CharacterSheet.TAB_SKILLS:
			active.skill_view.navigate(Vector2i(0, -1))
		else:
			active.focus_option(posmod(row - 1, active.buttons.size()))
	elif event.is_action_pressed(&"ui_down") or joy == JOY_BUTTON_DPAD_DOWN:
		if active.tab == CharacterSheet.TAB_SKILLS:
			active.skill_view.navigate(Vector2i(0, 1))
		else:
			active.focus_option(posmod(row + 1, active.buttons.size()))
	elif code == KEY_Z or joy == JOY_BUTTON_X:
		if not active.can_undo:
			return
		undo_requested.emit(active.slot)
	elif active.tab == CharacterSheet.TAB_SKILLS:
		if joy != JOY_BUTTON_A:
			return
		active.skill_view.press_focused()
	elif joy == JOY_BUTTON_A or (code >= KEY_1 and code <= KEY_9):
		var option := row if pad else code - KEY_1
		if active.choosable and option >= 0 and option < active.buttons.size():
			active.buttons[option].pressed.emit()
	else:
		return
	get_viewport().set_input_as_handled()
