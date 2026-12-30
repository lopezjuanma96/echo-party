extends RefCounted
## Builds for tests and tools: a hero or echo at level L with job J, chosen in order.
## The level a job is taken at comes from the rules, so a change there moves every
## build made here with it.

const JOB_LEVEL := HeroProgression.ADVANCEMENT_LEVEL


## A build at `level` with every choice made. `attributes` are the attribute picks in
## order, the last one repeating; Might when the list is empty. Below `JOB_LEVEL` no
## job is taken.
static func at_level(level: int, job: StringName, attributes: Array = []) -> HeroProgression:
	var build := HeroProgression.new()
	build.grant_experience(HeroProgression.xp_to_reach(level))
	choose_all(build, job, attributes)
	return build


## Makes every choice `build` has pending, as `at_level` does.
static func choose_all(build: HeroProgression, job: StringName, attributes: Array = []) -> void:
	var next := 0
	for choice_level in build.get_pending_choice_levels():
		if choice_level == JOB_LEVEL:
			build.apply_job_choice(choice_level, job)
		else:
			var attribute: StringName = &"might"
			if not attributes.is_empty():
				attribute = attributes[mini(next, attributes.size() - 1)]
			build.apply_attribute_choice(choice_level, attribute)
			next += 1


## As `at_level`, taking the job's primary attribute at even levels and Vitality at
## odd ones, as the scenario builder does.
static func by_parity(level: int, job: StringName) -> HeroProgression:
	var attributes: Array = []
	for choice_level in range(2, level + 1):
		if choice_level != JOB_LEVEL:
			attributes.append(JobCatalog.get_primary_attribute(job) if choice_level % 2 == 0 else &"vitality")
	return at_level(level, job, attributes)


## A hero standing at the job choice: every level below it chosen, the job not.
static func awaiting_job(attributes: Array = []) -> HeroProgression:
	var build := at_level(JOB_LEVEL - 1, &"", attributes)
	build.grant_experience(HeroProgression.xp_to_reach(JOB_LEVEL) - build.experience)
	return build


## Makes a hand-built hero's spells heal and last what their definitions say: the
## factors that four points of Intellect and of Vitality give, without the damage and
## health those points bring.
static func cast_at_face_value(hero: HeroActor) -> void:
	hero.stats.intellect_factor = HeroStats.factor_for(4)
	hero.stats.vitality_factor = HeroStats.factor_for(4)
