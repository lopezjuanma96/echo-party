class_name PartyStrip
extends Control
## The command recipient is independent of strategy, focus and tactical intent.
const GOLD := Color("ffe376")
const GLASS := Color("4ce2dc")
const STEEL := Color("adc7dc")
const IVORY := Color("fff4d6")
const TRACK := Color("343451")
const ROW := 31
## Height of the line that says who hears the next order.
const ORDERS := 27
const WIDTH := 238
const ACK_SECONDS := 1.8

var recipient := PartyCommander.ADDRESS_ALL
var acknowledgement := ""
var causes := {}
var strategies: Array[StringName] = []
var _ack_left := 0.0
var _defeat_left := 0.0
var _full := false
var _portraits: Array[CourtIcon] = []
var _main: Node
var _rows := 0
## With no echo in the party there is nobody to order, so no order controls show.
var _solo := false
var _short_run := ""
## Every string and mark of the last draw; `HudLedger` lets a test measure them.
var ledger := HudLedger.new()


func _ready() -> void:
	for slot in 3:
		var portrait := CourtIcon.new()
		portrait.size = Vector2.ONE * (42 if slot == 0 else 32)
		add_child(portrait)
		_portraits.append(portrait)


func reset() -> void:
	causes.clear()
	_defeat_left = 0
	acknowledgement = ""


func acknowledge(command: Dictionary, action: String) -> void:
	var slot := int(command.address)
	var who := "All" if slot < 0 else str(slot + 1)
	acknowledgement = "%s %s" % [who, action]
	_ack_left = ACK_SECONDS


func on_damage(enemy_id: StringName, target: Node, amount: float) -> void:
	if amount > 0 and target is EchoActor and target.is_defeated:
		causes[target.slot_index] = String(enemy_id).capitalize()
		_defeat_left = 4.0


func refresh(main: Node, full: bool, delta: float) -> void:
	_main = main
	_full = full
	_short_run = main.run_value.text if main.run_value.text.length() < 11 else ""
	main.run_value.visible = full and _short_run.is_empty()
	recipient = main.party_commander.address
	_ack_left -= delta
	_defeat_left -= delta
	if _ack_left <= 0.0:
		acknowledgement = ""
	_rows = mini(main.party_slots, 2)
	if (_defeat_left <= 0 and not main.echoes.is_empty()
			and main._defeated_echo_slots.size() == main.echoes.size()):
		_rows = 0
	_solo = main.echoes.is_empty()
	if _solo:
		_rows = 0
	_portraits[0].visible = not full
	_portraits[0].present(main.player.job_id)
	strategies.clear()
	for slot in 2:
		var actor: EchoActor = main.echoes[slot] if slot < main.echoes.size() else null
		_portraits[slot + 1].visible = not full and is_instance_valid(actor)
		if is_instance_valid(actor):
			_portraits[slot + 1].present(actor.job_id, true)
			strategies.append(strategy(actor))
		else:
			strategies.append(&"")
	custom_minimum_size = Vector2(WIDTH, 24 if full else (89 + _rows * ROW - (ORDERS if _solo else 0)))
	if not acknowledgement.is_empty():
		custom_minimum_size.y += 22
	queue_redraw()


static func strategy(actor: EchoActor) -> StringName:
	var value := actor.get_command_status()
	# Focus and regroup are orders, not new movement strategies.
	return &"follow" if value in [&"focus", &"regroup"] else value


func _text(x: float, y: float, value: String, color: Color, pixels := 15, room := -1.0) -> float:
	return ledger.text(self, Vector2(x, y), value, color, pixels, room)


func _bar(rect: Rect2, fraction: float, color: Color) -> void:
	ledger.mark(rect, "bar")
	draw_rect(rect, TRACK)
	rect.size.x = roundf(rect.size.x * fraction)
	draw_rect(rect, color)


func _draw() -> void:
	ledger.clear()
	if _main == null:
		return
	var y := 0 if _full else 43
	if _solo:
		y -= ORDERS
	else:
		_text(1, y + 17, "%s orders" % InputPrompt.by_device("Wheel ·", "D-pad ·"), STEEL, 14, 105.0)
	for index in (0 if _solo else 3):
		var slot := index - 1
		var active := recipient == slot
		var enabled: bool = slot == -1 or (slot < _main.echoes.size() and is_instance_valid(_main.echoes[slot]))
		var rect := Rect2(109 + index * 42, y, 36 if slot == -1 else 24, 24)
		ledger.mark(rect, "order chip")
		EchoStatusOverlay.draw_number(self, rect, "All" if slot == -1 else str(index), active, enabled)
	if not acknowledgement.is_empty():
		_text(2, y + 41, acknowledgement, GOLD, 14, size.x - 2)
		y += 22
	if _full:
		_text(257, 18, _short_run, GOLD, 14)
		return
	var hero: HeroActor = _main.player
	var progress: HeroProgression = _main.progression
	_portraits[0].position = Vector2(-5, -4)
	var hp := "%d/%d HP" % [ceili(hero.health), hero.max_health]
	var hp_width := ledger.text_right(self, WIDTH, 16, hp, IVORY, 15, 100.0)
	_text(40, 16, "%s Lv %d" % [JobCatalog.get_display_name(hero.job_id), progress.level], GOLD, 14,
		WIDTH - hp_width - 6 - 40)
	_bar(Rect2(40, 22, WIDTH - 40, 9), hero.health / hero.max_health, Color("e64345"))
	_bar(Rect2(40, 34, WIDTH - 40, 3), float(progress.get_experience_into_level())
		/ progress.get_experience_to_next_level(), GLASS)
	for slot in _rows:
		_draw_echo(slot, y + 27 + slot * ROW)
	var room: RoomRunner = _main.room_runner
	var status := "Open arena"
	if room.room_id != RoomCatalog.ARENA_ROOM_ID:
		status = "%s %d/%d" % [ZoneCatalog.get_short_name(room.zone_id), RunPlan.slot_at(maxi(room.index, 0)) + 1, ZoneCatalog.ROOMS_PER_ZONE]
		status += " · Exit open " + room.exit_arrow() if room.is_exit_open() else " · Exit locked"
		if not _main._loot_pickups.is_empty():
			status += " · Loot"
	elif _main.trial_banner.visible or _main.encounter_director.state == EncounterDirector.STATE_ACTIVE:
		status = "Trial"
	_text(1, size.y - 3, status, GOLD, 14, size.x - 1)


func _draw_echo(slot: int, y: int) -> void:
	var active := recipient in [slot, PartyCommander.ADDRESS_ALL]
	var actor: EchoActor = _main.echoes[slot] if slot < _main.echoes.size() else null
	var live := is_instance_valid(actor) and not strategies[slot].is_empty()
	ledger.mark(Rect2(0, y + 3, 23, 23), "slot number")
	EchoStatusOverlay.draw_number(self, Rect2(0, y + 3, 23, 23), str(slot + 1), active and live, live)
	if not live:
		var fallen: bool = _main._defeated_echo_slots.has(slot)
		var line := "Defeated" if fallen else "Empty slot"
		if causes.has(slot):
			line += " · " + causes[slot]
		_text(32, y + 20, line, STEEL, 15, WIDTH - 32)
		return
	_portraits[slot + 1].position = Vector2(24, y - 1)
	var fraction := actor.health / actor.max_health
	_text(58, y + 15, "%d/%d" % [ceili(actor.health), actor.max_health], IVORY, 14)
	_bar(Rect2(58, y + 20, 70, 5), fraction, EchoStatusOverlay.health_color(fraction))
	var value := strategies[slot]
	var color := GOLD if value == &"hold" else GLASS
	draw_strategy(self, Vector2(142, y + 12), value, color)
	ledger.mark(Rect2(137, y + 6, 11, 12), "strategy mark")
	_text(154, y + 16, String(value).replace("_", " ").to_upper(), color, 14, WIDTH - 154)
	if is_instance_valid(actor.focused_target):
		_text(146, y + 30, "› " + String(actor.focused_target.get("enemy_id")).capitalize(), Color("c9a1ff"),
			HudLedger.MIN_PIXELS, WIDTH - 146)


static func draw_strategy(canvas: Control, center: Vector2, value: StringName, color: Color) -> void:
	match value:
		&"hold":
			for x in [-5, 2]:
				canvas.draw_rect(Rect2(center + Vector2(x, -6), Vector2(3, 12)), color)
		&"press", &"keep_back":
			var dir := Vector2.RIGHT if value == &"press" else Vector2.LEFT
			for x in [-3, 3]:
				var tip := center + Vector2(x, 0) + dir * 2
				for sign_y in [-1, 1]:
					canvas.draw_line(tip, tip - dir * 4 + Vector2(0, 5 * sign_y), color, 2)
		_:
			for x in [-5, 0, 5]:
				canvas.draw_rect(Rect2(center + Vector2(x - 1, -2), Vector2(3, 4)), color)
