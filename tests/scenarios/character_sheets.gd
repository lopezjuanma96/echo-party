extends Node
## The live game has two follow anchors. Populate the paused UI with four
## real replay actors here only, without changing roster unlocks or saves.

const MAIN := preload("res://src/main/main.tscn")
const ECHO := preload("res://src/echo/echo.tscn")
const JOBS := [&"mender", &"arcanist", &"vanguard", &"mender"]
const RECORD_LEVELS := [9, 6, 8, 5]

## False leaves nothing pending, to show the sheets as a plain look at the party.
@export var grant_pending_levels := true
## True turns on "only between fights" with one enemy alive: sheets open, choices wait.
@export var require_clear := false
## Spends this many queued choices (the second option each) once the sheets are open,
## so Undo shows on the sheets that spent one.
@export var spend_choices := 0
## True puts the hero one level short of the job, so the sheets open on the job choice.
@export var job_choice := false


func _ready() -> void:
	var main := MAIN.instantiate()
	main.save_path = ""
	add_child(main)
	main.document.next_hero_number = 5
	main.apply_scenario(&"vanguard", &"", HeroProgression.ADVANCEMENT_LEVEL - 1 if job_choice else 6, &"")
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
		# The last echo's record ends at level 5, so a later level leaves it pending.
		var past := 7 if job_choice else 6
		var echo_level: int = past if grant_pending_levels else mini(past, RECORD_LEVELS[i])
		echo.grant_shared_experience(HeroProgression.xp_to_reach(echo_level))
		main.roster.party.append(record)
		main.echoes.append(echo)
	if job_choice:
		main.debug_grant_experience(HeroProgression.xp_to_next(HeroProgression.ADVANCEMENT_LEVEL - 1))
	elif grant_pending_levels:
		main.debug_grant_experience(HeroProgression.xp_to_next(6) + 55)
	if require_clear:
		var enemy := (load("res://src/enemy/enemy.tscn") as PackedScene).instantiate() as EnemyActor
		enemy.position = Vector2(900.0, 0.0)
		main.get_node("Enemies").add_child(enemy)
		main.level_up_requires_clear = true
	main.open_level_up()
	for _i in spend_choices:
		main._apply_pending_choice(1)
