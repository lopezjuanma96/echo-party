extends SceneTree
## Spells as data: unlock levels, the five targeting modes, every effect, invalid
## casts, the player's press-aim-release cast and its cancel, and guard maths.


const MainScene := preload("res://src/main/main.tscn")
const EnemyScene := preload("res://src/enemy/enemy.tscn")
const HexcallerScene := preload("res://src/enemy/hexcaller.tscn")
const DT := 1.0 / 60.0
const Builds := preload("res://tests/support/builds.gd")

var _failures: Array[String] = []
var _world: Node2D


func _init() -> void:
	call_deferred(&"_run_tests")


func _run_tests() -> void:
	_test_catalog_numbers()
	_test_unlock_levels_and_hotbar()
	_test_friend_targeting_and_mend()
	_test_enemy_targeting_and_shield_bash()
	_test_ground_targeting_clamps()
	_test_self_modes()
	_test_guard_and_armour_maths()
	_test_frost_ring()
	_test_sanctuary()
	_test_meteor()
	_test_spells_are_not_basic_hits()
	_test_invalid_casts_spend_nothing()
	_test_determinism()
	await _test_player_tap_aim_and_cancel()
	await _test_player_cancel_inputs_do_not_attack_or_pause()

	if _failures.is_empty():
		print("Spell tests passed (15 cases).")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _begin() -> Node2D:
	_world = Node2D.new()
	root.add_child(_world)
	current_scene = _world
	return _world


func _end() -> void:
	_world.free()
	_world = null
	current_scene = null


func _hero(job: StringName, level: int, at := Vector2.ZERO, label := "Caster") -> HeroActor:
	var hero := HeroActor.new()
	hero.name = label
	_world.add_child(hero)
	hero.add_to_group(&"friendly_actors")
	if job != &"novice":
		hero.apply_job_loadout(job)
	hero.spell_level = level
	hero.global_position = at
	hero.attack_damage = 25.0
	Builds.cast_at_face_value(hero)
	return hero


func _enemy(at: Vector2, health := 200.0, order := 0, scene := EnemyScene) -> EnemyActor:
	var enemy := scene.instantiate() as EnemyActor
	enemy.set_physics_process(false)
	_world.add_child(enemy)
	enemy.spawn_grace = 0.0
	enemy.max_health = health
	enemy.health = health
	enemy.stable_spawn_order = order
	enemy.global_position = at
	return enemy


func _step(seconds: float) -> void:
	for _i in int(round(seconds / DT)):
		for node in _world.get_children():
			if node.is_queued_for_deletion():
				continue
			if node.has_method(&"tick_combat"):
				node.tick_combat(DT)
			elif node is SanctuaryZone or node is MeteorStrike:
				node._physics_process(DT)


func _test_catalog_numbers() -> void:
	var expected := {
		&"mend": [&"friend", 6.0, 240.0, 0.0],
		&"sanctuary": [&"ground", 14.0, 320.0, 100.0],
		&"guard": [&"around_self", 10.0, 0.0, 130.0],
		&"shield_bash": [&"enemy", 7.0, 90.0, 0.0],
		&"frost_ring": [&"around_self", 12.0, 0.0, 150.0],
		&"meteor": [&"ground", 11.0, 480.0, 110.0],
	}
	for id: StringName in expected:
		var spell := SpellCatalog.get_spell(id)
		_expect(spell != null and spell.id == id, "%s is in the catalog under its own ID" % id)
		if spell == null:
			continue
		var want: Array = expected[id]
		_expect(
			spell.targeting == want[0] and is_equal_approx(spell.cooldown, want[1])
			and is_equal_approx(spell.cast_range, want[2]) and is_equal_approx(spell.radius, want[3]),
			"%s: targeting, cooldown, range and radius match the design" % id
		)
		_expect(SpellDefinition.TARGETING_MODES.has(spell.targeting) and spell.icon == id, "%s uses a known targeting mode and its own icon" % id)
	var sanctuary := SpellCatalog.get_spell(&"sanctuary")
	var guard := SpellCatalog.get_spell(&"guard")
	var bash := SpellCatalog.get_spell(&"shield_bash")
	var frost := SpellCatalog.get_spell(&"frost_ring")
	var meteor := SpellCatalog.get_spell(&"meteor")
	_expect(is_equal_approx(sanctuary.amount, 7.0) and is_equal_approx(sanctuary.duration, 5.0), "Sanctuary heals 7 per second for 5 s")
	_expect(is_equal_approx(guard.duration, 2.5) and is_equal_approx(guard.reduction, 0.6), "Guard is 60% for 2.5 s")
	_expect(is_equal_approx(bash.damage_multiplier, 1.5) and is_equal_approx(bash.knockback, 90.0) and bash.interrupts, "Shield Bash is 1.5x, knocks back 90 and interrupts")
	_expect(is_equal_approx(frost.duration, 1.5) and not frost.interrupts, "Frost Ring freezes 1.5 s and interrupts nothing")
	_expect(is_equal_approx(meteor.damage_multiplier, 2.5) and is_equal_approx(meteor.telegraph, 0.9) and not meteor.interrupts, "Meteor is 2.5x after a 0.9 s telegraph and does not interrupt")
	for id: StringName in SpellCatalog.SPELLS:
		_expect(id == &"shield_bash" or not SpellCatalog.get_spell(id).interrupts, "only Vanguard spells interrupt (%s)" % id)


func _test_unlock_levels_and_hotbar() -> void:
	var table := {
		&"mender": [&"mend", &"sanctuary"],
		&"vanguard": [&"guard", &"shield_bash"],
		&"arcanist": [&"frost_ring", &"meteor"],
	}
	for job: StringName in table:
		var pair: Array = table[job]
		_expect(JobCatalog.get_spell_ids(job, 2) == [&"", &"", &"", &""], "%s knows nothing at level 2" % job)
		_expect(JobCatalog.get_spell_ids(job, 3) == [pair[0], &"", &"", &""], "%s gets slot 1 at level 3" % job)
		_expect(JobCatalog.get_spell_ids(job, 5) == [pair[0], &"", &"", &""], "%s waits for level 6 at level 5" % job)
		_expect(JobCatalog.get_spell_ids(job, 6) == [pair[0], pair[1], &"", &""], "%s gets slot 2 at level 6" % job)
		_expect(JobCatalog.get_spell_ids(job, 40) == [pair[0], pair[1], &"", &""], "slots 3 and 4 stay empty for %s" % job)
	_expect(JobCatalog.get_spell_ids(&"novice", 12) == [&"", &"", &"", &""], "a Novice never has spells")
	_begin()
	var hero := _hero(&"vanguard", 5)
	var entries := hero.get_hotbar_entries()
	_expect(entries.size() == 4, "the hotbar always has four entries")
	_expect(
		entries[0].state == &"ready" and entries[0].id == &"guard" and entries[0].name == "Guard"
		and entries[0].icon == &"guard" and entries[1].state == &"locked" and entries[1].unlock_level == 6
		and entries[2].state == &"tree" and entries[3].state == &"tree"
		and entries[2].name == "Skill tree" and entries[2].unlock_level == 0,
		"level 5: Guard ready, Shield Bash locked until 6, slots 3 and 4 say Skill tree: %s" % [entries]
	)
	hero.spell_level = 6
	hero.spell_cooldowns[&"guard"] = 5.0
	entries = hero.get_hotbar_entries()
	_expect(
		entries[0].state == &"cooling" and is_equal_approx(entries[0].seconds_left, 5.0)
		and is_equal_approx(entries[0].cooldown_fraction, 0.5) and entries[1].state == &"ready",
		"level 6 with Guard half cooled: %s" % [entries]
	)
	for entry in entries:
		_expect(
			entry.has_all(["id", "name", "icon", "cooldown_fraction", "seconds_left", "state"]),
			"every entry carries the whole contract"
		)
	var novice := _hero(&"novice", 1, Vector2.ZERO, "Novice")
	_expect(novice.get_hotbar_entries().all(func(e: Dictionary) -> bool: return e.state == &"empty"), "a Novice has four empty slots")
	_expect(not hero.cast_spell(&"sanctuary"), "a spell the job does not have cannot be cast")
	hero.spell_level = 5
	_expect(not hero.can_cast_spell(&"shield_bash"), "a locked spell cannot be cast")
	_end()


func _test_friend_targeting_and_mend() -> void:
	_begin()
	var caster := _hero(&"mender", 3, Vector2.ZERO, "Mender")
	var near_friend := _hero(&"vanguard", 3, Vector2(150, 0), "Near")
	var worst_friend := _hero(&"vanguard", 3, Vector2(-150, 0), "Worst")
	var far_friend := _hero(&"vanguard", 3, Vector2(600, 0), "Far")
	near_friend.health = 70.0
	worst_friend.health = 20.0
	far_friend.health = 5.0
	var mend := SpellCatalog.get_spell(&"mend")
	var tap := SpellCasting.resolve(caster, mend, null)
	_expect(tap.valid and tap.target == worst_friend, "a tap with no aim heals the most wounded friend in range, not the out-of-range one")
	var aimed := SpellCasting.resolve(caster, mend, Vector2(170, 20))
	_expect(aimed.valid and aimed.target == near_friend, "the friend nearest the cursor within 60 px wins over the most wounded")
	var missed := SpellCasting.resolve(caster, mend, Vector2(150, 200))
	_expect(missed.valid and missed.target == worst_friend, "a cursor more than 60 px from anyone falls back to the most wounded")
	var out_of_range := SpellCasting.resolve(caster, mend, Vector2(600, 0))
	_expect(out_of_range.valid and out_of_range.target == worst_friend, "a friend beyond cast range cannot be picked by the cursor")
	caster.health = 40.0
	var self_aim := SpellCasting.resolve(caster, mend, Vector2(10, 10))
	_expect(self_aim.valid and self_aim.target == caster, "aiming at yourself works")
	_expect(caster.cast_spell(&"mend", Vector2(10, 10)), "the self cast goes through")
	_expect(is_equal_approx(caster.health, 65.0) and is_equal_approx(caster.total_healing_done, 25.0), "Mend heals the caster for half: 25")
	_expect(is_equal_approx(caster.get_spell_cooldown_left(&"mend"), 6.0), "and costs only the 6 s cooldown")
	caster.spell_cooldowns.clear()
	_expect(caster.cast_spell(&"mend", Vector2(150, 0)), "an aimed Mend casts")
	_expect(is_equal_approx(near_friend.health, 100.0) and worst_friend.health == 20.0, "it healed the friend under the cursor by 50 (capped at full)")
	_expect(is_equal_approx(caster.total_healing_done, 25.0 + 30.0), "healing done counts what was actually restored: %s" % caster.total_healing_done)
	caster.spell_cooldowns.clear()
	var chosen := SpellCasting.resolve(caster, mend, worst_friend)
	_expect(chosen.valid and chosen.target == worst_friend, "an echo can name its target")
	var full := SpellCasting.resolve(caster, mend, far_friend)
	_expect(not full.valid, "a named target out of range is invalid")
	_end()


func _test_enemy_targeting_and_shield_bash() -> void:
	_begin()
	var caster := _hero(&"vanguard", 6, Vector2.ZERO, "Vanguard")
	caster.attack_damage = 30.0
	var close := _enemy(Vector2(60, 0), 200.0, 1)
	var cursor_one := _enemy(Vector2(0, 80), 200.0, 2)
	var far := _enemy(Vector2(300, 0), 200.0, 3)
	var bash := SpellCatalog.get_spell(&"shield_bash")
	var tap := SpellCasting.resolve(caster, bash, null)
	_expect(tap.valid and tap.target == close, "a tap picks the nearest enemy in range")
	var aimed := SpellCasting.resolve(caster, bash, Vector2(10, 100))
	_expect(aimed.valid and aimed.target == cursor_one, "the enemy nearest the cursor within 80 px wins")
	var empty_aim := SpellCasting.resolve(caster, bash, Vector2(500, 500))
	_expect(empty_aim.valid and empty_aim.target == close, "a cursor far from every enemy falls back to the nearest in range")
	var beyond := SpellCasting.resolve(caster, bash, far)
	_expect(not beyond.valid, "a named enemy beyond 90 px is invalid")
	var grace := _enemy(Vector2(30, 0), 200.0, 0)
	grace.spawn_grace = 1.0
	_expect(SpellCasting.resolve(caster, bash, null).target == close, "an enemy still spawning in is not a target")
	grace.free()
	var hexcaller := _enemy(Vector2(70, 0), 200.0, 5, HexcallerScene)
	hexcaller.state = &"cast"
	hexcaller.state_time_left = 2.0
	close.free()
	cursor_one.free()
	_expect(hexcaller.is_casting(), "setup: the Hexcaller is casting")
	_expect(caster.cast_spell(&"shield_bash", hexcaller), "Shield Bash casts on a casting enemy")
	_expect(not hexcaller.is_casting() and hexcaller.state == &"stunned", "and interrupts it")
	_expect(is_equal_approx(hexcaller.health, 200.0 - 45.0), "for 1.5x attack damage: %s" % hexcaller.health)
	_expect(is_equal_approx(hexcaller.global_position.x, 70.0 + 90.0) and absf(hexcaller.global_position.y) < 0.01, "and knocks it back 90 px along the line from the caster: %s" % hexcaller.global_position)
	_expect(not hexcaller.is_frozen(), "it freezes nothing")
	_expect(is_equal_approx(caster.get_spell_cooldown_left(&"shield_bash"), 7.0), "7 s cooldown")
	# Kill credit: a lethal Bash defeats normally.
	var victim := _enemy(Vector2(40, 0), 20.0, 9)
	var rewards: Array[int] = []
	victim.defeated.connect(func(xp: int) -> void: rewards.append(xp))
	caster.spell_cooldowns.clear()
	_expect(caster.cast_spell(&"shield_bash", victim) and victim.is_defeated and rewards.size() == 1, "a lethal Bash gives normal kill credit")
	_end()


func _test_ground_targeting_clamps() -> void:
	_begin()
	var caster := _hero(&"arcanist", 6, Vector2(0, 0), "Arcanist")
	var meteor := SpellCatalog.get_spell(&"meteor")
	var inside := SpellCasting.resolve(caster, meteor, Vector2(300, 0))
	_expect(inside.valid and inside.point.is_equal_approx(Vector2(300, 0)) and is_equal_approx(inside.radius, 110.0), "a cursor inside range is used as it is")
	var beyond := SpellCasting.resolve(caster, meteor, Vector2(1200, 0))
	_expect(beyond.point.is_equal_approx(Vector2(480, 0)), "a cursor beyond range clamps to the range: %s" % beyond.point)
	caster.global_position = Vector2(700, 400)
	var wall := SpellCasting.resolve(caster, meteor, Vector2(1200, 500))
	var bounds := SpellCasting.room_bounds()
	_expect(wall.point.x <= bounds.end.x and wall.point.y <= bounds.end.y and is_equal_approx(wall.point.x, bounds.end.x), "a point past the wall is pulled inside the room: %s" % wall.point)
	var sanctuary := SpellCatalog.get_spell(&"sanctuary")
	caster.global_position = Vector2.ZERO
	_expect(SpellCasting.resolve(caster, sanctuary, Vector2(0, 900)).point.is_equal_approx(Vector2(0, 320)), "Sanctuary's range is 320")
	_expect(SpellCasting.resolve(caster, sanctuary, null).valid, "a ground spell with no cursor still resolves, in front of the caster")
	_end()


func _test_self_modes() -> void:
	_begin()
	var caster := _hero(&"mender", 3, Vector2(40, 60), "Mender")
	var own := SpellDefinition.new()
	own.id = &"test_self"
	own.targeting = SpellDefinition.TARGET_SELF
	own.effect = SpellDefinition.EFFECT_HEAL
	own.amount = 10.0
	var resolution := SpellCasting.resolve(caster, own, Vector2(900, 900))
	_expect(
		resolution.valid and resolution.target == caster and resolution.point.is_equal_approx(caster.global_position),
		"a self spell ignores the cursor and targets the caster"
	)
	_expect(not own.is_aimed(), "self spells are not aimed")
	var ring := SpellCatalog.get_spell(&"guard")
	var around := SpellCasting.resolve(caster, ring, Vector2(900, 900))
	_expect(
		around.valid and around.point.is_equal_approx(caster.global_position) and is_equal_approx(around.radius, 130.0)
		and not ring.is_aimed(),
		"an around_self spell is centred on the caster whatever the cursor does"
	)
	for aimed_id: StringName in [&"mend", &"shield_bash", &"sanctuary", &"meteor"]:
		_expect(SpellCatalog.get_spell(aimed_id).is_aimed(), "%s is aimed" % aimed_id)
	_end()


func _test_guard_and_armour_maths() -> void:
	_begin()
	var vanguard := _hero(&"vanguard", 3, Vector2.ZERO, "Vanguard")
	var friend := _hero(&"arcanist", 3, Vector2(100, 0), "Friend")
	var distant := _hero(&"arcanist", 3, Vector2(131, 0), "Distant")
	_expect(vanguard.cast_spell(&"guard"), "Guard casts at once")
	_expect(
		is_equal_approx(vanguard.guard_reduction, 0.6) and is_equal_approx(friend.guard_reduction, 0.6)
		and distant.guard_reduction == 0.0,
		"friendlies within 130 px are covered, the one at 131 is not"
	)
	friend.invulnerability_time_left = 0.0
	friend.take_damage(50.0)
	_expect(is_equal_approx(friend.health, 100.0 - 20.0), "a guarded Arcanist takes 40%%: 50 becomes 20 (%s)" % friend.health)
	vanguard.invulnerability_time_left = 0.0
	vanguard.take_damage(50.0)
	_expect(is_equal_approx(vanguard.health, 100.0 - 50.0 * 0.8 * 0.4), "Guard multiplies with Vanguard armour: 50 becomes 16 (%s)" % vanguard.health)
	distant.invulnerability_time_left = 0.0
	distant.take_damage(50.0)
	_expect(is_equal_approx(distant.health, 50.0), "an unguarded friend takes the full hit")
	# No stacking: the strongest applies and a second cast only refreshes.
	friend.apply_guard(0.3, 5.0)
	_expect(is_equal_approx(friend.guard_reduction, 0.6) and is_equal_approx(friend.guard_time_left, 2.5), "a weaker Guard does not replace a stronger one")
	friend.tick_combat(1.0)
	friend.apply_guard(0.6, 2.5)
	_expect(is_equal_approx(friend.guard_reduction, 0.6) and is_equal_approx(friend.guard_time_left, 2.5), "an equal Guard refreshes the time and never stacks to 84%")
	friend.apply_guard(0.8, 1.0)
	_expect(is_equal_approx(friend.guard_reduction, 0.8) and is_equal_approx(friend.guard_time_left, 1.0), "a stronger Guard takes over")
	friend.tick_combat(1.0)
	_expect(friend.guard_reduction == 0.0 and friend.guard_time_left == 0.0, "it ends when its time does")
	vanguard.tick_combat(2.4)
	_expect(vanguard.guard_reduction > 0.0, "Guard lasts the full 2.5 s")
	vanguard.tick_combat(0.2)
	_expect(vanguard.guard_reduction == 0.0, "and is gone after 2.5 s")
	_expect(not vanguard.cast_spell(&"guard"), "still on cooldown")
	vanguard.take_damage(0.0)
	vanguard.reset_actor(Vector2.ZERO, false)
	_expect(vanguard.guard_time_left == 0.0 and vanguard.spell_cooldowns.is_empty(), "a reset clears Guard and cooldowns")
	_end()


func _test_frost_ring() -> void:
	_begin()
	var caster := _hero(&"arcanist", 3, Vector2.ZERO, "Arcanist")
	var inside := _enemy(Vector2(140, 0), 200.0, 1)
	var outside := _enemy(Vector2(160, 0), 200.0, 2)
	var casting := _enemy(Vector2(0, -100), 200.0, 3, HexcallerScene)
	casting.state = &"cast"
	casting.state_time_left = 2.0
	_expect(caster.cast_spell(&"frost_ring"), "Frost Ring casts with enemies around")
	_expect(inside.is_frozen() and is_equal_approx(inside.get_freeze_left(), 1.5), "an enemy within 150 px is frozen for 1.5 s")
	_expect(not outside.is_frozen(), "one at 160 px is not")
	_expect(casting.is_frozen() and casting.is_casting(), "a frozen cast is paused, not broken")
	var left_before: float = casting.state_time_left
	for _i in 30:
		casting._physics_process(DT)
	_expect(casting.is_casting() and is_equal_approx(casting.state_time_left, left_before), "its timer does not run while frozen")
	_expect(is_equal_approx(inside.health, 200.0), "Frost Ring deals no damage")
	for _i in 120:
		casting._physics_process(DT)
	_expect(not casting.is_frozen() and casting.is_casting(), "after the freeze the cast is still there")
	_expect(is_equal_approx(caster.get_spell_cooldown_left(&"frost_ring"), 12.0), "12 s cooldown")
	_end()


func _test_sanctuary() -> void:
	_begin()
	var caster := _hero(&"mender", 6, Vector2.ZERO, "Mender")
	var inside := _hero(&"vanguard", 3, Vector2(300, 0), "Inside")
	var edge := _hero(&"vanguard", 3, Vector2(399, 0), "Edge")
	var outside := _hero(&"vanguard", 3, Vector2(401, 0), "Outside")
	for actor: HeroActor in [inside, edge, outside, caster]:
		actor.health = 50.0
	_expect(caster.cast_spell(&"sanctuary", Vector2(300, 0)), "Sanctuary casts on the ground")
	_expect(is_equal_approx(caster.get_spell_cooldown_left(&"sanctuary"), 14.0), "14 s cooldown")
	var zones := get_nodes_in_group(HeroActor.TRANSIENT_COMBAT_GROUP).filter(func(n: Node) -> bool: return n is SanctuaryZone)
	_expect(zones.size() == 1 and zones[0].global_position.is_equal_approx(Vector2(300, 0)), "one zone sits where it was aimed")
	_step(1.0)
	_expect(is_equal_approx(inside.health, 57.0) and is_equal_approx(edge.health, 57.0), "friendlies inside heal 7 per second (%s)" % inside.health)
	_expect(outside.health == 50.0 and caster.health == 50.0, "those outside the 100 px circle do not")
	_step(4.1)
	_expect(is_equal_approx(inside.health, 85.0), "for the whole 5 s: 7 x 5 = 35 (%s)" % inside.health)
	_expect(not is_instance_valid(zones[0]) or zones[0].is_queued_for_deletion(), "and then it is gone")
	_expect(is_equal_approx(caster.total_healing_done, 70.0), "the caster is credited with the healing: %s" % caster.total_healing_done)
	caster.spell_cooldowns.clear()
	inside.health = 50.0
	edge.health = edge.max_health
	caster.cast_spell(&"sanctuary", Vector2(300, 0))
	var counted := inside.total_healing_done
	caster.free()
	_step(1.0)
	_expect(is_equal_approx(inside.health, 57.0), "the circle outlives its caster")
	_expect(is_equal_approx(inside.total_healing_done - counted, 7.0), "and its healing still counts for the party")
	_end()


func _test_meteor() -> void:
	_begin()
	var caster := _hero(&"arcanist", 6, Vector2.ZERO, "Arcanist")
	caster.attack_damage = 40.0
	var inside := _enemy(Vector2(400, 0), 300.0, 1)
	var rim := _enemy(Vector2(400, 109), 300.0, 2)
	var outside := _enemy(Vector2(400, 125), 300.0, 3)
	var friendly := _hero(&"vanguard", 3, Vector2(405, 0), "Friend")
	var graced := _enemy(Vector2(380, 20), 300.0, 4)
	graced.spawn_grace = 5.0
	_expect(caster.cast_spell(&"meteor", Vector2(400, 0)), "Meteor casts on the ground")
	_step(0.8)
	_expect(inside.health == 300.0, "nothing lands before the 0.9 s telegraph ends")
	_step(0.15)
	_expect(is_equal_approx(inside.health, 300.0 - 100.0) and is_equal_approx(rim.health, 200.0), "everything inside 110 px takes 2.5x attack damage (100): %s %s" % [inside.health, rim.health])
	_expect(outside.health == 300.0, "an enemy outside the circle is untouched")
	_expect(friendly.health == 100.0, "friendlies are never hurt")
	_expect(graced.health == 300.0, "spawn grace still protects")
	_expect(is_equal_approx(caster.get_spell_cooldown_left(&"meteor"), 11.0 - 0.95), "11 s cooldown")
	# Kill credit and a moved enemy: damage is taken where the enemy is at impact.
	caster.spell_cooldowns.clear()
	var drifting := _enemy(Vector2(400, 0), 60.0, 7)
	var rewards: Array[int] = []
	drifting.defeated.connect(func(xp: int) -> void: rewards.append(xp))
	caster.cast_spell(&"meteor", Vector2(400, 0))
	drifting.global_position = Vector2(700, 0)
	_step(1.0)
	_expect(drifting.health == 60.0 and rewards.is_empty(), "an enemy that left the circle in the telegraph is spared")
	drifting.global_position = Vector2(400, 0)
	caster.spell_cooldowns.clear()
	caster.cast_spell(&"meteor", Vector2(400, 0))
	_step(1.0)
	_expect(drifting.is_defeated and rewards.size() == 1, "an enemy still inside is killed with normal credit")
	_end()


func _test_spells_are_not_basic_hits() -> void:
	_begin()
	var caster := _hero(&"vanguard", 6, Vector2.ZERO, "Vanguard")
	caster.take_loot(&"splinter_bead")
	var target := _enemy(Vector2(50, 0), 400.0, 1)
	var neighbour := _enemy(Vector2(110, 0), 400.0, 2)
	var charm_events: Array[StringName] = []
	caster.charm_fired.connect(func(id: StringName, _t: Node2D) -> void: charm_events.append(id))
	caster.cast_spell(&"shield_bash", target)
	_expect(charm_events.is_empty() and neighbour.health == 400.0, "a spell does not trigger charms or the Splinter Bead's splash")
	caster.tick_combat(10.0)
	caster.set_aim_direction(Vector2.RIGHT)
	target.global_position = Vector2(50, 0)
	caster.attack_slot(0)
	_expect(charm_events == [&"splinter_bead"] and neighbour.health < 400.0, "while a basic hit with the same charm does splash: %s" % [charm_events])
	_end()


func _test_invalid_casts_spend_nothing() -> void:
	_begin()
	var mender := _hero(&"mender", 3, Vector2.ZERO, "Mender")
	var messages: Array[String] = []
	mender.spell_feedback.connect(func(text: String) -> void: messages.append(text))
	_expect(not mender.cast_spell(&"mend"), "nobody needs healing")
	_expect(mender.spell_cooldowns.is_empty() and messages == ["No one needs healing"], "nothing spent, and it says why: %s" % [messages])
	var arcanist := _hero(&"arcanist", 3, Vector2(900, 0), "Arcanist")
	arcanist.spell_feedback.connect(func(text: String) -> void: messages.append(text))
	_expect(not arcanist.cast_spell(&"frost_ring"), "Frost Ring with nobody near")
	_expect(arcanist.spell_cooldowns.is_empty() and messages[-1] == "No enemies in range", "spends nothing: %s" % [messages])
	var vanguard := _hero(&"vanguard", 6, Vector2(-900, 0), "Vanguard")
	vanguard.spell_feedback.connect(func(text: String) -> void: messages.append(text))
	_expect(not vanguard.cast_spell(&"shield_bash"), "Shield Bash with nobody in reach")
	_expect(vanguard.spell_cooldowns.is_empty() and messages[-1] == "No enemy in range", "spends nothing and says so")
	vanguard.is_defeated = true
	_expect(not vanguard.can_cast_spell(&"guard"), "a defeated hero casts nothing")
	_end()


func _scripted_run() -> Array:
	_begin()
	var caster := _hero(&"vanguard", 6, Vector2.ZERO, "Vanguard")
	var mender := _hero(&"mender", 6, Vector2(-80, 0), "Mender")
	var enemies: Array[EnemyActor] = []
	for index in 5:
		enemies.append(_enemy(Vector2(60 + index * 30, index * 20 - 40), 150.0, index))
	caster.cast_spell(&"guard")
	caster.cast_spell(&"shield_bash", Vector2(80, 0))
	mender.cast_spell(&"sanctuary", Vector2(-60, 0))
	_step(1.5)
	var result: Array = []
	for enemy in enemies:
		result.append([enemy.health, enemy.global_position])
	result.append([caster.guard_time_left, caster.spell_cooldowns.duplicate()])
	_end()
	return result


func _test_determinism() -> void:
	var first := _scripted_run()
	var second := _scripted_run()
	_expect(first == second, "the same casts give the same outcome twice: %s vs %s" % [first, second])


func _player_main() -> Node:
	var main := MainScene.instantiate()
	root.add_child(main)
	current_scene = main
	main.apply_scenario(&"mender", &"vanguard", 6, &"")
	# These tests are the hold-to-aim rules, which the Quick casting setting keeps.
	main.player.click_casting = false
	for enemy in main.get_node("Enemies").get_children():
		enemy.set_physics_process(false)
	for echo in main.echoes:
		echo.set_physics_process(false)
	return main


func _free_main(main: Node) -> void:
	Input.action_release(&"spell_1")
	Input.action_release(&"spell_2")
	Input.action_release(&"secondary_attack")
	main.free()
	current_scene = null


func _test_player_tap_aim_and_cancel() -> void:
	var main := _player_main()
	var player: HeroActor = main.player
	player.spell_aim_override = Vector2(500, 500)
	var ally: HeroActor = main.echo
	ally.global_position = player.global_position + Vector2(120, 0)
	ally.health = 20.0
	player.health = 60.0
	_expect(player.get_spell_slots().slice(0, 2) == [&"mend", &"sanctuary"], "setup: a level-6 Mender knows Mend and Sanctuary")
	# Hold: the slot is targeting and nothing is spent until release.
	Input.action_press(&"spell_1")
	await physics_frame
	await physics_frame
	_expect(player.targeting_slot == 0 and player.get_hotbar_entries()[0].state == &"targeting", "pressing 1 starts aiming Mend and the hotbar says targeting")
	_expect(player.get_spell_cooldown_left(&"mend") == 0.0 and ally.health == 20.0, "nothing is cast while held")
	player.spell_aim_override = ally.global_position + Vector2(10, 0)
	Input.action_release(&"spell_1")
	await physics_frame
	await physics_frame
	var mended: float = player.get_spell_definition(&"mend").amount
	_expect(player.targeting_slot == -1 and ally.health == 20.0 + mended, "releasing casts where the cursor is: the friend under it healed")
	_expect(player.get_spell_cooldown_left(&"mend") > 5.0, "and the cooldown started")
	# A quick tap casts at once.
	player.spell_cooldowns.clear()
	player.spell_aim_override = Vector2(500, 500)
	player.health = 30.0
	ally.health = 100.0
	_expect(player.begin_spell_targeting(0) and player.release_spell_targeting(), "a tap (press then release in one go) casts at once")
	_expect(player.health == 30.0 + mended * 0.5, "with no one under the cursor it healed the most wounded in range: you, by half")
	# Cancel: nothing spent, nothing cast.
	player.spell_cooldowns.clear()
	player.health = 30.0
	player.begin_spell_targeting(0)
	player.cancel_spell_targeting()
	_expect(player.targeting_slot == -1 and player.health == 30.0 and player.spell_cooldowns.is_empty(), "cancelling spends and does nothing")
	_expect(not player.release_spell_targeting(), "and a later release casts nothing")
	# Ground spell: Sanctuary lands at the clamped cursor.
	player.spell_aim_override = player.global_position + Vector2(900, 0)
	player.begin_spell_targeting(1)
	_expect(player.get_hotbar_entries()[1].state == &"targeting", "slot 2 is targeting too")
	player.release_spell_targeting()
	var zone: Node
	for node in get_nodes_in_group(HeroActor.TRANSIENT_COMBAT_GROUP):
		if node is SanctuaryZone:
			zone = node
	_expect(zone != null and is_equal_approx(zone.global_position.distance_to(player.global_position), 320.0) or zone != null and SpellCasting.room_bounds().has_point(zone.global_position), "Sanctuary landed at range or at the room edge, never beyond")
	# A spell on cooldown says so and starts no aiming.
	var messages: Array[String] = []
	player.spell_feedback.connect(func(text: String) -> void: messages.append(text))
	_expect(not player.begin_spell_targeting(1) and player.targeting_slot == -1 and messages.size() == 1, "a cooling spell cannot be aimed and says how long: %s" % [messages])
	# Empty and locked slots do nothing.
	_expect(not player.begin_spell_targeting(2) and not player.begin_spell_targeting(3), "empty slots 3 and 4 do nothing")
	_free_main(main)


func _test_player_cancel_inputs_do_not_attack_or_pause() -> void:
	var main := _player_main()
	var player: HeroActor = main.player
	player.set_physics_process(true)
	var dummy := main.get_node("Enemies").get_child(0) as EnemyActor
	dummy.spawn_grace = 0.0
	dummy.max_health = 1000.0
	dummy.health = 1000.0
	dummy.global_position = player.global_position + Vector2(40, 0)
	player.set_aim_direction(Vector2.RIGHT)
	player.spell_aim_override = player.global_position + Vector2(40, 0)
	await physics_frame
	await physics_frame
	# Right click while aiming cancels, and the held button does not then attack.
	Input.action_press(&"spell_1")
	await physics_frame
	await physics_frame
	_expect(player.targeting_slot == 0, "setup: aiming Mend (suppressed %s, level %s, slots %s)" % [player.suppress_combat_input, player.get_spell_level(), player.get_spell_slots()])
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	root.push_input(click)
	Input.action_press(&"secondary_attack")
	await physics_frame
	await physics_frame
	_expect(player.targeting_slot == -1, "right click cancels the aim")
	Input.action_release(&"spell_1")
	for _i in 30:
		await physics_frame
	_expect(dummy.health == 1000.0 and player.get_spell_cooldown_left(&"mend") == 0.0, "the cancel neither attacked nor cast, even with the button still held")
	Input.action_release(&"secondary_attack")
	for _i in 3:
		await physics_frame
	player.tick_combat(2.0)
	Input.action_press(&"secondary_attack")
	for _i in 10:
		await physics_frame
	_expect(dummy.health < 1000.0 or player.attack_cooldowns[player.weapon_loadout[1]] > 0.0, "after letting go, the button attacks again")
	Input.action_release(&"secondary_attack")
	# Esc while aiming cancels and does not open the pause menu.
	player.tick_combat(2.0)
	Input.action_press(&"spell_1")
	await physics_frame
	await physics_frame
	_expect(player.targeting_slot == 0, "setup: aiming again")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	await physics_frame
	_expect(player.targeting_slot == -1 and not paused and not main.pause_menu.visible, "Esc cancels the aim and does not pause")
	escape.pressed = false
	root.push_input(escape)
	Input.action_release(&"spell_1")
	await physics_frame
	# With nothing being aimed, Esc still pauses.
	escape.pressed = true
	root.push_input(escape)
	await physics_frame
	_expect(main.pause_menu.visible, "with no aim, Esc pauses as before")
	paused = false
	_free_main(main)
