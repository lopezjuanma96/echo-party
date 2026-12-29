extends Node2D
## Render at 20 fps for 70 frames. Casts (three waves of short effects),
## held previews, then a Trial overlap. No input, simulation or save needed.

const MEND := Vector2(214, 198)
const POOL := Vector2(640, 192)
const GUARD := Vector2(1066, 192)
const BASH := Vector2(214, 552)
const FROST := Vector2(640, 552)
const METEOR := Vector2(1066, 552)

var _page := Node2D.new()
var _time := 0.0
var _wave := 0
var _meteor: SpellVisual


func _ready() -> void:
	$Arena.apply_room(RoomCatalog.TRIAL_ROOM_ID)
	add_child(_page)
	var points := [MEND, POOL, GUARD, BASH, FROST, METEOR]
	for i in points.size():
		var id: StringName = CourtIcon.SPELLS[i]
		var at := Vector2(points[i].x - 192, 344 if i >= 3 else 8)
		_label(at, String(id).capitalize())
		for side in [16, 32]:
			var icon := CourtIcon.new()
			icon.position = at + Vector2(128 if side == 16 else 154, (36 - side) / 2)
			icon.size = Vector2(side, side)
			icon.present(id)
			_page.add_child(icon)
	_actor("mender", MEND)
	_actor("echo_vanguard", POOL + Vector2(-42, 0))
	var knight := _actor("vanguard", GUARD)
	_actor("echo_mender", GUARD + Vector2(76, 18))
	_actor("vanguard", BASH - Vector2(76, 0))
	_actor("drifter", BASH)
	_actor("arcanist", FROST)
	var frozen := EnemyCatalog.get_scene(&"drifter").instantiate()
	frozen.position = FROST + Vector2(-58, 38)
	_page.add_child(frozen)
	frozen.apply_freeze(1.5)
	frozen.set_physics_process(false)
	_actor("skitter", METEOR - Vector2(34, 12))
	_actor("skitter", METEOR + Vector2(42, 22))
	SpellVisual.spawn(_page, &"sanctuary", POOL, 100, 5)
	SpellVisual.spawn(_page, &"guard", GUARD, 130, 2.5, knight)
	_meteor = SpellVisual.spawn(_page, &"meteor", METEOR, 110, 0.9)
	_bursts()


func _process(delta: float) -> void:
	var before := _time
	_time += delta
	if is_instance_valid(_meteor):
		_meteor.set_progress(fmod(_time, 2.2) / 0.9)
	if _time < 1.2 and int(_time / 0.4) > _wave:
		_wave += 1
		_bursts()
	if before < 1.2 and _time >= 1.2:
		_next_page()
		_previews()
	if before < 2.2 and _time >= 2.2:
		_next_page()
		_overlap()


func _bursts() -> void:
	SpellVisual.spawn(_page, &"mend", MEND, 240, 0.4)
	SpellVisual.spawn(_page, &"shield_bash", BASH, 90, 0.4)
	SpellVisual.spawn(_page, &"frost_ring", FROST, 150, 0.4)


func _next_page() -> void:
	_page.queue_free()
	_page = Node2D.new()
	add_child(_page)


func _previews() -> void:
	_label(Vector2(36, 24), "Range and area")
	_label(Vector2(686, 24), "Friendly target")
	_label(Vector2(984, 24), "Enemy target")
	_label(Vector2(686, 360), "Invalid area")
	_label(Vector2(984, 360), "Invalid target")
	var caster := _actor("mender", Vector2(332, 372))
	var area := SpellPreview.new()
	_page.add_child(area)
	area.show_range(caster.position, 320)
	area.show_area(Vector2(490, 276), 100, true)
	var invalid := SpellPreview.new()
	_page.add_child(invalid)
	invalid.show_area(Vector2(788, 538), 110, false)
	var friend := _actor("echo_arcanist", Vector2(788, 208))
	friend.add_to_group(&"friendly_actors")
	var caster_target := _hexcaller(Vector2(1084, 208), caster)
	caster_target.get_node("Telegraph").clear()
	for target: Node2D in [friend, caster_target, _actor("hexcaller", Vector2(1084, 538))]:
		var preview := SpellPreview.new()
		_page.add_child(preview)
		preview.show_target(target, target.position.y < 360)


func _hexcaller(at: Vector2, target: Node2D) -> EnemyActor:
	var hex := EnemyCatalog.get_scene(&"hexcaller").instantiate()
	hex.position = at
	_page.add_child(hex)
	hex.set_physics_process(false)
	hex.target = target
	hex._start_cast()
	hex._tick_cast(1.38)
	return hex


func _overlap() -> void:
	_label(Vector2(36, 24), "Trial overlap")
	var knight := _actor("vanguard", Vector2(606, 318))
	_actor("echo_mender", Vector2(492, 388))
	_actor("echo_arcanist", Vector2(674, 402))
	var brute := EnemyCatalog.get_scene(&"brute").instantiate()
	brute.position = Vector2(656, 282)
	_page.add_child(brute)
	brute.set_physics_process(false)
	brute._start_windup()
	brute._tick_windup(0.82)
	_hexcaller(Vector2(858, 380), knight)
	for i in 6:
		var point := Vector2.from_angle(i * TAU / 6) * Vector2(170, 142)
		_actor("skitter" if i % 2 else "drifter", knight.position + point.round())
	SpellVisual.spawn(_page, &"guard", knight.position, 130, 2.5, knight)
	SpellVisual.spawn(_page, &"sanctuary", Vector2(530, 368), 100, 5)
	_meteor = SpellVisual.spawn(_page, &"meteor", Vector2(740, 308), 110, 0.9)


func _actor(id: String, at: Vector2) -> Sprite2D:
	var actor := Sprite2D.new()
	actor.texture = load("res://assets/art/%s.png" % id)
	actor.hframes = actor.texture.get_width() / 32
	actor.position = at
	actor.scale = Vector2(2, 2)
	actor.z_index = 1
	_page.add_child(actor)
	return actor


func _label(at: Vector2, title: String) -> void:
	var plaque := ColorRect.new()
	plaque.position = at
	plaque.color = Color("17172d")
	plaque.size = Vector2(190, 36)
	_page.add_child(plaque)
	var label := Label.new()
	label.text = title
	label.position = Vector2(10, 6)
	label.modulate = Color("fff4d6")
	plaque.add_child(label)
