class_name RunSummary
extends RefCounted
## The short account of one run, read on arriving in the hub and again at the board.
## Plain data: the hub fills it in as the run ends, and nothing here is saved.

const OUTCOME_DEATH := &"death"
const OUTCOME_VICTORY := &"victory"

var outcome := OUTCOME_DEATH
var hero_name := ""
var job_name := ""
var level := 1
var cause := ""
var room_number := 0
var room_count := 0
var seconds := 0.0
## One per echo that came along: {name, job, level, survived, healing, casts}.
var echoes: Array[Dictionary] = []
## Human-readable things gained during the run.
var unlocked: Array[String] = []


func title() -> String:
	return "%s %s" % [hero_name.to_upper(), "CAME HOME" if outcome == OUTCOME_VICTORY else "FELL"]


func time_text() -> String:
	var whole := int(seconds)
	return "%d:%02d" % [floori(whole / 60.0), whole % 60]


func lines() -> Array[String]:
	var result: Array[String] = []
	var who := "Level %d %s" % [level, job_name] if not job_name.is_empty() else "Level %d, no job yet" % level
	if outcome == OUTCOME_VICTORY:
		result.append("%s went home from room %d of %d in %s." % [who, room_number, room_count, time_text()])
	else:
		var cause_part := "Killed by %s" % cause if not cause.is_empty() else "Fell"
		result.append("%s · %s in room %d of %d · %s" % [who, cause_part, room_number, room_count, time_text()])
	if echoes.is_empty():
		result.append("No echoes came along.")
	for echo in echoes:
		var did: Array[String] = []
		if int(echo["healing"]) > 0:
			did.append("healed %d" % int(echo["healing"]))
		if int(echo["casts"]) > 0:
			did.append("cast %d spell%s" % [int(echo["casts"]), "" if int(echo["casts"]) == 1 else "s"])
		if did.is_empty():
			did.append("fought beside you")
		result.append("%s · %s Lv %d · %s · %s" % [
			echo["name"], echo["job"], int(echo["level"]), ", ".join(did),
			"stood to the end" if bool(echo["survived"]) else "fell",
		])
	result.append("Unlocked: %s" % (", ".join(unlocked) if not unlocked.is_empty() else "nothing new"))
	return result


func text() -> String:
	var all: Array[String] = [title()]
	all.append_array(lines())
	return "\n".join(all)
