extends SceneTree
## Whole-run balance tool. Plays the real Main scene from the Gate Yard through all
## three zones (the Old Court, the Sunken Cloister and the Ember Foundry, each four
## rooms and a Trial), one row per party and hero number, with a deterministic bot
## driving the active hero, and prints per zone how long the rooms took, the level
## reached, the hero's health at the zone's end and how many echoes fell. Echoes
## start as Novices and replay a level-5 record, as in a real run. Hero numbers 1 and
## 2 use the game's own run seeds. A run ends when the hero dies, a room times out,
## or the bot takes the last Trial's Go home door.
##
##   godot --headless --fixed-fps 60 --path . --script res://tests/run_matrix.gd
##   godot --headless --fixed-fps 60 --path . --script res://tests/run_matrix.gd -- --detail
##   godot --headless --fixed-fps 60 --path . --script res://tests/run_matrix.gd -- --probe
##   tests/run_sharded.sh run_matrix 3
##
## `--detail` adds one line per room: its ID, objective, seconds, and hero health at
## entry and clear. `--probe` instead plays every combat room alone, as a fixture, with
## a solo Vanguard at the level a run reaches it (1, 3, 3 and 5 by slot in the Old Court, then 6 and 7), and prints the
## clear time of each: the tool for tuning how long a room takes.
## `--strategy=<follow|press|keep_back|hold>` sets every echo's strategy before the
## run (the default is follow, as in the game). `--spells` lets the hero bot also use
## its slot-1 spell (Guard, Frost Ring); Mend is always used. `--zones=N` stops after
## N zones. `--skills` buys skills by tests/skill_plans.gd for the hero as it levels and
## for the echoes' records. `--loot=none` (the default) takes nothing; `--loot=seeded`
## walks to the first offered pickup of each room and takes it.
##
## The bot is court_matrix.gd's PlayerBot plus what a run needs: it refreshes its
## loadout after the job choice, walks to the open door (preferring healing when hurt,
## else the first door), gets around pillars, and, unless `--no-evade` is passed, walks
## out of a Brute slam or Hexcaller circle 0.3 s after it appears. It never dodge-rolls
## or sidesteps darts. For objectives it stands in for a player: it tours the hiding
## places of lost clappers nearest-first when nothing is near, stays by the bell and
## fights what comes at it, and otherwise hits the nearest monster, totems included.
## Level choices take the row's job, and each class's primary attribute: Might for a
## Vanguard, Intellect for an Arcanist or Mender (`JobCatalog.get_primary_attribute`). Exits 1 if a solo row does not reach
## the first Trial Hall or a room times out. Not a substitute for playtesting.


const CourtMatrix := preload("res://tests/court_matrix.gd")
const MainScene := preload("res://src/main/main.tscn")
const Brute := preload("res://src/enemy/brute.gd")
const Hexcaller := preload("res://src/enemy/hexcaller.gd")
const SkillPlans := preload("res://tests/skill_plans.gd")
## The active hero's job first, then the echoes' recorded jobs in slot order.
const PARTIES := [
	[&"vanguard"],
	[&"arcanist"],
	[&"vanguard", &"mender"],
	[&"mender", &"vanguard", &"arcanist"],
]
const HERO_NUMBERS := [1, 2]
const ECHO_RECORD_LEVEL := 6
const COMBAT_ROOM_SECONDS := 150.0
## Active Trial seconds allowed after the 3 s warning, as in court_matrix.gd.
const TRIAL_SECONDS := 64.0
const PHYSICS_STEP := 1.0 / 60.0
## The level a hero has on reaching a room: by slot in the first zone, then by zone.
const PROBE_COURT_LEVELS := [1, 5, 5, 6]
const PROBE_LEVELS := {&"sunken_cloister": 6, &"ember_foundry": 7}
const COLUMN_WIDTHS := [26, 4, 17, 6, 8, 6, 8, 6, 20]
const LOOT_NONE := &"none"
const LOOT_SEEDED := &"seeded"
## Seconds allowed to leave a cleared room before the row is given up.
const CLEARED_ROOM_SECONDS := 30.0

var _evade := true
var _loot := LOOT_NONE
var _strategy := &""
var _skills := false
var _detail := false
var _zones := 3


class RunBot:
	extends CourtMatrix.PlayerBot

	const REACTION_SECONDS := 0.3
	const TELEGRAPH_MARGIN := 30.0
	const SIDESTEP_SECONDS := 0.35
	const BOLT_HALF_SIZE := 9.0

	var evade := true
	var take_pickups := false
	var runner: RoomRunner
	var leaving_to := &""
	var _visited: Array[Vector2] = []
	var _room_seen := &""
	var _sidestep := Vector2.ZERO
	var _sidestep_left := 0.0
	var _sidestep_sign := 1.0


	func drive(delta: float) -> void:
		player.tick_combat(delta)
		policy.job_id = player.job_id
		policy.weapon_loadout = player.weapon_loadout
		if runner.room_id != _room_seen:
			_room_seen = runner.room_id
			_visited.clear()
		if runner.is_exit_open():
			_leave_room()
		else:
			step()
			_adjust()
			_objective_moves()
		_move(delta)


	## The door the bot takes: healing when hurt, else the first one.
	func chosen_door() -> int:
		if runner.doors.size() < 2:
			return 0
		if player.health < player.max_health * 0.6:
			for door in runner.doors.size():
				if runner.doors[door]["reward"] == RunPlan.REWARD_HEALING:
					return door
		return 0


	## What a player does that the nearest-monster rule does not: look for lost
	## clappers when nothing is near, and stay by the bell.
	func _objective_moves() -> void:
		var near := _nearest_enemy()
		var busy := near != null and player.global_position.distance_to(near.global_position) < 380.0
		match runner.objective.kind:
			&"find":
				if busy:
					return
				var point := _next_hiding_place()
				if point != Vector2.INF:
					player.velocity = player.global_position.direction_to(point) * _speed()
			&"defend":
				var bell := runner.objective.bell
				if bell == null or not is_instance_valid(bell) or near != null and busy:
					return
				if player.global_position.distance_to(bell.global_position) > 180.0:
					player.velocity = player.global_position.direction_to(bell.global_position) * _speed()


	func _next_hiding_place() -> Vector2:
		var best := Vector2.INF
		for point: Vector2 in RoomCatalog.get_objective(runner.room_id).get("candidates", []):
			if player.global_position.distance_to(point) < 40.0 and not _visited.has(point):
				_visited.append(point)
			if _visited.has(point):
				continue
			if best == Vector2.INF or player.global_position.distance_to(point) < player.global_position.distance_to(best):
				best = point
		return best


	## In a defend room the bot fights what is nearest the bell.
	func choose_target() -> Node2D:
		var bell := runner.objective.bell if runner.objective != null else null
		if bell != null and is_instance_valid(bell):
			var best: Node2D
			for enemy_node in player.get_tree().get_nodes_in_group(&"enemies"):
				var enemy := enemy_node as Node2D
				if enemy == null or enemy.is_queued_for_deletion():
					continue
				if best == null or enemy.global_position.distance_to(bell.global_position) < best.global_position.distance_to(bell.global_position):
					best = enemy
			return best
		return super()


	func _leave_room() -> void:
		player.velocity = Vector2.ZERO
		if player.can_cast_spell(&"mend") and player.get_wounded_friend(CourtMatrix.MEND_THRESHOLD, 240.0) != null:
			player.cast_spell(&"mend")
		var pickups := player.get_tree().get_nodes_in_group(&"loot")
		if take_pickups and not pickups.is_empty():
			# Stand on the first offered pickup until it is taken.
			var pickup := pickups[0] as LootPickup
			if player.position.distance_to(pickup.position) > LootPickup.TAKE_RADIUS * 0.5:
				player.velocity = player.position.direction_to(pickup.position) * _speed()
			return
		var choice := chosen_door()
		leaving_to = runner.doors[choice]["room"]
		var door := (runner.doors[choice]["rect"] as Rect2).get_center()
		player.velocity = player.position.direction_to(door) * _speed()


	func _adjust() -> void:
		var escape := _escape_direction() if evade else Vector2.ZERO
		if not escape.is_zero_approx():
			player.velocity = escape * _speed()
			return
		var target := choose_target()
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
	var args := OS.get_cmdline_user_args()
	_evade = not args.has("--no-evade")
	_detail = args.has("--detail")
	_skills = args.has("--skills")
	for arg in args:
		if arg.begins_with("--loot="):
			_loot = StringName(arg.trim_prefix("--loot="))
		elif arg.begins_with("--strategy="):
			_strategy = StringName(arg.trim_prefix("--strategy="))
		elif arg.begins_with("--zones="):
			_zones = clampi(int(arg.trim_prefix("--zones=")), 1, RunPlan.zone_count())
	if _strategy != &"" and not (_strategy == EchoActor.STRATEGY_HOLD or EchoActor.STRATEGY_CYCLE.has(_strategy)):
		printerr("--strategy requires follow, press, keep_back, or hold")
		quit(2)
		return
	if _loot != LOOT_NONE and _loot != LOOT_SEEDED and ItemCatalog.get_item(_loot) == null:
		printerr("--loot requires none, seeded, or an item ID")
		quit(2)
		return
	print("Run matrix (deterministic player bot, %s%s%s)" % [
		"walks out of slams and circles" if _evade else "never avoids a telegraph",
		"" if _loot == LOOT_NONE else ", loot %s" % _loot,
		"" if _strategy == &"" else ", echo strategy %s" % _strategy,
	])
	if args.has("--probe"):
		await _probe_all()
		return
	print("One line per zone: rooms cleared, fight time, hero level and health at the zone's end, echo deaths.")
	print(_format_row(["party (hero+echoes)", "no.", "zone", "rooms", "fight", "level", "hero HP", "echoes", "result"]))
	var failures: Array[String] = []
	var row_index := -1
	for party: Array in PARTIES:
		for hero_number: int in HERO_NUMBERS:
			row_index += 1
			if not CourtMatrix.shard_plays(row_index):
				continue
			var row: Dictionary = await _play(party, hero_number)
			for line: Array in row["lines"]:
				print(_format_row(line))
			for line: String in row["detail"]:
				print("    " + line)
			var label := "%s #%d" % ["+".join(PackedStringArray(party)), hero_number]
			if party.size() == 1 and not row["reached_trial"]:
				failures.append("solo row did not reach the first Trial Hall: %s" % label)
			if row["timed_out"]:
				failures.append("a room timed out: %s" % label)
	if failures.is_empty():
		print("Every solo row reached the first Trial Hall and no room timed out.")
		quit(0)
		return
	for failure in failures:
		print("FAIL: %s" % failure)
	quit(1)


## With `--skills` an echo's record arrives with its points spent, and the hero and echoes
## keep spending as they level, by `tests/skill_plans.gd`.
func _skilled(build: HeroProgression) -> HeroProgression:
	if _skills:
		SkillPlans.spend(build)
	return build


## One run, whole. Returns the per-zone lines for the table.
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
			_skilled(main._build_scenario_progression(party[slot], ECHO_RECORD_LEVEL))
		))
	# A fresh Novice leaves no candidate, so this starts the next run directly.
	if hero_number == 1:
		main._begin_run()
	else:
		main.run_number = hero_number - 1
		main._start_next_run()

	if _strategy != &"":
		for echo_value: Variant in main.get("echoes"):
			if is_instance_valid(echo_value):
				(echo_value as EchoActor).set_strategy(_strategy)
	var runner: RoomRunner = main.room_runner
	var director: EncounterDirector = main.encounter_director
	var player := main.get_node("Player") as HeroActor
	player.set_physics_process(false)
	var bot := RunBot.new(player, main)
	bot.runner = runner
	bot.evade = _evade
	bot.use_spells = OS.get_cmdline_user_args().has("--spells")
	bot.take_pickups = _loot == LOOT_SEEDED
	var granted := false
	var cleared_frames := 0
	var echoes_at_start := _living_echoes(main)

	var zones: Array[Dictionary] = []
	for zone_index in _zones:
		zones.append({"rooms": 0, "frames": 0, "level": 0, "hp": "-", "echoes_lost": 0, "result": ""})
	var detail: Array[String] = []
	var result := {"lines": [], "detail": detail, "reached_trial": false, "timed_out": false}
	var room_index := 0
	var room_frames := 0
	var entry_health := player.health
	var health := player.health
	var echoes_before_zone := echoes_at_start
	var last_room := runner.room_id
	var finished := ""
	while finished.is_empty():
		await physics_frame
		_resolve_choices(main, hero_job)
		if _skills:
			SkillPlans.spend_party(main)
		var zone_index := mini(RunPlan.zone_index_at(room_index), _zones - 1)
		var zone: Dictionary = zones[zone_index]
		if main.run_number != hero_number or main._defeat_transition_pending:
			var went_home := room_index >= RunPlan.total() - 1 and bot.leaving_to == RunPlan.HOME_ID
			finished = "HOME" if went_home else "died"
			zone["result"] = finished if went_home else "died in %s" % last_room
			zone["frames"] += room_frames
			zone["hp"] = "%d%%" % roundi(100.0 * health / player.max_health) if went_home else "dead"
			zone["level"] = main.progression.level
			zone["echoes_lost"] += echoes_before_zone - _living_echoes(main)
			if _detail:
				detail.append("%s %s %.1fs %d>%s" % [last_room, "home" if went_home else "died", room_frames * PHYSICS_STEP, roundi(entry_health), "-"])
			break
		if runner.index != room_index:
			var old_zone := mini(RunPlan.zone_index_at(room_index), _zones - 1)
			room_index = runner.index
			room_frames = 0
			entry_health = player.health
			cleared_frames = 0
			last_room = runner.room_id
			if room_index == ZoneCatalog.SLOT_COUNT:
				result["reached_trial"] = true
			var new_zone := RunPlan.zone_index_at(room_index)
			if new_zone != old_zone or room_index >= RunPlan.total():
				# The zone before this room is done.
				var done: Dictionary = zones[old_zone]
				done["level"] = main.progression.level
				done["hp"] = "%d%%" % roundi(100.0 * health / player.max_health)
				done["echoes_lost"] += echoes_before_zone - _living_echoes(main)
				done["result"] = "cleared"
				echoes_before_zone = _living_echoes(main)
				if new_zone >= _zones or room_index >= RunPlan.total():
					finished = "stop"
					break
		health = player.health
		var in_trial := RoomCatalog.get_kind(runner.room_id) == RoomCatalog.KIND_TRIAL
		if runner.state == RoomRunner.STATE_FIGHTING:
			room_frames += 1
			zone["frames"] += 1
		var limit := TRIAL_SECONDS + 10.0 if in_trial else COMBAT_ROOM_SECONDS
		if room_frames * PHYSICS_STEP > limit:
			zone["result"] = "TIMEOUT %s" % runner.room_id
			zone["level"] = main.progression.level
			zone["hp"] = "%d%%" % roundi(100.0 * health / player.max_health)
			zone["echoes_lost"] += echoes_before_zone - _living_echoes(main)
			result["timed_out"] = not in_trial
			finished = "timeout"
			break
		if not paused:
			if runner.state == RoomRunner.STATE_CLEARED:
				if room_frames > 0:
					zone["rooms"] += 1
					if _detail:
						detail.append("%-18s %-8s %6.1fs %3d>%d%%" % [
							runner.room_id, runner.objective.kind if not in_trial else "trial",
							room_frames * PHYSICS_STEP, roundi(100.0 * entry_health / player.max_health),
							roundi(100.0 * health / player.max_health),
						])
					room_frames = 0
				if not granted and _loot != LOOT_NONE and _loot != LOOT_SEEDED:
					granted = player.take_loot(_loot)
				cleared_frames += 1
				# A sidestep that ends against a second wall starts the next one, so from a
				# corner the bot can swap between the two for ever. A player would walk out,
				# so before giving the row up it tries without sidesteps.
				if cleared_frames * PHYSICS_STEP > CLEARED_ROOM_SECONDS:
					bot._sidestep_left = 0.0
				if cleared_frames * PHYSICS_STEP > CLEARED_ROOM_SECONDS * 1.5:
					zone["result"] = "STUCK in %s" % runner.room_id
					result["timed_out"] = true
					finished = "stuck"
					break
			bot.drive(PHYSICS_STEP)

	for zone_index in zones.size():
		var zone: Dictionary = zones[zone_index]
		var zone_id: StringName = ZoneCatalog.order()[zone_index]
		if zone["result"].is_empty() and zone["rooms"] == 0 and zone["frames"] == 0:
			continue
		var line: Array = [
			"+".join(PackedStringArray(party)), "%d" % hero_number,
			ZoneCatalog.get_display_name(zone_id).trim_prefix("The "),
			"%d/%d" % [zone["rooms"], ZoneCatalog.ROOMS_PER_ZONE],
			"%.0fs" % (zone["frames"] * PHYSICS_STEP), "L%d" % zone["level"], zone["hp"],
			"%d/%d" % [zone["echoes_lost"], echoes_at_start], zone["result"],
		]
		(result["lines"] as Array).append(line)
	main.free()
	current_scene = null
	paused = false
	# Let deferred transitions and queued frees from this row settle.
	await process_frame
	return result


func _living_echoes(main: Node) -> int:
	var living := 0
	for echo_value: Variant in main.get("echoes"):
		var echo := echo_value as HeroActor if is_instance_valid(echo_value) else null
		if echo != null and not echo.is_defeated:
			living += 1
	return living


# --- Probe: one room at a time ---


## Every combat room alone, a solo Vanguard at the zone's level, the same bot.
func _probe_all() -> void:
	print("Probe: a solo level-appropriate Vanguard in each room alone; seconds to clear.")
	print(_format_row(["room", "no.", "zone", "kind", "secs", "mix", "hero HP", "", "result"]))
	var row_index := -1
	for room_id in RoomCatalog.all_ids():
		if RoomCatalog.get_kind(room_id) != RoomCatalog.KIND_COMBAT:
			continue
		row_index += 1
		if not CourtMatrix.shard_plays(row_index):
			continue
		var cells: Array = await _probe_room(room_id)
		print(_format_row(cells))
	quit(0)


func _probe_room(room_id: StringName) -> Array:
	var main := MainScene.instantiate()
	main.party_slots = 1
	main.start_room_id = room_id
	root.add_child(main)
	current_scene = main
	var zone_id := RoomCatalog.get_zone(room_id)
	var jobs: Array[StringName] = []
	var level := int(PROBE_LEVELS.get(zone_id, 5))
	if zone_id == &"old_court":
		level = PROBE_COURT_LEVELS[RunPlan.slot_at(RunPlan.position_of(room_id))]
	main.apply_scenario(&"vanguard", &"", level, &"", jobs, [] as Array[int], [] as Array[int], room_id)
	var runner: RoomRunner = main.room_runner
	runner.bonus = null
	var player := main.get_node("Player") as HeroActor
	player.set_physics_process(false)
	var bot := RunBot.new(player, main)
	bot.runner = runner
	bot.evade = _evade
	var frames := 0
	var outcome := "cleared"
	while runner.state != RoomRunner.STATE_CLEARED:
		await physics_frame
		_resolve_choices(main, &"vanguard")
		if player.is_defeated or main._defeat_transition_pending:
			outcome = "died"
			break
		if frames * PHYSICS_STEP > COMBAT_ROOM_SECONDS:
			outcome = "TIMEOUT"
			break
		frames += 1
		if not paused:
			bot.drive(PHYSICS_STEP)
	var kinds := {}
	for enemy_id in RoomCatalog.enemy_ids(room_id):
		kinds[enemy_id] = true
	var cells: Array = [
		String(room_id), "", String(zone_id).get_slice("_", 1) if "_" in String(zone_id) else String(zone_id),
		String(RoomCatalog.get_objective_kind(room_id)), "%.1f" % (frames * PHYSICS_STEP),
		"%d" % kinds.size(), "%d%%" % roundi(100.0 * player.health / player.max_health), "", outcome,
	]
	main.free()
	current_scene = null
	paused = false
	await process_frame
	return cells


## The row's job for the hero, and the class's primary attribute for everything else.
## Level-ups queue without a panel, so the bot answers the queue directly.
func _resolve_choices(main: Node, hero_job: StringName) -> void:
	var guard := 0
	while not main._pending_choice_subjects().is_empty() and guard < 32:
		var subject: Dictionary = main._pending_choice_subjects()[0]
		var is_job: bool = (
			subject["kind"] == &"hero" and int(subject["level"]) == HeroProgression.ADVANCEMENT_LEVEL
		)
		var job: StringName = (
			main.echoes[int(subject["slot"])].progression.get_job_id()
			if subject["kind"] == &"echo"
			else hero_job
		)
		main._apply_pending_choice(
			HeroProgression.JOB_IDS.find(hero_job) if is_job
			else HeroProgression.ATTRIBUTE_IDS.find(JobCatalog.get_primary_attribute(job))
		)
		guard += 1


func _format_row(cells: Array) -> String:
	var parts: Array[String] = []
	for index in cells.size():
		parts.append(String(cells[index]).rpad(COLUMN_WIDTHS[index]))
	return " ".join(parts).strip_edges(false, true)
