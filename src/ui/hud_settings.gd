class_name HudSettings
extends RefCounted
## Local display preferences never travel with a hero record or save slot.

const PATH := "user://settings.cfg"
## Names are what a settings file stores, so new sizes only ever go on the end.
const SIZES := ["Auto", "Small", "Normal", "Large", "Extra large"]
const SCALES := [1.0, 0.82, 1.0, 1.14, 1.4]

var full := false
var size_index := 0
## Casting: click the target (true) or hold the key to aim and release to cast.
var click_casting := true
var rumble := true
var shake := true
## "Camera: Near" keeps runs at the old distance (see `CameraDistance`).
var camera_near := false
## First-time tips already shown on this computer (see `FirstHints`).
var hints_seen: Array[StringName] = []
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
	click_casting = _config.get_value("input", "casting", "click") != "quick"
	var pad: Variant = _config.get_value("input", "rumble", true)
	rumble = not (pad is bool and not pad)
	var shaking: Variant = _config.get_value("hud", "shake", true)
	shake = not (shaking is bool and not shaking)
	camera_near = str(_config.get_value("hud", "camera", "far")) == "near"
	var seen: Variant = _config.get_value("hud", "hints", PackedStringArray())
	if seen is PackedStringArray or seen is Array:
		for id: Variant in seen:
			hints_seen.append(StringName(str(id)))


func save() -> void:
	if _path.is_empty():
		return
	_config.set_value("hud", "full", full)
	_config.set_value("hud", "size", SIZES[size_index])
	_config.set_value("input", "casting", "click" if click_casting else "quick")
	_config.set_value("input", "rumble", rumble)
	_config.set_value("hud", "shake", shake)
	_config.set_value("hud", "camera", "near" if camera_near else "far")
	_config.set_value("hud", "hints", PackedStringArray(hints_seen))
	if _config.save(_path) != OK:
		push_warning("Could not save HUD preferences")


func ui_scale(stretch: float) -> float:
	if size_index != 0:
		return SCALES[size_index]
	# Counteract part of canvas_items' magnification, including letterboxed windows.
	return clampf(1.0 / sqrt(maxf(stretch, 0.01)), 0.8, 1.12)
