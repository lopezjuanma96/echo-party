class_name ActionBar
extends Control
## The two attack buttons use the first and second weapon; four keys cast spells. Every
## key is named by `InputPrompt` for the device in use.
const ATTACK_ACTIONS: Array[StringName] = [&"basic_attack", &"secondary_attack"]
const SPELL_ACTIONS: Array[StringName] = [&"spell_1", &"spell_2", &"spell_3", &"spell_4"]
const GOLD := Color("ffe376")
const GLASS := Color("4ce2dc")
const STEEL := Color("adc7dc")
const IVORY := Color("fff4d6")
const TRACK := Color("343451")
const SLOT := Color("101126")

var spells: Array[Dictionary] = []
var spent := ""
var item_text := ""
var _hero: HeroActor
var _dodge_charge := 1.0
var _icons: Array[CourtIcon] = []
var _prompt_revision := -1


func _ready() -> void:
	for i in 2:
		var icon := CourtIcon.new()
		icon.size = Vector2(16, 16)
		add_child(icon)
		_icons.append(icon)


func _process(_delta: float) -> void:
	if _prompt_revision != InputPrompt.revision:
		_prompt_revision = InputPrompt.revision
		queue_redraw()


## The hero reports its own four hotbar entries; see HeroActor.get_hotbar_entries.
func refresh(hero: HeroActor, dodge_charge: float) -> void:
	_hero = hero
	_dodge_charge = dodge_charge
	set_spells(hero.get_hotbar_entries())
	for i in 2:
		_icons[i].visible = i < hero.weapon_loadout.size()
		if _icons[i].visible:
			_icons[i].present(hero.weapon_loadout[i])
	var item := hero.get_held_item()
	if item != null:
		spent = ""
		item_text = "Hush · nearby casts" if item.id == &"hush_powder" else item.display_name
	else:
		item_text = "Empty" if spent.is_empty() else spent


## Each icon can be a texture or the stable ID of a procedural emblem.
func set_spells(entries: Array[Dictionary]) -> void:
	spells = entries.slice(0, 4)
	queue_redraw()


func _text(at: Vector2, value: String, color: Color, pixels := 15) -> void:
	draw_string(get_theme_default_font(), at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)


func _meter(rect: Rect2, charge: float) -> void:
	draw_rect(rect, TRACK)
	rect.size.x = roundf(rect.size.x * clampf(charge, 0, 1))
	draw_rect(rect, GLASS if charge >= 1.0 else GOLD)


func _draw() -> void:
	if _hero == null:
		return
	for i in 2:
		_draw_attack(i)
	for i in 4:
		_draw_spell(i, spells[i] if i < spells.size() else {"state": &"locked"})
	_text(Vector2(163, 54), InputPrompt.label(&"dodge") + "  Dodge", STEEL, 14)
	_meter(Rect2(163, 62, size.x - 163, 5), _dodge_charge)
	_draw_loot()


func _draw_attack(i: int) -> void:
	# Leave a little more width for the cast-breaking role label.
	var x := 0 if i == 0 else 99
	var w := 93.0 if i == 0 else size.x - x
	var key := InputPrompt.label(ATTACK_ACTIONS[i])
	if key in ["LMB", "RMB"]:
		draw_rect(Rect2(x, 5, 12, 17), STEEL, false, 1)
		draw_rect(Rect2(x + (1 if key == "LMB" else 7), 6, 5, 8), GOLD)
	elif key in ["LT", "RT"]:
		# A trigger: the pad's body outline with the pulled half lit.
		draw_rect(Rect2(x, 8, 12, 14), STEEL, false, 1)
		draw_rect(Rect2(x + (1 if key == "LT" else 6), 4, 5, 8), GOLD)
		_text(Vector2(x, 21), key[0], IVORY, 11)
	else:
		_text(Vector2(x, 20), key, STEEL)
	if i >= _hero.weapon_loadout.size():
		_text(Vector2(x + 24, 20), "—", STEEL)
		return
	var weapon := _hero.get_weapon_definition(_hero.weapon_loadout[i])
	_icons[i].position = Vector2(x + 15, 6)
	_text(Vector2(x + 34, 20), weapon.display_name, GOLD if _hero.get_weapon_cooldown_fraction(weapon.id) > 0.0 else IVORY)
	if weapon.interrupts and weapon.attack_kind != WeaponDefinition.AttackKind.BLOCK:
		_text(Vector2(x + 83, 20), "breaks casts", GOLD, 13)
	_draw_weapon_state(weapon, Vector2(x + w - 14, 14))
	_meter(Rect2(x, 26, w, 4), 1.0 - _hero.get_weapon_cooldown_fraction(weapon.id))


## A raised shield is a filled shield, a resting one an outline; a ward shows a pip
## for each hit it has left. Shapes first, colour second.
func _draw_weapon_state(weapon: WeaponDefinition, at: Vector2) -> void:
	if weapon.attack_kind == WeaponDefinition.AttackKind.BLOCK:
		var shape := PackedVector2Array([
			at + Vector2(-6, -7), at + Vector2(6, -7), at + Vector2(6, 1), at + Vector2(0, 8), at + Vector2(-6, 1),
		])
		if _hero.is_blocking():
			draw_colored_polygon(shape, GLASS)
		draw_polyline(shape + PackedVector2Array([shape[0]]), GLASS if _hero.is_blocking() else STEEL, 1.5)
	elif weapon.attack_kind == WeaponDefinition.AttackKind.WARD and _hero.weapon_state.ward_hits_left > 0:
		for pip in _hero.weapon_state.ward_hits_left:
			draw_rect(Rect2(at + Vector2(-8 + pip * 9, -4), Vector2(7, 7)), GLASS)


func _draw_spell(i: int, entry: Dictionary) -> void:
	var origin := Vector2(i * 39, 36)
	var box := Rect2(origin, Vector2(35, 34))
	var state := StringName(entry.state)
	var targeting := state == &"targeting"
	draw_rect(box, Color("174964") if targeting else SLOT)
	draw_rect(box, GOLD if targeting else (TRACK if state in [&"empty", &"locked", &"tree"] else GLASS),
		false, 2.0 if targeting else 1.0)
	if state == &"tree":
		_draw_tree_slot(origin)
	elif state == &"locked":
		draw_rect(Rect2(origin + Vector2(13, 10), Vector2(9, 9)), Color("667694"), false, 2)
		draw_rect(Rect2(origin + Vector2(10, 16), Vector2(15, 10)), Color("667694"))
	elif state != &"empty":
		_draw_emblem(origin + Vector2(21, 18), entry)
		if state == &"cooling":
			var fraction := clampf(entry.cooldown_fraction, 0.0, 1.0)
			var sweep := PackedVector2Array([box.get_center()])
			for step in 25:
				var axis := Vector2.UP.rotated(TAU * fraction * step / 24.0)
				sweep.append(box.get_center() + axis * 16.0 / maxf(absf(axis.x), absf(axis.y)))
			if fraction >= 0.999:
				draw_rect(box.grow(-1), Color(0.04, 0.05, 0.13, 0.84))
			elif fraction > 0.001:
				draw_colored_polygon(sweep, Color(0.04, 0.05, 0.13, 0.84))
			_text(origin + Vector2(5, 28), "%.1f" % entry.seconds_left, IVORY, 14)
	_text(origin + Vector2(3, 13), InputPrompt.label(SPELL_ACTIONS[i]), GOLD, 13)


## An unbought tree slot: a small branching shape and the words "Skill tree".
func _draw_tree_slot(origin: Vector2) -> void:
	var stem := origin + Vector2(23, 18)
	var color := Color("667694")
	draw_line(stem + Vector2(0, 2), stem + Vector2(0, -3), color, 2.0)
	draw_line(stem + Vector2(0, -3), stem + Vector2(-5, -7), color, 2.0)
	draw_line(stem + Vector2(0, -3), stem + Vector2(5, -7), color, 2.0)
	for leaf: Vector2 in [Vector2(0, 3), Vector2(-6, -8), Vector2(6, -8)]:
		draw_rect(Rect2(stem + leaf - Vector2(2, 2), Vector2(4, 4)), color)
	_text(origin + Vector2(3, 25), "Skill", STEEL, 10)
	_text(origin + Vector2(3, 33), "tree", STEEL, 10)


func _draw_emblem(c: Vector2, entry: Dictionary) -> void:
	var icon: Variant = entry.get("icon", entry.id)
	if icon is Texture2D:
		draw_texture_rect(icon, Rect2(c - Vector2(10, 10), Vector2(20, 20)), false)
		return
	var id := StringName(icon)
	if id in CourtIcon.SPELLS or id in CourtIcon.EMBLEMS:
		CourtIcon.draw_spell(self, id, c)
	else:
		_text(c + Vector2(-6, 5), String(entry.name).left(1), IVORY)


func _draw_loot() -> void:
	var active := _hero.get_held_item() != null
	var key := InputPrompt.label(&"use_item")
	_text(Vector2(0, 91), key, GOLD)
	var gap := maxf(15.0, get_theme_default_font().get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 3.0)
	draw_rect(Rect2(gap, 80, 11, 11), GOLD if active else STEEL, active, -1 if active else 2)
	if not spent.is_empty():
		draw_line(Vector2(gap - 1, 92), Vector2(gap + 12, 79), STEEL, 2)
	_text(Vector2(gap + 17, 91), item_text, IVORY if active else STEEL, 14)
	var charm := _hero.get_charm()
	if charm == null:
		return
	var x := size.x - 85
	draw_colored_polygon(PackedVector2Array([Vector2(x, 85), Vector2(x+6, 78),
		Vector2(x+12, 85), Vector2(x+6, 92)]), GLASS)
	_text(Vector2(x + 18, 90), charm.short_name, GLASS, 14)
	_meter(Rect2(x + 18, 94, 63, 3), 1.0 - _hero.charm_cooldown_left / maxf(0.001, charm.cooldown))
