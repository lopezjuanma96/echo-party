extends Node
## Opens a scenario like `scenario_launcher.gd`, then sets the HUD detail, size and device
## so a capture shows one cell of the size matrix.

@export var full := false
@export var size_name := "Normal"
@export var pad := false
## Gives the hero a charm, an item and a pending level-up so every panel has content.
@export var busy := true

const LAUNCHER := preload("res://tests/scenarios/scenario_launcher.gd")


func _ready() -> void:
	var launcher := Node.new()
	launcher.set_script(LAUNCHER)
	launcher.set("player_job", &"vanguard")
	launcher.set("echo_jobs", [&"mender", &"arcanist"] as Array[StringName])
	launcher.set("level", 5)
	launcher.set("party_slots", 2)
	launcher.set("encounter_id", &"bell_court")
	if busy:
		launcher.set("charm_id", &"clapper_charm")
		launcher.set("item_id", &"hush_powder")
		launcher.set("bonus_experience", 150)
		launcher.set("open_level_up_panel", false)
	add_child(launcher)
	await get_tree().process_frame
	var main := launcher.get_child(launcher.get_child_count() - 1)
	var hud: RunHud = main.hud
	hud.settings = HudSettings.new("")
	hud.settings.full = full
	hud.settings.size_index = maxi(0, HudSettings.SIZES.find(size_name))
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD if pad else InputPrompt.Device.KEYBOARD_MOUSE)
	hud._apply_settings()
	main._update_run_hud()
	main._update_ability_hud()
	main._update_trial_hud()
