class_name PartyNeeds
extends RefCounted
## Pure coverage logic: which encounter needs a party covers. A member is named by a
## provider ID: a job's ID stands for that job in its starter set (the tags in
## JobCatalog), a weapon set's ID for its job wearing that set (the tags in
## EquipmentCatalog), because swapping a weapon can lose a job's interrupt. Holds no
## nodes and no state.


## The ID under which a job wearing `equipment` is counted. The Novice has no set.
static func provider_id(job_id: StringName, equipment: HeroEquipment) -> StringName:
	var set_id := equipment.get_weapon_set(job_id) if equipment != null else EquipmentCatalog.default_weapon_set(job_id)
	if set_id.is_empty() or set_id == EquipmentCatalog.default_weapon_set(job_id):
		return job_id
	return set_id


static func provides_of(member: StringName) -> Array:
	if EquipmentCatalog.WEAPON_SETS.has(member):
		return EquipmentCatalog.WEAPON_SETS[member]["provides"]
	return JobCatalog.get_provides(member)


## What the party panel names a member: its job, or its set when that is not the
## starter one.
static func member_label(member: StringName) -> String:
	if EquipmentCatalog.WEAPON_SETS.has(member):
		return EquipmentCatalog.get_display_name(member)
	return JobCatalog.get_display_name(member)


## Returns {"covered": {need: covering_job_id}, "uncovered": [need, ...]}.
## The first job in `job_ids` that provides a need is its covering job; empty
## job ids (no echo) are ignored. Result order follows `needs`.
static func evaluate(job_ids: Array, needs: Array) -> Dictionary:
	var covered := {}
	var uncovered: Array[StringName] = []
	for need_value: Variant in needs:
		var need := StringName(need_value)
		var covering_job := &""
		for job_value: Variant in job_ids:
			var job_id := StringName(job_value)
			if job_id.is_empty():
				continue
			if provides_of(job_id).has(need):
				covering_job = job_id
				break
		if covering_job.is_empty():
			uncovered.append(need)
		else:
			covered[need] = covering_job
	return {"covered": covered, "uncovered": uncovered}


static func covered(job_ids: Array, needs: Array) -> Dictionary:
	return evaluate(job_ids, needs)["covered"]


static func uncovered(job_ids: Array, needs: Array) -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(evaluate(job_ids, needs)["uncovered"])
	return result


## Choosable jobs that provide `need`, in level-3 choice order.
static func providers(need: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for job_id in HeroProgression.JOB_IDS:
		if JobCatalog.get_provides(job_id).has(need):
			result.append(job_id)
	return result


## Which of `uncovered_needs` a job would newly cover.
static func fills(job_id: StringName, uncovered_needs: Array, equipment: HeroEquipment = null) -> Array[StringName]:
	var result: Array[StringName] = []
	var provided := provides_of(provider_id(job_id, equipment))
	for need_value: Variant in uncovered_needs:
		if provided.has(StringName(need_value)):
			result.append(StringName(need_value))
	return result


static func need_label(need: StringName) -> String:
	return String(need).to_upper()


## Level-3 modal annotation, e.g. "Fills Trial need: SUSTAIN ★"; empty when the
## job covers none of the uncovered needs.
static func fill_annotation(job_id: StringName, uncovered_needs: Array, equipment: HeroEquipment = null) -> String:
	var labels: Array[String] = []
	for need in fills(job_id, uncovered_needs, equipment):
		labels.append(need_label(need))
	if labels.is_empty():
		return ""
	return "Fills Trial need: %s ★" % " · ".join(labels)


## Report line for an uncovered need, e.g. "Missing: SUSTAIN → Mender provides SUSTAIN".
static func missing_line(need: StringName, members: Array = []) -> String:
	var names: Array[String] = []
	for job_id in providers(need):
		names.append(JobCatalog.get_display_name(job_id))
	var label := need_label(need)
	if names.is_empty():
		return "Missing: %s → no job provides %s" % [label, label]
	return "Missing: %s → %s provides %s%s" % [label, " or ".join(names), label, _gave_up_note(need, members)]


## " · Greatsword does not; wear Sword and Lance or Sword and Shield" when a member's
## job would cover the need in another set, or "".
static func _gave_up_note(need: StringName, members: Array) -> String:
	var wearing: Array[String] = []
	var others: Array[String] = []
	for member_value: Variant in members:
		var member := StringName(member_value)
		if not EquipmentCatalog.WEAPON_SETS.has(member) or provides_of(member).has(need):
			continue
		var job_id: StringName = EquipmentCatalog.WEAPON_SETS[member]["job"]
		if not JobCatalog.get_provides(job_id).has(need):
			continue
		wearing.append(EquipmentCatalog.get_display_name(member))
		for set_id in EquipmentCatalog.weapon_sets_for_job(job_id):
			var name := EquipmentCatalog.get_display_name(set_id)
			if provides_of(set_id).has(need) and not others.has(name):
				others.append(name)
	if wearing.is_empty():
		return ""
	return " · %s does not; wear %s" % [" and ".join(wearing), " or ".join(others)]
