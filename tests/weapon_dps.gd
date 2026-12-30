extends SceneTree
## Balance tool, not a test: single-target damage per second against one Brute,
## per button, for the Knife and every weapon set, with the hero at 30 attack. Each
## button is held for 20 s (a shield is tapped); shots hit the Brute the moment they
## leave, and the Brute is put back after every push. A whirl's hit shows as 0
## because it lands after its windup, so read its dps.
##
##   godot --headless --fixed-fps 60 --path . --script res://tests/weapon_dps.gd


const Builds := preload("res://tests/support/builds.gd")
const BruteScene := preload("res://src/enemy/brute.tscn")
const BoltScript := preload("res://src/combat/bolt.gd")
const SECONDS := 20.0
const DT := 1.0 / 60.0


func _init() -> void:
	call_deferred(&"_run")


func _run() -> void:
	print("%-16s %-18s %8s %8s %s" % ["set", "weapon", "hit", "dps", "notes"])
	await _measure(&"novice", &"")
	for set_id: StringName in EquipmentCatalog.WEAPON_SETS:
		await _measure(EquipmentCatalog.WEAPON_SETS[set_id]["job"], set_id)
	quit(0)


func _measure(job: StringName, set_id: StringName) -> void:
	var loadout: Array = [&"knife"] if set_id.is_empty() else EquipmentCatalog.WEAPON_SETS[set_id]["weapons"]
	for slot in loadout.size():
		var scene := Node2D.new()
		root.add_child(scene)
		current_scene = scene
		var hero := HeroActor.new()
		hero.set_physics_process(false)
		scene.add_child(hero)
		hero.add_to_group(&"friendly_actors")
		if not set_id.is_empty():
			hero.equipment.set_weapon_set(set_id)
		var build := HeroProgression.new()
		if job != &"novice":
			build.grant_experience(HeroProgression.xp_to_reach(Builds.JOB_LEVEL))
			Builds.choose_all(build, job)
		hero.apply_progression(build, true)
		hero.attack_damage = 30.0
		hero.set_aim_direction(Vector2.RIGHT)
		hero.attack_aim_point = Vector2(40, 0)
		var brute := BruteScene.instantiate() as EnemyActor
		scene.add_child(brute)
		brute.set_physics_process(false)
		brute.position = Vector2(40, 0)
		brute.spawn_grace = 0.0
		brute.max_health = 1.0e7
		brute.health = 1.0e7
		var hit := 0.0
		var hits := 0
		for _i in roundi(SECONDS / DT):
			hero.tick_combat(DT)
			brute.position = Vector2(40, 0)
			var before := brute.health
			var weapon_now := WeaponCatalog.get_weapon(loadout[slot])
			# A shield shoves on a fresh press, so it is tapped when ready, not held.
			if weapon_now.attack_kind != WeaponDefinition.AttackKind.BLOCK or float(hero.attack_cooldowns.get(loadout[slot], 0.0)) <= 0.0:
				hero.attack_slot(slot)
			for node in scene.get_children():
				if node.get_script() == BoltScript and not node.has_meta(&"counted"):
					node.set_meta(&"counted", true)
					node.body_entered.emit(brute)
			if brute.health < before:
				hits += 1
				hit = before - brute.health
			brute.health = minf(brute.health, 1.0e7)
		var dealt := 1.0e7 - brute.health
		var weapon := WeaponCatalog.get_weapon(loadout[slot])
		var note := ""
		if weapon.attack_kind == WeaponDefinition.AttackKind.WARD or weapon.attack_kind == WeaponDefinition.AttackKind.CLOUD:
			note = "no damage"
		elif weapon.attack_kind == WeaponDefinition.AttackKind.BLOCK:
			note = "shove only; the hold blocks"
		elif weapon.attack_kind == WeaponDefinition.AttackKind.TOLL:
			note = "ring also heals %d" % int(weapon.heal_amount)
		elif weapon.pierces:
			note = "same hit on every enemy in line"
		elif weapon.splash_radius > 0.0:
			note = "splash on others"
		print("%-16s %-18s %8.1f %8.1f %s" % [String(set_id) if not set_id.is_empty() else "novice", weapon.display_name, hit, dealt / SECONDS, note])
		scene.free()
		current_scene = null
