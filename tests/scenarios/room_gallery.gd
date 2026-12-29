extends Node
## Visual check of every room: loads each one in the real Main scene, lets it run for a
## few seconds with the hero out of harm, and saves two frames to `ROOM_GALLERY_DIR`
## (or `user://room_gallery`): `<room>_view.png` as a player sees it at the entry, and
## `<room>_map.png` zoomed out to the whole floor. `-- --open` opens the doors first;
## `-- --only=a,b` picks rooms. Needs a window; headless renders nothing.

const MainScene := preload("res://src/main/main.tscn")
const SETTLE_SECONDS := 4.6


func _ready() -> void:
	var out := OS.get_environment("ROOM_GALLERY_DIR")
	if out.is_empty():
		out = ProjectSettings.globalize_path("user://room_gallery")
	DirAccess.make_dir_recursive_absolute(out)
	var only: PackedStringArray = []
	var open := OS.get_cmdline_user_args().has("--open")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	for room_id in RoomCatalog.all_ids():
		if not only.is_empty() and not only.has(String(room_id)):
			continue
		await _shoot(room_id, out, open)
	get_tree().quit()


func _shoot(room_id: StringName, out: String, open: bool) -> void:
	var main := MainScene.instantiate()
	main.start_room_id = room_id
	add_child(main)
	var hero := main.get_node("Player") as HeroActor
	hero.set_collision_layer_value(1, false)
	var clock := 0.0
	while clock < SETTLE_SECONDS:
		hero.invulnerability_time_left = 1.0
		await get_tree().physics_frame
		clock += get_physics_process_delta_time()
	if open:
		main.room_runner.debug_clear_room()
		await get_tree().create_timer(0.6).timeout
	await _save("%s/%s_view.png" % [out, room_id])
	var camera := hero.get_node("Camera2D") as Camera2D
	var size := RoomCatalog.get_size(room_id) + Vector2(80.0, 80.0)
	var view := get_viewport().get_visible_rect().size
	camera.limit_enabled = false
	camera.top_level = true
	camera.position_smoothing_enabled = false
	camera.offset = Vector2.ZERO
	camera.global_position = Vector2.ZERO
	camera.zoom = Vector2.ONE * minf(view.x / size.x, view.y / size.y)
	(main.get_node("HUD") as CanvasLayer).hide()
	await get_tree().process_frame
	await _save("%s/%s_map.png" % [out, room_id])
	main.queue_free()
	await get_tree().process_frame


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
