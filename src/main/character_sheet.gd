class_name CharacterSheet
extends Control
## A paused snapshot. Only the buttons can request a change, by slot and level.

signal chosen(option: int, slot: int, level: int)
signal selected(sheet: CharacterSheet)

const WIDTH := 376
const HEIGHT := 544
const GOLD := Color("ffe376")
const GLASS := Color("4ce2dc")
const STEEL := Color("adc7dc")
const INK := Color("101126")
const IVORY := Color("fff4d6")
const JOB_KITS := {
	&"vanguard": "Sword and Lance · Interrupt",
	&"arcanist": "Wand and Staff · Splash",
	&"mender": "Mace and Sling · Mend",
}
const BONUSES := {
	&"might": "+%d attack damage" % HeroProgression.MIGHT_ATTACK_BONUS,
	&"vitality": "+%d current and max HP" % HeroProgression.VITALITY_HEALTH_BONUS,
}

var slot: int
var level := 0
var advancing := false
## False when nothing is pending here, or the room rule holds the choices back.
var choosable := false
var title: String
var buttons: Array[Button] = []
var _accent: Color
var _active := false
var _keys: Array[Label] = []


func present(
	actor: HeroActor, build: HeroProgression, display_name: String,
	index: int, pending: Array[int], needs: Array[StringName], can_choose := true
) -> void:
	size = Vector2(WIDTH, HEIGHT)
	slot = index
	var echo := actor as EchoActor
	_accent = GOLD if slot < 0 else GLASS
	var role := "PLAYER" if slot < 0 else "ECHO %d" % (slot + 1)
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

	_icon(&"vitality", 20, 264, 32)
	_label(Rect2(60, 262, 132, 36), "%d/%d HP" % [ceili(actor.health), actor.max_health], 17)
	_icon(&"might", 194, 264, 32)
	_label(Rect2(234, 262, 126, 36), "%d base ATK" % actor.attack_damage, 17)
	if advancing:
		_jobs(needs)
	else:
		_label(Rect2(20, 305, 200, 30), "Attributes", 20, _accent)
		if level > 0:
			var verb := "Extend" if echo else "Choose"
			_label(Rect2(211, 306, 145, 28), "%s Lv %d" % [verb, level], 16, STEEL, HORIZONTAL_ALIGNMENT_RIGHT)
		_attributes(build)


func _loot(x: int, kind: String, id: StringName) -> void:
	_label(Rect2(x + 10, 207, 146, 20), kind, 14, STEEL)
	_label(Rect2(x + 10, 226, 146, 24), "Empty" if id.is_empty() else ItemCatalog.get_display_name(id),
		16, STEEL if id.is_empty() else IVORY)


func _attributes(build: HeroProgression) -> void:
	var ids := HeroProgression.ATTRIBUTE_IDS
	var stride := mini(76, floori(198.0 / ids.size()))
	for i in ids.size():
		var id := ids[i]
		var y := 342 + i * stride
		var tall := stride >= 54
		var h := stride - (8 if tall else 2)
		var attribute := String(id).capitalize()
		var amount := build.get_attribute_points(id)
		_label(Rect2(28, y + 3 if tall else y, 164, 30 if tall else h), attribute, 19 if tall else 16)
		if tall:
			_label(Rect2(28, y + 31, 246, 28), BONUSES.get(id, ""), 16, STEEL)
		_label(Rect2(186, y, 44, 36 if tall else h), str(amount), 21 if tall else 16, _accent, HORIZONTAL_ALIGNMENT_RIGHT)
		_keys.append(_label(Rect2(248, y, 40, h), "[%d]" % (i + 1), 16, GOLD, HORIZONTAL_ALIGNMENT_CENTER))
		var button_height := mini(50, h)
		var plus := _option(Rect2(294, y + floorf((h - button_height) * 0.5), 60, button_height), "+", 26 if tall else 13)
		plus.accessibility_name = "Increase %s for %s" % [attribute, title]
		plus.tooltip_text = BONUSES.get(id, "")
	if ids.size() == 2:
		var note := "Choices apply immediately."
		if slot >= 0:
			note = "Extends this echo’s history." if level > 0 else "Replays recorded choices."
		elif level == 0:
			note = "No choices pending."
		if level > 0 and not choosable:
			note = "Clear the room first."
		_label(Rect2(16, 496, 344, 30), note, 16, STEEL, HORIZONTAL_ALIGNMENT_CENTER)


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
		draw_rect(Rect2(18, 301, 340, 2), Color("505879"))
	if not advancing and HeroProgression.ATTRIBUTE_IDS.size() == 2:
		for i in 2:
			draw_rect(Rect2(18, 342 + i * 76, 340, 68), Color("242547"))
	draw_rect(Rect2(Vector2.ZERO, size), edge, false, 3)
	for x in [0, WIDTH - 12]:
		for y in [0, HEIGHT - 12]:
			draw_rect(Rect2(x, y, 12, 12), _accent)
			draw_rect(Rect2(x + 3, y + 3, 6, 6), INK)
