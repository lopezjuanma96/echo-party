extends Node
## Frames of the hub for the eye: `view` picks what is on screen.
## first: a new save at the start. walking: a returning hero with a party.
## gate_shut: a fallen hero waiting, the run summary open (`long_summary` makes it the
## longest realistic one). marked: the same once the summary is put away.
## first_fall: the first hero ever fell and the first-fall tip shows. run_tip: a tip in
## a run. armoury, stones, pedestal: those screens open.

const MAIN_SCENE := preload("res://src/main/main.tscn")

@export var view := &"walking"
@export var stand_at := &""
@export var long_summary := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main := MAIN_SCENE.instantiate()
	main.hub_enabled = true
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	get_tree().current_scene = main
	await get_tree().process_frame
	if view == &"run_tip":
		main.hub.enter_gate()
		return
	if view != &"first":
		_dress(main)
	var hub: HubController = main.hub
	if not stand_at.is_empty():
		main.player.global_position = HubWorld.POSITIONS[stand_at] + Vector2(0.0, 40.0)
	hub.summary_panel._guard = 0.0
	if view in [&"walking", &"first", &"marked", &"first_fall"]:
		hub.summary_panel.hide()
		hub.summary_panel.dismissed.emit()
	match view:
		&"armoury":
			hub.open_armoury()
		&"stones":
			main._sync_unlocks_to_capacity(main.roster.get_memorial_slots())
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
	var first_fall := view == &"first_fall"
	if not first_fall:
		main.party_slots = 2
		main.roster.set_capacity(2, 2)
		main.roster.party.append(build.call(&"vanguard", 5, "hero-1", "Hero 1"))
		main.roster.party.append(build.call(&"mender", 6, "hero-2", "Hero 2"))
		main.roster.memorial.append(build.call(&"arcanist", 7, "hero-3", "Hero 3"))
	main.run_number = 5
	main.document.owned_equipment.append_array([&"bell_crown", &"plate_coat"] as Array[StringName])
	main.document.hero_equipment.set_armour(&"head", &"iron_helm")
	if view in [&"gate_shut", &"marked", &"first_fall"]:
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
	if first_fall:
		report.echoes = []
	if long_summary:
		report.job_name = "Arcanist"
		report.cause = "Choir Mother's resonance blast while the whole gallery chorus sang"
		report.echoes.append({"name": "Hero 3", "job": "Arcanist", "level": 7, "survived": false, "healing": 0.0, "casts": 14})
		report.unlocked = ["Bell Crown", "Plate Coat", "a second party slot", "a Trial clear"]
	hub.summary = report
	hub._show_summary()
	hub._refresh_spots()
