extends "res://src/ui/court_menu.gd"
## The menu only requests transitions. Main owns the pause and scene change.

signal detail_requested
signal size_requested
signal casting_requested
signal rumble_requested
signal shake_requested
signal resume_requested
signal exit_requested(to_title: bool)

@onready var resume: Button = $Menu/Resume
@onready var confirm: VBoxContainer = $Confirm
@onready var leave: Button = $Confirm/Leave

var _to_title := true
## In the hub nothing is at risk, and the confirmation says so.
var hub_mode := false


func _ready() -> void:
	super()
	$Menu/Detail.pressed.connect(detail_requested.emit)
	$Menu/Size.pressed.connect(size_requested.emit)
	$Menu/Casting.pressed.connect(casting_requested.emit)
	$Menu/Rumble.pressed.connect(rumble_requested.emit)
	$Menu/Shake.pressed.connect(shake_requested.emit)
	resume.pressed.connect(resume_requested.emit)
	$Menu/Title.pressed.connect(_confirm_exit.bind(true))
	$Menu/Quit.pressed.connect(_confirm_exit.bind(false))
	$Confirm/Cancel.pressed.connect(_go_back)
	leave.pressed.connect(_leave)


func show_preferences(settings: HudSettings) -> void:
	$Menu/Detail.text = "HUD detail: %s  %s" % [("Full" if settings.full else "Compact"), InputPrompt.by_device(InputPrompt.for_action(&"hud_detail"), "")]
	$Menu/Size.text = "HUD size: %s" % HudSettings.SIZES[settings.size_index]
	$Menu/Casting.text = "Casting: %s" % ("Click" if settings.click_casting else "Quick")
	$Menu/Rumble.text = "Rumble: %s" % ("On" if settings.rumble else "Off")
	$Menu/Shake.text = "Screen shake: %s" % ("On" if settings.shake else "Off")


func present(run_text := "") -> void:
	$Menu/Run.text = run_text
	guide.hide()
	confirm.hide()
	menu.show()
	show()
	resume.grab_focus()


func _confirm_exit(to_title: bool) -> void:
	_to_title = to_title
	leave.text = "Quit to title" if to_title else "Quit game"
	$Confirm/Heading.text = "LEAVE THE HUB" if hub_mode else "ABANDON RUN"
	$Confirm/Warning.text = (
		"Nothing is lost. Your party, gear and any hero waiting for a place are saved."
		if hub_mode else "You’ll lose this run and any echo choices since the last save. Your last save will stay intact."
	)
	menu.hide()
	confirm.show()
	$Confirm/Cancel.grab_focus()


func _leave() -> void:
	if confirm.is_visible_in_tree():
		exit_requested.emit(_to_title)


func _unhandled_input(event: InputEvent) -> void:
	if visible and menu.visible and event.is_action_pressed(&"hud_detail"):
		get_viewport().set_input_as_handled()
		detail_requested.emit()
	elif visible and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_go_back()
	else:
		super(event)


func _go_back() -> void:
	if guide.visible:
		super()
	elif confirm.visible:
		confirm.hide()
		menu.show()
		var previous: Button = $Menu/Title if _to_title else $Menu/Quit
		previous.grab_focus()
	else:
		resume_requested.emit()
