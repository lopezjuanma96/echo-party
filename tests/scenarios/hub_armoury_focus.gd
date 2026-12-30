extends "res://tests/scenarios/hub_scenario.gd"
## The Armoury and the pedestal with the focus on one chosen thing, for the eye.
## `target` for the Armoury: worn, owned, locked, tab, take_off, empty, feet, weapons. For the pedestal: job.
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
			armoury._remove.grab_focus()
		&"empty":
			armoury.select_person(1)
			armoury._open_slot(1)
			armoury._cards[0].grab_focus()
		&"feet":
			var main := get_tree().current_scene
			main.document.owned_equipment.append(&"tumbler_boots")
			main.document.hero_equipment.set_armour(&"feet", &"swift_boots")
			armoury.present(hub.armoury_people(), main.document.owned_equipment.duplicate())
			armoury._open_slot(2)
		&"weapons":
			var main := get_tree().current_scene
			main.hud.settings.size_index = HudSettings.SIZES.find("Extra large")
			main.hud._apply_settings()
			main.document.owned_equipment.append(&"greatsword")
			armoury.present(hub.armoury_people(), main.document.owned_equipment.duplicate(), 1)
			armoury._open_slot(3)
			armoury._cards[1].grab_focus()
		&"job":
			hub.pedestal._job_buttons[&"arcanist"].grab_focus()
