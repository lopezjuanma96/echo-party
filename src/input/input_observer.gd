extends Node
## Autoload. Installs the default bindings before any scene exists and tells
## `InputPrompt` about every event, including while the game is paused.


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputBindings.install()


func _input(event: InputEvent) -> void:
	InputPrompt.observe(event)
