extends Control
## The two pieces and their effect on this particular build. Keep all preview
## equipment local. Neither the player in the hub nor a roster record is edited.

const UI := preload("res://src/hub/armoury_screen.gd")
const STAT_NAMES := {
	"max_health": "Health", "move_speed": "Move speed", "attack_range": "Attack reach",
	"dodge_distance": "Dodge distance", "dodge_cooldown": "Dodge cooldown",
	"spell_cooldown": "Spell cooldown", "spell_area": "Spell area", "cast_range": "Spell reach",
	"damage_taken": "Damage taken",
}

var _slot: StringName
var _worn: StringName
var _preview: StringName
var _locked: bool
var _heading: String
var _rows: Array[Dictionary] = []
var _coverage: Array[String] = []


func present(who: Dictionary, slot: StringName, worn: StringName, preview: StringName,
		locked: bool, coverage: Array[String]) -> void:
	_slot = slot
	_worn = worn
	_preview = preview
	_locked = locked
	_coverage = coverage
	_rows.clear()
	var build: HeroProgression = who.get("build")
	if build == null:
		build = HeroProgression.new()
	_heading = "%s   ·   %s Lv %d" % [who["name"], JobCatalog.get_display_name(build.get_job_id()), build.level]
	if not locked:
		# An off-tree actor applies the real health, passive and weapon rules.
		# No scene, physics, buffs or signals from the live actor are involved.
		var actor := HeroActor.new()
		actor.equipment = who["equipment"]
		actor.apply_progression(build)
		if slot == UI.WEAPONS:
			_weapon_rows(actor)
		else:
			_armour_rows(actor)
		actor.free()
	queue_redraw()


func _armour_rows(actor: HeroActor) -> void:
	var stats: Dictionary = {}
	for piece in [_worn, _preview]:
		stats.merge(EquipmentCatalog.get_item(piece).get("stats", {}))
	var before := {}
	for stat: String in stats:
		before[stat] = actor.max_health if stat == "max_health" else actor.get_stat_multiplier(stat)
	var proposed := actor.equipment.duplicate()
	proposed.set_armour(_slot, _preview)
	actor.set_equipment(proposed)
	for stat: String in STAT_NAMES:
		if not stats.has(stat):
			continue
		if stat == "max_health":
			_row("Health", before[stat], actor.max_health, "")
		else:
			_row(STAT_NAMES[stat], before[stat] * 100.0, actor.get_stat_multiplier(stat) * 100.0,
					"%", EquipmentText.STATS[stat]["good_when_more"])


func _weapon_rows(actor: HeroActor) -> void:
	# The next hero is still a Novice. Look up the selected job's primary
	# directly so all three plans show their actual weapons, never the Knife.
	var old := actor.get_weapon_definition(EquipmentCatalog.WEAPON_SETS[_worn]["weapons"][0])
	var next := actor.get_weapon_definition(EquipmentCatalog.WEAPON_SETS[_preview]["weapons"][0])
	_heading = "%s   ·   First weapon" % _heading
	_row("Hit power", old.damage_multiplier * 100.0, next.damage_multiplier * 100.0, "%")
	# Steps, like every distance on the character sheets.
	_row("Reach", float(SkillText.step_number(old.attack_range)), float(SkillText.step_number(next.attack_range)), " steps")
	_row("Cooldown", actor.get_attack_cooldown(old), actor.get_attack_cooldown(next), " s", false)


func _row(title: String, current: float, proposed: float, unit: String, more_is_good := true) -> void:
	var mark := ""
	if not is_equal_approx(current, proposed):
		mark = EquipmentText.UP if (proposed > current) == more_is_good else EquipmentText.DOWN
	_rows.append({"title": title, "before": String.num(current, 3).trim_suffix(".0") + unit,
			"after": String.num(proposed, 3).trim_suffix(".0") + unit, "mark": mark})


func _piece_title(id: StringName) -> String:
	return "Empty" if id.is_empty() else EquipmentCatalog.get_display_name(id)


func _piece_lines(id: StringName) -> Array[String]:
	if id.is_empty():
		return ["No bonuses"]
	return EquipmentText.item_lines(id)


func _message() -> String:
	if _locked:
		return "Found through %s." % EquipmentText.EARNED_BY
	if _worn == _preview:
		return "Already worn. Choose another piece to compare."
	return ""


func get_text() -> String:
	var lines: Array[String] = [_heading, "Worn now", _piece_title(_worn)]
	lines.append_array(_piece_lines(_worn))
	if not _message().is_empty():
		lines.append(_message())
	else:
		lines.append(_piece_title(_preview))
		lines.append_array(_piece_lines(_preview))
	for row in _rows:
		var line: String = "%s %s" % [row.title, row.before]
		if _preview != _worn:
			line += " → %s %s" % [row.after, row.mark]
		lines.append(line)
	lines.append_array(_coverage)
	return "\n".join(lines)


func _draw() -> void:
	_piece(0, _worn, "Worn now", UI.GOLD)
	if _message().is_empty():
		_piece(256, _preview, "Take off" if _preview.is_empty() else "Try on", UI.CYAN)
	else:
		_text(256, 27, "Locked" if _locked else "Equipped", UI.MIST, 19)
		_panel(256)
		UI.draw_piece(self, _slot, &"" if _locked else _worn, Vector2(377, 98), 4)
		_paragraph(272, 155, _message(), 210, UI.MIST)
	if _locked:
		return
	_text(0, 276, _heading, UI.CREAM, 18)
	var y := 308
	for row in _rows:
		draw_rect(Rect2(0, y - 22, size.x, 30), Color("101226"))
		var color := UI.MIST
		if row.mark != "":
			color = UI.GOOD if row.mark == EquipmentText.UP else UI.BAD
		_text(14, y, row.title, UI.MIST)
		_text(182, y, row.before, UI.CREAM, 17, 100, HORIZONTAL_ALIGNMENT_RIGHT)
		if _worn != _preview:
			_text(306, y, "→", UI.MIST, 18)
			_text(338, y, row.after, color, 17, 100, HORIZONTAL_ALIGNMENT_RIGHT)
			_text(460, y, row.mark, color)
		y += 32
	for line in _coverage:
		_paragraph(0, y + 2, line, size.x, UI.BAD if line.begins_with("✗") else UI.GOOD)
		y += 40


func _panel(x: int) -> void:
	var style := UI.card_style(false, false)
	style.bg_color = UI.INK
	style.set_border_width_all(2)
	draw_style_box(style, Rect2(x, 44, 242, 198))


func _piece(x: int, id: StringName, title: String, color: Color) -> void:
	_text(x, 27, title, color, 19)
	_panel(x)
	UI.draw_piece(self, _slot, id, Vector2(x + 121, 90), 4)
	_text(x, 146, _piece_title(id), color, 18, 242, HORIZONTAL_ALIGNMENT_CENTER)
	var y := 171
	for line in _piece_lines(id):
		var tint := UI.CREAM
		if line.begins_with(EquipmentText.UP):
			tint = UI.GOOD
		elif line.begins_with(EquipmentText.DOWN):
			tint = UI.BAD
		_paragraph(x + 5, y, line, 232, tint)
		y += 21


func _paragraph(x: int, y: int, line: String, width: float, color: Color) -> void:
	draw_multiline_string(get_theme_font(&"font", &"Label"), Vector2(x, y), line,
			HORIZONTAL_ALIGNMENT_CENTER, width, 15, -1, color)


func _text(x: int, y: int, line: String, color: Color, pixels := 17, width := -1,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(get_theme_font(&"font", &"Label"), Vector2(x, y), line, align, width, pixels, color)
