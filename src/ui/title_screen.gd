extends "res://src/ui/court_menu.gd"

const Main := preload("res://src/main/main.gd")

@onready var start: Button = $Menu/Start


func _ready() -> void:
	super()
	options.toggle_requested.connect(_toggle_setting)
	show_preferences(HudSettings.new())
	var waiting := HubEntry.pending_line(Main.DEFAULT_SAVE_PATH)
	if not waiting.is_empty():
		menu.add_theme_constant_override("separation", 7)
		var note := Label.new()
		note.text = waiting
		note.theme_type_variation = &"Caption"
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		menu.add_child(note)
	start.pressed.connect(_start)
	$Menu/Quit.pressed.connect(get_tree().quit)
	start.grab_focus()


func _toggle_setting(property: StringName) -> void:
	var settings: HudSettings = options.settings
	settings.set(property, not settings.get(property))
	settings.save()


func _start() -> void:
	HubEntry.start(self)
