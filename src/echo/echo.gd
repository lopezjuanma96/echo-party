class_name EchoActor
extends HeroActor


signal progression_changed
## Emitted when XP carries the echo past its recorded history and it needs the
## player to author its next attribute.
signal extension_pending(echo: EchoActor)

const ArenaScript := preload("res://src/main/arena.gd")
const DISPLAY_INTENT_DWELL := 0.25
## A holding ranged or support echo steps off an enemy this close.
const HOLD_CONTACT_DISTANCE := 64.0
## A ranged or support echo whose longest weapon is shorter than this does not kite.
const MELEE_SET_RANGE := 200.0
## A holding echo returns to its post only when no enemy stands this close to it.
const HOLD_POST_CLEAR_DISTANCE := 110.0
## Strategies, one stable ID each. `hold` is the Q stance; the others cycle on E.
const STRATEGY_FOLLOW := &"follow"
const STRATEGY_PRESS := &"press"
const STRATEGY_KEEP_BACK := &"keep_back"
const STRATEGY_HOLD := &"hold"
const STRATEGY_CYCLE: Array[StringName] = [&"follow", &"press", &"keep_back"]
## `press` backs off only from enemies this fraction of the normal distance.
const PRESS_SPACING_SCALE := 0.5
const PRESS_SUPPORT_LEASH_SCALE := 1.6
## `keep_back`: stands this far behind the hero, fights at this share of weapon
## range, shoots only with no enemy this close, and flees below the health share.
const KEEP_BACK_BEHIND := 80.0
const KEEP_BACK_RANGE_FRACTION := 0.65
const KEEP_BACK_HERO_DISTANCE := 180.0
const KEEP_BACK_SAFE_DISTANCE := 90.0
const KEEP_BACK_ENGAGE_RADIUS := 280.0
const KEEP_BACK_FLEE_HEALTH := 0.35
const KEEP_BACK_RESUME_HEALTH := 0.5
const KEEP_BACK_DART_COOLDOWN := 0.4
const KEEP_BACK_THREAT_RADIUS := 700.0
const FOLLOW_ANCHOR_OFFSETS: Array[Vector2] = [Vector2(92.0, 0.0), Vector2(-92.0, 0.0)]
const LABEL_OFFSET_TOP := -75.0
const LABEL_OFFSET_BOTTOM := -27.0
const LABEL_SLOT_RISE := 30.0
const INTENT_LABELS := {
	&"attack": "Attack",
	&"approach": "Approach",
	&"retreat": "Retreat",
	&"hold": "Hold",
	&"follow": "Follow",
	&"regroup": "Regroup",
	&"heal": "Heal",
	&"cast": "Cast",
	&"interrupt": "Interrupt",
	&"evade": "Evade",
	&"block": "Block",
	&"idle": "Idle",
}

@export var move_speed := 220.0
@export var target_leash := 620.0
@export var follow_distance := 105.0
@export var ranged_retreat_distance := 180.0
@export var mend_threshold := 0.6
@export var support_retreat_distance := 140.0
@export var support_hero_distance := 70.0
@export var support_leash := 260.0
@export var interrupt_target_range := 450.0

var active_hero: Node2D
var hero_record: HeroRecord
var slot_index := 0
var progression := HeroProgression.new()
var current_target: Node2D
var intent_target: Node2D
var current_intent := &"idle"
var focused_target: Node2D
var is_regrouping := false
var is_holding_position := false
## The strategy the echo returns to when hold ends; one of STRATEGY_CYCLE.
var chosen_strategy := STRATEGY_FOLLOW
## Where `Q` was pressed. A holding echo steps off threats but returns here.
var hold_point := Vector2.ZERO
## Movement choices for threats, darts and crowding; see EchoTactics.
var tactics := EchoTactics.new()
## Label for the active hero in intent summaries; Main sets it to "Hero N".
var active_hero_label := "Hero"
var _recorded_choices: Array[Dictionary] = []
var _recorded_skills: Array[StringName] = []
var _recorded_skills_of: HeroRecord
var _replay_level_limit := 1
var _hold_is_cooldown := false
var _heal_fraction_before := 0.0
var _display_intent := &"idle"
var _display_target: Node2D
var _display_heal_fraction := 0.0
var _has_pending_heal := false
var _pending_heal_target: Node2D
var _pending_heal_fraction := 0.0
var _display_age := DISPLAY_INTENT_DWELL
var _hold_displaced := false
var _cast_spell_id := &""
var _cast_focus: Node2D
var _pending_cast_spell := &""
var _pending_cast_focus: Node2D
var _display_spell := &""
var _keep_back_fleeing := false
var _tick_plan: Dictionary = {}
var _tick_context: Dictionary = {}


func _ready() -> void:
	super()
	if sprite != null:
		sprite.modulate.a = 0.9


func _art_id() -> String:
	return "echo_" + String(job_id)


func configure(record: HeroRecord, new_active_hero: Node2D) -> bool:
	if record == null or new_active_hero == null:
		return false
	var recorded_progression := record.replay_progression()
	if recorded_progression == null:
		return false
	hero_record = record
	equipment = record.get_equipment()
	active_hero = new_active_hero
	_recorded_choices = recorded_progression.get_choices()
	_replay_level_limit = mini(recorded_progression.level, _recorded_choices.size() + 1)
	progression = HeroProgression.new()
	job_id = HeroProgression.JOB_NOVICE
	if not apply_progression(progression, true):
		return false
	reset_actor(position, true)
	_update_label()
	return true


## Grants XP without a cap. Levels covered by the record replay its choices; levels
## past the record become pending extension levels the player must author.
func grant_shared_experience(amount: int) -> int:
	if amount <= 0:
		return 0
	var levels_gained := progression.grant_experience(amount)
	var job_replayed := false
	for choice_level in progression.get_pending_choice_levels():
		var choice_index := choice_level - 2
		if choice_index >= _recorded_choices.size():
			break
		var choice := _recorded_choices[choice_index]
		var applied := false
		if choice.has("job_id"):
			applied = progression.apply_job_choice(choice_level, StringName(choice["job_id"]))
			job_replayed = job_replayed or applied
		elif choice.has("attribute_id"):
			applied = progression.apply_attribute_choice(
				choice_level,
				StringName(choice["attribute_id"])
			)
		if not applied:
			push_error("Failed to replay recorded choice at level %d" % choice_level)
			break
	replay_recorded_skills()
	if levels_gained > 0:
		job_id = progression.get_job_id()
		_apply_progression_without_loadout_reset(job_replayed)
		_update_label()
		progression_changed.emit()
		if not get_pending_extension_levels().is_empty():
			extension_pending.emit(self)
	return levels_gained


## The skills the record bought, in order, which this echo learns as its levels allow.
func get_recorded_skills() -> Array[StringName]:
	if hero_record != _recorded_skills_of:
		_recorded_skills_of = hero_record
		var recorded := hero_record.replay_progression() if hero_record != null else null
		_recorded_skills = recorded.get_skills() if recorded != null else []
	return _recorded_skills


## Learns the recorded skills this level opens, in their order. Returns how many.
func replay_recorded_skills() -> int:
	var learned := progression.replay_skills(get_recorded_skills())
	if learned > 0:
		progression_changed.emit()
	return learned


## The build the player spends this echo's skill points on: its record. Every level
## the echo chooses goes into the record at once, so the record always holds at least
## as many points as the echo has earned, and an echo below its recorded level has more
## of them in it than it has earned yet.
func get_skill_plan() -> HeroProgression:
	var recorded := hero_record.replay_progression() if hero_record != null else null
	return recorded if recorded != null else progression


## Takes back live skill ranks, newest first, until `count` are left. Returns whether
## any went; a spell that is no longer known forgets its cooldown.
func undo_skills_to(count: int) -> bool:
	var went := false
	while progression.get_skills().size() > count:
		progression.undo_last_skill()
		went = true
	if went:
		forget_unknown_spells()
		progression_changed.emit()
	return went


## Levels past the recorded history that still need an attribute choice, in order.
## A level-3 gap (a record with no job) is not extendable: records that become
## echoes always chose a job, so it is reported as nothing pending.
func get_pending_extension_levels() -> Array[int]:
	var pending: Array[int] = []
	for choice_level in progression.get_pending_choice_levels():
		if choice_level - 2 < _recorded_choices.size():
			continue
		if choice_level == HeroProgression.ADVANCEMENT_LEVEL:
			return []
		pending.append(choice_level)
	return pending


## Authors the next extension level. Only the first pending level accepts a choice,
## and only attributes: the echo already has a job.
func apply_extension_choice(choice_level: int, attribute_id: StringName) -> bool:
	if is_defeated:
		return false
	var pending := get_pending_extension_levels()
	if pending.is_empty() or pending[0] != choice_level:
		return false
	if not progression.apply_attribute_choice(choice_level, attribute_id):
		return false
	_apply_progression_without_loadout_reset(false)
	_update_label()
	progression_changed.emit()
	return true


## True while the echo holds a choice past its recorded history, which is the
## only kind that can be undone.
func has_extension_choice() -> bool:
	return progression.get_choices().size() > _recorded_choices.size()


## Takes back the newest extension choice. Recorded levels are never touched.
func undo_extension_choice() -> bool:
	if is_defeated or not has_extension_choice():
		return false
	progression.undo_last_choice()
	revert_progression_stats(progression)
	_update_label()
	progression_changed.emit()
	return true


## Refreshes stats after a level change. Only a replayed job choice rebuilds the
## loadout: doing it on every level-up would reset cooldowns and the Mend timer.
func _apply_progression_without_loadout_reset(rebuild_loadout: bool) -> void:
	if rebuild_loadout:
		apply_progression(progression)
	else:
		apply_progression_stats(progression.get_max_health(), progression.get_attack_damage())


## The record this echo would leave behind: its source record plus the levels it
## chose this run, or null when nothing was extended. Levels the echo reached but
## never chose (still pending) are not recorded, so a fallen echo keeps exactly
## what the player authored. The source record is never mutated.
func extension_record() -> HeroRecord:
	if hero_record == null:
		return null
	var trimmed := progression.chosen_only()
	return hero_record.extended_with(trimmed) if trimmed != null else null


func get_record_level() -> int:
	if hero_record == null:
		return 0
	var recorded := hero_record.replay_progression()
	return recorded.level if recorded != null else 0


func get_replay_level_limit() -> int:
	return _replay_level_limit


func command_focus(target: Node2D) -> bool:
	if not _is_valid_focus_target(target):
		return false
	focused_target = target
	is_regrouping = false
	return true


func command_regroup() -> void:
	focused_target = null
	current_target = null
	is_regrouping = true
	current_intent = &"regroup"


func toggle_hold_position() -> bool:
	is_holding_position = not is_holding_position
	is_regrouping = false
	_hold_displaced = false
	if is_holding_position:
		hold_point = global_position if is_inside_tree() else position
	current_intent = &"hold" if is_holding_position else &"idle"
	return is_holding_position


## A holding echo's post becomes where it stands now (new room, regroup).
func reset_hold_post() -> void:
	hold_point = global_position if is_inside_tree() else position
	_hold_displaced = false


func get_command_status() -> StringName:
	if is_regrouping:
		return &"regroup"
	if is_holding_position:
		return &"hold"
	if _is_valid_focus_target(focused_target):
		return &"focus"
	return chosen_strategy


## The strategy in force: hold while the Q stance is on, otherwise the chosen one.
func get_strategy() -> StringName:
	return STRATEGY_HOLD if is_holding_position else chosen_strategy


## Sets a strategy by ID. `hold` turns the stance on (the echo keeps the strategy
## it will return to); any other ID ends hold and takes effect at once.
func set_strategy(strategy_id: StringName) -> bool:
	if strategy_id == STRATEGY_HOLD:
		if not is_holding_position:
			toggle_hold_position()
		return true
	if not STRATEGY_CYCLE.has(strategy_id):
		return false
	chosen_strategy = strategy_id
	_keep_back_fleeing = false
	if is_holding_position:
		toggle_hold_position()
	return true


## The strategy after the chosen one in follow → press → keep_back → follow.
func next_strategy() -> StringName:
	var index := STRATEGY_CYCLE.find(chosen_strategy)
	return STRATEGY_CYCLE[posmod(index + 1, STRATEGY_CYCLE.size())]


func _is_valid_focus_target(target: Variant) -> bool:
	return (
		is_instance_valid(target)
		and not target.is_queued_for_deletion()
		and target.is_in_group(&"enemies")
		and is_instance_valid(active_hero)
		and target.global_position.distance_to(active_hero.global_position) <= target_leash
	)


func _update_label() -> void:
	var label := get_node_or_null("EchoLabel") as Label
	if label == null:
		return
	# Keep the full text for standalone actors and inspection. The in-run overlay
	# draws a matching numbered badge and separates it from nearby tracks.
	label.visible = not ($StatusOverlay as EchoStatusOverlay).badge_rect.has_area()
	var command := get_command_status()
	var pending_marker := "*" if not get_pending_extension_levels().is_empty() else ""
	label.text = "ECHO %d · Lv %d%s" % [slot_index + 1, progression.level, pending_marker]
	if command != &"follow":
		label.text += "\n%s" % String(command).to_upper()
		if command in [&"focus", &"regroup"] and chosen_strategy != STRATEGY_FOLLOW:
			label.text += " · %s" % String(chosen_strategy).to_upper().replace("_", " ")
	var rise := LABEL_SLOT_RISE * float(slot_index)
	label.offset_top = LABEL_OFFSET_TOP - rise
	label.offset_bottom = LABEL_OFFSET_BOTTOM - rise


func _physics_process(delta: float) -> void:
	tick_combat(delta)
	velocity = Vector2.ZERO
	intent_target = null
	_hold_is_cooldown = false
	_tick_context = {}
	if not _try_mend():
		if is_regrouping:
			current_target = null
			_regroup_with_active_hero()
		else:
			if focused_target != null and not _is_valid_focus_target(focused_target):
				focused_target = null
			current_target = choose_target(get_tree().get_nodes_in_group(&"enemies"))
			_tick_context = _tactics_context()
			var plan := tactics.evade(_tick_context, delta)
			_tick_plan = plan
			var cast := _try_cast_spells(bool(plan["active"]))
			var supported := _try_weapon_support(bool(plan["active"]))
			if current_target == null:
				if is_holding_position:
					current_intent = &"hold"
				else:
					_follow_active_hero()
			else:
				_fight_target()
			_apply_tactics(plan)
			if cast:
				# Casting costs no movement, so the walk and the swing above still happen.
				current_intent = &"cast"
				intent_target = _cast_focus
			elif supported:
				current_intent = &"block" if is_blocking() else &"cast"
				intent_target = null
	_tick_context = {}
	_tick_plan = {}
	velocity *= get_move_speed_scale()
	move_and_slide()
	_update_display_intent(delta)
	_update_label()


func _try_mend() -> bool:
	if not can_cast_spell(&"mend"):
		return false
	var target := get_wounded_friend(mend_threshold, get_spell_definition(&"mend").cast_range)
	if target == null:
		return false
	_heal_fraction_before = target.health / maxf(target.max_health, 1.0)
	if not cast_spell(&"mend", target):
		return false
	current_intent = &"heal"
	intent_target = target
	return true


## One spell from EchoSpells per tick, never while the echo is sidestepping a threat.
func _try_cast_spells(evading: bool) -> bool:
	var choice := EchoSpells.choose(self, evading)
	if choice.is_empty():
		return false
	var spell_id: StringName = choice["spell"]
	if not cast_spell(spell_id, choice["aim"]):
		return false
	_cast_spell_id = spell_id
	_cast_focus = choice["focus"] as Node2D
	return true


## One weapon rule from EchoWeapons per tick: raise or hold the shield, ward, toll
## or throw smoke. Returns whether the echo did.
func _try_weapon_support(evading: bool) -> bool:
	var choice := EchoWeapons.support(self, evading)
	if choice.is_empty():
		return false
	var weapon_id: StringName = choice["weapon"]
	if choice.get("hold", false):
		return hold_shield(get_weapon_definition(weapon_id))
	attack_aim_point = choice["point"]
	if not attack_with(weapon_id):
		return false
	_cast_spell_id = weapon_id
	return true


func get_spell_level() -> int:
	return progression.level


func get_build() -> HeroProgression:
	return progression


func _spell_active_hero() -> HeroActor:
	return active_hero as HeroActor


func _regroup_with_active_hero() -> void:
	current_intent = &"regroup"
	if not is_instance_valid(active_hero):
		is_regrouping = false
		return
	var to_anchor := _follow_anchor() - global_position
	if to_anchor.length() <= follow_distance * 0.8:
		is_regrouping = false
		current_intent = &"idle"
		if is_holding_position:
			hold_point = global_position
			_hold_displaced = false
		return
	velocity = to_anchor.normalized() * move_speed


func choose_target(candidates: Array[Node]) -> Node2D:
	if _is_valid_focus_target(focused_target):
		return focused_target
	focused_target = null
	if not is_instance_valid(active_hero):
		return null
	var pool: Array[Node2D] = []
	for candidate_node in candidates:
		var candidate := candidate_node as Node2D
		if candidate == null or candidate.is_queued_for_deletion():
			continue
		if is_holding_position:
			# A guard answers what reaches its post, wherever the hero has gone.
			if global_position.distance_to(candidate.global_position) > _longest_weapon_range():
				continue
		elif candidate.global_position.distance_to(active_hero.global_position) > target_leash:
			continue
		pool.append(candidate)
	if _guards_hero():
		# A Vanguard on keep_back stays on the hero: it only takes enemies near them.
		var near_hero: Array[Node2D] = []
		for candidate in pool:
			if (
				candidate.global_position.distance_to(active_hero.global_position)
				<= KEEP_BACK_ENGAGE_RADIUS
			):
				near_hero.append(candidate)
		pool = near_hero
	if get_interrupt_weapon_id() != &"":
		var casters: Array[Node2D] = []
		for candidate in pool:
			if (
				_is_casting(candidate)
				and global_position.distance_to(candidate.global_position) <= interrupt_target_range
			):
				casters.append(candidate)
		if not casters.is_empty():
			pool = casters
	pool = EchoFoes.prefer(self, pool)
	if (
		get_strategy() == STRATEGY_PRESS
		and is_instance_valid(current_target)
		and pool.has(current_target)
	):
		# Press commits: it stays on its target until that target is gone.
		return current_target
	var priority := ObjectivePriority.target_for(self, pool)
	if priority != null:
		return priority
	return _nearest_candidate(pool)


## A caster or healer whose set has nothing that reaches (Bell Staff, Censer) has no
## range to keep, so it stands and fights like a frontliner instead of kiting.
func _fights_in_melee() -> bool:
	return JobCatalog.get_posture(job_id) != &"frontline" and _longest_weapon_range() < MELEE_SET_RANGE


func _longest_weapon_range() -> float:
	var longest := 0.0
	for weapon_id in weapon_loadout:
		var weapon := get_weapon_definition(weapon_id)
		if weapon != null and weapon.is_attack():
			longest = maxf(longest, weapon.attack_range)
	return longest


func _guards_hero() -> bool:
	return (
		get_strategy() == STRATEGY_KEEP_BACK
		and JobCatalog.get_posture(job_id) == &"frontline"
		and is_instance_valid(active_hero)
	)


func _nearest_candidate(pool: Array[Node2D]) -> Node2D:
	var best: Node2D
	var best_distance_squared := INF
	var best_order := 9223372036854775807
	for candidate in pool:
		var distance_squared := global_position.distance_squared_to(candidate.global_position)
		var order := _target_order(candidate)
		if (
			distance_squared < best_distance_squared
			or (is_equal_approx(distance_squared, best_distance_squared) and order < best_order)
			or (
				is_equal_approx(distance_squared, best_distance_squared)
				and order == best_order
				and (best == null or candidate.name.naturalnocasecmp_to(best.name) < 0)
			)
		):
			best = candidate
			best_distance_squared = distance_squared
			best_order = order
	return best


func get_interrupt_weapon_id() -> StringName:
	for weapon_id in weapon_loadout:
		var weapon := get_weapon_definition(weapon_id)
		if weapon != null and weapon.interrupts:
			return weapon_id
	return &""


func _is_casting(target: Node2D) -> bool:
	return (
		is_instance_valid(target)
		and target.has_method(&"is_casting")
		and bool(target.call(&"is_casting"))
	)


func choose_weapon_for_distance(distance: float) -> StringName:
	if weapon_loadout.is_empty():
		return &""
	var choice := weapon_loadout[-1]
	for weapon_id in weapon_loadout:
		var weapon := get_weapon_definition(weapon_id)
		if weapon != null and weapon.is_attack():
			choice = weapon_id
			if distance <= weapon.attack_range:
				break
	select_weapon(choice)
	return choice


func choose_weapon_for_target(target: Node2D, distance: float) -> StringName:
	var interrupt_id := get_interrupt_weapon_id()
	if interrupt_id != &"" and _is_casting(target):
		var weapon := get_weapon_definition(interrupt_id)
		if distance <= weapon.attack_range:
			select_weapon(interrupt_id)
			return interrupt_id
	var by_rule := EchoWeapons.pick_attack(self, target, distance)
	if by_rule != &"":
		select_weapon(by_rule)
		return by_rule
	return choose_weapon_for_distance(distance)


func _follow_active_hero() -> void:
	current_intent = &"idle"
	if not is_instance_valid(active_hero):
		return
	var to_anchor := _follow_anchor() - global_position
	if to_anchor.length() > follow_distance:
		current_intent = &"follow"
		velocity = to_anchor.normalized() * move_speed


func _follow_anchor() -> Vector2:
	var offset := FOLLOW_ANCHOR_OFFSETS[mini(slot_index, FOLLOW_ANCHOR_OFFSETS.size() - 1)]
	return active_hero.global_position + offset


func _fight_target() -> void:
	var to_target := current_target.global_position - global_position
	var distance := to_target.length()
	if distance <= 0.0:
		return
	set_aim_direction(to_target)
	var weapon_id := choose_weapon_for_target(current_target, distance)
	var guard_step := EchoFoes.guard_step(self, current_target, distance)
	if guard_step.has("weapon"):
		weapon_id = guard_step["weapon"]
		select_weapon(weapon_id)
	elif guard_step.has("direction") and not is_holding_position:
		current_intent = &"approach"
		velocity = Vector2(guard_step["direction"]) * move_speed
		_assign_intent_target()
		return
	var weapon := get_weapon_definition(weapon_id)
	if weapon == null:
		current_intent = &"idle"
		return
	if is_holding_position:
		current_intent = &"hold"
		if distance <= weapon.attack_range:
			current_intent = &"attack" if can_attack() else &"hold"
			_mark_interrupt_intent(weapon)
			_assign_intent_target()
			attack_selected_weapon()
		return
	var posture := JobCatalog.get_posture(job_id)
	var strategy := get_strategy()
	if strategy == STRATEGY_KEEP_BACK and _keep_back_should_flee():
		# Hurt: stop attacking and get away; heals still land (see `_try_mend`).
		var away := _flee_direction()
		current_intent = &"retreat" if away != Vector2.ZERO else &"hold"
		velocity = away * move_speed
		_assign_intent_target()
		return
	var spacing_direction := Vector2.ZERO if _fights_in_melee() else _spacing_direction(posture, distance, weapon)
	var approach_leash := support_leash
	if strategy == STRATEGY_PRESS:
		approach_leash *= PRESS_SUPPORT_LEASH_SCALE
	if spacing_direction != Vector2.ZERO:
		current_intent = &"retreat"
		velocity = spacing_direction * move_speed
	elif (
		distance > weapon.attack_range * 0.9
		and (
			posture != &"support"
			or global_position.distance_to(active_hero.global_position) <= approach_leash
		)
		and (strategy != STRATEGY_KEEP_BACK or posture == &"frontline")
	):
		current_intent = &"approach"
		velocity = to_target.normalized() * move_speed
	else:
		current_intent = &"attack" if can_attack() else &"hold"
		_hold_is_cooldown = current_intent == &"hold"
	_mark_interrupt_intent(weapon)
	_assign_intent_target()
	if distance <= weapon.attack_range and _may_fire():
		attack_selected_weapon()


## Keep_back shoots only when nothing is about to hit it and nobody is on top of it;
## every other strategy fires whenever the target is in range.
func _may_fire() -> bool:
	if get_strategy() != STRATEGY_KEEP_BACK:
		return true
	if bool(_tick_plan.get("active", false)):
		return false
	var context := _current_context()
	for threat: Dictionary in context["threats"]:
		if threat["kind"] == &"circle":
			if global_position.distance_to(threat["center"]) <= float(threat["radius"]):
				return false
		elif EchoTactics.line_hits(global_position, threat, 0.0):
			return false
	if JobCatalog.get_posture(job_id) == &"frontline":
		return true
	for enemy: Vector2 in context["enemies"]:
		if global_position.distance_to(enemy) < KEEP_BACK_SAFE_DISTANCE:
			return false
	return true


## Hurt keep_back echoes run until healed, with a gap so they do not flicker.
func _keep_back_should_flee() -> bool:
	var fraction := health / maxf(max_health, 1.0)
	if _keep_back_fleeing:
		_keep_back_fleeing = fraction < KEEP_BACK_RESUME_HEALTH
	else:
		_keep_back_fleeing = fraction < KEEP_BACK_FLEE_HEALTH
	return _keep_back_fleeing


## The spot behind the hero, away from the enemies near them.
func _keep_back_anchor(context: Dictionary) -> Vector2:
	var hero_position: Vector2 = context["hero_position"]
	var centre := Vector2.ZERO
	var count := 0
	for enemy: Vector2 in context["enemies"]:
		if enemy.distance_to(hero_position) <= KEEP_BACK_THREAT_RADIUS:
			centre += enemy
			count += 1
	if count == 0:
		return hero_position
	var away := hero_position - centre / float(count)
	if away.is_zero_approx():
		return hero_position
	return hero_position + away.normalized() * KEEP_BACK_BEHIND


## Behind the hero (the enemy side is in front) and within a short walk of the spot.
func _keep_back_positioned(context: Dictionary, anchor: Vector2) -> bool:
	var hero_position: Vector2 = context["hero_position"]
	var behind := anchor - hero_position
	if behind.is_zero_approx():
		return global_position.distance_to(hero_position) <= KEEP_BACK_HERO_DISTANCE
	var depth := (global_position - hero_position).dot(behind.normalized())
	return (
		depth >= KEEP_BACK_BEHIND * 0.25
		and global_position.distance_to(anchor) <= KEEP_BACK_HERO_DISTANCE
	)


func _flee_direction() -> Vector2:
	var context := _current_context()
	var anchor := _keep_back_anchor(context)
	var toward := anchor - global_position
	var result := tactics.spacing(context, 330.0, toward, 0.9)
	var direction: Vector2 = result["direction"]
	if direction == Vector2.ZERO and toward.length() > follow_distance * 0.5:
		direction = tactics.steer(context, toward.normalized())
	return direction


## The direction a ranged or support echo backs off in, or ZERO when it should
## not. Every nearby enemy pushes, not only the target; the push turns along walls
## and pillars, and a support echo is pulled back toward the hero and its allies.
## Press backs off later; keep_back backs off at the outer part of the weapon's
## range and otherwise returns to the spot behind the hero.
func _spacing_direction(posture: StringName, target_distance: float, weapon: WeaponDefinition) -> Vector2:
	if posture != &"ranged" and posture != &"support":
		return Vector2.ZERO
	var strategy := get_strategy()
	var context := _current_context()
	var trigger := support_retreat_distance if posture == &"support" else ranged_retreat_distance
	if strategy == STRATEGY_PRESS:
		trigger *= PRESS_SPACING_SCALE
	elif strategy == STRATEGY_KEEP_BACK:
		trigger = maxf(trigger * 1.5, weapon.attack_range * KEEP_BACK_RANGE_FRACTION)
	var nearest := target_distance
	for enemy: Vector2 in context["enemies"]:
		nearest = minf(nearest, global_position.distance_to(enemy))
	var spacing_active := tactics.should_space(nearest, trigger)
	var toward := Vector2.ZERO
	var weight := 0.0
	var hero_position: Vector2 = context["hero_position"]
	if strategy == STRATEGY_KEEP_BACK:
		var anchor := _keep_back_anchor(context)
		toward = anchor - global_position
		weight = 0.9
		if not spacing_active:
			# Stand where it is while it is behind the hero and close; otherwise
			# walk back there. It never walks up to the enemy: they come to the hero.
			if _keep_back_positioned(context, anchor) or nearest > KEEP_BACK_THREAT_RADIUS:
				return Vector2.ZERO
			return tactics.steer(context, toward.normalized())
	elif not spacing_active:
		return Vector2.ZERO
	elif posture == &"support":
		var rally := hero_position
		var allies: Array = context["allies"]
		if not allies.is_empty():
			var centre := Vector2.ZERO
			for ally: Vector2 in allies:
				centre += ally
			rally = (hero_position + centre / float(allies.size())) * 0.5
		if global_position.distance_to(rally) > support_hero_distance:
			toward = rally - global_position
		weight = 0.8
	elif strategy != STRATEGY_PRESS:
		if global_position.distance_to(hero_position) > follow_distance:
			toward = hero_position - global_position
		weight = 0.45
	var leash_distance := support_leash if posture == &"support" else target_leash * 0.8
	if strategy == STRATEGY_PRESS:
		leash_distance *= PRESS_SUPPORT_LEASH_SCALE
	context["leash_center"] = hero_position
	context["leash"] = leash_distance
	var result := tactics.spacing(context, trigger * 1.5, toward, weight)
	return result["direction"]


## Evasion and hold override the movement chosen above. Evading wins over approach
## and attack movement (the echo still fires from where it stands); otherwise a
## holding echo returns to its post, and any other walk is bent around live circles.
func _apply_tactics(plan: Dictionary) -> void:
	if bool(plan["active"]):
		velocity = Vector2(plan["direction"]) * move_speed * get_stat_multiplier(&"dodge_distance")
		current_intent = &"evade"
		intent_target = null
		_hold_displaced = _hold_displaced or is_holding_position
		return
	var context := _current_context()
	var allow_id := int(context.get("interrupt_id", 0)) if bool(plan["wait"]) else 0
	if is_holding_position:
		_apply_hold(context, allow_id)
		return
	if velocity == Vector2.ZERO:
		return
	var bent := EchoTactics.avoid_circles(
		global_position, velocity.normalized(), context["threats"], allow_id
	)
	if bool(bent["changed"]):
		velocity = Vector2(bent["direction"]) * move_speed
		current_intent = &"evade"
		intent_target = null


## Hold keeps the post: ranged and support echoes step off an enemy that is on top
## of them, and after any step the echo walks back to `hold_point`.
func _apply_hold(context: Dictionary, allow_id: int) -> void:
	var posture := JobCatalog.get_posture(job_id)
	if posture != &"frontline":
		var nearest := INF
		for enemy: Vector2 in context["enemies"]:
			nearest = minf(nearest, global_position.distance_to(enemy))
		if nearest < HOLD_CONTACT_DISTANCE:
			context["leash_center"] = hold_point
			context["leash"] = EchoTactics.GUARD_LEASH
			var result := tactics.spacing(context, HOLD_CONTACT_DISTANCE * 2.0, Vector2.ZERO, 0.0)
			var direction: Vector2 = result["direction"]
			if direction != Vector2.ZERO:
				velocity = direction * move_speed
				current_intent = &"evade"
				intent_target = null
				_hold_displaced = true
				return
	if not _hold_displaced:
		return
	# Do not walk back into the enemies that pushed the echo off its post.
	for enemy: Vector2 in context["enemies"]:
		if enemy.distance_to(hold_point) < HOLD_POST_CLEAR_DISTANCE:
			return
	var to_post := hold_point - global_position
	if to_post.length() <= EchoTactics.GUARD_ARRIVE:
		_hold_displaced = false
		return
	var bent := EchoTactics.avoid_circles(
		global_position, to_post.normalized(), context["threats"], allow_id
	)
	velocity = Vector2(bent["direction"]) * move_speed
	if velocity == Vector2.ZERO:
		current_intent = &"evade"
		intent_target = null


func _current_context() -> Dictionary:
	return _tick_context if not _tick_context.is_empty() else _tactics_context()


## Everything EchoTactics needs this tick, as plain data.
func _tactics_context() -> Dictionary:
	var here := global_position
	var enemies: Array[Vector2] = []
	var threats: Array[Dictionary] = []
	for enemy_node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := enemy_node as EnemyActor
		if enemy == null or enemy.is_queued_for_deletion() or enemy.is_defeated:
			continue
		enemies.append(enemy.global_position)
		var threat := enemy.get_threat()
		if not threat.is_empty():
			threats.append(threat)
	for shot_node in get_tree().get_nodes_in_group(EnemyShot.SHOT_GROUP):
		var shot := shot_node as EnemyShot
		if shot == null:
			continue
		var threat := shot.get_threat()
		if not threat.is_empty():
			threats.append(threat)
	threats.append_array(EchoFoes.hidden_threats(get_tree()))
	for hazard_node in get_tree().get_nodes_in_group(RoomHazards.GROUP):
		threats.append_array((hazard_node as RoomHazards).get_threats())
	var allies: Array[Vector2] = []
	for actor_node in get_tree().get_nodes_in_group(&"friendly_actors"):
		var actor := actor_node as HeroActor
		if actor == null or actor == self or actor == active_hero or actor.is_defeated:
			continue
		if actor.is_queued_for_deletion():
			continue
		allies.append(actor.global_position)
	var context := {
		"position": here,
		"speed": move_speed * get_move_speed_scale(),
		"bounds": ArenaScript.room_rect,
		"obstacles": _room_obstacles(),
		"threats": threats,
		"enemies": enemies,
		"allies": allies,
		"hero_position": active_hero.global_position if is_instance_valid(active_hero) else here,
	}
	if is_holding_position:
		context["anchor"] = hold_point
		context["anchor_leash"] = EchoTactics.GUARD_LEASH
	match get_strategy():
		STRATEGY_PRESS:
			context["dodge_lines"] = false
		STRATEGY_KEEP_BACK:
			context["dart_cooldown"] = KEEP_BACK_DART_COOLDOWN
	context["dart_cooldown"] = float(context.get("dart_cooldown", EchoTactics.DART_COOLDOWN)) * get_stat_multiplier(&"dodge_cooldown")
	var interrupt_id := get_interrupt_weapon_id()
	if interrupt_id != &"" and is_instance_valid(current_target) and _is_casting(current_target):
		context["interrupt_id"] = current_target.get_instance_id()
		context["interrupt_eta"] = _interrupt_eta(interrupt_id)
	return context


## Seconds until the interrupting weapon could land on the current target: the walk
## into range or the weapon's cooldown, whichever is longer. A holding echo does not
## walk, so it only counts when already in range.
func _interrupt_eta(weapon_id: StringName) -> float:
	var weapon := get_weapon_definition(weapon_id)
	var gap := global_position.distance_to(current_target.global_position) - weapon.attack_range * 0.9
	if gap > 0.0 and is_holding_position:
		return INF
	return maxf(maxf(gap, 0.0) / move_speed, float(attack_cooldowns.get(weapon_id, 0.0)))


func _room_obstacles() -> Array[Rect2]:
	var obstacles: Array[Rect2] = []
	var scene := get_tree().current_scene
	var arena := scene.get_node_or_null("Arena") if scene != null else null
	if arena != null:
		var rects: Variant = arena.get("pillar_rects")
		if rects is Array:
			obstacles.assign(rects)
	return obstacles


func _mark_interrupt_intent(weapon: WeaponDefinition) -> void:
	if (
		weapon.interrupts
		and current_intent in [&"approach", &"attack"]
		and _is_casting(current_target)
	):
		current_intent = &"interrupt"
		intent_target = current_target


func _assign_intent_target() -> void:
	if current_intent in [&"attack", &"approach", &"retreat", &"interrupt"]:
		intent_target = current_target


func _target_order(target: Node2D) -> int:
	var value: Variant = target.get("stable_spawn_order")
	return int(value) if value != null else 9223372036854775807


## The intent shown to the player. It follows `current_intent` but dwells at
## least DISPLAY_INTENT_DWELL seconds per value, shows a fight-time wait for
## weapon cooldown as attack (or interrupt), and keeps one-tick intents such
## as heal visible. The hold stance still shows as hold.
func get_display_intent() -> StringName:
	return _display_intent


func get_display_target() -> Node2D:
	return _display_target if is_instance_valid(_display_target) else null


func get_intent_summary() -> String:
	var label: String = INTENT_LABELS.get(_display_intent, String(_display_intent).capitalize())
	if _display_intent == &"heal":
		label = SpellCatalog.get_display_name(&"mend")
	elif _display_intent == &"cast":
		label = SpellCatalog.get_display_name(_display_spell) if SpellCatalog.get_spell(_display_spell) != null else WeaponCatalog.get_display_name(_display_spell)
	var target := get_display_target()
	if target == null:
		return label
	var detail := ""
	if _display_intent == &"heal":
		detail = "%d%%" % roundi(_display_heal_fraction * 100.0)
	else:
		detail = "%d px" % roundi(global_position.distance_to(target.global_position))
	return "%s → %s · %s" % [label, _describe_target(target), detail]


func get_cooldown_summary() -> String:
	var parts: PackedStringArray = []
	for weapon_id in weapon_loadout:
		parts.append("%s %s" % [
			WeaponCatalog.get_display_name(weapon_id),
			format_cooldown(float(attack_cooldowns.get(weapon_id, 0.0))),
		])
	# A ready spell shows only its name, which keeps four of them inside the HUD panel.
	for spell_id in get_spell_slots():
		if spell_id == &"":
			continue
		var left := get_spell_cooldown_left(spell_id)
		var spell_name := SpellCatalog.get_display_name(spell_id)
		parts.append(spell_name if left <= 0.0 else "%s %s" % [spell_name, format_cooldown(left)])
	return " · ".join(parts)


func _describe_target(target: Node2D) -> String:
	if target == self:
		return "Self"
	if target == active_hero:
		return active_hero_label
	var enemy_id: Variant = target.get("enemy_id")
	if enemy_id != null:
		return String(enemy_id).capitalize()
	return String(target.name)


func _resolve_display_intent() -> StringName:
	if current_intent == &"hold" and _hold_is_cooldown:
		var weapon := get_weapon_definition(selected_weapon_id)
		if weapon != null and weapon.interrupts and _is_casting(current_target):
			return &"interrupt"
		return &"attack"
	return current_intent


func _resolve_display_target(intent: StringName) -> Node2D:
	if is_instance_valid(intent_target):
		return intent_target
	if intent in [&"attack", &"interrupt"] and is_instance_valid(current_target):
		return current_target
	if intent in [&"follow", &"regroup"] and is_instance_valid(active_hero):
		return active_hero
	return null


func _update_display_intent(delta: float) -> void:
	_display_age += delta
	var candidate := _resolve_display_intent()
	if candidate == &"heal" and _display_intent != &"heal":
		# Heal lasts a single tick; latch it so a dwelling intent cannot swallow it.
		_pending_heal_target = intent_target
		_pending_heal_fraction = _heal_fraction_before
		_has_pending_heal = true
	if candidate == &"cast" and (_display_intent != &"cast" or _display_spell != _cast_spell_id):
		# A cast is one tick too: latch it the same way, with the spell that was cast.
		_pending_cast_spell = _cast_spell_id
		_pending_cast_focus = intent_target
	if _has_pending_heal or _pending_cast_spell != &"":
		if _display_age >= DISPLAY_INTENT_DWELL:
			_display_age = 0.0
			if _has_pending_heal:
				_display_intent = &"heal"
				_display_target = _pending_heal_target if is_instance_valid(_pending_heal_target) else null
				_display_heal_fraction = _pending_heal_fraction
				_has_pending_heal = false
				_pending_heal_target = null
			else:
				_display_intent = &"cast"
				_display_spell = _pending_cast_spell
				_display_target = _pending_cast_focus if is_instance_valid(_pending_cast_focus) else null
				_pending_cast_spell = &""
				_pending_cast_focus = null
		return
	if candidate != _display_intent:
		if _display_age < DISPLAY_INTENT_DWELL:
			return
		_display_intent = candidate
		_display_age = 0.0
		_display_target = _resolve_display_target(candidate)
		return
	var live_target := _resolve_display_target(candidate)
	if live_target != null:
		_display_target = live_target


func get_current_target() -> Node2D:
	return current_target


func get_current_intent() -> StringName:
	return current_intent


func _mcp_state() -> Dictionary:
	return {
		"pos_x": global_position.x,
		"pos_y": global_position.y,
		"health": health,
		"max_health": max_health,
		"job_id": String(job_id),
		"weapon_id": String(selected_weapon_id),
		"weapon_loadout": Array(weapon_loadout).map(func(id: StringName) -> String: return String(id)),
		"weapon_cooldown_left": float(attack_cooldowns.get(selected_weapon_id, 0.0)),
		"spells": Array(get_spell_slots()).map(func(id: StringName) -> String: return String(id)),
		"spell_cooldowns": spell_cooldowns.duplicate(),
		"total_healing_done": total_healing_done,
		"level": progression.level,
		"record_level": get_record_level(),
		"pending_extension_levels": get_pending_extension_levels(),
		"current_intent": String(current_intent),
		"display_intent": String(_display_intent),
		"intent_summary": get_intent_summary(),
		"cooldown_summary": get_cooldown_summary(),
		"weapon_cooldown_fraction": get_weapon_cooldown_fraction(),
		"intent_target": String(intent_target.name) if is_instance_valid(intent_target) else "",
		"current_target": String(current_target.name) if is_instance_valid(current_target) else "",
		"command_status": String(get_command_status()),
		"strategy": String(get_strategy()),
		"focused_target": String(focused_target.name) if is_instance_valid(focused_target) else "",
		"interrupt_weapon_id": String(get_interrupt_weapon_id()),
		"target_is_casting": is_instance_valid(current_target) and _is_casting(current_target),
		"mend_threshold": mend_threshold,
		"support_leash": support_leash,
		"is_defeated": is_defeated,
	}
