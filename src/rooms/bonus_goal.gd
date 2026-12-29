class_name BonusGoal
extends RefCounted
## An optional goal some rooms carry, picked by the run seed. Meeting it earns a
## better offer (see `RoomRewards`); missing it costs nothing. It starts pending
## and ends done or missed, and the HUD shows which.

const KIND_TIME := &"time"
const KIND_NO_FALL := &"no_fall"
const KIND_FEW_HITS := &"few_hits"
const KIND_BREAK_CASTS := &"break_casts"
const STATE_PENDING := &"pending"
const STATE_DONE := &"done"
const STATE_MISSED := &"missed"
## Share of rooms that carry a goal.
const CHANCE := 0.6
const HIT_LIMIT := 3
const CASTS_TO_BREAK := 2
const SEED_SALT := 0x0b0105

var kind := &""
var value := 0.0
var state := STATE_PENDING
## Live counts, set by the room runner every step.
var elapsed := 0.0
var hero_hits := 0
var echo_falls := 0
var casts_broken := 0


## The goal for a room, or null. The first room, the Trial and the arena have none.
static func pick(run_seed: int, index: int, room_id: StringName, echo_count: int) -> BonusGoal:
	if index <= 0 or RoomCatalog.get_kind(room_id) != RoomCatalog.KIND_COMBAT:
		return null
	var random := RandomNumberGenerator.new()
	random.seed = ((run_seed * 2654435761) ^ ((index + 5) * 40503) ^ SEED_SALT) & 0x7fffffff
	var roll := random.randf()
	var choice := random.randi()
	if roll >= CHANCE:
		return null
	var kinds: Array[StringName] = [KIND_FEW_HITS]
	var objective := RoomCatalog.get_objective_kind(room_id)
	if RoomCatalog.get_par(room_id) > 0.0 and objective != &"survive" and objective != &"defend":
		kinds.append(KIND_TIME)
	if echo_count > 0:
		kinds.append(KIND_NO_FALL)
	for enemy_id in RoomCatalog.enemy_ids(room_id):
		if RoomCatalog.CASTER_IDS.has(enemy_id):
			kinds.append(KIND_BREAK_CASTS)
			break
	var goal := BonusGoal.new()
	goal.kind = kinds[choice % kinds.size()]
	match goal.kind:
		KIND_TIME:
			goal.value = RoomCatalog.get_par(room_id)
		KIND_FEW_HITS:
			goal.value = HIT_LIMIT
		KIND_BREAK_CASTS:
			goal.value = CASTS_TO_BREAK
	return goal


## Equipment for the harder goals, a bigger offer for the rest.
func rewards_equipment() -> bool:
	return kind == KIND_FEW_HITS or kind == KIND_BREAK_CASTS


## Looks at the live counts. A goal that can no longer be met is missed at once; one
## that is met stays pending until the room ends, except casts, which count as done.
func update() -> void:
	if state != STATE_PENDING:
		return
	match kind:
		KIND_TIME:
			if elapsed > value:
				state = STATE_MISSED
		KIND_FEW_HITS:
			if hero_hits > int(value):
				state = STATE_MISSED
		KIND_NO_FALL:
			if echo_falls > 0:
				state = STATE_MISSED
		KIND_BREAK_CASTS:
			if casts_broken >= int(value):
				state = STATE_DONE


## The room is cleared: whatever has not failed was met.
func finish() -> void:
	update()
	if state != STATE_PENDING:
		return
	state = STATE_MISSED if kind == KIND_BREAK_CASTS else STATE_DONE


func is_done() -> bool:
	return state == STATE_DONE


func get_text() -> String:
	var goal := ""
	match kind:
		KIND_TIME:
			goal = "Clear in under %d s" % int(value)
		KIND_NO_FALL:
			goal = "No echo falls"
		KIND_FEW_HITS:
			goal = "Take at most %d hits" % int(value)
		KIND_BREAK_CASTS:
			goal = "Break %d casts" % int(value)
	var mark := ""
	match state:
		STATE_DONE:
			mark = " ✓ done"
		STATE_MISSED:
			mark = " ✗ missed"
		_:
			match kind:
				KIND_FEW_HITS:
					mark = " (%d)" % hero_hits
				KIND_BREAK_CASTS:
					mark = " (%d)" % casts_broken
				KIND_TIME:
					mark = " (%d s)" % int(elapsed)
	return "Bonus: " + goal + mark


func _mcp_state() -> Dictionary:
	return {"kind": String(kind), "value": value, "state": String(state), "text": get_text()}
