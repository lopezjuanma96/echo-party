extends Node2D
## Four contact sheets per zone. Capture 48 frames at 4 fps.

const ZoneArt := preload("res://src/main/zone_art.gd")
const Props := preload("res://src/main/court_props.gd")
const Elite := preload("res://src/actor/elite_art.gd")
const Worn := preload("res://src/actor/worn_art.gd")
const Effects := preload("res://src/combat/court_effects.gd")
const Arena := preload("res://src/main/arena.gd")
const ENEMIES := ["shieldbearer", "cinderling", "bellringer", "chanter", "burrower", "twin_wisp"]
const PAGE_TIME := 1.0
var _age := 0.0
var _page := -1
var _atlas: Texture2D
var _art := {}


func _ready() -> void:
	for id: String in ENEMIES + ["novice", "vanguard", "arcanist", "mender", "orb", "storm_bolt"]:
		_art[id] = load("res://assets/art/%s.png" % id)
	_show_page(0)


func _process(delta: float) -> void:
	_age += delta
	_show_page(int(_age / PAGE_TIME) % 12)


func _show_page(page: int) -> void:
	if page == _page:
		return
	_page = page
	_atlas = ZoneArt.atlas(ZoneCatalog.order()[page / 4])
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if page % 4 == 0:
		_gear()
	elif page % 4 >= 2:
		_spells(page % 4 == 3)
	queue_redraw()


func _draw() -> void:
	for x in 3:
		for y in 3:
			draw_texture_rect_region(_atlas, Rect2(x * 512, y * 256, 512, 256), Arena.PAVING)
	match _page % 4:
		0: _actors()
		1: _stations()
		2, 3: _weapons()


func _label(at: Vector2, text: String) -> void:
	draw_string_outline(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, PixelFX.INK)
	draw_string(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, PixelFX.LIGHT)


func _actors() -> void:
	_label(Vector2(24, 32), "Keepers & quarry    /    Idle     ·     stride     ·     wind-up     ·     special     ·     release     ·     hurt     ·     defeat")
	Elite.draw(self, &"warding", Vector2(1250, 242), false)
	for row in ENEMIES.size():
		var y := 76 + row * 60
		_label(Vector2(24, y + 5), ENEMIES[row].capitalize())
		var tex: Texture2D = _art[ENEMIES[row]]
		for i in 16:
			var frame := i if i < 11 else (7 if i == 11 else tex.get_width() / 32 - 16 + i)
			draw_texture_rect_region(tex, Rect2(140 + i * 62, y - 32, 64, 64), Rect2(frame * 32, 0, 32, 32),
				CombatSprite.FLASH if i == 11 else Color.WHITE)
		if row < Elite.IDS.size():
			draw_texture_rect_region(tex, Rect2(1168, y - 18, 64, 64), Rect2(0, 0, 32, 32))
			Elite.draw(self, Elite.IDS[row], Vector2(1200, y - 17))
		elif row == 4:
			draw_texture_rect_region(tex, Rect2(1168, y - 32, 64, 64), Rect2(11 * 32, 0, 32, 32))
		else:
			for x in [1140, 1174, 1208]:
				draw_rect(Rect2(x + 11, y, 6, 6), PixelFX.INK)
				draw_rect(Rect2(x + 13, y + 2, 2, 2), Color("ff87cd"))
			for x in [1112, 1212]:
				draw_texture_rect_region(tex, Rect2(x, y - 32, 64, 64), Rect2(0, 0, 32, 32))
	_label(Vector2(24, 448), "Guard")
	_label(Vector2(24, 522), "Equipment")
	for i in CourtIcon.EMBLEMS.size():
		var point := Vector2(38 + 46 * (i % 26), 600 + 68 * (i / 26))
		CourtIcon.draw_spell(self, CourtIcon.EMBLEMS[i], point, 2)
		CourtIcon.draw_spell(self, CourtIcon.EMBLEMS[i], point + Vector2(0, 24))


func _gear() -> void:
	for i in 8:
		var body := Polygon2D.new()
		add_child(body)
		var sprite := CombatSprite.attach(body, "shieldbearer")
		sprite.position = Vector2(168 + i * 62, 442)
		sprite.animate(Vector2.ZERO, Vector2.from_angle(i * PI / 4), 0)
		sprite.set_process(false)
	for i in Worn.SETS.size():
		var set_id: StringName = Worn.SETS[i]
		var job := String(EquipmentCatalog.get_item(set_id).get("job", &"novice"))
		var body := Polygon2D.new()
		add_child(body)
		var sprite := CombatSprite.attach(body, job)
		sprite.position = Vector2(170 + i * 108, 516)
		sprite.wear(set_id, Worn.HATS[i % 3])
		sprite.set_process(false)


func _stations() -> void:
	for i in 6:
		draw_texture_rect_region(_atlas, Rect2(0, 128 * i, 32, 128), Arena.WALL)
	_label(Vector2(64, 42), ZoneCatalog.get_display_name(ZoneCatalog.order()[_page / 4]))
	for i in Props.IDS.size():
		var point := Vector2(120 + (i % 6) * 170, 132 + (i / 6) * 132)
		Props.draw(self, Props.IDS[i], point)
		_label(point + Vector2(-60, 62), String(Props.IDS[i]).capitalize())
	for i in 2:
		Props.draw(self, &"gate", Vector2(1104 + i * 88, 196), i == 1)
	draw_texture_rect_region(_atlas, Rect2(72, 360, 64, 64), Arena.PILLAR)
	draw_texture_rect_region(_atlas, Rect2(196, 360, 96, 96), Arena.BLOCK)
	draw_texture_rect_region(_atlas, Rect2(360, 360, 64, 192), Arena.GATE)
	draw_texture_rect_region(_atlas, Rect2(456, 360, 64, 192), Arena.PORTAL)
	ZoneArt.water(self, Rect2(62, 482, 254, 194))
	for i in 3:
		ZoneArt.vent(self, Vector2(672 + i * 226, 516), 102, -1 if i == 0 else 0.68, 0.75 if i == 2 else 0.0)


const SPELL_X := [212, 550, 772, 943, 1028, 1160]
const RADII := [200, 120, 90, 0, 40, 110]


func _spells(aim: bool) -> void:
	for i in 6:
		var id: StringName = CourtIcon.EMBLEMS[i]
		var at := Vector2(SPELL_X[i], 248 if i != 4 else 372)
		var radius: float = RADII[i]
		if aim:
			_preview(at, id, radius)
			continue
		if id == &"chain_spark":
			_freeze(SpellVisual.chain(self, PackedVector2Array([at - Vector2(72, 30), at + Vector2(0, 52), at + Vector2(66, -42)])))
		else:
			_freeze(SpellVisual.spawn(self, id, at, radius, 1))
	_freeze(SpellVisual.spawn(self, &"bell_toll", Vector2(860, 590), 120, 1))
	_freeze(SpellVisual.spawn(self, &"censer_smoke", Vector2(1084, 590), 90, 1))


func _preview(at: Vector2, id: StringName, radius: float) -> void:
	var preview := SpellPreview.new()
	add_child(preview)
	if id in [&"chain_spark", &"blessing"]:
		var target := Sprite2D.new()
		target.texture = _art["chanter" if id == &"chain_spark" else "mender"]
		target.hframes = target.texture.get_width() / 32
		target.scale = Vector2(2, 2)
		target.position = at
		add_child(target)
		if id == &"blessing":
			target.add_to_group(&"friendly_actors")
		preview.show_target(target, true, id)
	else:
		preview.show_area(at, radius, true, id)


func _freeze(fx: SpellVisual) -> void:
	fx.set_process(false)
	fx._process(fx._duration * 0.4)


func _weapons() -> void:
	for i in 6:
		_label(Vector2(SPELL_X[i] - (64 if i == 3 else 38), 30), String(CourtIcon.EMBLEMS[i]).capitalize())
	for i in 8:
		var label: String = ["Whirl", "Shove", "Block", "Burst", "Ward", "Toll", "Smoke", "Flight"][i]
		var x: int = [100, 252, 403, 560, 683, 846, 1064, 1196][i]
		_label(Vector2(x, 465), label)
	for i in 5:
		draw_set_transform(Vector2(120 + i * 144 - (24 if i == 3 else 0), 590))
		match i:
			0: Effects.swing(self, &"greatsword_whirl", 0, PI, 108, 0.4)
			1: Effects.swing(self, &"shield", 0, deg_to_rad(50), 64, 0.55)
			2: Effects.shield(self, 0, deg_to_rad(75))
			3: Effects.swing(self, &"storm_burst", 0, 0.87, 108, 0.4)
			4: Effects.ward(self, 3, 1.0)
	draw_set_transform(Vector2.ZERO)
	for i in 2:
		for j in 2:
			draw_texture_rect_region(_art["orb" if i else "storm_bolt"],
				Rect2(1190 + j * 42, 544 + 46 * i, 24, 24), Rect2(12 * j, 0, 12, 12))
