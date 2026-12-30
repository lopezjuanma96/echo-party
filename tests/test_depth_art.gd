extends SceneTree

const ZoneArt := preload("res://src/main/zone_art.gd")
const Props := preload("res://src/main/court_props.gd")
const Elite := preload("res://src/actor/elite_art.gd")
const Gallery := preload("res://tests/scenarios/depth_gallery.tscn")
var _errors: Array[String] = []


func _init() -> void:
	call_deferred(&"_run")


func _run() -> void:
	for id in EquipmentCatalog.all_ids():
		_check(id in CourtIcon.EMBLEMS, "Missing equipment icon %s" % id)
	for id in [&"challenge", &"bell_breaker", &"ember_wall", &"chain_spark", &"blessing", &"still_air"]:
		_check(id in CourtIcon.SPELLS and id in CourtIcon.EMBLEMS, "Missing spell %s" % id)
	_strip("training_dummy", 32, 10)
	_strip("hex_totem", 32, 10)
	_strip("depth_icons", 16, CourtIcon.EMBLEMS.size(), true)
	_strip("elite_marks", 16, Elite.IDS.size() + 1, true)
	_strip("court_props", 64, Props.IDS.size(), true)
	for id in ["storm_bolt", "orb"]:
		_strip(id, 12, 2, true)
	for id in ["shieldbearer", "bellringer", "cinderling", "chanter", "burrower", "twin_wisp"]:
		_strip(id, 32, {"shieldbearer": 59, "burrower": 16}.get(id, 15))
	for zone in ZoneCatalog.order():
		var atlas := ZoneArt.atlas(zone)
		_check(atlas != null and atlas.get_size() == Vector2(256, 256), "Missing atlas %s" % zone)
		_check(zone == &"old_court" or String(zone) in atlas.resource_path, "Wrong atlas %s" % zone)
	_check(ZoneArt.atlas(&"unknown") == ZoneArt.atlas(&"old_court"), "Unknown zone fallback")
	var body := Polygon2D.new()
	root.add_child(body)
	var sprite := CombatSprite.attach(body, "shieldbearer")
	for i in 8:
		sprite.animate(Vector2.ZERO, Vector2.from_angle(i * PI / 4), 7)
		var expected: int = [0, 1, 2, 1, 0, 3, 4, 3][i]
		_check(sprite.frame == expected * 11 + 7, "Wrong shield facing %d" % i)
	sprite.show_art("vanguard")
	sprite.strike(&"greatsword_whirl", Vector2.LEFT)
	sprite.animate(Vector2.ZERO, Vector2.RIGHT)
	_check(sprite.flip_h and sprite.frame == 8, "A strike turned around or lost its pose")
	_check(sprite.get_child_count() == 0, "Equipment is drawn on the hero")
	# Every weapon must strike with a pose that its job's sheet has.
	for set_id: StringName in EquipmentCatalog.WEAPON_SETS:
		var item := EquipmentCatalog.get_item(set_id)
		sprite.show_art(String(item["job"]))
		for weapon: StringName in item["weapons"]:
			sprite.strike(weapon, Vector2.RIGHT)
			_check(sprite._contact_frame + 1 < sprite.hframes - CombatSprite.CHIP_FRAMES - CombatSprite.ROLL_FRAMES,
				"%s has no strike pose for %s" % [item["job"], weapon])
	sprite.free()
	body.free()
	var gallery := Gallery.instantiate()
	root.add_child(gallery)
	gallery.set_process(false)
	for page in 12:
		gallery._show_page(page)
		await process_frame
	gallery.free()
	for error in _errors:
		push_error(error)
	quit(0 if _errors.is_empty() else 1)


func _strip(id: String, cell: int, count: int, distinct := false) -> void:
	var texture := load("res://assets/art/%s.png" % id) as Texture2D
	var image := texture.get_image() if texture else null
	if image == null or image.get_size() != Vector2i(cell * count, cell):
		_errors.append("Invalid strip %s" % id)
		return
	var seen := {}
	for i in count:
		var frame := image.get_region(Rect2i(i * cell, 0, cell, cell))
		_check(frame.get_used_rect().has_area(), "Empty %s frame %d" % [id, i])
		if distinct:
			var data := frame.get_data()
			_check(not seen.has(data), "Repeated %s frame %d" % [id, i])
			seen[data] = true


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors.append(message)
