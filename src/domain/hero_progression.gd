class_name HeroProgression
extends RefCounted


const ATTRIBUTE_MIGHT := HeroStats.MIGHT
const ATTRIBUTE_VITALITY := HeroStats.VITALITY
const ATTRIBUTE_INTELLECT := HeroStats.INTELLECT
const ATTRIBUTE_QUICKNESS := HeroStats.QUICKNESS
## In the order the sheets offer them; a record stores the ID, never the position.
const ATTRIBUTE_IDS: Array[StringName] = [
	ATTRIBUTE_MIGHT, ATTRIBUTE_VITALITY, ATTRIBUTE_INTELLECT, ATTRIBUTE_QUICKNESS,
]
const JOB_NOVICE := &"novice"
const JOB_VANGUARD := &"vanguard"
const JOB_ARCANIST := &"arcanist"
const JOB_MENDER := &"mender"
## The level the job is taken at. Every level before it is an attribute pick.
const ADVANCEMENT_LEVEL := 5
const JOB_IDS: Array[StringName] = [JOB_VANGUARD, JOB_ARCANIST, JOB_MENDER]
const BASE_MAX_HEALTH := HeroStats.BASE_MAX_HEALTH
const BASE_ATTACK_DAMAGE := HeroStats.BASE_ATTACK_DAMAGE
const MIGHT_ATTACK_BONUS := HeroStats.MIGHT_ATTACK_BONUS
const INTELLECT_ATTACK_BONUS := HeroStats.INTELLECT_ATTACK_BONUS
const VITALITY_HEALTH_BONUS := HeroStats.VITALITY_HEALTH_BONUS
## The cost of the first levels, from 1 to 2 onward. They are cheap, so the job
## comes early in the second room, and they add up to the same total at level 8 as
## the curve that follows, so later levels and the Trial gates do not move.
const EARLY_LEVEL_COSTS: Array[int] = [40, 45, 60, 65, 190, 250, 400]
## From there, the cost of going from level L to L + 1 is
## CURVE_BASE + CURVE_STEP * (L - CURVE_ORIGIN) squared.
const CURVE_BASE := 100
const CURVE_STEP := 25
const CURVE_ORIGIN := 4
## Every level from this one gives a skill point beside its choice. The point
## arrives when that level's choice is made, so a record that keeps only its
## chosen levels never holds more skills than it earned.
const FIRST_SKILL_POINT_LEVEL := ADVANCEMENT_LEVEL

var _experience := 0
var _choices: Array[Dictionary] = []
## Skill ranks bought, in order. Each entry is one point.
var _skills: Array[StringName] = []

var level: int:
	get:
		return level_for_experience(_experience)

var experience: int:
	get:
		return _experience


func grant_experience(amount: int) -> int:
	if amount <= 0:
		return 0
	var previous_level := level
	_experience += amount
	return level - previous_level


func get_experience_into_level() -> int:
	return _experience - xp_to_reach(level)


func get_experience_to_next_level() -> int:
	return xp_to_next(level)


## XP needed to go from `from_level` to the next level.
static func xp_to_next(from_level: int) -> int:
	if from_level <= EARLY_LEVEL_COSTS.size():
		return EARLY_LEVEL_COSTS[maxi(from_level, 1) - 1]
	var past := from_level - CURVE_ORIGIN
	return CURVE_BASE + CURVE_STEP * past * past


## Total XP at which a hero reaches `target_level` (0 for level 1).
static func xp_to_reach(target_level: int) -> int:
	var total := 0
	for from_level in range(1, target_level):
		total += xp_to_next(from_level)
	return total


static func level_for_experience(total_experience: int) -> int:
	var current := 1
	var remaining := maxi(total_experience, 0)
	while remaining >= xp_to_next(current):
		remaining -= xp_to_next(current)
		current += 1
	return current


func get_pending_choice_levels() -> Array[int]:
	var pending: Array[int] = []
	for choice_level in range(2 + _choices.size(), level + 1):
		pending.append(choice_level)
	return pending


func has_pending_choice() -> bool:
	return _choices.size() < level - 1


func apply_attribute_choice(choice_level: int, attribute_id: StringName) -> bool:
	if not ATTRIBUTE_IDS.has(attribute_id):
		return false
	if not has_pending_choice() or choice_level != 2 + _choices.size():
		return false
	if choice_level == ADVANCEMENT_LEVEL:
		return false
	_choices.append({
		"level": choice_level,
		"attribute_id": String(attribute_id),
	})
	return true


func apply_job_choice(choice_level: int, job_id: StringName) -> bool:
	if not JOB_IDS.has(job_id):
		return false
	if not has_pending_choice() or choice_level != 2 + _choices.size():
		return false
	if choice_level != ADVANCEMENT_LEVEL:
		return false
	_choices.append({
		"level": choice_level,
		"job_id": String(job_id),
	})
	return true


## Removes the newest choice and returns it, or {} when there is none or when a
## skill was bought with its point (undo that first). XP is untouched, so the level
## returns to pending and every derived number follows from the shorter list.
func undo_last_choice() -> Dictionary:
	if _choices.is_empty() or (not _skills.is_empty() and get_skill_points() <= 0):
		return {}
	return _choices.pop_back()


## The level whose choices are all made: 1 for a hero that has chosen nothing.
func get_chosen_level() -> int:
	return _choices.size() + 1


func get_skill_points_earned() -> int:
	return maxi(get_chosen_level() - FIRST_SKILL_POINT_LEVEL + 1, 0)


## Points not spent yet. They keep: nothing forces a hero to spend them.
func get_skill_points() -> int:
	return get_skill_points_earned() - _skills.size()


func get_skills() -> Array[StringName]:
	return _skills.duplicate()


## The rank held: points spent on it, plus the free rank of a job's own spell from
## its level on. 0 for a skill not known or of another job.
func get_skill_rank(skill_id: StringName) -> int:
	if SkillCatalog.get_skill(skill_id).get("job", &"") != get_job_id():
		return 0
	var innate := SkillCatalog.get_innate_level(skill_id)
	return _skills.count(skill_id) + (1 if innate > 0 and level >= innate else 0)


## Why the next rank cannot be bought, in words for the player, or "" when it can.
func get_skill_block(skill_id: StringName) -> String:
	if not SkillCatalog.has_skill(skill_id) or SkillCatalog.get_skill(skill_id)["job"] != get_job_id():
		return "Not a skill of this job"
	if get_skill_rank(skill_id) >= SkillCatalog.get_max_rank(skill_id):
		return "Highest rank"
	var innate := SkillCatalog.get_innate_level(skill_id)
	if innate > get_chosen_level():
		return "Opens at level %d" % innate
	var requires: Dictionary = SkillCatalog.get_skill(skill_id)["requires"]
	for needed: StringName in requires:
		if get_skill_rank(needed) < int(requires[needed]):
			return "Needs %s %d" % [SkillCatalog.get_display_name(needed), int(requires[needed])]
	return "" if get_skill_points() > 0 else "No skill points"


## Buys the next rank with one point.
func learn_skill(skill_id: StringName) -> bool:
	if not get_skill_block(skill_id).is_empty():
		return false
	_skills.append(skill_id)
	return true


## Takes back the newest rank bought and returns its ID, or empty when none is.
func undo_last_skill() -> StringName:
	return _skills.pop_back() if not _skills.is_empty() else &""


## Learns the next recorded skills this level allows, in their recorded order, and
## returns how many. An entry that is not open yet waits, and so do those after it.
func replay_skills(recorded: Array[StringName]) -> int:
	var learned := 0
	while _skills.size() < recorded.size() and learn_skill(recorded[_skills.size()]):
		learned += 1
	return learned


func get_job_id() -> StringName:
	for choice in _choices:
		if choice.has("job_id"):
			return StringName(choice["job_id"])
	return JOB_NOVICE


## What this build is worth in a fight.
func get_stats() -> HeroStats:
	return HeroStats.from_points(
		get_attribute_points(ATTRIBUTE_MIGHT), get_attribute_points(ATTRIBUTE_VITALITY),
		get_attribute_points(ATTRIBUTE_INTELLECT), get_attribute_points(ATTRIBUTE_QUICKNESS)
	)


func get_max_health() -> int:
	return roundi(get_stats().max_health)


func get_choices() -> Array[Dictionary]:
	return _choices.duplicate(true)


func to_dict() -> Dictionary:
	return {
		"level": level,
		"experience": _experience,
		"choices": get_choices(),
		"skills": _skills.map(func(id: StringName) -> String: return String(id)),
	}


## A copy that keeps only chosen levels: unchosen pending levels and their XP
## are dropped, so a record never claims a level whose choice was not made.
func chosen_only() -> HeroProgression:
	if not has_pending_choice():
		return HeroProgression.from_dict(to_dict())
	var chosen := get_choices()
	return HeroProgression.from_dict({
		"level": chosen.size() + 1,
		"experience": xp_to_reach(chosen.size() + 1),
		"choices": chosen,
		"skills": to_dict()["skills"],
	})


static func from_dict(data: Variant) -> HeroProgression:
	if not data is Dictionary:
		return null
	var dictionary: Dictionary = data
	if dictionary.size() != 4 or not dictionary.has_all(["level", "experience", "choices", "skills"]):
		return null
	if not _is_nonnegative_integer(dictionary["experience"]):
		return null
	if not _is_positive_integer(dictionary["level"]):
		return null
	if not dictionary["choices"] is Array or not dictionary["skills"] is Array:
		return null

	var experience_value := int(dictionary["experience"])
	var expected_level := level_for_experience(experience_value)
	if int(dictionary["level"]) != expected_level:
		return null

	var choices_value: Array = dictionary["choices"]
	if choices_value.size() > expected_level - 1:
		return null
	var validated_choices: Array[Dictionary] = []
	for index in choices_value.size():
		var choice_value: Variant = choices_value[index]
		if not choice_value is Dictionary:
			return null
		var choice: Dictionary = choice_value
		if choice.size() != 2 or not choice.has("level"):
			return null
		if not _is_positive_integer(choice["level"]):
			return null
		if int(choice["level"]) != index + 2:
			return null
		var choice_level := index + 2
		if choice_level == ADVANCEMENT_LEVEL:
			if not choice.has("job_id") or not choice["job_id"] is String:
				return null
			var job_id := StringName(choice["job_id"])
			if not JOB_IDS.has(job_id):
				return null
			validated_choices.append({"level": choice_level, "job_id": String(job_id)})
		else:
			if not choice.has("attribute_id") or not choice["attribute_id"] is String:
				return null
			var attribute_id := StringName(choice["attribute_id"])
			if not ATTRIBUTE_IDS.has(attribute_id):
				return null
			validated_choices.append({
				"level": choice_level,
				"attribute_id": String(attribute_id),
			})

	var progression := new()
	progression._experience = experience_value
	progression._choices = validated_choices
	for value: Variant in dictionary["skills"]:
		if not value is String or not progression.learn_skill(StringName(value)):
			return null
	return progression


func get_attribute_points(attribute_id: StringName) -> int:
	var count := 0
	for choice in _choices:
		if choice.has("attribute_id") and StringName(choice["attribute_id"]) == attribute_id:
			count += 1
	return count


static func _is_nonnegative_integer(value: Variant) -> bool:
	if value is int:
		return value >= 0
	if value is float:
		return is_finite(value) and value >= 0.0 and value == floor(value)
	return false


static func _is_positive_integer(value: Variant) -> bool:
	return _is_nonnegative_integer(value) and value >= 1
