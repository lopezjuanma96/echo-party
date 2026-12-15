extends SceneTree
## Whole-run balance tool. Plays the real Main scene from the Gate Yard to the
## end of the Trial, one row per party and hero number, with a deterministic bot
## driving the active hero. Echoes start as Novices and replay a level-5 record,
## as in a real run. Hero numbers 1 and 2 use the game's own run seeds, so
## together they cover all four tier 2 and 3 rooms and both Trials.
##
##   godot --headless --fixed-fps 60 --path . --script res://tests/run_matrix.gd
##   godot --headless --fixed-fps 60 --path . --script res://tests/run_matrix.gd -- --no-evade
##
## The bot is court_matrix.gd's PlayerBot plus what a run needs: it refreshes its
## loadout after the job choice, walks to the open door, gets around pillars,
## and, unless `--no-evade` is passed, walks out of a Brute slam or Hexcaller
## circle 0.3 s after it appears. It never dodge-rolls or sidesteps darts. Level
## choices take the row's job, then Might. Exits 1 if a solo row does not reach
## the Trial Hall or a combat room times out. Not a substitute for playtesting.


const CourtMatrix := preload("res://tests/court_matrix.gd")
const MainScene := preload("res://src/main/main.tscn")
const Brute := preload("res://src/enemy/brute.gd")
const Hexcaller := preload("res://src/enemy/hexcaller.gd")
## The active hero's job first, then the echoes' recorded jobs in slot order.
const PARTIES := [
	[&"vanguard"],
	[&"arcanist"],
	[&"mender"],
	[&"vanguard", &"mender"],
	[&"mender", &"vanguard"],
	[&"vanguard", &"mender", &"arcanist"],
	[&"mender", &"vanguard", &"arcanist"],
]
const HERO_NUMBERS := [1, 2]
const ECHO_RECORD_LEVEL := 5
const COMBAT_ROOM_SECONDS := 90.0
## Active Trial seconds allowed after the 3 s warning, as in court_matrix.gd.
const TRIAL_SECONDS := 64.0
const PHYSICS_STEP := 1.0 / 60.0
const COLUMN_WIDTHS := [28, 4, 34, 34, 34, 30, 8]

var _evade := true


class RunBot:
	extends CourtMatrix.PlayerBot

	const REACTION_SECONDS := 0.3
	const TELEGRAPH_MARGIN := 30.0
	const SIDESTEP_SECONDS := 0.35
	const BOLT_HALF_SIZE := 9.0

	var evade := true
	var runner: RoomRunner
	var _sidestep := Vector2.ZERO
	var _sidestep_left := 0.0
	var _sidestep_sign := 1.0


	func drive(delta: float) -> void:
		player.tick_combat(delta)
		policy.job_id = player.job_id
		policy.weapon_loadout = player.weapon_loadout
		if runner.is_exit_open():
			_walk_to_exit()
		else:
			step()
			_adjust()
		_move(delta)


	func _walk_to_exit() -> void:
		player.velocity = Vector2.ZERO
		if player.can_use_ability() and player.get_ability_target(CourtMatrix.MEND_THRESHOLD) != null:
			player.use_ability()
		var door := RoomCatalog.get_exit(runner.room_id).get_center()
		player.velocity = player.position.direction_to(door) * _speed()


	func _adjust() -> void:
		var escape := _escape_direction() if evade else Vector2.ZERO
		if not escape.is_zero_approx():
			player.velocity = escape * _speed()
			return
		var target := policy.choose_target(player.get_tree().get_nodes_in_group(&"enemies"))
		if target == null:
			# Beyond the echo leash the policy sees nothing; a player would go there.
			var nearest := _nearest_enemy()
			if nearest != null:
				player.velocity = player.global_position.direction_to(nearest.global_position) * _speed()
			return
		var weapon := WeaponCatalog.get_weapon(player.selected_weapon_id)
		if (
			weapon.attack_kind == WeaponDefinition.AttackKind.PROJECTILE
			and _is_shot_blocked(target.global_position)
		):
			var to_target := player.global_position.direction_to(target.global_position)
			player.velocity = to_target.orthogonal() * _speed()


	func _move(delta: float) -> void:
		if _sidestep_left > 0.0:
			_sidestep_left -= delta
			player.velocity = _sidestep
		var wanted := player.velocity
		var before := player.position
		player.move_and_slide()
		if (
			_sidestep_left <= 0.0
			and wanted.length() > 0.0
			and player.get_slide_collision_count() > 0
			and player.position.distance_to(before) < wanted.length() * delta * 0.3
		):
			_sidestep_sign = -_sidestep_sign
			_sidestep = player.get_slide_collision(0).get_normal().orthogonal() * _sidestep_sign * _speed()
			_sidestep_left = SIDESTEP_SECONDS


	func _escape_direction() -> Vector2:
		var here := player.global_position
		for enemy_node in player.get_tree().get_nodes_in_group(&"enemies"):
			var enemy := enemy_node as EnemyActor
			if enemy == null or enemy.is_queued_for_deletion():
				continue
			var center := Vector2.ZERO
			var radius := 0.0
			if enemy is Brute:
				var brute := enemy as Brute
				if brute.state != &"windup" or Brute.WINDUP_DURATION - brute.state_time_left < REACTION_SECONDS:
					continue
				center = brute.global_position
				radius = Brute.SLAM_RADIUS
			elif enemy is Hexcaller:
				var caster := enemy as Hexcaller
				if not caster.is_casting() or Hexcaller.CAST_DURATION - caster.state_time_left < REACTION_SECONDS:
					continue
				center = caster.circle_center
				radius = Hexcaller.CIRCLE_RADIUS
			else:
				continue
			if here.distance_to(center) > radius + TELEGRAPH_MARGIN:
				continue
			return Vector2.LEFT if here.is_equal_approx(center) else center.direction_to(here)
		return Vector2.ZERO


	func _is_shot_blocked(target: Vector2) -> bool:
		for pillar in RoomCatalog.get_obstacles(runner.room_id):
			var rect := pillar.grow(BOLT_HALF_SIZE)
			var corners := PackedVector2Array([
				rect.position,
				Vector2(rect.end.x, rect.position.y),
				rect.end,
				Vector2(rect.position.x, rect.end.y),
			])
			for side in 4:
				if Geometry2D.segment_intersects_segment(
					player.global_position, target, corners[side], corners[(side + 1) % 4]
				) != null:
					return true
		return false


	func _nearest_enemy() -> Node2D:
		var best: Node2D
		var best_distance := INF
		for enemy_node in player.get_tree().get_nodes_in_group(&"enemies"):
			var enemy := enemy_node as Node2D
			if enemy == null or enemy.is_queued_for_deletion():
				continue
			var distance := player.global_position.distance_to(enemy.global_position)
			if distance < best_distance:
				best = enemy
				best_distance = distance
		return best


	func _speed() -> float:
		return float(player.get("move_speed"))


func _init() -> void:
	call_deferred(&"_run_matrix")


func _run_matrix() -> void:
	_evade = not OS.get_cmdline_user_args().has("--no-evade")
	print("Run matrix (deterministic player bot, %s)" % (
		"walks out of slams and circles" if _evade else "never avoids a telegraph"
	))
	print("Combat cells: room, clear time, hero HP at entry>at clear, echo HP at clear.")
	print(_format_row(["party (hero+echoes)", "no.", "room 1", "room 2", "room 3", "Trial", "fight"]))
	var failures: Array[String] = []
	for party: Array in PARTIES:
		for hero_number: int in HERO_NUMBERS:
			var row: Dictionary = await _play(party, hero_number)
			print(_format_row(row["cells"]))
			var label := "%s #%d" % ["+".join(PackedStringArray(party)), hero_number]
			if party.size() == 1 and not row["reached_trial"]:
				failures.append("solo row did not reach the Trial Hall: %s" % label)
			if row["timed_out"]:
				failures.append("combat room timed out: %s" % label)
	if failures.is_empty():
		print("Every solo row reached the Trial Hall and no combat room timed out.")
		quit(0)
		return
	for failure in failures:
		print("FAIL: %s" % failure)
	quit(1)


func _play(party: Array, hero_number: int) -> Dictionary:
	var hero_job: StringName = party[0]
	var main := MainScene.instantiate()
	main.party_slots = maxi(party.size() - 1, 1)
	root.add_child(main)
	current_scene = main
	for slot in range(1, party.size()):
		main.roster.party.append(HeroRecord.capture(
			"matrix-%d" % slot,
			"Echo %d" % slot,
			main._build_scenario_progression(party[slot], ECHO_RECORD_LEVEL)
		))
	# A fresh Novice leaves no candidate, so this starts the next run directly.
	if hero_number == 1:
		main._begin_run()
	else:
		main.run_number = hero_number - 1
		main._start_next_run()

	var runner: RoomRunner = main.room_runner
	var director: EncounterDirector = main.encounter_director
	var player := main.get_node("Player") as HeroActor
	player.set_physics_process(false)
	var bot := RunBot.new(player, main)
	bot.runner = runner
	bot.evade = _evade

	var cells: Array = ["+".join(PackedStringArray(party)), "%d" % hero_number, "-", "-", "-", "-", "-"]
	var result := {"cells": cells, "reached_trial": false, "timed_out": false}
	var fight_seconds := 0.0
	var room_index := 0
	var room_frames := 0
	var entry_health := player.health
	var health := player.health
	var echo_health := _echo_health(main)
	while true:
		await physics_frame
		_resolve_choices(main, hero_job)
		if main.run_number != hero_number or main._defeat_transition_pending:
			var outcome := "FAILED" if runner.index == 3 or room_index == 3 else "died"
			_record(cells, room_index, outcome, room_frames, entry_health, 0.0, echo_health)
			fight_seconds += room_frames * PHYSICS_STEP
			break
		if runner.index != room_index:
			room_index = runner.index
			room_frames = 0
			entry_health = player.health
			if room_index == 3:
				result["reached_trial"] = true
		health = player.health
		echo_health = _echo_health(main)
		var in_trial := room_index == 3
		if runner.state == RoomRunner.STATE_FIGHTING:
			room_frames += 1
		var limit := TRIAL_SECONDS if in_trial else COMBAT_ROOM_SECONDS
		if room_frames * PHYSICS_STEP > limit:
			_record(cells, room_index, "TIMEOUT", room_frames, entry_health, health, echo_health)
			result["timed_out"] = not in_trial
			fight_seconds += room_frames * PHYSICS_STEP
			break
		if in_trial and director.state == EncounterDirector.STATE_CLEARED:
			_record(cells, room_index, "CLEARED", room_frames, entry_health, health, echo_health)
			fight_seconds += room_frames * PHYSICS_STEP
			break
		if not paused:
			if runner.state == RoomRunner.STATE_CLEARED and _cell_is_empty(cells, room_index):
				_record(cells, room_index, "", room_frames, entry_health, health, echo_health)
				fight_seconds += room_frames * PHYSICS_STEP
			bot.drive(PHYSICS_STEP)

	cells[6] = "%.0fs" % fight_seconds
	main.free()
	current_scene = null
	paused = false
	# Let deferred transitions and queued frees from this row settle.
	await process_frame
	return result


func _cell_is_empty(cells: Array, room_index: int) -> bool:
	return String(cells[2 + room_index]) == "-"


func _record(
	cells: Array,
	room_index: int,
	outcome: String,
	frames: int,
	entry_health: float,
	health: float,
	echo_health: String
) -> void:
	var parts: PackedStringArray = []
	if not outcome.is_empty():
		parts.append(outcome)
	if room_index == 1 or room_index == 2:
		var room_id: StringName = RoomCatalog.build_sequence(_current_seed())[room_index]
		parts.append(String(room_id).get_slice("_", 0))
	parts.append("%.1fs %d>%d" % [frames * PHYSICS_STEP, roundi(entry_health), roundi(health)])
	if not echo_health.is_empty():
		parts.append("e%s" % echo_health)
	cells[2 + room_index] = " ".join(parts)


func _current_seed() -> int:
	return (current_scene.get("room_runner") as RoomRunner).run_seed


func _echo_health(main: Node) -> String:
	var values: Array[String] = []
	for echo_value: Variant in main.get("echoes"):
		var echo := echo_value as HeroActor if is_instance_valid(echo_value) else null
		values.append("0" if echo == null or echo.is_defeated else "%d" % roundi(echo.health))
	return "/".join(PackedStringArray(values))


## The job at level 3 for the hero; option 1 (Might) for everything else.
func _resolve_choices(main: Node, hero_job: StringName) -> void:
	var guard := 0
	while bool(main.get("choice_modal").visible) and guard < 32:
		var subject: Dictionary = main._pending_choice_subjects()[0]
		var is_job: bool = (
			subject["kind"] == &"hero" and int(subject["level"]) == HeroProgression.ADVANCEMENT_LEVEL
		)
		main._apply_pending_choice(HeroProgression.JOB_IDS.find(hero_job) if is_job else 0)
		guard += 1


func _format_row(cells: Array) -> String:
	var parts: Array[String] = []
	for index in cells.size():
		parts.append(String(cells[index]).rpad(COLUMN_WIDTHS[index]))
	return " ".join(parts).strip_edges(false, true)
