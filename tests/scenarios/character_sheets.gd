extends Node
## The live game has two follow anchors. Populate the paused UI with four
## real replay actors here only, without changing roster unlocks or saves.

const MAIN := preload("res://src/main/main.tscn")
const ECHO := preload("res://src/echo/echo.tscn")
const JOBS := [&"mender", &"arcanist", &"vanguard", &"mender"]
const RECORD_LEVELS := [7, 4, 6, 3]


func _ready() -> void:
	var main := MAIN.instantiate()
	main.save_path = ""
	add_child(main)
	main.document.next_hero_number = 5
	main.apply_scenario(&"vanguard", &"", 4, &"")
	main.get_node("Enemies").set_population(0)
	main.player.take_loot(&"clapper_charm")
	main.player.take_loot(&"rally_flask")
	main.roster.set_capacity(JOBS.size(), 1)
	for i in JOBS.size():
		var record := HeroRecord.capture("echo-%d" % i, "Hero %d" % (i + 1),
			main._build_scenario_progression(JOBS[i], RECORD_LEVELS[i]))
		var echo := ECHO.instantiate() as EchoActor
		echo.slot_index = i
		main.add_child(echo)
		echo.configure(record, main.player)
		echo.grant_shared_experience(HeroProgression.xp_to_reach(4))
		main.roster.party.append(record)
		main.echoes.append(echo)
	main.debug_grant_experience(155)
	main.open_level_up()
