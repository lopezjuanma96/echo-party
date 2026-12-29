extends Node
## Frames of the hub for the eye: `view` picks what is on screen.
## first: a new save at the start. walking: a returning hero with a party.
## gate_shut: a fallen hero waiting. armoury, stones, pedestal: those screens open.

const MAIN_SCENE := preload("res://src/main/main.tscn")

@export var view := &"walking"
@export var stand_at := &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main := MAIN_SCENE.instantiate()
	main.hub_enabled = true
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	get_tree().current_scene = main
	await get_tree().process_frame
	if view != &"first":
		_dress(main)
	var hub: HubController = main.hub
	if not stand_at.is_empty():
		main.player.global_position = HubWorld.POSITIONS[stand_at] + Vector2(0.0, 40.0)
	hub.summary_panel._guard = 0.0
	if view == &"walking" or view == &"first":
		hub.summary_panel.hide()
		hub.summary_panel.dismissed.emit()
	match view:
		&"armoury":
			hub.open_armoury()
		&"stones":
			hub.open_stones()
		&"pedestal":
			hub.open_pedestal()
		&"compare":
			hub.open_armoury()
			await get_tree().process_frame
			hub.armoury._cards[1].grab_focus()


func _dress(main: Node) -> void:
	var hub: HubController = main.hub
	var build := func(job: StringName, level: int, id: String, label: String) -> HeroRecord:
		return HeroRecord.capture(id, label, main._build_scenario_progression(job, level))
	main.party_slots = 2
	main.roster.set_capacity(2, 2)
	main.roster.party.append(build.call(&"vanguard", 5, "hero-1", "Hero 1"))
	main.roster.party.append(build.call(&"mender", 6, "hero-2", "Hero 2"))
	main.roster.memorial.append(build.call(&"arcanist", 7, "hero-3", "Hero 3"))
	main.run_number = 5
	main.document.owned_equipment.append_array([&"bell_crown", &"plate_coat"] as Array[StringName])
	main.document.hero_equipment.set_armour(&"head", &"iron_helm")
	if view == &"gate_shut":
		main.roster.candidate = build.call(&"arcanist", 4, "hero-4", "Hero 4")
	var report := RunSummary.new()
	report.hero_name = "Hero 4"
	report.job_name = "Arcanist"
	report.level = 4
	report.cause = "Brute slam"
	report.room_number = 3
	report.room_count = 5
	report.seconds = 412.0
	report.echoes = [
		{"name": "Hero 1", "job": "Vanguard", "level": 5, "survived": true, "healing": 0.0, "casts": 6},
		{"name": "Hero 2", "job": "Mender", "level": 6, "survived": false, "healing": 140.0, "casts": 9},
	]
	report.unlocked = ["Bell Crown"]
	hub.summary = report
	hub.summary_panel.show_summary(report)
	hub._refresh_spots()
