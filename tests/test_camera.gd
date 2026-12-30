extends SceneTree
## The camera: even pixels at each window size, small rooms centred, the hub at 1.0,
## the saved option, and labels that keep their screen size.

const MainScene := preload("res://src/main/main.tscn")
const CONFIG := "user://test_camera.cfg"
const FULL_HD := Vector2i(1920, 1080)
const EPSILON := 0.001

var _failures: Array[String] = []
var _checks := 0


func _init() -> void:
	call_deferred(&"_run")


func _run() -> void:
	_test_zoom_steps()
	_test_limits()
	_test_option_persists()
	await _test_rooms()
	await _test_readable_marks()
	await _test_hub()
	if _failures.is_empty():
		print("Camera tests passed (%d checks)." % _checks)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _expect(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(description)


func _test_zoom_steps() -> void:
	# window, far, near, screen pixels per art pixel when far (0: no even step in reach)
	for row: Array in [
		[Vector2(1920, 1080), 2.0 / 3.0, 1.0, 2],
		[Vector2(2560, 1440), 0.75, 1.0, 3],
		[Vector2(3840, 2160), 2.0 / 3.0, 1.0, 4],
		[Vector2(5120, 2880), 0.625, 1.0, 5],
		[Vector2(1280, 720), 2.0 / 3.0, 1.0, 0],
		[Vector2(1600, 900), 0.8, 1.2, 2],
		[Vector2(1366, 768), 2.0 / 3.0, 0.9375, 0],
		# Letterboxed: the narrow side decides.
		[Vector2(1920, 1200), 2.0 / 3.0, 1.0, 2],
	]:
		var window: Vector2 = row[0]
		var far := CameraDistance.zoom_for(window, false)
		var near := CameraDistance.zoom_for(window, true)
		var pixels := 2.0 * far * minf(window.x / 1280.0, window.y / 720.0)
		_expect(absf(far - row[1]) < EPSILON and absf(near - row[2]) < EPSILON,
			"%s gives far %.4f and near %.4f, got %.4f and %.4f" % [window, row[1], row[2], far, near])
		_expect(far < near, "%s: far shows more than near" % window)
		_expect(row[3] == 0 or absf(pixels - row[3]) < EPSILON, "%s: an art pixel covers %d screen pixels, got %.3f" % [window, row[3], pixels])
	# A headless or unusably small window takes the wanted distance as it is.
	_expect(is_equal_approx(CameraDistance.zoom_for(Vector2(64, 64), false), 2.0 / 3.0)
		and CameraDistance.zoom_for(Vector2(64, 64), true) == 1.0, "a tiny window keeps the plain distances")


func _test_limits() -> void:
	var view := Vector2(1280, 720) / (2.0 / 3.0)
	var large := Rect2(-1500, -700, 3000, 1400)
	_expect(CameraDistance.limits_for(large, view) == Rect2i(large), "a large room stops the camera at its walls")
	var small := Rect2(-650, -400, 1300, 800)
	_expect(CameraDistance.limits_for(small, view) == Rect2i(-960, -540, 1920, 1080), "a small room sits in the middle of the view")
	var long := Rect2(-1500, -400, 3000, 800)
	_expect(CameraDistance.limits_for(long, view) == Rect2i(-1500, -540, 3000, 1080), "each axis is judged on its own")


func _test_option_persists() -> void:
	DirAccess.remove_absolute(CONFIG)
	var settings := HudSettings.new(CONFIG)
	_expect(not settings.camera_near, "Far is the default")
	settings.camera_near = true
	settings.save()
	_expect(HudSettings.new(CONFIG).camera_near, "Near is saved")
	settings.camera_near = false
	settings.save()
	_expect(not HudSettings.new(CONFIG).camera_near, "and Far again")
	DirAccess.remove_absolute(CONFIG)


func _main(room: StringName, hub := false) -> Node:
	var main := MainScene.instantiate()
	main.save_path = ""
	main.start_room_id = room
	main.hub_enabled = hub
	root.add_child(main)
	current_scene = main
	return main


func _finish(main: Node) -> void:
	main.free()
	current_scene = null
	paused = false


func _frames() -> void:
	for i in 2:
		await physics_frame
	for i in 3:
		await process_frame


func _camera(main: Node) -> Camera2D:
	return main.player.get_node("Camera2D") as Camera2D


func _test_rooms() -> void:
	root.size = FULL_HD
	var main := _main(&"gate_yard")
	var camera := _camera(main)
	var distance := CameraDistance.of(main.player)
	var narrow := 0
	for room_id in RoomCatalog.all_ids():
		var bounds := RoomCatalog.get_bounds(room_id)
		if bounds.size.x >= 1920.0 and bounds.size.y >= 1080.0:
			continue
		narrow += 1
		main._enter_room(room_id, 5, RoomCatalog.get_tier(room_id))
		await _frames()
		var centre := camera.get_screen_center_position()
		for axis in 2:
			if bounds.size[axis] < Vector2(1920, 1080)[axis]:
				_expect(absf(centre[axis] - bounds.get_center()[axis]) <= 1.0,
					"%s is centred on axis %d: %s" % [room_id, axis, centre])
		# No pan afterwards: the camera is already where it stays.
		await _frames()
		_expect(camera.get_screen_center_position().distance_to(centre) <= 1.0, "%s: the camera does not drift in" % room_id)
	_expect(narrow > 0, "some rooms are smaller than the far view")
	_expect(is_equal_approx(camera.zoom.x, 2.0 / 3.0), "a run at 1080p is seen from 2/3: %f" % camera.zoom.x)
	root.size = Vector2i(2560, 1440)
	await _frames()
	_expect(is_equal_approx(camera.zoom.x, 0.75), "the window's size is followed: %f" % camera.zoom.x)
	root.size = FULL_HD
	main.hud.settings = HudSettings.new("")
	main._pause_run()
	main.pause_menu.options_button.pressed.emit()
	main.pause_menu.options.rows[&"camera_near"].get_child(2).pressed.emit()
	_expect(distance.near and camera.zoom.x == 1.0, "Near applies at once, behind the menu")
	main.pause_menu.options.rows[&"camera_near"].get_child(1).pressed.emit()
	_expect(not distance.near and is_equal_approx(camera.zoom.x, 2.0 / 3.0), "and Far again")
	_finish(main)


func _test_readable_marks() -> void:
	root.size = FULL_HD
	var main := _main(RoomCatalog.ARENA_ROOM_ID)
	main.hud.settings = HudSettings.new("")
	var spawner := main.get_node("Enemies") as EnemySpawner
	spawner.set_population(0)
	spawner.clear_enemies()
	var elite := spawner.spawn_authored(&"skitter", Vector2(200, 0), 3, 0.0, &"swift")
	elite.process_mode = Node.PROCESS_MODE_DISABLED
	var number := DamageNumber.spawn(main, Vector2.ZERO, 12.0)
	EnemyPopup.show_on(elite, "BLOCKED", Color.WHITE)
	main._replace_loot_callout("Callout", main.player.global_position)
	await _frames()
	var bar: EnemyHealthBar
	var name_label: Label
	var popup: Label
	for child in elite.get_children():
		if child is EnemyHealthBar:
			bar = child
		elif child is EliteMarker:
			name_label = child.get_child(0)
		elif child is EnemyPopup:
			popup = child
	for mark: CanvasItem in [number, bar, name_label, popup, main._loot_callout]:
		var shown := mark.get_global_transform_with_canvas().get_scale().x
		_expect(absf(shown - 1.0) < EPSILON, "%s keeps its screen size: %f" % [mark.get_class(), shown])
	var shown_body := elite.get_global_transform_with_canvas().get_scale().x
	_expect(absf(shown_body - 2.0 / 3.0) < EPSILON, "while the enemy itself is seen from farther off")
	main._clear_loot()
	main._offer_loot([&"salve_knot"] as Array[StringName], main.room_runner.room_id)
	await _frames()
	for pickup: LootPickup in main._loot_pickups:
		var rect := pickup.panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, pickup.panel.size)
		_expect(absf(rect.size.x - pickup.panel.size.x * main.hud.ui_scale) < 1.0, "a pickup card keeps its screen size")
		_expect(Rect2(0, 0, 1280, 720).encloses(rect), "and stays on screen: %s" % rect)
	_expect(not main._loot_pickups.is_empty(), "there was a card to check")
	_finish(main)


func _test_hub() -> void:
	root.size = FULL_HD
	var main := _main(&"", true)
	await _frames()
	var camera := _camera(main)
	_expect(camera.zoom.x == 1.0, "the hub is seen at 1.0")
	_expect(camera.get_screen_center_position().is_equal_approx(HubWorld.VIEW.get_center()), "as one picture")
	main._begin_run()
	# Black on the very frame the distance changes, then it fades in.
	_expect(is_equal_approx(camera.zoom.x, 2.0 / 3.0) and main.hub._fade.color.a == 1.0, "the run begins under the fade")
	root.size = Vector2i(2560, 1440)
	await _frames()
	_expect(is_equal_approx(camera.zoom.x, 0.75), "the window is followed during the run")
	main.hub.enter()
	_expect(camera.zoom.x == 1.0 and main.hub._fade.color.a == 1.0, "home again at 1.0, under the fade")
	root.size = FULL_HD
	await _frames()
	_expect(camera.zoom.x == 1.0, "a window change leaves the hub at 1.0")
	_finish(main)
