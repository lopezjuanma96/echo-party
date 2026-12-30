extends SceneTree
## Balance tool, not a pass/fail test. Loads every `*_5_court.tscn` (Bell Court)
## and then every `*_5_gallery.tscn` (Slinger Gallery) scenario as the real
## current scene, steps physics frames, and prints one table per Trial with one
## row per scenario.
## The default deterministic bot drives only the harness player. `--idle`
## reproduces the original idle-player matrix. Neither mode replaces playtesting.
##
##   godot --headless --fixed-fps 60 --path . --script res://tests/court_matrix.gd
##   godot --headless --fixed-fps 60 --path . --script res://tests/court_matrix.gd -- --idle
##   godot --headless --fixed-fps 60 --path . --script res://tests/court_matrix.gd -- --charm=clapper_charm
##
## `--fixed-fps 60` only makes the run fast (one 1/60 s step per frame, no
## real-time wait); without it the table is identical but takes minutes.
## `--hero-ability` remains available with `--idle` for the old Mend-only mode.
## `--skills` buys skills by tests/skill_plans.gd for the hero and echoes; `--hero-level=N`
## sets the hero's level (`--echo-level=N` the echoes'), for skilled level-10 parties.
## `--spells` lets the hero bot also use its slot-1 spell (Guard, Frost Ring), by the
## same rules an echo uses; Mend is always used, with or without it.
## Level-up and echo-extension choices are answered with a fixed rule (the class's
## primary attribute; a job choice takes the first job) so XP from the fight can never
## stall a row. Pass
## `--leave-choices` to leave them unanswered, which reproduces the M2 tables.
## `--echo-level=N` replaces every echo's recorded level before scenario setup;
## echo HP is listed by party slot and losses include the earliest loss time.
## `--only=<text>` plays only the scenarios whose file name contains the text.
## `--strategy=<follow|press|keep_back|hold>` sets every echo's strategy.
## `--set=<weapon set ID>` has the hero and every echo of that set's job wear it, and
## plays only the scenarios that have that job, so every set can be compared for its
## job in both Trials (`--shard=i/n` still splits those rows). The Trial needs follow
## the worn sets, so the report shows what a set gives up.
## `--charm=<id>` and `--item=<id>` give the hero run loot in every scenario and
## add a column with how often the charm fired or the item was used.


const HexcallerScript := preload("res://src/enemy/hexcaller.gd")
const SkillPlans := preload("res://tests/skill_plans.gd")
const SCENARIO_DIR := "res://tests/scenarios"
## One table per Trial, in print order: scenario suffix and table title.
const TRIAL_TABLES := [
	{"suffix": "_5_court.tscn", "title": "Bell Court"},
	{"suffix": "_5_gallery.tscn", "title": "Slinger Gallery"},
	{"suffix": "_8_choir.tscn", "title": "Drowned Choir"},
	{"suffix": "_11_foundry.tscn", "title": "Foundry Heart"},
]
## Active-fight seconds allowed after the 3 s warning before a row is "timeout".
const MAX_ACTIVE_SECONDS := 60.0
const SETUP_FRAME_LIMIT := 60
const PHYSICS_STEP := 1.0 / 60.0
const MEND_THRESHOLD := 0.6
const COLUMN_WIDTHS := [36, 9, 9, 14, 8, 9, 14, 10, 8, 5, 6]

var _idle := false
var _hero_uses_ability := false
var _use_spells := false
var _leave_choices := false
var _echo_level_override := 0
var _hero_level_override := 0
var _skills := false
var _strategy := &""
var _charm_id := &""
var _item_id := &""
var _only := ""
var _set_id := &""


class PlayerBot:
	extends RefCounted

	## How far into a cast the bot throws Hush Powder.
	const HUSH_REACTION_SECONDS := 0.3
	## Anyone at or below this share of health makes the bot drink a Rally Flask.
	const FLASK_HEALTH_FRACTION := 0.4

	var player: HeroActor
	var policy: EchoActor
	## Also cast the slot-1 spell (Mend is always cast, as before).
	var use_spells := false


	func _init(hero: HeroActor, parent: Node) -> void:
		player = hero
		policy = EchoActor.new()
		policy.set_physics_process(false)
		parent.add_child(policy)
		policy.active_hero = player
		policy.job_id = player.job_id
		policy.weapon_loadout = player.weapon_loadout
		policy.equipment = player.equipment
		policy.weapon_state = player.weapon_state
		policy.attack_cooldowns = player.attack_cooldowns


	func step() -> void:
		player.velocity = Vector2.ZERO
		_use_held_item()
		if player.can_cast_spell(&"mend") and player.get_wounded_friend(MEND_THRESHOLD, 240.0) != null:
			player.cast_spell(&"mend")
			return
		if use_spells:
			_cast_slot_one_spell()

		policy.global_position = player.global_position
		_use_set_support()
		var target := choose_target()
		if target == null:
			return
		var to_target := target.global_position - player.global_position
		var distance := to_target.length()
		if distance <= 0.0:
			return
		player.set_aim_direction(to_target)
		var weapon_id := policy.choose_weapon_for_target(target, distance)
		policy.attack_cooldowns = player.attack_cooldowns
		var guard := EchoFoes.guard_step(policy, target, distance)
		if guard.has("weapon"):
			weapon_id = guard["weapon"]
		elif guard.has("direction"):
			# A guarded Shieldbearer: walk round to its flank and hold the swing.
			player.velocity = Vector2(guard["direction"]) * float(player.get("move_speed"))
			return
		player.select_weapon(weapon_id)
		var weapon := player.get_weapon_definition(weapon_id)
		if weapon == null:
			return

		var move_speed := float(player.get("move_speed")) * player.get_move_speed_scale()
		var posture := JobCatalog.get_posture(player.job_id)
		if posture == &"support" and distance < policy.support_retreat_distance:
			player.velocity = -to_target.normalized() * move_speed
		elif posture == &"ranged" and distance < policy.ranged_retreat_distance:
			player.velocity = -to_target.normalized() * move_speed
		elif distance > weapon.attack_range * 0.9:
			player.velocity = to_target.normalized() * move_speed
		if distance <= weapon.attack_range:
			player.attack_selected_weapon()


	## The echo's rules for the weapons beyond a plain hit: shield, ward, toll, smoke.
	func _use_set_support() -> void:
		var choice := EchoWeapons.support(player, false)
		if choice.is_empty():
			return
		if choice.get("hold", false):
			player.hold_shield(player.get_weapon_definition(choice["weapon"]))
		else:
			player.attack_aim_point = choice["point"]
			player.attack_with(choice["weapon"])


	## Borrows the echo's spell rules for the hero: the same job, level, cooldowns and
	## weapons, with the hero standing as "the hero". Only the slot-1 spell is used.
	func _cast_slot_one_spell() -> void:
		var spell_id := player.get_spell_slots()[0]
		if spell_id == &"" or spell_id == &"mend" or not player.can_cast_spell(spell_id):
			return
		policy.job_id = player.job_id
		policy.global_position = player.global_position
		policy.aim_direction = player.aim_direction
		policy.attack_cooldowns = player.attack_cooldowns
		policy.spell_cooldowns = player.spell_cooldowns
		var level := player.get_spell_level()
		if policy.progression.level < level:
			policy.progression.grant_experience(HeroProgression.xp_to_reach(level) - policy.progression.experience)
		var choice := EchoSpells.choose(policy, false)
		if choice.get("spell") == spell_id:
			player.cast_spell(spell_id, choice["aim"])


	## The echo's target, except that a ready Clapper Charm goes for a caster.
	func choose_target() -> Node2D:
		var enemies := player.get_tree().get_nodes_in_group(&"enemies")
		var target := policy.choose_target(enemies)
		if (
			player.run_loadout.charm_id != &"clapper_charm"
			or player.charm_cooldown_left > 0.0
			# The echo policy already prefers casters with an interrupting weapon.
			or policy.get_interrupt_weapon_id() != &""
		):
			return target
		var casters: Array[Node] = []
		for enemy_node in enemies:
			var enemy := enemy_node as EnemyActor
			if (
				enemy != null
				and player.can_charm_hit(enemy)
				and enemy.is_casting()
				and player.global_position.distance_to(enemy.global_position) <= policy.interrupt_target_range
			):
				casters.append(enemy)
		if casters.is_empty():
			return target
		var caster := policy.choose_target(casters)
		return caster if caster != null else target


	func _use_held_item() -> void:
		var item := player.get_held_item()
		if item == null:
			return
		match item.id:
			&"hush_powder":
				for enemy_node in player.get_tree().get_nodes_in_group(&"enemies"):
					var caster := enemy_node as HexcallerScript
					if (
						caster != null
						and player.can_charm_hit(caster)
						and caster.is_casting()
						and HexcallerScript.CAST_DURATION - caster.state_time_left >= HUSH_REACTION_SECONDS
						and player.global_position.distance_to(caster.global_position) <= item.radius
					):
						player.use_item()
						return
			&"rally_flask":
				for actor_node in player.get_tree().get_nodes_in_group(&"friendly_actors"):
					var actor := actor_node as HeroActor
					if (
						actor != null
						and not actor.is_defeated
						and not actor.is_queued_for_deletion()
						and actor.health <= actor.max_health * FLASK_HEALTH_FRACTION
						and player.global_position.distance_to(actor.global_position) <= item.radius
					):
						player.use_item()
						return


func _init() -> void:
	call_deferred(&"_run_matrix")


## `--shard=i/n` plays every nth row, starting at row i, so rows that do not depend
## on each other can run in separate processes (see run_sharded.sh).
static func shard_plays(row: int) -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shard="):
			var parts := arg.trim_prefix("--shard=").split("/")
			return parts.size() == 2 and row % maxi(int(parts[1]), 1) == int(parts[0])
	return true


func _run_matrix() -> void:
	var args := OS.get_cmdline_user_args()
	_idle = args.has("--idle")
	_hero_uses_ability = args.has("--hero-ability")
	_leave_choices = args.has("--leave-choices")
	_use_spells = args.has("--spells")
	_skills = args.has("--skills")
	for arg in args:
		if arg.begins_with("--hero-level="):
			_hero_level_override = int(arg.trim_prefix("--hero-level="))
	for arg in args:
		if not arg.begins_with("--echo-level="):
			continue
		var level_text := arg.trim_prefix("--echo-level=")
		if not level_text.is_valid_int() or int(level_text) < 1:
			printerr("--echo-level requires a positive integer")
			quit(2)
			return
		_echo_level_override = int(level_text)
	for arg in args:
		if arg.begins_with("--strategy="):
			_strategy = StringName(arg.trim_prefix("--strategy="))
			if not (_strategy == EchoActor.STRATEGY_HOLD or EchoActor.STRATEGY_CYCLE.has(_strategy)):
				printerr("--strategy requires follow, press, keep_back, or hold")
				quit(2)
				return
	for arg in args:
		if arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=")
	for arg in args:
		if arg.begins_with("--charm="):
			_charm_id = StringName(arg.trim_prefix("--charm="))
			if not _is_item_of_kind(_charm_id, ItemDefinition.Kind.CHARM):
				printerr("--charm requires a charm ID")
				quit(2)
				return
		elif arg.begins_with("--item="):
			_item_id = StringName(arg.trim_prefix("--item="))
			if not _is_item_of_kind(_item_id, ItemDefinition.Kind.CONSUMABLE):
				printerr("--item requires a consumable ID")
				quit(2)
				return
	for arg in args:
		if arg.begins_with("--set="):
			_set_id = StringName(arg.trim_prefix("--set="))
			if not EquipmentCatalog.WEAPON_SETS.has(_set_id):
				printerr("--set requires a weapon set ID: %s" % ", ".join(EquipmentCatalog.WEAPON_SETS.keys()))
				quit(2)
				return
	var mode := (
		"idle player" + (" pressing its ability key" if _hero_uses_ability else "")
		if _idle else "deterministic player bot"
	)
	if _use_spells:
		mode += ", hero casts its slot-1 spell"
	if _hero_level_override > 0:
		mode += ", hero level %d" % _hero_level_override
	if _skills:
		mode += ", skills bought"
	if _echo_level_override > 0:
		mode += ", echo level %d" % _echo_level_override
	if _strategy != &"":
		mode += ", echo strategy %s" % _strategy
	if not _set_id.is_empty():
		mode += ", %s wear %s" % [JobCatalog.get_display_name(EquipmentCatalog.WEAPON_SETS[_set_id]["job"]), EquipmentCatalog.get_display_name(_set_id)]
	if not _charm_id.is_empty():
		mode += ", charm %s" % _charm_id
	if not _item_id.is_empty():
		mode += ", item %s" % _item_id
	var scenario_names: Array[String] = []
	for file_name in DirAccess.get_files_at(SCENARIO_DIR):
		scenario_names.append(file_name)
	scenario_names.sort()
	var row_index := -1
	for table_index in TRIAL_TABLES.size():
		var table: Dictionary = TRIAL_TABLES[table_index]
		var suffix: String = table["suffix"]
		if table_index > 0:
			print("")
		print("%s matrix (%s, <= %d s of fight per scenario)" % [
			table["title"],
			mode,
			int(MAX_ACTIVE_SECONDS),
		])
		var header := [
			"scenario and Trial", "bot side", "outcome", "time", "hero HP", "echo HP", "echoes lost", "casts L/B", "healing", "left",
		]
		if _has_loot():
			header.append("loot")
		print(_format_row(header))
		for file_name in scenario_names:
			if not file_name.ends_with(suffix):
				continue
			if not _only.is_empty() and not file_name.contains(_only):
				continue
			if not _set_id.is_empty() and not _scenario_has_job("%s/%s" % [SCENARIO_DIR, file_name], EquipmentCatalog.WEAPON_SETS[_set_id]["job"]):
				continue
			row_index += 1
			if not shard_plays(row_index):
				continue
			var row: Array = await _run_scenario("%s/%s" % [SCENARIO_DIR, file_name])
			row.push_front(file_name.trim_suffix(".tscn"))
			print(_format_row(row))
	quit(0)


## Whether the hero or any echo of a scenario scene has this job.
func _scenario_has_job(path: String, job_id: StringName) -> bool:
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return false
	var scenario := packed.instantiate()
	var jobs: Array = [scenario.get("player_job"), scenario.get("echo_job")]
	jobs.append_array(scenario.get("echo_jobs"))
	scenario.free()
	return jobs.has(job_id)


## Has everyone of the set's job wear it, and counts the Trial's needs again with
## what they now wear (the scenario counted them in their starter sets).
func _wear_set(main: Node, player: HeroActor, encounter: EncounterDirector) -> void:
	var job: StringName = EquipmentCatalog.WEAPON_SETS[_set_id]["job"]
	var actors: Array[HeroActor] = [player]
	for echo_value: Variant in main.get("echoes"):
		if is_instance_valid(echo_value):
			actors.append(echo_value as HeroActor)
	for actor in actors:
		if actor.job_id == job:
			var worn := actor.equipment.duplicate()
			worn.set_weapon_set(_set_id)
			actor.set_equipment(worn)
	if encounter.state != EncounterDirector.STATE_IDLE:
		encounter.party_jobs.assign(main._party_job_ids())


func _has_loot() -> bool:
	return not _charm_id.is_empty() or not _item_id.is_empty()


func _is_item_of_kind(item_id: StringName, kind: ItemDefinition.Kind) -> bool:
	var item := ItemCatalog.get_item(item_id)
	return item != null and item.kind == kind


## Returns the row cells after the scenario name.
func _run_scenario(path: String) -> Array:
	var bot_side := "idle" if _idle else "hero"
	var scene_error := ""
	if _echo_level_override > 0 or _hero_level_override > 0:
		scene_error = _change_scene_with_echo_level(path)
	elif change_scene_to_file(path) != OK:
		scene_error = "load-error"
	if not scene_error.is_empty():
		return [bot_side, "SKIPPED", scene_error, "-", "-", "-", "-", "-", "-"]
	var main: Node
	var frames := 0
	while main == null and frames < SETUP_FRAME_LIMIT:
		await physics_frame
		frames += 1
		if current_scene != null:
			main = current_scene.get_node_or_null("Main")
	if main == null:
		return [bot_side, "no-main", "-", "-", "-", "-", "-", "-", "-"]

	var player := main.get_node("Player") as HeroActor
	var encounter := main.get_node("EncounterDirector") as EncounterDirector
	if _skills:
		SkillPlans.spend_party(main)
	if _strategy != &"":
		for echo_value: Variant in main.get("echoes"):
			if is_instance_valid(echo_value):
				(echo_value as EchoActor).set_strategy(_strategy)
	if not _set_id.is_empty():
		_wear_set(main, player, encounter)
	var bot: PlayerBot
	if not _idle:
		player.set_physics_process(false)
		bot = PlayerBot.new(player, main)
		bot.use_spells = _use_spells
	var loot_events: Array[StringName] = []
	if _has_loot():
		if not _charm_id.is_empty():
			player.take_loot(_charm_id)
		if not _item_id.is_empty():
			player.take_loot(_item_id)
		player.charm_fired.connect(
			func(item_id: StringName, _target: Node2D) -> void: loot_events.append(item_id)
		)
		player.item_used.connect(func(item_id: StringName) -> void: loot_events.append(item_id))
	var hero_health := player.health
	var echo_health: Array[float] = []
	var echo_lost_at: Array[float] = []
	var initial_echoes: Array = main.get("echoes")
	for echo_value: Variant in initial_echoes:
		var echo := echo_value as HeroActor
		echo_health.append(echo.health if is_instance_valid(echo) else 0.0)
		echo_lost_at.append(-1.0)
	var alive := 0
	var state: Dictionary = main._mcp_state()
	var director: Dictionary = state["director"]
	var max_frames := int((MAX_ACTIVE_SECONDS + 4.0) / PHYSICS_STEP)
	for _frame in max_frames:
		await physics_frame
		_resolve_choice_modals(main)
		if bot != null:
			player.tick_combat(PHYSICS_STEP)
			bot.step()
			player.move_and_slide()
		elif _hero_uses_ability and player.can_cast_spell(&"mend"):
			player.cast_spell(&"mend")
		# Snapshot before reading the outcome: a failed run resets the hero,
		# echoes, and director in the same frame it reports the failure.
		var previous_hero := hero_health
		var previous_echo: Array[float] = echo_health.duplicate()
		var previous_losses: Array[float] = echo_lost_at.duplicate()
		var previous_alive := alive
		hero_health = player.health
		_snapshot_echoes(main, encounter, echo_health, echo_lost_at)
		state = main._mcp_state()
		director = state["director"]
		alive = int(director["alive_enemies"])
		var failed := int(state["run_number"]) > 1
		if failed:
			hero_health = previous_hero
			echo_health = previous_echo
			echo_lost_at = previous_losses
			alive = previous_alive
		if (
			failed
			or StringName(director["state"]) == EncounterDirector.STATE_CLEARED
		):
			break

	var failed_run := int(state["run_number"]) > 1
	var cleared := StringName(director["state"]) == EncounterDirector.STATE_CLEARED
	var outcome := "CLEARED" if cleared else ("FAILED" if failed_run else "TIMEOUT")
	var report := _read_report(main, director, failed_run)
	var row := [
		bot_side,
		outcome,
		"%.1fs" % float(report["time"]),
		"%d" % int(roundf(hero_health)),
		_format_echo_health(echo_health, bool(report["had_echo"])),
		_format_echo_losses(echo_lost_at, bool(report["had_echo"])),
		"%d/%d" % [int(report["casts_landed"]), int(report["casts_broken"])],
		"%d" % int(roundf(float(report["healing_done"]))),
		"%d" % alive,
	]
	if _has_loot():
		row.append("x%d" % loot_events.size())
	return row


func _change_scene_with_echo_level(path: String) -> String:
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return "load-error"
	var scenario := packed.instantiate()
	if scenario == null:
		return "instantiate-error"
	var jobs: Array[StringName] = []
	for job_value: Variant in scenario.get("echo_jobs"):
		jobs.append(StringName(job_value))
	if jobs.is_empty():
		var echo_job := StringName(scenario.get("echo_job"))
		if not echo_job.is_empty():
			jobs.append(echo_job)
	if jobs.is_empty():
		scenario.free()
		return "no echoes"
	if jobs.size() > int(scenario.get("party_slots")):
		scenario.free()
		return "party too small"
	if _hero_level_override > 0:
		scenario.set("level", _hero_level_override)
	var levels: Array[int] = []
	for _job in jobs:
		levels.append(_echo_level_override)
	if _echo_level_override > 0:
		scenario.set("echo_levels", levels)
	var configured := PackedScene.new()
	var pack_result := configured.pack(scenario)
	scenario.free()
	if pack_result != OK:
		return "override-error"
	if change_scene_to_packed(configured) != OK:
		return "load-error"
	return ""


func _snapshot_echoes(
	main: Node,
	encounter: EncounterDirector,
	health: Array[float],
	lost_at: Array[float]
) -> void:
	var echoes: Array = main.get("echoes")
	for index in health.size():
		var echo: HeroActor
		if index < echoes.size():
			echo = echoes[index] as HeroActor
		health[index] = (
			echo.health
			if is_instance_valid(echo) and not echo.is_defeated and not echo.is_queued_for_deletion()
			else 0.0
		)
	for index in mini(encounter.echo_survival.size(), lost_at.size()):
		if not encounter.echo_survival[index] and lost_at[index] < 0.0:
			lost_at[index] = encounter.elapsed


func _format_echo_health(health: Array[float], had_echo: bool) -> String:
	if not had_echo:
		return "-"
	var values: Array[String] = []
	for value in health:
		values.append("%d" % int(roundf(value)))
	return "/".join(values)


func _format_echo_losses(lost_at: Array[float], had_echo: bool) -> String:
	if not had_echo:
		return "-"
	var count := 0
	var earliest := -1.0
	for value in lost_at:
		if value < 0.0:
			continue
		count += 1
		if earliest < 0.0 or value < earliest:
			earliest = value
	if count == 0:
		return "0"
	return "%d @ %.1fs" % [count, earliest]


## Fixed rule for deterministic rows: the class's primary attribute for every pending
## attribute, the first job for a job choice (level-ups queue without a panel, so this
## answers the queue itself).
func _resolve_choice_modals(main: Node) -> void:
	if _leave_choices:
		return
	var guard := 0
	while not main._pending_choice_subjects().is_empty() and guard < 32:
		var subject: Dictionary = main._pending_choice_subjects()[0]
		var is_echo: bool = subject["kind"] == &"echo"
		var job: StringName = (
			main.echoes[int(subject["slot"])].progression.get_job_id() if is_echo else main.progression.get_job_id()
		)
		var option := 0
		if is_echo or int(subject["level"]) != HeroProgression.ADVANCEMENT_LEVEL:
			option = HeroProgression.ATTRIBUTE_IDS.find(JobCatalog.get_primary_attribute(job))
		main._apply_pending_choice(option)
		guard += 1


## A failed run resets the live director counters, so read its saved report.
func _read_report(main: Node, director: Dictionary, failed: bool) -> Dictionary:
	if failed:
		var last_report: Dictionary = main.get_node("EncounterDirector").last_report
		if not last_report.is_empty():
			return last_report
	return {
		"time": director["elapsed"],
		"casts_landed": director["casts_landed"],
		"casts_broken": director["casts_broken"],
		"healing_done": director["healing_done"],
		"had_echo": director["had_echo"],
	}


func _format_row(cells: Array) -> String:
	var parts: Array[String] = []
	for index in cells.size():
		parts.append(String(cells[index]).rpad(COLUMN_WIDTHS[index]))
	return " ".join(parts).strip_edges(false, true)
