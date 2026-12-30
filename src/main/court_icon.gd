class_name CourtIcon
extends Control
## Idle portraits share the actors' first frame. The small equipment and
## attribute emblems use a 16px grid and need no imported textures.

const SPELLS := [&"mend", &"sanctuary", &"guard", &"shield_bash", &"frost_ring", &"meteor",
	&"challenge", &"bell_breaker", &"ember_wall", &"chain_spark", &"blessing", &"still_air"]
const EMBLEMS := [
	&"challenge", &"bell_breaker", &"ember_wall", &"chain_spark", &"blessing", &"still_air",
	&"iron_hide", &"battle_rhythm", &"brittle", &"quick_study", &"warm_light", &"swift_prayers",
	&"iron_helm", &"bell_crown", &"scout_hood", &"traveler_coat", &"plate_coat", &"woven_robe",
	&"swift_boots", &"tumbler_boots", &"anchor_greaves",
	&"sword_lance", &"sword_shield", &"greatsword", &"wand_staff", &"storm_rod", &"orb_ward",
	&"mace_sling", &"bell_staff", &"censer",
	&"shield", &"greatsword_slash", &"greatsword_whirl", &"storm_bolt", &"storm_burst",
	&"orb", &"ward", &"bell_swing", &"bell_toll", &"censer_swing", &"censer_smoke",
	&"charm", &"consumable", &"equipment", &"healing", &"echo_xp",
	&"clear", &"survive", &"find", &"destroy", &"hunt", &"defend",
]
## Attributes with no drawing of their own borrow an emblem.
const ATTRIBUTE_EMBLEMS := {&"quickness": &"swift_boots"}
const EMBLEM_SHEET := "res://assets/art/depth_icons.png"
static var _emblems: Texture2D
const SPELL_SHEET := "res://assets/art/spell_icons.png"
static var _spells: Texture2D

var _id: StringName
var _portrait: Texture2D


func present(id: StringName, echo := false) -> void:
	var key := StringName("echo_%s" % id) if echo else id
	if key == _id:
		return
	_id = key
	_portrait = null
	if id == HeroProgression.JOB_NOVICE or id in HeroProgression.JOB_IDS:
		var path := "res://assets/art/%s.png" % key
		if ResourceLoader.exists(path):
			_portrait = load(path)
	queue_redraw()


func _draw() -> void:
	var side := minf(size.x, size.y)
	var origin := ((size - Vector2.ONE * side) * 0.5).floor()
	if _portrait:
		draw_texture_rect_region(_portrait, Rect2(origin, Vector2.ONE * side), Rect2(0, 0, 32, 32))
		return
	if _id in SPELLS or _id in EMBLEMS:
		draw_spell(self, _id, (size * 0.5).floor(), maxf(1, floorf(side / 16.0)))
		return
	if ATTRIBUTE_EMBLEMS.has(_id):
		draw_spell(self, ATTRIBUTE_EMBLEMS[_id], (size * 0.5).floor(), maxf(1, floorf(side / 16.0)))
		return
	draw_set_transform(origin, 0, Vector2.ONE * maxf(1, floorf(side / 16.0)))
	match _id:
		&"vitality":
			for i in 6:
				_box(2 + i, 6 + i, 12 - i * 2, 2, "e64345")
			for x in [2, 9]:
				_box(x, 4, 5, 4, "e64345")
				_box(x + 1, 3, 3, 2, "ff8471")
			_box(3, 5, 2, 2, "fff4d6")
		&"intellect":
			# A four-pointed spark, big enough to read at one art pixel each.
			_box(7, 1, 2, 14, "c9a1ff")
			_box(1, 7, 14, 2, "c9a1ff")
			_box(5, 5, 6, 6, "c9a1ff")
			_box(6, 6, 4, 4, "8056cd")
			_box(7, 7, 2, 2, "fff4d6")
			for corner in [Vector2i(2, 2), Vector2i(12, 2), Vector2i(2, 12), Vector2i(12, 12)]:
				_box(corner.x, corner.y, 2, 2, "8056cd")
		&"sling":
			for i in 7:
				_box(2 + i, 12 - i, 2, 2, "ad592f")
				_box(3 + i, 13 - i, 2, 2, "ffe376")
			_box(8, 3, 5, 5, "ad592f")
			_box(9, 2, 5, 4, "667694")
			_box(10, 2, 3, 2, "fff4d6")
		&"mace", &"wand", &"staff":
			for i in 10:
				_box(2 + i, 12 - i, 2, 2, "f4aa37")
			_box(8, 2, 6, 6, "ad592f")
			_box(9, 1, 4, 8, "ffe376")
			_box(7, 3, 8, 4, "ffe376")
			if _id == &"mace":
				_box(8, 2, 6, 6, "adc7dc")
				_box(10, 2, 2, 6, "667694")
			elif _id == &"staff":
				_box(9, 0, 4, 7, "8056cd")
				_box(8, 2, 6, 3, "c9a1ff")
			else:
				_box(9, 2, 4, 5, "4ce2dc")
			_box(9, 2, 2, 2, "fff4d6")
		&"knife", &"sword", &"lance", &"might":
			for i in 12:
				_box(1 + i, 13 - i, 2, 2, "ad592f")
			var start := 4 if _id == &"lance" else 9
			for i in start:
				var x := (12 if _id == &"knife" else 14) - i
				_box(x - 1, 15 - x, 2, 2, "fff4d6")
				_box(x, 16 - x, 2, 2, "71b9ff")
			if _id != &"lance":
				for i in 6:
					_box(2 + i, 7 + i, 2, 2, "ffe376")
			_box(1, 13, 2, 2, "f4aa37")
		_:
			if _id != &"":
				_letter(self, _id, Vector2(8, 8), 1.0)


static func _letter(canvas: CanvasItem, id: StringName, center: Vector2, pixel: float) -> void:
	var letter := String(id).left(1).to_upper() if id != &"" else "?"
	canvas.draw_string(ThemeDB.fallback_font, center + Vector2(-8, 5) * pixel,
		letter, HORIZONTAL_ALIGNMENT_CENTER, 16 * pixel, int(14 * pixel), PixelFX.LIGHT)


## Shared by controls and directly drawn emblems. One art pixel is two in the world.
static func draw_spell(canvas: CanvasItem, id: StringName, center: Vector2, pixel := 1.0) -> void:
	var emblem := EMBLEMS.find(id)
	if emblem >= 0:
		if _emblems == null and ResourceLoader.exists(EMBLEM_SHEET):
			_emblems = load(EMBLEM_SHEET)
		if _emblems:
			var size_px := Vector2(16, 16) * pixel
			canvas.draw_texture_rect_region(_emblems, Rect2(center - size_px * 0.5, size_px),
				Rect2(emblem * 16, 0, 16, 16))
		else:
			_letter(canvas, id, center, pixel)
		return
	var frame := SPELLS.find(id)
	if frame < 0:
		_letter(canvas, id, center, pixel)
		return
	if _spells == null and ResourceLoader.exists(SPELL_SHEET):
		_spells = load(SPELL_SHEET)
	var cell := Vector2(16, 16) * pixel
	if _spells:
		var region := Rect2(frame * 16, 0, 16, 16)
		canvas.draw_texture_rect_region(_spells, Rect2(center - cell * 0.5, cell), region)
	else:
		var letter := ["+", "S", "G", "B", "*", "M"][frame] as String
		canvas.draw_string(ThemeDB.fallback_font, center + Vector2(-8, 5) * pixel,
			letter, HORIZONTAL_ALIGNMENT_CENTER, cell.x, int(14 * pixel), PixelFX.LIGHT)


func _box(x: int, y: int, width: int, height: int, color: String) -> void:
	draw_rect(Rect2(x, y, width, height), Color(color))
