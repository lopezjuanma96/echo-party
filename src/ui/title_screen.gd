extends "res://src/ui/court_menu.gd"

const Main := preload("res://src/main/main.gd")

@onready var start: Button = $Menu/Start


func _ready() -> void:
	super()
	# Only Main should open, migrate or recover the save.
	if FileAccess.file_exists(Main.DEFAULT_SAVE_PATH):
		start.text = "Continue"
	start.pressed.connect(_start)
	$Menu/Quit.pressed.connect(get_tree().quit)
	start.grab_focus()


func _start() -> void:
	get_tree().change_scene_to_file("res://src/main/main.tscn")
