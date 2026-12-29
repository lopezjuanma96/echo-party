class_name HudSettings
extends RefCounted
## Local display preferences never travel with a hero record or save slot.

const PATH := "user://settings.cfg"
const SIZES := ["Auto", "Small", "Normal", "Large"]
const SCALES := [1.0, 0.82, 1.0, 1.14]

var full := false
var size_index := 0
var _path: String
var _config := ConfigFile.new()


func _init(path := PATH) -> void:
	_path = "" if path == PATH and DisplayServer.get_name() == "headless" else path
	if _path.is_empty() or _config.load(_path) != OK:
		return
	var detail: Variant = _config.get_value("hud", "full", false)
	full = detail is bool and detail
	var size: Variant = _config.get_value("hud", "size", "Auto")
	if size is String:
		size_index = maxi(0, SIZES.find(size))


func save() -> void:
	if _path.is_empty():
		return
	_config.set_value("hud", "full", full)
	_config.set_value("hud", "size", SIZES[size_index])
	if _config.save(_path) != OK:
		push_warning("Could not save HUD preferences")


func ui_scale(stretch: float) -> float:
	if size_index != 0:
		return SCALES[size_index]
	# Counteract part of canvas_items' magnification, including letterboxed windows.
	return clampf(1.0 / sqrt(maxf(stretch, 0.01)), 0.8, 1.12)
