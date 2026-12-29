class_name SkillPoints
extends RefCounted
## How many unspent skill points a build can still put somewhere. A hero whose tree is
## full has nothing to count, so the level-up cue only shows points that can be spent.


static func spendable(build: HeroProgression) -> int:
	if build == null:
		return 0
	var open_ranks := 0
	for skill_id in SkillCatalog.for_job(build.get_job_id()):
		open_ranks += SkillCatalog.get_max_rank(skill_id) - build.get_skill_rank(skill_id)
	return mini(build.get_skill_points(), open_ranks)
