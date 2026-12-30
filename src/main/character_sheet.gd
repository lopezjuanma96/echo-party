class_name CharacterSheet
extends Control
## A paused snapshot. Only the buttons can request a change, by slot and level.

signal chosen(option: int, slot: int, level: int)
signal selected(sheet: CharacterSheet)
signal undo_requested(slot: int)
signal skill_requested(slot: int, skill_id: StringName)
signal tab_changed(slot: int, tab: int)
## The footer line changed (the tab or the device did) and this sheet is the one it names.
signal retitled(sheet: CharacterSheet)

const WIDTH := 376
const HEIGHT := 568
const GOLD := Color("ffe376")
const GLASS := Color("4ce2dc")
const STEEL := Color("adc7dc")
const INK := Color("101126")
const IVORY := Color("fff4d6")
const JOB_KITS := {
	&"vanguard": "Up front: guards, breaks casts",
	&"arcanist": "From afar: hits whole groups",
	&"mender": "Support: heals and protects",
}
## The Build page, top to bottom. Nothing on it is smaller than `TEXT_SIZE`.
const TEXT_SIZE := 14
const COVER_TOP := 148
const WEAPONS_TOP := 172
const LOOT_TOP := 210
const VITALS_TOP := 252
const KIT_TOP := 280
const ATTRIBUTES_TOP := 302
const ROW_TOP := 330
const ROW_STRIDE := 47
const ROW_HEIGHT := 44
const NOTE_TOP := 516
## The job choice: what was picked so far, then the three cards.
const PICKS_TOP := 281
const JOBS_TOP := 302
const JOB_STRIDE := 87
const JOB_HEIGHT := 86
const WARNING := Color("ff8471")
## The two pages of a sheet: its build (weapons, attributes) and its skill tree.
const TAB_BUILD := 0
const TAB_SKILLS := 1
const TABS_TOP := 536
const SKILLS_TOP := 144

var slot: int
var level := 0
var advancing := false
## False when nothing is pending here, or the room rule holds the choices back.
var choosable := false
var title: String
## "PLAYER" or "ECHO 2", and how many levels wait here.
var owner_name := ""
var pending_count := 0
## True when this visit made a choice here that can still be taken back.
var can_undo := false
## Skill points this sheet can still spend, and whether the room rule lets it.
var skill_points := 0
var can_buy := true
## The buttons of the page in view: the attribute or job buttons, or the skill nodes.
var buttons: Array[Button] = []
var tab := TAB_BUILD
var skill_view: SkillTreeView
var _build_buttons: Array[Button] = []
var _build_page: Control
var _page: Control = self
var _tab_buttons: Array[Button] = []
var _tab_hint: Label
var _build_note: Label
var _who := ""
var _level_title := ""
var _accent: Color
var _equipment := HeroEquipment.new()
var _active := false
var _attribute_buttons: Array[Button] = []
var _job_texts: Array[String] = []
var _undo_button: Button


func present(
	actor: HeroActor, build: HeroProgression, display_name: String,
	index: int, pending: Array[int], needs: Array[StringName], can_choose := true,
	undoable := false, skills := {}, start_tab := TAB_BUILD
) -> void:
	size = Vector2(WIDTH, HEIGHT)
	slot = index
	var echo := actor as EchoActor
	_equipment = actor.equipment
	_accent = GOLD if slot < 0 else GLASS
	var role := "PLAYER" if slot < 0 else "ECHO %d" % (slot + 1)
	owner_name = role.capitalize()
	pending_count = pending.size()
	can_undo = undoable
	var job := JobCatalog.get_display_name(build.get_job_id())
	level = pending[0] if not pending.is_empty() else 0
	advancing = slot < 0 and level == HeroProgression.ADVANCEMENT_LEVEL
	choosable = level > 0 and can_choose
	var has_tree := not advancing and not skills.is_empty() and (skills["plan"] as HeroProgression).get_job_id() != HeroProgression.JOB_NOVICE
	skill_points = SkillPoints.spendable(skills["plan"]) if has_tree else 0
	can_buy = bool(skills.get("can_buy", true))
	_who = "%s · %s" % [role, display_name]
	_level_title = "LEVEL %d — CHOOSE %s" % [level, "A JOB" if advancing else "AN ATTRIBUTE"]
	if echo:
		_level_title = "%s · %s (%s) · %s" % [role, display_name, job, _level_title]
	title = _compose_title()
	if not choosable:
		focus_mode = FOCUS_ALL
		focus_entered.connect(selected.emit.bind(self))

	_label(Rect2(20, 10, 166, 30), role, 19, _accent)
	var badge := "%d PENDING" % pending.size() if level > 0 else "UP TO DATE"
	if level == 0 and skill_points > 0:
		badge = "%d TO SPEND" % skill_points
	_label(Rect2(226, 12, 132, 28), badge, 15, INK if level > 0 else (_accent if skill_points > 0 else STEEL), HORIZONTAL_ALIGNMENT_CENTER)
	if can_undo:
		var undo := Button.new()
		_undo_button = undo
		undo.text = "Undo  [Z / X]"
		undo.add_theme_font_size_override(&"font_size", 14)
		undo.focus_mode = FOCUS_NONE
		undo.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		undo.accessibility_name = "Undo the last choice for %s" % _who
		undo.tooltip_text = "Take back the last choice made here, until the sheets close"
		undo.pressed.connect(undo_requested.emit.bind(slot))
		_place(undo, Rect2(112, 10, 108, 32))
	_icon(build.get_job_id(), 16, 49, 96, echo != null)
	_label(Rect2(124, 48, 234, 32), display_name, 24)
	_label(Rect2(124, 81, 234, 24), "%s  ·  Lv %d" % [job, build.level], 18, _accent)
	var xp := build.get_experience_into_level()
	var cost := build.get_experience_to_next_level()
	_label(Rect2(124, 108, 234, 22), "XP  %d / %d" % [xp, cost], 15, STEEL)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = cost
	bar.value = xp
	_place(bar, Rect2(124, 134, 234, 10))

	_build_page = Control.new()
	_build_page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_build_page)
	_build_page.size = Vector2(WIDTH, HEIGHT)
	_page = _build_page
	_coverage(build.get_job_id())
	for i in 2:
		var x := 18 + i * 174
		var weapon := actor.weapon_loadout[i] if i < actor.weapon_loadout.size() else &""
		var held := not weapon.is_empty()
		_icon(weapon, x + 6, WEAPONS_TOP + 1, 32)
		_label(Rect2(x + 46, WEAPONS_TOP + 2, 116, 30), WeaponCatalog.get_display_name(weapon) if held else "Empty",
			18, IVORY if held else STEEL)
	if echo:
		var record := echo.hero_record.replay_progression()
		var history := "%s  ·  Lv %d" % [JobCatalog.get_display_name(record.get_job_id()), record.level]
		_label(Rect2(28, LOOT_TOP + 1, 116, 36), "Recorded", 16, STEEL)
		_label(Rect2(136, LOOT_TOP + 1, 212, 36), history, 17, GLASS, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_loot(18, "Charm", actor.run_loadout.charm_id)
		_loot(192, "Item", actor.run_loadout.item_id)

	# Health, then the damage each school of weapons and spells starts from.
	var stats := build.get_stats()
	_icon(&"vitality", 22, VITALS_TOP + 5, 16)
	_label(Rect2(42, VITALS_TOP, 100, 26), "%d/%d HP" % [ceili(actor.health), actor.max_health], 16)
	_icon(&"might", 146, VITALS_TOP + 5, 16)
	_label(Rect2(166, VITALS_TOP, 86, 26), "%d weapon" % roundi(stats.might_power), 16)
	_icon(&"intellect", 256, VITALS_TOP + 5, 16)
	_label(Rect2(276, VITALS_TOP, 82, 26), "%d magic" % roundi(stats.magic_power), 16)
	if advancing:
		_label(Rect2(20, PICKS_TOP, 336, 20), "Picked: %s" % AttributeInfo.picks_summary(build), 15, _accent)
		_jobs(build, needs)
	else:
		_label(Rect2(20, KIT_TOP, 336, 20), get_kit_line(build.get_job_id(), build.level), 15, _accent)
		_label(Rect2(20, ATTRIBUTES_TOP, 200, 26), "Attributes", 19, _accent)
		if level > 0:
			var verb := "Extend" if echo else "Choose"
			_label(Rect2(211, ATTRIBUTES_TOP, 145, 26), "%s Lv %d" % [verb, level], 16, STEEL, HORIZONTAL_ALIGNMENT_RIGHT)
		_attributes(build)
	_page = self
	_build_buttons = buttons
	if has_tree:
		_skills_tab(skills, echo)
		set_tab(start_tab, false)
	refresh_prompts()


## The Skills page and the strip of tabs under it.
func _skills_tab(skills: Dictionary, echo: EchoActor) -> void:
	var plan: HeroProgression = skills["plan"]
	var live: HeroProgression = skills["live"]
	var note := "Spent now, undone until you close."
	if echo != null:
		var recorded := plan.level
		note = "Spends its record (Lv %d); ranks go live as it levels." % recorded if plan != live else "Past its record; spent now."
	skill_view = SkillTreeView.new()
	skill_view.position = Vector2(0, SKILLS_TOP)
	skill_view.size = Vector2(WIDTH, TABS_TOP - SKILLS_TOP)
	add_child(skill_view)
	skill_view.present(plan, live, bool(skills["can_buy"]), _accent, note)
	skill_view.buy_requested.connect(func(skill_id: StringName) -> void: skill_requested.emit(slot, skill_id))
	skill_view.node_focused.connect(selected.emit.bind(self))
	skill_view.visible = false
	var names := ["Build", "Skills" if skill_points <= 0 else "Skills  +%d" % skill_points]
	for i in 2:
		var button := Button.new()
		button.text = "  " + names[i]
		button.toggle_mode = true
		# Centred text lands on half pixels and the thin "+" of "Skills  +6" can drop out.
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = FOCUS_NONE
		button.add_theme_font_size_override(&"font_size", 15)
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.accessibility_name = "%s tab of %s" % [names[i], title]
		button.pressed.connect(set_tab.bind(i))
		_place(button, Rect2(18 + i * 118, TABS_TOP, 114, 28))
		_tab_buttons.append(button)
	_tab_hint = _label(Rect2(256, TABS_TOP, 102, 28), "[Tab]", 14, STEEL, HORIZONTAL_ALIGNMENT_RIGHT)


func has_tree() -> bool:
	return skill_view != null


## Shows the build or the skills. The sheet keeps both; only one is in view.
func set_tab(value: int, announce := true) -> void:
	if value == TAB_SKILLS and skill_view == null:
		value = TAB_BUILD
	tab = value
	_build_page.visible = tab == TAB_BUILD
	if skill_view != null:
		skill_view.visible = tab == TAB_SKILLS
		buttons = _build_buttons if tab == TAB_BUILD else _skill_buttons()
		for i in _tab_buttons.size():
			_tab_buttons[i].set_pressed_no_signal(i == tab)
	_write_keys()
	_retitle()
	queue_redraw()
	if announce:
		tab_changed.emit(slot, tab)
		if _active or has_focus():
			focus_option()


func toggle_tab() -> void:
	if has_tree():
		set_tab(TAB_SKILLS if tab == TAB_BUILD else TAB_BUILD)


## The page a sheet opens on: its Skills when spending points is all it has to do, else
## its Build. `pending` are the levels still waiting for a choice, `skills` the sheet's
## view of its tree. The room rule counts: points that cannot be spent now open nothing.
static func default_tab(pending: Array[int], skills: Dictionary) -> int:
	if not pending.is_empty() or skills.is_empty() or not bool(skills.get("can_buy", false)):
		return TAB_BUILD
	var plan: HeroProgression = skills["plan"]
	if plan.get_job_id() == HeroProgression.JOB_NOVICE or SkillPoints.spendable(plan) <= 0:
		return TAB_BUILD
	return TAB_SKILLS


## What is left to do here when no level waits: "2 skill points · Tab opens Skills". On
## Skills it does not send the player there; with nothing left it says so.
func status_line(on_skills := false) -> String:
	if skill_points <= 0:
		return "No choices pending"
	var points := "%d skill %s" % [skill_points, "point" if skill_points == 1 else "points"]
	if not can_buy:
		return "%s  ·  Clear the room first" % points
	if on_skills:
		return "%s to spend" % points
	return "%s  ·  %s opens Skills" % [points, InputPrompt.by_device("Tab", "(Y)")]


## The footer line for the sheet in focus. Attribute or job choices come first; the
## points are mentioned only when nothing else waits.
func _compose_title() -> String:
	if level > 0:
		if choosable and tab == TAB_SKILLS:
			return "%s  ·  %s opens Build" % [_level_title, InputPrompt.by_device("Tab", "(Y)")]
		return _level_title
	return "%s  ·  %s" % [_who, status_line(tab == TAB_SKILLS)]


func _retitle() -> void:
	var text := _compose_title()
	var changed := text != title
	title = text
	if _build_note != null:
		_build_note.text = _build_note_text()
	if changed:
		retitled.emit(self)


func _skill_buttons() -> Array[Button]:
	var list: Array[Button] = []
	for node in skill_view.nodes:
		list.append(node)
	return list


func _loot(x: int, kind: String, id: StringName) -> void:
	_label(Rect2(x + 10, LOOT_TOP, 146, 19), kind, TEXT_SIZE, STEEL)
	_label(Rect2(x + 10, LOOT_TOP + 18, 146, 20), "Empty" if id.is_empty() else ItemCatalog.get_display_name(id),
		15, STEEL if id.is_empty() else IVORY)


## One row per attribute: what it is, who has a use for it, what a point gives, and
## after the class whether that class is one of them.
func _attributes(build: HeroProgression) -> void:
	var ids := HeroProgression.ATTRIBUTE_IDS
	var job := build.get_job_id()
	for i in ids.size():
		var id := ids[i]
		var y := ROW_TOP + i * ROW_STRIDE
		var attribute := AttributeInfo.get_display_name(id)
		var wasted := job != HeroProgression.JOB_NOVICE and not AttributeInfo.is_used_by(job, id)
		_icon(id, 24, y + 4, 16)
		_label(Rect2(18, y + 22, 28, 20), str(build.get_attribute_points(id)), 16, _accent, HORIZONTAL_ALIGNMENT_CENTER)
		var heading := _label(Rect2(48, y + 2, 90, 20), attribute, 16, STEEL if wasted else IVORY)
		var name_width := ceili(heading.get_theme_font(&"font").get_string_size(attribute, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
		heading.size.x = name_width
		var users := 54 + name_width
		_label(Rect2(users, y + 2, 298 - users, 20), AttributeInfo.used_by_line(id), TEXT_SIZE, STEEL, HORIZONTAL_ALIGNMENT_RIGHT)
		var line := AttributeInfo.not_used_line(job) if wasted else AttributeInfo.card_line(id)
		_label(Rect2(48, y + 22, 250, 20), line, TEXT_SIZE, WARNING if wasted else STEEL)
		var plus := _option(Rect2(302, y + 4, 52, ROW_HEIGHT - 8), "+", TEXT_SIZE)
		_slim(plus)
		_attribute_buttons.append(plus)
		plus.focus_entered.connect(refresh_prompts)
		plus.focus_exited.connect(refresh_prompts)
		plus.accessibility_name = "Increase %s for %s" % [attribute, _who]
		plus.tooltip_text = "%s. %s." % [line, AttributeInfo.used_by_line(id)]
	_build_note = _label(Rect2(16, NOTE_TOP, 344, 20), _build_note_text(), 15, STEEL, HORIZONTAL_ALIGNMENT_CENTER)


## The theme's buttons keep a wide margin, which a key and a plus in one narrow
## button cannot spare.
func _slim(button: Button) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var style := button.get_theme_stylebox(state).duplicate() as StyleBox
		style.content_margin_left = 3.0
		style.content_margin_right = 3.0
		style.content_margin_top = 2.0
		style.content_margin_bottom = 3.0
		button.add_theme_stylebox_override(state, style)


## The key on each attribute button: a number on a keyboard, A on the focused one
## with a pad, and nothing on a sheet that is not the one in use.
func _write_keys() -> void:
	var pad := InputPrompt.device == InputPrompt.Device.GAMEPAD
	var keyed := _active and choosable and tab == TAB_BUILD
	for i in _attribute_buttons.size():
		var button := _attribute_buttons[i]
		if pad:
			button.text = "(A) +" if keyed and button.has_focus() else "+"
		else:
			button.text = "[%d] +" % (i + 1) if keyed else "+"


## The line under the attribute rows: what a choice here does, or what is left to do.
func _build_note_text() -> String:
	if level > 0:
		if not choosable:
			return "Clear the room first."
		if slot >= 0:
			return "Extends its history · Undo until you close."
		return "Applies now · Undo until you close."
	if skill_points > 0:
		return status_line()
	if can_undo:
		return "Final once you close the sheets."
	return "Replays recorded choices." if slot >= 0 else status_line()


## The class cards. Each says how many of the picks made so far the class would use,
## so nobody takes a class without seeing what it wastes.
func _jobs(build: HeroProgression, needs: Array[StringName]) -> void:
	for i in HeroProgression.JOB_IDS.size():
		var job := HeroProgression.JOB_IDS[i]
		var text := "%s\n%s" % [JobCatalog.get_display_name(job).to_upper(), JOB_KITS[job]]
		var picks := AttributeInfo.picks_line(build, job)
		if not picks.is_empty():
			text += "\n" + picks
		var annotation := PartyNeeds.fill_annotation(job, needs, _equipment)
		if not annotation.is_empty():
			text += "\n" + annotation
		_job_texts.append(text)
		var y := JOBS_TOP + i * JOB_STRIDE
		var button := _option(Rect2(14, y, 348, JOB_HEIGHT), text, TEXT_SIZE)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_entered.connect(refresh_prompts)
		button.focus_exited.connect(refresh_prompts)
		_icon(job, 20, y + 8, 64)


## The job's spells, with the level of any not opened yet, and its armour.
static func get_kit_line(job: StringName, at_level: int) -> String:
	var parts: Array[String] = []
	for slot in JobCatalog.SPELL_SLOTS:
		var spell := SpellCatalog.get_spell(JobCatalog.get_slot_spell_id(job, slot))
		if spell == null:
			continue
		var opens := JobCatalog.get_slot_unlock_level(slot)
		parts.append(spell.display_name if at_level >= opens else "%s at Lv %d" % [spell.display_name, opens])
	var reduction := JobCatalog.get_damage_reduction(job)
	if reduction > 0.0:
		parts.append("%d%% armour" % roundi(reduction * 100.0))
	return "  ·  ".join(parts)


func _option(rect: Rect2, text: String, pixels := 0) -> Button:
	var button := Button.new()
	if advancing:
		button.theme_type_variation = &"ChoiceCard"
	if pixels > 0:
		button.add_theme_font_size_override(&"font_size", pixels)
	button.text = text
	button.disabled = not choosable
	button.focus_mode = FOCUS_NONE if button.disabled else FOCUS_ALL
	if not button.disabled:
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.pressed.connect(chosen.emit.bind(buttons.size(), slot, level))
		button.focus_entered.connect(selected.emit.bind(self))
	buttons.append(button)
	_place(button, rect)
	return button


## Number keys on a keyboard; on a pad, A on the row that has focus.
func refresh_prompts() -> void:
	var pad := InputPrompt.device == InputPrompt.Device.GAMEPAD
	_write_keys()
	for i in _job_texts.size():
		_build_buttons[i].text = _job_texts[i] if pad else "[%d] %s" % [i + 1, _job_texts[i]]
	if _undo_button != null:
		_undo_button.text = "Undo  (X)" if pad else "Undo  [Z / X]"
	if _tab_hint != null:
		_tab_hint.text = "(Y)" if pad else "[Tab]"
	_retitle()


func set_active(active: bool) -> void:
	_active = active
	_write_keys()
	queue_redraw()


func focus_option(index := -1) -> void:
	if tab == TAB_SKILLS:
		if buttons.is_empty():
			grab_focus()
		else:
			buttons[_first_to_buy() if index < 0 else clampi(index, 0, buttons.size() - 1)].grab_focus()
	elif not choosable:
		grab_focus()
	else:
		buttons[clampi(index, 0, buttons.size() - 1)].grab_focus()


## Where focus lands on Skills when nothing says otherwise: the first skill that can be
## bought, so a sheet opened to spend points starts on something to spend them on.
func _first_to_buy() -> int:
	for i in skill_view.nodes.size():
		if skill_view.nodes[i].state == SkillNode.State.CAN_BUY:
			return i
	return 0


func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	if not control is Button:
		control.mouse_filter = MOUSE_FILTER_IGNORE
	_page.add_child(control)
	control.size = rect.size


func _label(
	rect: Rect2, text: String, pixels: int, color := IVORY,
	align := HORIZONTAL_ALIGNMENT_LEFT
) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", pixels)
	label.add_theme_color_override(&"font_color", color)
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_place(label, rect)
	return label


## "Covers  [icon] Interrupt  [icon] Area": what the weapons in hand answer in a Trial,
## one chip for each so two needs never read as one. Words alone if the icons are missing.
func _coverage(job: StringName) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 8)
	row.position = Vector2(20, COVER_TOP)
	_page.add_child(row)
	var covers := PartyNeeds.provides_of(PartyNeeds.provider_id(job, _equipment))
	var lead := Label.new()
	lead.text = "Covers" if not covers.is_empty() else "Covers nothing yet"
	lead.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	lead.add_theme_color_override(&"font_color", STEEL)
	lead.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(lead)
	for need: Variant in covers:
		var chip := PanelContainer.new()
		chip.mouse_filter = MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Color("242547")
		style.border_color = Color("505879")
		style.set_border_width_all(1)
		style.content_margin_left = 5
		style.content_margin_right = 6
		style.content_margin_top = 1
		style.content_margin_bottom = 1
		chip.add_theme_stylebox_override(&"panel", style)
		var inner := HBoxContainer.new()
		inner.mouse_filter = MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override(&"separation", 4)
		chip.add_child(inner)
		var texture := ResolutionScreen.Card.icon_texture(StringName(need))
		if texture != null:
			var icon := TextureRect.new()
			icon.texture = texture
			icon.custom_minimum_size = Vector2(16, 16)
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.mouse_filter = MOUSE_FILTER_IGNORE
			inner.add_child(icon)
		var word := Label.new()
		word.text = EquipmentText.need_name(need)
		word.add_theme_font_size_override(&"font_size", TEXT_SIZE)
		word.add_theme_color_override(&"font_color", IVORY)
		word.mouse_filter = MOUSE_FILTER_IGNORE
		inner.add_child(word)
		row.add_child(chip)


func _icon(id: StringName, x: int, y: int, side: int, echo := false) -> void:
	var icon := CourtIcon.new()
	_place(icon, Rect2(x, y, side, side))
	icon.present(id, echo)


func _draw() -> void:
	var edge := _accent if _active else Color("505879")
	draw_rect(Rect2(0, 5, WIDTH, HEIGHT), INK)
	draw_rect(Rect2(Vector2.ZERO, size), Color("17172d"))
	draw_rect(Rect2(3, 3, WIDTH - 6, 44), Color("382d3b") if slot < 0 else Color("153347"))
	draw_rect(Rect2(226, 12, 132, 28), GOLD if level > 0 else INK)
	draw_rect(Rect2(18, 54, 92, 90), INK)
	if tab == TAB_BUILD:
		for x in [18, 192]:
			draw_rect(Rect2(x, WEAPONS_TOP, 166, 34), Color("242547"))
			if slot < 0:
				draw_rect(Rect2(x, LOOT_TOP, 166, 38), INK)
		if slot >= 0:
			draw_rect(Rect2(18, LOOT_TOP, 340, 38), INK)
		if not advancing:
			draw_rect(Rect2(18, ATTRIBUTES_TOP - 2, 340, 2), Color("505879"))
			for i in HeroProgression.ATTRIBUTE_IDS.size():
				draw_rect(Rect2(18, ROW_TOP + i * ROW_STRIDE, 340, ROW_HEIGHT), Color("242547"))
	draw_rect(Rect2(Vector2.ZERO, size), edge, false, 3)
	for x in [0, WIDTH - 12]:
		for y in [0, HEIGHT - 12]:
			draw_rect(Rect2(x, y, 12, 12), _accent)
			draw_rect(Rect2(x + 3, y + 3, 6, 6), INK)
