extends Node
## Opens the character sheets on the Skills tab for a skilled party, for looking at the
## drawn trees: the hero (vanguard) and two echoes with some points bought and some left.

const MAIN := preload("res://src/main/main.tscn")
const ECHO := preload("res://src/echo/echo.tscn")
const SkillPlans := preload("res://tests/skill_plans.gd")
const JOBS := [&"arcanist", &"mender"]
const RECORD_LEVELS := [9, 8]

## How many of each plan's skills are bought before the sheets open.
@export var bought := 4


func _ready() -> void:
	var main := MAIN.instantiate()
	main.save_path = ""
	add_child(main)
	main.document.next_hero_number = 5
	main.apply_scenario(&"vanguard", &"", 9, &"")
	main.get_node("Enemies").set_population(0)
	main.roster.set_capacity(JOBS.size(), 1)
	for i in JOBS.size():
		var record := HeroRecord.capture("echo-%d" % i, "Hero %d" % (i + 1),
			main._build_scenario_progression(JOBS[i], RECORD_LEVELS[i]))
		var echo := ECHO.instantiate() as EchoActor
		echo.slot_index = i
		main.add_child(echo)
		echo.configure(record, main.player)
		echo.grant_shared_experience(HeroProgression.xp_to_reach(RECORD_LEVELS[i]))
		main.roster.party.append(record)
		main.echoes.append(echo)
	for _i in bought:
		var id := SkillPlans.next_for(main.progression)
		if not id.is_empty():
			main.progression.learn_skill(id)
	main.open_level_up()
	for slot in [-1, 0, 1]:
		main.choice_modal._tabs[slot] = CharacterSheet.TAB_SKILLS
	main._present_sheets()
