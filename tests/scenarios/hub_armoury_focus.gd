extends "res://tests/scenarios/hub_scenario.gd"
## The Armoury and the pedestal with the focus on one chosen thing, for the eye.
## `target` for the Armoury: worn, owned, locked, tab, take_off. For the pedestal: job.
## `pad` makes the device a controller, so prompts and cards name its buttons.

@export var target := &"worn"
@export var pad := false


func _ready() -> void:
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD if pad else InputPrompt.Device.KEYBOARD_MOUSE)
	await super._ready()
	await get_tree().process_frame
	await get_tree().process_frame
	var hub: HubController = get_tree().current_scene.hub
	var armoury := hub.armoury
	match target:
		&"worn":
			armoury._cards[0].grab_focus()
		&"owned":
			armoury._cards[1].grab_focus()
		&"locked":
			armoury._cards[2].grab_focus()
		&"tab":
			armoury._tabs[1].grab_focus()
		&"take_off":
			armoury._removers[&"head"].grab_focus()
		&"job":
			hub.pedestal._job_buttons[&"arcanist"].grab_focus()
