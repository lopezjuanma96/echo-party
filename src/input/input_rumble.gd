class_name InputRumble
extends RefCounted
## Short pad rumble. Only a pad in use rumbles, and `enabled` is the Pause toggle.
## `last` records the newest request so a test can read it without hardware.

const HIT := {"weak": 0.5, "strong": 0.0, "duration": 0.12}
const HEAVY_HIT := {"weak": 0.4, "strong": 0.9, "duration": 0.28}
## A hit this share of maximum health or more is heavy.
const HEAVY_SHARE := 0.2

static var last: Dictionary = {}


static func on_damage(taken: float, max_health: float, enabled: bool) -> void:
	if not enabled or taken <= 0.0 or InputPrompt.device != InputPrompt.Device.GAMEPAD:
		return
	request(HEAVY_HIT if max_health > 0.0 and taken >= max_health * HEAVY_SHARE else HIT)


static func request(strength: Dictionary) -> void:
	last = strength.duplicate()
	if Input.get_connected_joypads().has(InputPrompt.joypad_id):
		Input.start_joy_vibration(InputPrompt.joypad_id, strength["weak"], strength["strong"], strength["duration"])
