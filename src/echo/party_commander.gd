class_name PartyCommander
extends RefCounted


const ADDRESS_ALL := -1
## Seconds an echo picked by hand keeps hearing orders after the last one, so two
## orders in a row reach the same echo.
const RETURN_SECONDS := 4.0

var address := ADDRESS_ALL
var last_command := {}
var _return_left := 0.0


## Runs down the time a single echo stays addressed after an order.
func step(delta: float) -> void:
	if _return_left <= 0.0:
		return
	_return_left -= delta
	if _return_left <= 0.0:
		address = ADDRESS_ALL


func cycle_address(direction: int, echo_count: int) -> void:
	_return_left = 0.0
	if direction == 0 or echo_count <= 0:
		address = ADDRESS_ALL
		return
	var sequence_index := posmod(address + 1 + signi(direction), echo_count + 1)
	address = sequence_index - 1


func addressed(echoes: Array[EchoActor]) -> Array[EchoActor]:
	var result: Array[EchoActor] = []
	for echo in echoes:
		if not _is_commandable(echo):
			continue
		if address == ADDRESS_ALL or echo.slot_index == address:
			result.append(echo)
	return result


func focus(echoes: Array[EchoActor], target: Node2D) -> int:
	var command_address := address
	var accepted := 0
	for echo in addressed(echoes):
		if echo.command_focus(target):
			accepted += 1
	_record_command(command_address, "focus", _target_order(target))
	return accepted


func regroup(echoes: Array[EchoActor]) -> int:
	var command_address := address
	var targets := addressed(echoes)
	for echo in targets:
		echo.command_regroup()
	_record_command(command_address, "regroup", "")
	return targets.size()


func toggle_hold(echoes: Array[EchoActor]) -> bool:
	var command_address := address
	var targets := addressed(echoes)
	# One addressed echo toggles its own stance. All holds everyone unless
	# everyone already holds, in which case it releases everyone.
	var should_hold := targets.size() == 1 and not targets[0].is_holding_position
	if command_address == ADDRESS_ALL:
		should_hold = false
		for echo in targets:
			if not echo.is_holding_position:
				should_hold = true
				break
	for echo in targets:
		if echo.is_holding_position != should_hold:
			echo.toggle_hold_position()
	_record_command(command_address, "hold", "")
	return should_hold and not targets.is_empty()


## Cycles the strategy of the addressed echoes follow → press → keep_back → follow.
## Everyone addressed moves to the same next strategy: the one after the first
## addressed echo's own, so a mixed party converges. Selecting a strategy ends hold.
## Returns the strategy set, or &"" when no echo was addressed.
func cycle_strategy(echoes: Array[EchoActor]) -> StringName:
	var command_address := address
	var targets := addressed(echoes)
	var next := &""
	if not targets.is_empty():
		next = targets[0].next_strategy()
		for echo in targets:
			echo.set_strategy(next)
	_record_command(command_address, "strategy", String(next))
	return next


## Brings living echoes into a new room with the hero: standing at their follow
## anchors with no focus or regroup (their strategy, hold included, carries over
## with a fresh post), and the address back on All.
func arrive(echoes: Array[EchoActor], entry: Vector2) -> void:
	address = ADDRESS_ALL
	for echo in echoes:
		if not _is_commandable(echo):
			continue
		var slot := mini(echo.slot_index, EchoActor.FOLLOW_ANCHOR_OFFSETS.size() - 1)
		echo.position = entry + EchoActor.FOLLOW_ANCHOR_OFFSETS[slot]
		echo.velocity = Vector2.ZERO
		echo.focused_target = null
		echo.current_target = null
		echo.intent_target = null
		echo.reset_hold_post()
		echo.is_regrouping = false
		echo.current_intent = &"idle"


func address_label(echoes: Array[EchoActor]) -> String:
	if address == ADDRESS_ALL:
		return "All"
	for echo in echoes:
		if is_instance_valid(echo) and echo.slot_index == address:
			return "Echo %d · %s" % [address + 1, JobCatalog.get_display_name(echo.hero_record.replay_progression().get_job_id())]
	return "Echo %d" % (address + 1)


func on_echoes_changed(echo_count: int) -> void:
	if address < ADDRESS_ALL or address >= echo_count:
		address = ADDRESS_ALL


func _record_command(command_address: int, verb: String, target: String) -> void:
	last_command = {
		"tick": Engine.get_physics_frames(),
		"address": command_address,
		"verb": verb,
		"target": target,
	}
	if command_address != ADDRESS_ALL:
		_return_left = RETURN_SECONDS


func _target_order(target: Node2D) -> String:
	if not is_instance_valid(target):
		return ""
	var order: Variant = target.get("stable_spawn_order")
	return "" if order == null else str(order)


func _is_commandable(echo: EchoActor) -> bool:
	return (
		is_instance_valid(echo)
		and not echo.is_queued_for_deletion()
		and not echo.is_defeated
	)
