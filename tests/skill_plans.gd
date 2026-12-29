extends RefCounted
## What a sensible player buys, in order, for the matrices and tests that want a skilled
## party. A plan lists a skill once per rank wanted; the first entry that can be bought
## is bought, so an entry that is not open yet waits for the next level.

const PLANS := {
	&"vanguard": [
		&"iron_hide", &"guard", &"guard", &"challenge", &"iron_hide", &"shield_bash", &"shield_bash",
		&"bell_breaker", &"battle_rhythm", &"iron_hide", &"battle_rhythm", &"battle_rhythm", &"challenge",
	],
	&"arcanist": [
		&"frost_ring", &"ember_wall", &"brittle", &"meteor", &"chain_spark", &"brittle", &"quick_study",
		&"ember_wall", &"meteor", &"chain_spark", &"brittle", &"quick_study", &"quick_study",
	],
	&"mender": [
		&"mend", &"blessing", &"warm_light", &"sanctuary", &"still_air", &"warm_light", &"swift_prayers",
		&"mend", &"blessing", &"warm_light", &"swift_prayers", &"swift_prayers", &"sanctuary",
	],
}


## The next skill `build` should buy, or empty when its plan is spent or waiting.
static func next_for(build: HeroProgression) -> StringName:
	var bought := build.get_skills()
	var wanted: Array = PLANS.get(build.get_job_id(), [])
	var used: Dictionary = {}
	for id: StringName in wanted:
		var held := bought.count(id)
		var seen := int(used.get(id, 0))
		used[id] = seen + 1
		# Entries already bought are skipped (innate ranks are not in `bought`).
		if seen < held:
			continue
		if build.get_skill_block(id).is_empty():
			return id
	return &""


static func spend(build: HeroProgression) -> int:
	var count := 0
	while true:
		var id := next_for(build)
		if id.is_empty() or not build.learn_skill(id):
			break
		count += 1
	return count


## Spends the hero's points and every living echo's, the echoes' in their records.
static func spend_party(main: Node) -> void:
	spend(main.progression)
	for echo: EchoActor in main.echoes:
		if not is_instance_valid(echo) or echo.is_defeated:
			continue
		var record: HeroRecord = echo.hero_record
		while true:
			var id := next_for(record.replay_progression())
			var next := record.with_skill(id) if not id.is_empty() else null
			if next == null:
				break
			record = next
		if record != echo.hero_record and main.roster.replace_record(record.runtime_id, record):
			echo.hero_record = record
			echo.replay_recorded_skills()
