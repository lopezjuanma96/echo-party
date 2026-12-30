extends Node
## The live game has two follow anchors. Populate the paused UI with four
## real replay actors here only, without changing roster unlocks or saves.

const MAIN := preload("res://src/main/main.tscn")
const ECHO := preload("res://src/echo/echo.tscn")
const JOBS := [&"mender", &"arcanist", &"vanguard", &"mender"]
const RECORD_LEVELS := [7, 4, 6, 3]

## False leaves nothing pending, to show the sheets as a plain look at the party.
@export var grant_pending_levels := true
## True turns on "only between fights" with one enemy alive: sheets open, choices wait.
@export var require_clear := false
## Spends this many queued choices (the second option each) once the sheets are open,
## so Undo shows on the sheets that spent one.
@export var spend_choices := 0
## True puts the hero one level short of 3, so the sheets open on the job choice.
@export var job_choice := false


func _ready() -> void:
	var main := MAIN.instantiate()
	main.save_path = ""
	add_child(main)
	main.document.next_hero_number = 5
	main.apply_scenario(&"vanguard", &"", 2 if job_choice else 4, &"")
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
		# The last echo's record ends at level 3, so level 4 leaves it a pending extension.
		var echo_level := 4 if grant_pending_levels else mini(4, RECORD_LEVELS[i])
		echo.grant_shared_experience(HeroProgression.xp_to_reach(echo_level))
		main.roster.party.append(record)
		main.echoes.append(echo)
	if job_choice:
		main.debug_grant_experience(HeroProgression.xp_to_next(2))
	elif grant_pending_levels:
		main.debug_grant_experience(155)
	if require_clear:
		var enemy := (load("res://src/enemy/enemy.tscn") as PackedScene).instantiate() as EnemyActor
		enemy.position = Vector2(900.0, 0.0)
		main.get_node("Enemies").add_child(enemy)
		main.level_up_requires_clear = true
	main.open_level_up()
	for _i in spend_choices:
		main._apply_pending_choice(1)
