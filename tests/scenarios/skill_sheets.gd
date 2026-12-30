extends Node
## Opens the character sheets for a skilled party, for looking at the drawn trees and the
## footer: the hero (vanguard) and two echoes with some points bought and some left. The
## exports pick the state: which page, which device, how many levels, a skill to read, and
## whether an enemy still holds the points back.

const MAIN := preload("res://src/main/main.tscn")
const ECHO := preload("res://src/echo/echo.tscn")
const SkillPlans := preload("res://tests/skill_plans.gd")
const JOBS := [&"arcanist", &"mender"]

## How many of each plan's skills are bought before the sheets open.
@export var bought := 4
## The hero's level and the level each echo's record ended at.
@export var hero_level := 9
@export var record_levels: Array[int] = [9, 8]
## -1 leaves the sheets to choose the page they open on; 0 is Build, 1 is Skills.
@export var start_tab := -1
## True shows the prompts of a controller.
@export var gamepad := false
## Skills bought on the second echo's sheet before the sheets open, to leave a rank in hand.
@export var second_echo_buys: Array[StringName] = []
## A skill of the second echo to read (its description is in view), by id.
@export var read_skill: StringName = &""
## True holds the points back with a live enemy, like the "only between fights" rule.
@export var require_clear := false


func _ready() -> void:
	InputPrompt.set_device(InputPrompt.Device.GAMEPAD if gamepad else InputPrompt.Device.KEYBOARD_MOUSE)
	var main := MAIN.instantiate()
	main.save_path = ""
	add_child(main)
	main.document.next_hero_number = 5
	main.apply_scenario(&"vanguard", &"", hero_level, &"")
	main.get_node("Enemies").set_population(0)
	main.roster.set_capacity(JOBS.size(), 1)
	for i in JOBS.size():
		var record := HeroRecord.capture("echo-%d" % i, "Hero %d" % (i + 1),
			main._build_scenario_progression(JOBS[i], record_levels[i]))
		var echo := ECHO.instantiate() as EchoActor
		echo.slot_index = i
		main.add_child(echo)
		echo.configure(record, main.player)
		echo.grant_shared_experience(HeroProgression.xp_to_reach(record_levels[i]))
		main.roster.party.append(record)
		main.echoes.append(echo)
	for _i in bought:
		var id := SkillPlans.next_for(main.progression)
		if not id.is_empty():
			main.progression.learn_skill(id)
	main.open_level_up()
	for id in second_echo_buys:
		main.learn_skill_for(1, id)
	if require_clear:
		main.level_up_requires_clear = true
		var enemy := (load("res://src/enemy/enemy.tscn") as PackedScene).instantiate() as EnemyActor
		enemy.position = Vector2(900.0, 0.0)
		main.get_node("Enemies").add_child(enemy)
	if start_tab >= 0:
		for slot in [-1, 0, 1]:
			main.choice_modal._tabs[slot] = start_tab
	main._present_sheets()
	if not read_skill.is_empty():
		for node in main.choice_modal.sheets[2].skill_view.nodes:
			if node.skill_id == read_skill:
				node.grab_focus()
				main.choice_modal._select(main.choice_modal.sheets[2])
