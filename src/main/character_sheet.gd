class_name CharacterSheet
extends Control
## A paused snapshot. Only the buttons can request a change, by slot and level.

signal chosen(option: int, slot: int, level: int)
signal selected(sheet: CharacterSheet)
signal undo_requested(slot: int)

const WIDTH := 376
const HEIGHT := 544
const GOLD := Color("ffe376")
const GLASS := Color("4ce2dc")
const STEEL := Color("adc7dc")
const INK := Color("101126")
const IVORY := Color("fff4d6")
const JOB_KITS := {
	&"vanguard": "Sword and Lance · Guard",
	&"arcanist": "Wand and Staff · Frost Ring",
	&"mender": "Mace and Sling · Mend",
}
const BONUSES := {
	&"might": "+%d attack damage" % HeroProgression.MIGHT_ATTACK_BONUS,
	&"vitality": "+%d current and max HP" % HeroProgression.VITALITY_HEALTH_BONUS,
}
const ATTRIBUTES_TOP := 314
const ROW_TOP := 348
const ROW_STRIDE := 72
const ROW_HEIGHT := 64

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
var buttons: Array[Button] = []
var _accent: Color
var _active := false
var _keys: Array[Label] = []


func present(
	actor: HeroActor, build: HeroProgression, display_name: String,
	index: int, pending: Array[int], needs: Array[StringName], can_choose := true,
	undoable := false
) -> void:
	size = Vector2(WIDTH, HEIGHT)
	slot = index
	var echo := actor as EchoActor
	_accent = GOLD if slot < 0 else GLASS
	var role := "PLAYER" if slot < 0 else "ECHO %d" % (slot + 1)
	owner_name = role.capitalize()
	pending_count = pending.size()
	can_undo = undoable
	var job := JobCatalog.get_display_name(build.get_job_id())
	level = pending[0] if not pending.is_empty() else 0
	advancing = slot < 0 and level == HeroProgression.ADVANCEMENT_LEVEL
	choosable = level > 0 and can_choose
	title = "LEVEL %d — CHOOSE %s" % [level, "A JOB" if advancing else "AN ATTRIBUTE"]
	if echo:
		title = "%s · %s (%s) · %s" % [role, display_name, job, title]
	if level == 0:
		title = "%s · %s · No choices pending" % [role, display_name]
	if not choosable:
		focus_mode = FOCUS_ALL
		focus_entered.connect(selected.emit.bind(self))

	_label(Rect2(20, 10, 166, 30), role, 19, _accent)
	var badge := "%d PENDING" % pending.size() if level > 0 else "UP TO DATE"
	_label(Rect2(226, 12, 132, 28), badge, 15, INK if level > 0 else STEEL, HORIZONTAL_ALIGNMENT_CENTER)
	if can_undo:
		var undo := Button.new()
		undo.text = "Undo  [Z / X]"
		undo.add_theme_font_size_override(&"font_size", 14)
		undo.focus_mode = FOCUS_NONE
		undo.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		undo.accessibility_name = "Undo the last choice for %s" % title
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

	for i in 2:
		var x := 18 + i * 174
		var weapon := actor.weapon_loadout[i] if i < actor.weapon_loadout.size() else &""
		var held := not weapon.is_empty()
		_icon(weapon, x + 6, 162, 32)
		_label(Rect2(x + 46, 160, 116, 36), WeaponCatalog.get_display_name(weapon) if held else "Empty",
			18, IVORY if held else STEEL)
	if echo:
		var record := echo.hero_record.replay_progression()
		var history := "%s  ·  Lv %d" % [JobCatalog.get_display_name(record.get_job_id()), record.level]
		_label(Rect2(28, 208, 116, 44), "Recorded", 16, STEEL)
		_label(Rect2(136, 208, 212, 44), history, 17, GLASS, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_loot(18, "Charm", actor.run_loadout.charm_id)
		_loot(192, "Item", actor.run_loadout.item_id)

	_icon(&"vitality", 20, 260, 32)
	_label(Rect2(60, 258, 132, 36), "%d/%d HP" % [ceili(actor.health), actor.max_health], 17)
	_icon(&"might", 194, 260, 32)
	_label(Rect2(234, 258, 126, 36), "%d base ATK" % actor.attack_damage, 17)
	if advancing:
		_jobs(needs)
	else:
		_label(Rect2(20, 290, 336, 20), get_kit_line(build.get_job_id(), build.level), 15, _accent)
		_label(Rect2(20, ATTRIBUTES_TOP + 2, 200, 28), "Attributes", 19, _accent)
		if level > 0:
			var verb := "Extend" if echo else "Choose"
			_label(Rect2(211, ATTRIBUTES_TOP + 3, 145, 26), "%s Lv %d" % [verb, level], 16, STEEL, HORIZONTAL_ALIGNMENT_RIGHT)
		_attributes(build)


func _loot(x: int, kind: String, id: StringName) -> void:
	_label(Rect2(x + 10, 207, 146, 20), kind, 14, STEEL)
	_label(Rect2(x + 10, 226, 146, 24), "Empty" if id.is_empty() else ItemCatalog.get_display_name(id),
		16, STEEL if id.is_empty() else IVORY)


func _attributes(build: HeroProgression) -> void:
	var ids := HeroProgression.ATTRIBUTE_IDS
	for i in ids.size():
		var id := ids[i]
		var y := ROW_TOP + i * ROW_STRIDE
		var attribute := String(id).capitalize()
		_label(Rect2(28, y + 3, 150, 28), attribute, 19)
		_label(Rect2(28, y + 31, 228, 26), BONUSES.get(id, ""), 16, STEEL)
		_label(Rect2(184, y + 3, 60, 28), str(build.get_attribute_points(id)), 20, _accent, HORIZONTAL_ALIGNMENT_RIGHT)
		_keys.append(_label(Rect2(256, y + 1, 32, ROW_HEIGHT - 2), "[%d]" % (i + 1), 16, GOLD, HORIZONTAL_ALIGNMENT_CENTER))
		var plus := _option(Rect2(294, y + 7, 60, ROW_HEIGHT - 14), "+", 26)
		plus.accessibility_name = "Increase %s for %s" % [attribute, title]
		plus.tooltip_text = BONUSES.get(id, "")
	var note := "Applies now · Undo until you close."
	if slot >= 0:
		note = "Extends its history · Undo until you close." if level > 0 else "Replays recorded choices."
	elif level == 0:
		note = "No choices pending."
	if level == 0 and can_undo:
		note = "Final once you close the sheets."
	if level > 0 and not choosable:
		note = "Clear the room first."
	_label(Rect2(16, ROW_TOP + ids.size() * ROW_STRIDE + 2, 344, 26), note, 16, STEEL, HORIZONTAL_ALIGNMENT_CENTER)


func _jobs(needs: Array[StringName]) -> void:
	for i in HeroProgression.JOB_IDS.size():
		var job := HeroProgression.JOB_IDS[i]
		var text := "[%d] %s\n%s" % [i + 1, JobCatalog.get_display_name(job).to_upper(), JOB_KITS[job]]
		var annotation := PartyNeeds.fill_annotation(job, needs)
		if not annotation.is_empty():
			text += "\n" + annotation
		var y := 300 + i * 78
		var button := _option(Rect2(14, y, 348, 74), text)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_icon(job, 20, y + 4, 64)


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


func set_active(active: bool) -> void:
	_active = active
	for label in _keys:
		label.visible = active and choosable
	queue_redraw()


func focus_option(index := 0) -> void:
	if not choosable:
		grab_focus()
	else:
		buttons[clampi(index, 0, buttons.size() - 1)].grab_focus()


func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	if not control is Button:
		control.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(control)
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
	for x in [18, 192]:
		draw_rect(Rect2(x, 158, 166, 40), Color("242547"))
		if slot < 0:
			draw_rect(Rect2(x, 204, 166, 50), INK)
	if slot >= 0:
		draw_rect(Rect2(18, 204, 340, 50), INK)
	if not advancing:
		draw_rect(Rect2(18, ATTRIBUTES_TOP - 2, 340, 2), Color("505879"))
		for i in HeroProgression.ATTRIBUTE_IDS.size():
			draw_rect(Rect2(18, ROW_TOP + i * ROW_STRIDE, 340, ROW_HEIGHT), Color("242547"))
	draw_rect(Rect2(Vector2.ZERO, size), edge, false, 3)
	for x in [0, WIDTH - 12]:
		for y in [0, HEIGHT - 12]:
			draw_rect(Rect2(x, y, 12, 12), _accent)
			draw_rect(Rect2(x + 3, y + 3, 6, 6), INK)
