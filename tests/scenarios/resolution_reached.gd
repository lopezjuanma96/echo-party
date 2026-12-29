extends Node
## Hero 10's death at 12:30 (playtest 2026-12-28): the hero reached level 12 with
## one choice unspent, a Slinger dart finished them, and both roster zones are
## full. Frames: 0 s the opening screen, 1 s a pending loss on Party 1, 2 s the
## provider details open.

const MAIN_SCENE := preload("res://src/main/main.tscn")

var _main: Node
var _time := 0.0
var _step := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_main = MAIN_SCENE.instantiate()
	_main.party_slots = 2
	_main.save_path = ""
	add_child(_main)
	var party_jobs: Array[StringName] = [&"vanguard", &"mender"]
	var memorial_jobs: Array[StringName] = [&"arcanist", &"mender"]
	var party_levels: Array[int] = [6, 6]
	_main.apply_resolution_scenario(&"mender", 4, party_jobs, party_levels, memorial_jobs, 2, 1, 8)
	# Reopen the screen the way a real death does, for a leveled Arcanist.
	var screen: ResolutionScreen = _main.resolution_screen
	screen.hide()
	_main.roster.candidate = null
	_main._defeat_transition_pending = false
	_main.run_number = 10
	var hero: HeroProgression = _main._build_scenario_progression(&"arcanist", 11)
	hero.grant_experience(HeroProgression.xp_to_reach(12) - HeroProgression.xp_to_reach(11))
	_main.progression = hero
	_main._last_hero_damage_source = &"slinger"
	_main._start_next_run()


func _process(delta: float) -> void:
	_time += delta
	var screen: ResolutionScreen = _main.resolution_screen
	if _step == 0 and _time >= 1.0:
		_step = 1
		screen.end_input_guard()
		screen.select_row(Roster.ZONE_CANDIDATE, 0)
		screen.select_row(Roster.ZONE_PARTY, 0)
	elif _step == 1 and _time >= 2.0:
		_step = 2
		screen.cancel()
		screen.toggle_details()
