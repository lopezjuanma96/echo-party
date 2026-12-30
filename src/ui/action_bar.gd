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
const DIM := Color("667694")
## Side of the role icon that marks a weapon that breaks a cast.
const INTERRUPT_ICON := 16
## The slots sit 39 px apart in a row; each box is 35 x 34.
const SLOT_STEP := 39
const SLOT_BOX := Vector2(35, 34)
const ATTACK_GAP := 8.0
## Room kept at the right edge of an attack slot for its state mark or interrupt icon.
const MARK_ROOM := 22.0

static var _interrupt_texture: Texture2D

var spells: Array[Dictionary] = []
var spent := ""
var item_text := ""
var _hero: HeroActor
var _dodge_charge := 1.0
var _icons: Array[CourtIcon] = []
var _prompt_revision := -1
## Every string and mark of the last draw; `HudLedger` lets a test measure them.
var ledger := HudLedger.new()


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


func _text(at: Vector2, value: String, color: Color, pixels := 15, room := -1.0, box := Rect2()) -> float:
	return ledger.text(self, at, value, color, pixels, room, box)


func _meter(rect: Rect2, charge: float) -> void:
	ledger.mark(rect, "meter")
	draw_rect(rect, TRACK)
	rect.size.x = roundf(rect.size.x * clampf(charge, 0, 1))
	draw_rect(rect, GLASS if charge >= 1.0 else GOLD)


func _draw() -> void:
	ledger.clear()
	if _hero == null:
		return
	for i in 2:
		_draw_attack(i)
	for i in 4:
		_draw_spell(i, spells[i] if i < spells.size() else {"state": &"locked"})
	var dodge_x := 4.0 * SLOT_STEP + 7.0
	_text(Vector2(dodge_x, 54), InputPrompt.label(&"dodge") + "  Dodge", STEEL, 14, size.x - dodge_x)
	_meter(Rect2(dodge_x, 62, size.x - dodge_x, 5), _dodge_charge)
	_draw_loot()


func _draw_attack(i: int) -> void:
	var w := roundf((size.x - ATTACK_GAP) / 2.0)
	var x := 0.0 if i == 0 else size.x - w
	var key := InputPrompt.label(ATTACK_ACTIONS[i])
	var key_width := 16.0
	if key in ["LMB", "RMB"]:
		draw_rect(Rect2(x, 5, 12, 17), STEEL, false, 1)
		draw_rect(Rect2(x + (1 if key == "LMB" else 7), 6, 5, 8), GOLD)
		ledger.mark(Rect2(x, 5, 12, 17), "mouse button")
	elif key in ["LT", "RT"]:
		# A trigger: the pad's body outline with the pulled half lit.
		var body := Rect2(x, 5, 16, 17)
		draw_rect(body, STEEL, false, 1)
		draw_rect(Rect2(x + (1 if key == "LT" else 8), 6, 7, 5), GOLD)
		ledger.mark(body, "trigger")
		ledger.nested_text(self, Vector2(x + 4, 20), key[0], IVORY, 13, body)
	else:
		key_width = _text(Vector2(x, 20), key, STEEL, 15, 30.0)
	if i >= _hero.weapon_loadout.size():
		_text(Vector2(x + key_width + 8, 20), "—", STEEL)
		return
	var weapon := _hero.get_weapon_definition(_hero.weapon_loadout[i])
	var marked := _weapon_has_mark(weapon)
	var icon_x := x + key_width + 4
	_icons[i].position = Vector2(icon_x, 5)
	ledger.mark(Rect2(icon_x, 5, 16, 16), "weapon icon")
	var name_x := icon_x + 20
	var name_room := x + w - name_x - (MARK_ROOM if marked else 0.0)
	var name_width := _text(Vector2(name_x, 20), weapon.display_name,
		GOLD if _hero.get_weapon_cooldown_fraction(weapon.id) > 0.0 else IVORY, 15, name_room)
	if _interrupts_casts(weapon):
		_draw_interrupt_icon(Vector2(minf(name_x + name_width + 4, x + w - INTERRUPT_ICON), 5))
	_draw_weapon_state(weapon, x + w, 14.0)
	_meter(Rect2(x, 26, w, 4), 1.0 - _hero.get_weapon_cooldown_fraction(weapon.id))


func _weapon_has_mark(weapon: WeaponDefinition) -> bool:
	return _interrupts_casts(weapon) or weapon.attack_kind in [WeaponDefinition.AttackKind.BLOCK, WeaponDefinition.AttackKind.WARD]


func _interrupts_casts(weapon: WeaponDefinition) -> bool:
	return weapon.interrupts and weapon.attack_kind != WeaponDefinition.AttackKind.BLOCK


## The role icon the roster screen uses for "breaks casts", so the symbol is learned in
## one place. Without the sheet a small bolt takes its place.
func _draw_interrupt_icon(at: Vector2) -> void:
	var rect := Rect2(at, Vector2.ONE * INTERRUPT_ICON)
	ledger.mark(rect, "interrupt icon")
	var texture := _interrupt_frame()
	if texture != null:
		draw_texture_rect(texture, rect, false)
		return
	var bolt := PackedVector2Array([at + Vector2(9, 1), at + Vector2(3, 9), at + Vector2(7, 9),
		at + Vector2(5, 15), at + Vector2(13, 6), at + Vector2(8, 6)])
	draw_colored_polygon(bolt, GOLD)
	draw_polyline(bolt + PackedVector2Array([bolt[0]]), IVORY, 1.0)


static func _interrupt_frame() -> Texture2D:
	if _interrupt_texture == null:
		_interrupt_texture = ResolutionScreen.Card.icon_texture(&"interrupt")
	return _interrupt_texture


## A raised shield is a filled shield, a resting one an outline; a ward shows a pip
## for each hit it has left. Shapes first, colour second. Both sit against `right`.
func _draw_weapon_state(weapon: WeaponDefinition, right: float, middle: float) -> void:
	if weapon.attack_kind == WeaponDefinition.AttackKind.BLOCK:
		var at := Vector2(right - 7, middle)
		var shape := PackedVector2Array([
			at + Vector2(-6, -7), at + Vector2(6, -7), at + Vector2(6, 1), at + Vector2(0, 8), at + Vector2(-6, 1),
		])
		ledger.mark(Rect2(at + Vector2(-6, -7), Vector2(12, 15)), "shield mark")
		if _hero.is_blocking():
			draw_colored_polygon(shape, GLASS)
		draw_polyline(shape + PackedVector2Array([shape[0]]), GLASS if _hero.is_blocking() else STEEL, 1.5)
	elif weapon.attack_kind == WeaponDefinition.AttackKind.WARD and _hero.weapon_state.ward_hits_left > 0:
		var hits := _hero.weapon_state.ward_hits_left as int
		for pip in hits:
			var rect := Rect2(right - (hits - pip) * 9.0, middle - 4, 7, 7)
			ledger.mark(rect, "ward pip")
			draw_rect(rect, GLASS)


func _draw_spell(i: int, entry: Dictionary) -> void:
	var origin := Vector2(i * SLOT_STEP, 36)
	var box := Rect2(origin, SLOT_BOX)
	var state := StringName(entry.state)
	var targeting := state == &"targeting"
	ledger.mark(box, "spell slot", Rect2(), true)
	draw_rect(box, Color("174964") if targeting else SLOT)
	draw_rect(box, GOLD if targeting else (TRACK if state in [&"empty", &"locked", &"tree"] else GLASS),
		false, 2.0 if targeting else 1.0)
	if state == &"tree":
		_draw_tree_slot(origin)
	elif state == &"locked":
		draw_rect(Rect2(origin + Vector2(15, 14), Vector2(9, 9)), DIM, false, 2)
		draw_rect(Rect2(origin + Vector2(12, 20), Vector2(15, 10)), DIM)
	elif state != &"empty":
		_draw_emblem(origin + Vector2(23, 22), entry)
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
			_text(origin + Vector2(5, 29), "%.1f" % entry.seconds_left, IVORY, 14, SLOT_BOX.x - 6, box)
	_text(origin + Vector2(3, 13), InputPrompt.label(SPELL_ACTIONS[i]), GOLD, 13, SLOT_BOX.x - 5, box)


## An unbought tree slot says nothing in words: a dim two-branch shape and its key.
## It is plainer than an empty slot would be if it had an icon, and has no lock.
func _draw_tree_slot(origin: Vector2) -> void:
	var stem := origin + Vector2(24, 26)
	draw_line(stem + Vector2(0, 2), stem + Vector2(0, -3), DIM, 2.0)
	draw_line(stem + Vector2(0, -3), stem + Vector2(-5, -7), DIM, 2.0)
	draw_line(stem + Vector2(0, -3), stem + Vector2(5, -7), DIM, 2.0)
	for leaf: Vector2 in [Vector2(0, 3), Vector2(-6, -8), Vector2(6, -8)]:
		draw_rect(Rect2(stem + leaf - Vector2(2, 2), Vector2(4, 4)), DIM)


func _draw_emblem(c: Vector2, entry: Dictionary) -> void:
	var icon: Variant = entry.get("icon", entry.id)
	if icon is Texture2D:
		draw_texture_rect(icon, Rect2(c - Vector2(10, 10), Vector2(20, 20)), false)
		return
	var id := StringName(icon)
	if id in CourtIcon.SPELLS or id in CourtIcon.EMBLEMS:
		CourtIcon.draw_spell(self, id, c)
	else:
		draw_string(get_theme_default_font(), c + Vector2(-6, 5), String(entry.name).left(1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, IVORY)


func _draw_loot() -> void:
	var active := _hero.get_held_item() != null
	var key := InputPrompt.label(&"use_item")
	var key_width := _text(Vector2(0, 91), key, GOLD, 15, 34.0)
	var gap := maxf(15.0, key_width + 3.0)
	var square := Rect2(gap, 80, 11, 11)
	ledger.mark(square, "item box")
	draw_rect(square, GOLD if active else STEEL, active, -1 if active else 2)
	if not spent.is_empty():
		draw_line(Vector2(gap - 1, 92), Vector2(gap + 12, 79), STEEL, 2)
	var charm := _hero.get_charm()
	var charm_x := size.x - 85
	var item_x := gap + 17
	_text(Vector2(item_x, 91), item_text, IVORY if active else STEEL, 14,
		(charm_x - 8 if charm != null else size.x) - item_x)
	if charm == null:
		return
	ledger.mark(Rect2(charm_x, 78, 13, 14), "charm mark")
	draw_colored_polygon(PackedVector2Array([Vector2(charm_x, 85), Vector2(charm_x + 6, 78),
		Vector2(charm_x + 12, 85), Vector2(charm_x + 6, 92)]), GLASS)
	_text(Vector2(charm_x + 18, 90), charm.short_name, GLASS, 14, size.x - charm_x - 18)
	_meter(Rect2(charm_x + 18, 95, 63, 3), 1.0 - _hero.charm_cooldown_left / maxf(0.001, charm.cooldown))
