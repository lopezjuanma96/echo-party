extends SceneTree
## Open-arena pacing tool, not a pass/fail test. Drops a party into the open
## arena (as if just out of the Trial) and plays it with run_matrix.gd's
## deterministic bot for a number of simulated minutes, printing one line per
## minute: the hero's and echoes' levels, kills, and how hurt the hero got. It
## stops early if the hero dies, which is what an endless arena must allow.
##
##   godot --headless --fixed-fps 60 --path . --script res://tests/arena_soak.gd
##   godot --headless --fixed-fps 60 --path . --script res://tests/arena_soak.gd -- --minutes=10 --hero=mender --echoes=vanguard,arcanist
##
## Options: `--minutes=N` (default 6), `--hero=<job>` (default vanguard),
## `--echoes=<job>[,<job>]` (default mender; `none` for a solo hero),
## `--level=N` (hero start level, default 6, the level a normal run leaves the
## Trial at), `--echo-level=N` (recorded level, default 5), `--leave-choices`
## (never answer level-ups; useful to watch the pending count grow).
## Level choices alternate the job's primary attribute (even levels) and Vitality
## (odd) so XP cannot stall the party; the job choice is not part of this tool.


const RunMatrix := preload("res://tests/run_matrix.gd")
const MainScene := preload("res://src/main/main.tscn")
const PHYSICS_STEP := 1.0 / 60.0
const SECONDS_PER_ROW := 60

var _minutes := 6
var _hero_job := &"vanguard"
var _echo_jobs: Array[StringName] = [&"mender"]
var _hero_level := 6
var _echo_level := 5
var _leave_choices := false


func _init() -> void:
	call_deferred(&"_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--minutes="):
			_minutes = maxi(int(arg.trim_prefix("--minutes=")), 1)
		elif arg.begins_with("--hero="):
			_hero_job = StringName(arg.trim_prefix("--hero="))
		elif arg.begins_with("--echoes="):
			_echo_jobs.clear()
			var names := arg.trim_prefix("--echoes=")
			if names != "none":
				for job_name in names.split(","):
					_echo_jobs.append(StringName(job_name))
		elif arg.begins_with("--level="):
			_hero_level = maxi(int(arg.trim_prefix("--level=")), 1)
		elif arg.begins_with("--echo-level="):
			_echo_level = maxi(int(arg.trim_prefix("--echo-level=")), 1)
		elif arg == "--leave-choices":
			_leave_choices = true
	print("Arena soak: %s hero (level %d) + [%s] (records level %d), %d min" % [
		_hero_job,
		_hero_level,
		", ".join(PackedStringArray(_echo_jobs.map(func(job: StringName) -> String: return String(job)))),
		_echo_level,
		_minutes,
	])
	print("min  hero lv  xp         echo lv     kills  pending  hero HP min/end  echoes alive  crowd")
	var main := MainScene.instantiate()
	main.party_slots = maxi(_echo_jobs.size(), 1)
	root.add_child(main)
	current_scene = main
	var echo_levels: Array[int] = []
	for _job in _echo_jobs:
		echo_levels.append(_echo_level)
	var start_levels: Array[int] = []
	if not main.apply_scenario(
		_hero_job, &"", _hero_level, &"", _echo_jobs, echo_levels, start_levels, RoomCatalog.ARENA_ROOM_ID
	):
		printerr("scenario setup failed")
		quit(2)
		return
	var player := main.get_node("Player") as HeroActor
	var spawner := main.get_node("Enemies") as EnemySpawner
	player.set_physics_process(false)
	var bot := RunMatrix.RunBot.new(player, main)
	bot.runner = main.room_runner
	var kill_counter: Array[int] = [0]
	spawner.enemy_defeated.connect(func(_reward: int) -> void: kill_counter[0] += 1)
	var minute_kills := 0
	var minute_min_health := player.health
	var frames := 0
	var died_at := -1.0
	var total_frames := _minutes * SECONDS_PER_ROW * 60
	while frames < total_frames:
		await physics_frame
		if not _leave_choices:
			var guard := 0
			while not main._pending_choice_subjects().is_empty() and guard < 64:
				# Alternate damage and Vitality by level, like a player who wants both.
				var subject: Dictionary = main._pending_choice_subjects()[0]
				var job: StringName = (
					main.echoes[int(subject["slot"])].progression.get_job_id()
					if subject["kind"] == &"echo"
					else main.progression.get_job_id()
				)
				var attribute := (
					JobCatalog.get_primary_attribute(job)
					if int(subject["level"]) % 2 == 0
					else HeroProgression.ATTRIBUTE_VITALITY
				)
				main._apply_pending_choice(HeroProgression.ATTRIBUTE_IDS.find(attribute))
				guard += 1
		if main.run_number != 1 or main._defeat_transition_pending:
			died_at = frames * PHYSICS_STEP
			break
		if not paused:
			bot.drive(PHYSICS_STEP)
		frames += 1
		minute_min_health = minf(minute_min_health, player.health)
		if frames % (SECONDS_PER_ROW * 60) == 0:
			var row_kills: int = kill_counter[0] - minute_kills
			minute_kills = kill_counter[0]
			print(_row(main, player, spawner, frames / (SECONDS_PER_ROW * 60), row_kills, minute_min_health))
			minute_min_health = player.health
	if died_at >= 0.0:
		print("HERO DIED at %.0f s (level %d)." % [died_at, main.progression.level])
	else:
		print("Hero survived %d min at level %d." % [_minutes, main.progression.level])
	main.free()
	current_scene = null
	quit(0)


func _row(
	main: Node, player: HeroActor, spawner: EnemySpawner, minute: int, kills: int, min_health: float
) -> String:
	var echo_levels: Array[String] = []
	var alive := 0
	for echo_value: Variant in main.get("echoes"):
		var echo := echo_value as EchoActor if is_instance_valid(echo_value) else null
		if echo == null:
			continue
		echo_levels.append("%d" % echo.progression.level)
		if not echo.is_defeated:
			alive += 1
	var pending: int = 0
	if main.has_method(&"_pending_choice_count"):
		pending = main._pending_choice_count()
	else:
		pending = main._pending_choice_subjects().size()
	return "%-4d %-8d %-10d %-11s %-6d %-8d %4d/%-4d        %-13d %d" % [
		minute,
		main.progression.level,
		main.progression.experience,
		"/".join(PackedStringArray(echo_levels)),
		kills,
		pending,
		roundi(min_health),
		roundi(player.health),
		alive,
		spawner.target_population,
	]
