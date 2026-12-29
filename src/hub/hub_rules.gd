class_name HubRules
extends RefCounted
## What the hub shows and allows, as plain rules over the save's data: which
## stations exist, whether the Gate is open, and what the party covers. Nothing here
## touches a node, a file or a random number.

const STATION_GATE := &"gate"
const STATION_STONES := &"echo_stones"
const STATION_ARMOURY := &"armoury"
const STATION_DUMMY := &"dummy"
const STATION_PEDESTAL := &"pedestal"
const STATION_BOARD := &"board"
## Levels the pedestal lends, one per spell slot that opens.
const LEND_LEVELS: Array[int] = [3, 6, 9, 12]


## A save with no hero in it yet: the first visit, or a first hero who left no echo.
static func is_first_visit(roster: Roster) -> bool:
	return roster.party.is_empty() and roster.memorial.is_empty() and roster.candidate == null


## Stations that exist now. A new player sees only what works: the Gate, the
## Armoury, the dummy and the pedestal. The Echo Stones wait for a hero to place and
## the board waits for a run to read.
static func stations(roster: Roster, has_summary: bool) -> Array[StringName]:
	var shown: Array[StringName] = [STATION_GATE, STATION_ARMOURY, STATION_DUMMY, STATION_PEDESTAL]
	if not is_first_visit(roster):
		shown.append(STATION_STONES)
	if has_summary:
		shown.append(STATION_BOARD)
	return shown


## {open, reason, zone, trial, needs: [{need, label, covered, by}], missing: []}
## for the Gate sign. The Gate is shut only while a fallen hero has no place.
static func gate(roster: Roster, encounter_id: StringName) -> Dictionary:
	var needs := EncounterCatalog.get_needs(encounter_id)
	var coverage := party_coverage(roster.party, needs)
	var reason := ""
	if roster.candidate != null:
		reason = "%s still needs a place. See the Echo Stones." % roster.candidate.display_name
	var rows: Array[Dictionary] = []
	var missing: Array[String] = []
	for need_value: Variant in needs:
		var need := StringName(need_value)
		var by: String = coverage["covered"].get(need, "")
		rows.append({"need": need, "label": EquipmentText.need_name(need), "covered": not by.is_empty(), "by": by})
		if by.is_empty():
			missing.append(PartyNeeds.missing_line(need))
	return {
		"open": reason.is_empty(),
		"reason": reason,
		"zone": ZoneCatalog.get_display_name(ZoneCatalog.order()[0]),
		"trial": EncounterCatalog.get_display_name(encounter_id),
		"trial_level": EncounterCatalog.get_trigger_level(encounter_id),
		"needs": rows,
		"missing": missing,
	}


## Which of `needs` the party's echoes cover, counting each echo's chosen weapon set
## for its job, because a set names the needs it covers. {covered: {need: "Name"}}.
static func party_coverage(party: Array[HeroRecord], needs: Array) -> Dictionary:
	var covered := {}
	for need_value: Variant in needs:
		var need := StringName(need_value)
		for record in party:
			if _provides(record).has(need):
				covered[need] = record.display_name
				break
	return {"covered": covered}


static func _provides(record: HeroRecord) -> Array:
	var job_id := record.replay_progression().get_job_id()
	var set_id := record.get_equipment().get_weapon_set(job_id)
	if set_id.is_empty():
		return JobCatalog.get_provides(job_id)
	return EquipmentCatalog.WEAPON_SETS[set_id].get("provides", [])


## The words under the Gate: one line each for the Trial, the needs and the state.
static func gate_text(info: Dictionary) -> String:
	var lines: Array[String] = ["%s · %s Trial, Lv %d" % [info["zone"], info["trial"], int(info["trial_level"])]]
	var marks: Array[String] = []
	for row: Dictionary in info["needs"]:
		marks.append(("✓ %s (%s)" % [row["label"], row["by"]]) if row["covered"] else ("✗ %s" % row["label"]))
	lines.append("The Trial tests: " + ("  ".join(marks) if not marks.is_empty() else "none"))
	if not info["missing"].is_empty():
		lines.append("Your job can cover a ✗, and you may go without. Nothing here is required.")
	lines.append("Open — step through." if info["open"] else "Shut: %s" % info["reason"])
	return "\n".join(lines)
