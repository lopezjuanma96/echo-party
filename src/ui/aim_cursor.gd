class_name AimCursor
extends Node
## The mouse pointer: a crosshair while the hero can be controlled, the system arrow in
## menus. Drawn in code at the art's pixel size, dark-edged so it reads on any floor.

const SIDE := 34
const PIXEL := 2
const IVORY := Color("fff4d6")
const INK := Color("17172d")

var main: Node
var _image: ImageTexture
var _aiming := false


func _init() -> void:
	name = "AimCursor"
	# Menus pause the tree, and the arrow has to come back for them.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	_set_aiming(
		not get_tree().paused and not main._pause_blocked()
		and InputPrompt.device == InputPrompt.Device.KEYBOARD_MOUSE
	)


func _exit_tree() -> void:
	_set_aiming(false)


func _set_aiming(aiming: bool) -> void:
	if aiming == _aiming or DisplayServer.get_name() == "headless":
		return
	_aiming = aiming
	if aiming:
		Input.set_custom_mouse_cursor(_crosshair(), Input.CURSOR_ARROW, Vector2.ONE * SIDE / 2.0)
	else:
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)


func _crosshair() -> ImageTexture:
	if _image != null:
		return _image
	var image := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var middle := SIDE / 2 - PIXEL / 2
	var arms: Array[Rect2i] = [Rect2i(middle, middle, PIXEL, PIXEL)]
	for start: int in [4, SIDE - 4 - 8]:
		arms.append(Rect2i(start, middle, 8, PIXEL))
		arms.append(Rect2i(middle, start, PIXEL, 8))
	for arm in arms:
		image.fill_rect(arm.grow(PIXEL), INK)
	for arm in arms:
		image.fill_rect(arm, IVORY)
	_image = ImageTexture.create_from_image(image)
	return _image
