class_name FirstHints
extends PanelContainer
## One short tip the first time each thing matters, never again. The settings file
## remembers which were seen, so they belong to the computer, not to a save. Tips wait
## for each other, never pause the game and never take input.

const SHOW_SECONDS := 9.0
const GAP_SECONDS := 1.5
const ORDER: Array[StringName] = [
	&"premise", &"controls", &"level_up", &"interrupt", &"doors", &"echoes", &"skills",
]

var main: Node
var settings: HudSettings
var current := &""
var _label := Label.new()
var _left := 0.0
var _gap := 1.0
var _revision := -1


func setup(new_main: Node, new_settings: HudSettings) -> void:
	main = new_main
	settings = new_settings
	name = "FirstHints"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.custom_minimum_size.x = 440.0
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(&"font_size", 17)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	hide()


## The HUD stops with the game, so a screen that pauses it is only heard of here.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_step_aside(true)
	elif what == NOTIFICATION_UNPAUSED:
		_step_aside(false)


func _step_aside(away: bool) -> void:
	visible = not current.is_empty() and not away


func step(delta: float) -> void:
	# A tip steps aside for any open screen and for a station's own prompt.
	_step_aside(main.get_tree().paused or (main.in_hub and main.hub.near != null))
	if main.get_tree().paused:
		return
	if current.is_empty():
		_gap -= delta
		if _gap > 0.0:
			return
		for id in ORDER:
			if not settings.hints_seen.has(id) and _is_due(id):
				_present(id)
				return
		return
	if _revision != InputPrompt.revision:
		_write()
	_left -= delta
	if _left <= 0.0 or not _is_due(current):
		hide()
		current = &""
		_gap = GAP_SECONDS


func _present(id: StringName) -> void:
	current = id
	_left = SHOW_SECONDS
	_write()
	show()
	settings.hints_seen.append(id)
	settings.save()


func _write() -> void:
	_revision = InputPrompt.revision
	_label.text = text_for(current)
	reset_size()


## Whether the thing a tip is about is on screen now.
func _is_due(id: StringName) -> bool:
	var runner: RoomRunner = main.room_runner
	var fighting := runner.state == RoomRunner.STATE_FIGHTING
	match id:
		&"premise":
			return main.in_hub
		&"controls":
			return not main.in_hub and fighting
		&"level_up":
			return not main.in_hub and main._pending_choice_count() > 0 and main.can_open_level_up()
		&"skills":
			return not main.in_hub and not fighting and main.progression.get_skill_points() > 0
		&"interrupt":
			return not main.in_hub and get_tree().get_nodes_in_group(&"enemies").any(_is_breakable_cast)
		&"doors":
			return runner.is_exit_open() and runner.doors.size() > 1
		&"echoes":
			return not main.in_hub and fighting and main.echoes.any(
				func(echo: Variant) -> bool: return is_instance_valid(echo) and not echo.is_defeated
			)
	return false


func _is_breakable_cast(node: Node) -> bool:
	var enemy := node as EnemyActor
	return enemy != null and enemy.is_casting() and get_viewport_rect().has_point(
		enemy.get_global_transform_with_canvas().origin
	)


static func text_for(id: StringName) -> String:
	match id:
		&"premise":
			return "Every hero who falls can come back as an echo: an ally that fights with the build you gave them. Walk to the gate to start a run."
		&"controls":
			return "%s attacks where you aim. %s dodges through danger." % [
				InputPrompt.for_action(&"basic_attack"), InputPrompt.for_action(&"dodge"),
			]
		&"level_up":
			return "Level up! Press %s to choose. Your choices are what your echo will repeat." % InputPrompt.for_action(&"level_up")
		&"skills":
			return "You have a skill point. Press %s to spend it in your tree." % InputPrompt.for_action(&"level_up")
		&"interrupt":
			return "A dashed circle and a white ring mark a cast you can break. Hit the caster with anything that interrupts."
		&"doors":
			return "Each door names the next room and what clearing it pays. Take the one your party needs."
		&"echoes":
			return "Echoes fight on their own. %s holds them in place, %s changes how they fight, %s calls them back." % [
				InputPrompt.for_action(&"echo_hold"), InputPrompt.for_action(&"echo_strategy"), InputPrompt.for_action(&"echo_regroup"),
			]
	return ""
