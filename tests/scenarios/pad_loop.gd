extends Node
## Plays the loop a new player meets with injected controller events only: title, hub,
## gate, first room, job choice, death, placing the hero, and a second run with the
## echo. Prints each check and exits with the number that failed. With `PAD_LOOP_DIR`
## it saves a picture at each step. It starts at the title, so it uses the default save
## path and refuses to run unless `XDG_DATA_HOME` points to a throwaway folder:
##
##   XDG_DATA_HOME=$(mktemp -d) godot --path . --fixed-fps 60 res://tests/scenarios/pad_loop.tscn

const TITLE := "res://src/ui/title_screen.tscn"
const LIMIT_FRAMES := 5400

var _main: Node
var _failures := 0
var _frame := 0
var _shots := 0


func _ready() -> void:
	if OS.get_environment("XDG_DATA_HOME").is_empty():
		print("LOOP refused: set XDG_DATA_HOME to a throwaway folder")
		get_tree().quit(98)
		return
	# The title replaces the current scene; this node has to outlive that.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_move_to_root.call_deferred()


func _move_to_root() -> void:
	var tree := get_tree()
	var title := (load(TITLE) as PackedScene).instantiate()
	tree.root.add_child(title)
	tree.current_scene = title
	_play()


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame > LIMIT_FRAMES:
		print("LOOP stalled")
		get_tree().quit(99)


func _play() -> void:
	await _wait(30)
	await _tap(JOY_BUTTON_A)
	await _wait(30)
	_main = get_tree().current_scene
	_check(_main.get("in_hub") == true, "A on Play opens the hub")
	if _failures > 0:
		_finish()
		return
	await _wait(90)
	await _shoot("hub")
	await _walk_to(HubWorld.POSITIONS[&"dummy"] + Vector2(44.0, 0.0))
	_axis(JOY_AXIS_RIGHT_X, -1.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(90)
	await _shoot("dummy")
	_check(_main.hub.dummy.hit_count > 0, "RT strikes the dummy: %d hits" % _main.hub.dummy.hit_count)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _start_run()
	await _wait(60)
	await _shoot("first_room")

	_main.player.invulnerability_time_left = 30.0
	_main.debug_grant_experience(200)
	await _wait(20)
	await _tap(JOY_BUTTON_BACK)
	await _wait(40)
	_check(get_tree().paused, "Back opens the sheets")
	await _tap(JOY_BUTTON_A)
	await _wait(10)
	_check(not _main.hud.hints.visible, "and no tip covers them")
	await _shoot("jobs")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	await _wait(10)
	_check(_main.progression.get_job_id() != HeroProgression.JOB_NOVICE, "A picks a job: %s" % _main.progression.get_job_id())
	await _tap(JOY_BUTTON_B)
	await _wait(20)
	_check(not get_tree().paused, "B closes the sheets")
	await _tap(JOY_BUTTON_X)
	await _wait(8)
	await _shoot("spell")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(20)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)

	_main.player.invulnerability_time_left = 0.0
	_main.player.take_damage(100000.0)
	await _wait(150)
	_check(_main.in_hub, "death leads back to the hub")
	await _shoot("fallen")
	await _walk_to(HubWorld.POSITIONS[&"gate"] + Vector2(-60.0, 60.0))
	await _wait(10)
	await _tap(JOY_BUTTON_A)
	await _wait(20)
	_check(_main.in_hub, "the gate waits for the fallen hero's place")
	await _walk_to(HubWorld.POSITIONS[&"echo_stones"] + Vector2(0.0, 60.0))
	await _tap(JOY_BUTTON_A)
	await _wait(40)
	_check(_main.resolution_screen.visible, "A opens the Echo Stones")
	_check(not _main.hub.prompt.visible, "and the prompt makes room")
	await _shoot("stones")
	await _tap(JOY_BUTTON_A)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _shoot("placing")
	await _tap(JOY_BUTTON_A)
	await _wait(10)
	_check(_main.roster.party.size() == 1 and _main.roster.candidate == null, "the hero is placed with the pad")
	await _shoot("placed")
	await _tap(JOY_BUTTON_START)
	await _wait(40)
	_check(not _main.resolution_screen.visible, "Start closes the stones")
	await _start_run()
	await _wait(100)
	_check(_main.echoes.size() == 1, "the second run brings the echo")
	await _shoot("second_run")
	await _tap(JOY_BUTTON_START)
	await _wait(20)
	await _shoot("pause")
	_check(_main.pause_menu.visible, "Start pauses")
	_finish()


func _start_run() -> void:
	await _walk_to(HubWorld.POSITIONS[&"gate"] + Vector2(-60.0, 60.0))
	await _wait(10)
	if _main.in_hub:
		await _shoot("gate")
		await _tap(JOY_BUTTON_A)
	await _wait(20)
	_check(not _main.in_hub, "the gate starts a run")


## Steers with the left stick only.
func _walk_to(goal: Vector2) -> void:
	for _n in 400:
		var offset: Vector2 = goal - _main.player.global_position
		if offset.length() < 14.0:
			break
		var push := offset.normalized()
		_axis(JOY_AXIS_LEFT_X, push.x)
		_axis(JOY_AXIS_LEFT_Y, push.y)
		await get_tree().physics_frame
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _wait(5)


func _finish() -> void:
	print("LOOP done, failures: %d" % _failures)
	get_tree().quit(_failures)


func _shoot(shot: String) -> void:
	var out := OS.get_environment("PAD_LOOP_DIR")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		return
	_shots += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [out, _shots, shot])


func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _wait(4)


func _wait(frames: int) -> void:
	for _n in frames:
		await get_tree().physics_frame


func _check(ok: bool, what: String) -> void:
	_failures += int(not ok)
	print("%5d %s %s" % [_frame, "ok  " if ok else "FAIL", what])
