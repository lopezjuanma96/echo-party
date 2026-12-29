extends "res://src/ui/court_menu.gd"

const Main := preload("res://src/main/main.gd")

@onready var start: Button = $Menu/Start


func _ready() -> void:
	super()
	start.text = "Play"
	var waiting := HubEntry.pending_line(Main.DEFAULT_SAVE_PATH)
	if not waiting.is_empty():
		var note := Label.new()
		note.text = waiting
		note.theme_type_variation = &"Caption"
		note.position = Vector2(106.0, 640.0)
		add_child(note)
	start.pressed.connect(_start)
	$Menu/Quit.pressed.connect(get_tree().quit)
	start.grab_focus()


func _start() -> void:
	HubEntry.start(self)
