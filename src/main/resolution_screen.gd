class_name ResolutionScreen
extends Control
## Roster resolution UI shown between runs. It only reads and drives the
## `Roster` it is given; the Echo Anchor count it spends is reported back through
## `resolved`. Keys are modal-only (the tree is paused while it is open).

signal resolved(anchors_left: int)
## A move or discard was committed. Main saves the open resolution.
signal roster_changed
## The player asked to leave for the title. Main saves, then changes scene.
signal title_requested
## In the hub the screen is a station, not a gate: leaving it is always allowed and
## starts nothing.
signal closed

const MAX_ROWS := 5
const ROW_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]
const RESULT_IGNORED := &"ignored"
const RESULT_REJECTED := &"rejected"
const RESULT_SELECTED := &"selected"
const RESULT_DESELECTED := &"deselected"
const RESULT_PENDING := &"pending"
const RESULT_COMMITTED := &"committed"
const KIND_MOVE := &"move"
const KIND_DISCARD := &"discard"
const Card := preload("res://src/main/resolution_card.gd")
const ICONS := "res://assets/art/roster_icons.png"
const ICON_FRAMES := {&"anchor": 0, &"interrupt": 1, &"area": 2, &"sustain": 3, &"range": 4}
## Clicks and keys are ignored until every combat input is up and this long has
## passed, so the rapid attack clicks of a death cannot land on a row.
const INPUT_GUARD_SECONDS := 0.4
const COMBAT_ACTIONS: Array[StringName] = [
	&"basic_attack", &"secondary_attack", &"dodge", &"use_item", &"echo_focus",
	&"spell_1", &"spell_2", &"spell_3", &"spell_4",
]
const CAUSE_LABELS := {
	&"slinger": "Slinger dart",
	&"hexcaller": "Hexcaller field",
	&"brute": "Brute slam",
	&"skitter": "Skitter bite",
	&"drifter": "Drifter contact",
	&"shieldbearer": "Shieldbearer bash",
	&"cinderling": "Cinderling burst",
	&"burrower": "Burrower eruption",
	&"twin_wisp": "Twin Wisp sting",
}

@onready var needs_box: HBoxContainer = $Center/Panel/Margin/Content/Strip/Needs
@onready var title_label: Label = $Center/Panel/Margin/Content/Title
@onready var summary_label: Label = $Center/Panel/Margin/Content/Summary
@onready var trial_label: Label = $Center/Panel/Margin/Content/Strip/Trial
@onready var details_button: Button = $Center/Panel/Margin/Content/Strip/Details
@onready var notes_row: Control = $Center/Panel/Margin/Content/Notes
@onready var missing_label: Label = $Center/Panel/Margin/Content/Notes/Missing
@onready var capacity_label: Label = $Center/Panel/Margin/Content/Notes/Unlock
@onready var details_label: Label = $Center/Panel/Margin/Content/DetailsLine
@onready var outcome_label: Label = $Center/Panel/Margin/Content/Outcome
@onready var title_button: Button = $Center/Panel/Margin/Content/Buttons/Title
@onready var discard_box: Control = $Center/Panel/Margin/Content/Buttons/DiscardBox
@onready var discard_button: Button = $Center/Panel/Margin/Content/Buttons/DiscardBox/Discard
@onready var discard_note: Label = $Center/Panel/Margin/Content/Buttons/DiscardBox/DiscardNote
@onready var confirm_button: Button = $Center/Panel/Margin/Content/Buttons/Confirm
@onready var cancel_button: Button = $Center/Panel/Margin/Content/Buttons/Cancel
@onready var start_button: Button = $Center/Panel/Margin/Content/Buttons/Start
@onready var panel: Control = $Center/Panel
@onready var row_buttons: Array[Card] = [
	$Center/Panel/Margin/Content/Rows/Row1,
	$Center/Panel/Margin/Content/Rows/Row2,
	$Center/Panel/Margin/Content/Rows/Row3,
	$Center/Panel/Margin/Content/Rows/Row4,
	$Center/Panel/Margin/Content/Rows/Row5,
]

var roster: Roster
var anchors := 0
var _context := {}
var _row_locations: Array[Dictionary] = []
var _selected := {}
var _pending := {}
var _outcome_text := ""
var _coverage := ""
var _needs: Array = []
var _need_marks: Array[Label] = []
var _details_open := false
var _guard_left := 0.0
var hub_mode := false
var _prompt_revision := -1


func _ready() -> void:
	title_label.draw.connect(_draw_trim)
	for index in row_buttons.size():
		row_buttons[index].pressed.connect(_on_row_pressed.bind(index))
	discard_button.pressed.connect(_guarded.bind(discard))
	confirm_button.pressed.connect(_guarded.bind(confirm))
	cancel_button.pressed.connect(_guarded.bind(cancel))
	start_button.pressed.connect(_guarded.bind(start))
	title_button.pressed.connect(_guarded.bind(request_title))
	details_button.pressed.connect(_guarded.bind(toggle_details))


func _process(delta: float) -> void:
	if visible and _prompt_revision != InputPrompt.revision:
		_refresh()
		_sync_focus()
	if _guard_left <= 0.0:
		return
	if combat_input_held():
		_guard_left = INPUT_GUARD_SECONDS
	else:
		_guard_left = maxf(_guard_left - delta, 0.0)


## True while a combat input is down, e.g. the attack button of the fight that
## just ended.
static func combat_input_held() -> bool:
	for action in COMBAT_ACTIONS:
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			return true
	return false


## False for the first moments after the screen opens and while a combat input
## is still held. Mouse and key handlers ignore input until then; the direct
## API (`select_row`, `discard`, `start`) is not gated.
func input_ready() -> bool:
	return _guard_left <= 0.0


## Tests and scenarios skip the guard.
func end_input_guard() -> void:
	_guard_left = 0.0


## `new_context` keys (all optional): `anchors`, `encounter_id`, `unlocks`,
## `trial_clears`, `title`, `summary`, `waiting_summary` (shown instead while the fallen
## hero has no place), `candidate_note`.
func present(new_roster: Roster, new_context: Dictionary = {}) -> void:
	roster = new_roster
	_context = new_context.duplicate(true)
	anchors = maxi(int(_context.get("anchors", 0)), 0)
	hub_mode = bool(_context.get("hub", false))
	_selected = {}
	_pending = {}
	_guard_left = INPUT_GUARD_SECONDS
	if roster.candidate != null:
		if _zones_full():
			_outcome_text = "Both zones are full, so placing %s replaces a hero for good.\nPick %s, then pick who to replace." % [
				roster.candidate.display_name, roster.candidate.display_name,
			]
		else:
			_outcome_text = "Pick %s, then pick where it goes." % roster.candidate.display_name
	else:
		_outcome_text = "Nothing to place. Pick a hero, then another to swap them."
	_build_trial()
	show()
	_refresh()
	_sync_focus()


func select_row(zone: StringName, index: int) -> StringName:
	if not visible or roster == null:
		return RESULT_IGNORED
	var location := {"zone": zone, "index": index}
	if _row_index_of(location) < 0:
		return RESULT_IGNORED
	if not _pending.is_empty():
		if _pending["kind"] == KIND_MOVE and _same_location(_pending["dest"], location):
			return confirm()
		_pending = {}
	if _selected.is_empty():
		var record := _record_at(location)
		if record == null:
			_set_outcome("That slot is empty. Pick a hero to move first.")
			return RESULT_REJECTED
		_selected = location
		_set_outcome(_moving_text(record, location))
		return RESULT_SELECTED
	if _same_location(_selected, location):
		_selected = {}
		_set_outcome("Selection cancelled.")
		return RESULT_DESELECTED
	if zone == Roster.ZONE_CANDIDATE:
		var candidate_record := _record_at(location)
		if candidate_record == null:
			_set_outcome("There is no candidate. The candidate row cannot be a destination.")
			return RESULT_REJECTED
		_selected = location
		_set_outcome(_moving_text(candidate_record, location))
		return RESULT_SELECTED
	return _try_move(_selected, location)


## Commits the pending loss or discard (the second confirming press).
func confirm() -> StringName:
	if not visible or _pending.is_empty():
		return RESULT_IGNORED
	var pending := _pending
	_pending = {}
	if pending["kind"] == KIND_DISCARD:
		return _commit_discard()
	var result := roster.move(pending["source"], pending["dest"])
	if not bool(result["ok"]):
		_set_outcome("Cannot move: %s" % String(result["reason"]))
		return RESULT_REJECTED
	_selected = {}
	_set_outcome("Done: %s" % String(pending["text"]))
	roster_changed.emit()
	return RESULT_COMMITTED


## First press arms the discard; the second press (or Confirm) spends the Anchor.
func discard() -> StringName:
	if not visible or roster == null:
		return RESULT_IGNORED
	if roster.candidate == null:
		_set_outcome("There is no fallen hero to discard.")
		return RESULT_IGNORED
	if anchors <= 0:
		_set_outcome(
			"Discarding %s needs an Echo Anchor, and you hold none. Clear a Trial to earn one."
			% roster.candidate.display_name
		)
		return RESULT_REJECTED
	if not _pending.is_empty() and _pending["kind"] == KIND_DISCARD:
		return confirm()
	_selected = {}
	_pending = {"kind": KIND_DISCARD, "lost_name": roster.candidate.display_name}
	_set_outcome(
		"Spend 1 Echo Anchor and discard %s for good?\nPress %s again or %s to confirm, %s to cancel."
		% [roster.candidate.display_name, InputPrompt.by_device("X", "X"), InputPrompt.by_device("Enter", "Start"), InputPrompt.by_device("Esc", "B")]
	)
	return RESULT_PENDING


func cancel() -> bool:
	if not visible or (_selected.is_empty() and _pending.is_empty()):
		return false
	_selected = {}
	_pending = {}
	_set_outcome("Selection cancelled.")
	return true


## Leaves for the title with the decision still open. Main saves the current
## roster and Anchors (pending stays set) before it changes scene.
func request_title() -> bool:
	if not visible or roster == null:
		return false
	_selected = {}
	_pending = {}
	title_requested.emit()
	return true


func toggle_details() -> void:
	_details_open = not _details_open
	_refresh()


func can_start() -> bool:
	return visible and roster != null and roster.candidate == null


## A controller needs something focused the moment the screen opens.
func start() -> bool:
	if hub_mode and visible:
		_selected = {}
		_pending = {}
		hide()
		closed.emit()
		return true
	if not can_start():
		if visible:
			_set_outcome("Place or discard the fallen hero before starting the run.")
		return false
	_selected = {}
	_pending = {}
	_guard_left = 0.0
	hide()
	resolved.emit(anchors)
	return true


func get_text() -> String:
	var lines: Array[String] = [title_label.text, summary_label.text]
	for index in _row_locations.size():
		lines.append(row_buttons[index].full_text())
	lines.append_array([
		outcome_label.text,
		trial_label.text,
		_coverage,
		missing_label.text,
		discard_button.text,
		discard_note.text,
		capacity_label.text,
	])
	return "\n".join(lines)


func get_row_text(row_index: int) -> String:
	if row_index < 0 or row_index >= _row_locations.size():
		return ""
	return row_buttons[row_index].full_text()


func get_coverage_text() -> String:
	return _coverage


func get_outcome_text() -> String:
	return outcome_label.text


## Enter keeps meaning "confirm or start", not "press the focused button" (that is
## the controller's A), so it is taken before the focused button can use it.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_unhandled_input(event)


## With a pad the buttons take focus, so the D-pad and A work them; with a mouse and
## keyboard they stay unfocused so Enter and the number keys keep their own meaning.
func _sync_focus() -> void:
	_prompt_revision = InputPrompt.revision
	var pad := InputPrompt.device == InputPrompt.Device.GAMEPAD
	var controls: Array[Button] = [details_button, title_button, discard_button, confirm_button, cancel_button, start_button]
	controls.append_array(row_buttons)
	for button in controls:
		button.focus_mode = Control.FOCUS_ALL if pad else Control.FOCUS_NONE
	if not pad:
		var owner := get_viewport().gui_get_focus_owner()
		if owner != null and is_ancestor_of(owner):
			owner.release_focus()
	elif visible and not (get_viewport().gui_get_focus_owner() != null and is_ancestor_of(get_viewport().gui_get_focus_owner())):
		row_buttons[0].grab_focus()


## Pad buttons: B cancels like Esc, X discards, Y shows details, Start confirms or
## starts. A and the D-pad act through focus.
func _pad_input(event: InputEvent) -> bool:
	var pad := event as InputEventJoypadButton
	if pad == null or not pad.pressed:
		return false
	match pad.button_index:
		JOY_BUTTON_B:
			if not cancel():
				if hub_mode:
					start()
				else:
					request_title()
		JOY_BUTTON_X:
			discard()
		JOY_BUTTON_Y:
			toggle_details()
		JOY_BUTTON_START:
			if not _pending.is_empty():
				confirm()
			else:
				start()
		_:
			return false
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not input_ready():
		return
	if _pad_input(event):
		_refresh()
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var handled := true
	var row_slot := ROW_KEYS.find(key.physical_keycode)
	if row_slot >= 0:
		if row_slot < _row_locations.size():
			_press_row(row_slot)
	elif key.physical_keycode == KEY_ESCAPE:
		# A selection or pending loss is cancelled first; Esc on an idle
		# screen leaves for the title.
		if not cancel():
			if hub_mode:
				start()
			else:
				request_title()
	elif key.physical_keycode == KEY_BACKSPACE:
		cancel()
	elif key.physical_keycode == KEY_T:
		request_title()
	elif key.physical_keycode == KEY_D:
		toggle_details()
	elif key.physical_keycode == KEY_X:
		discard()
	elif key.physical_keycode == KEY_ENTER or key.physical_keycode == KEY_KP_ENTER:
		if not _pending.is_empty():
			confirm()
		else:
			start()
	else:
		handled = false
	if handled:
		_refresh()
		get_viewport().set_input_as_handled()


func _on_row_pressed(row_index: int) -> void:
	if not input_ready():
		return
	_press_row(row_index)
	_refresh()


## Runs a button's action once the screen accepts input.
func _guarded(action: Callable) -> void:
	if not input_ready():
		return
	action.call()
	_refresh()


func _press_row(row_index: int) -> void:
	if row_index < 0 or row_index >= _row_locations.size():
		return
	var location := _row_locations[row_index]
	select_row(StringName(location["zone"]), int(location["index"]))


func _moving_text(record: HeroRecord, location: Dictionary) -> String:
	if StringName(location["zone"]) == Roster.ZONE_CANDIDATE and _zones_full():
		return "Moving %s. Both zones are full: the hero in the slot you pick is lost for good (%s cancels)." % [record.display_name, InputPrompt.by_device("Esc", "B")]
	return "Moving %s. Pick a destination (%s cancels)." % [record.display_name, InputPrompt.by_device("Esc", "B")]


func _zones_full() -> bool:
	return (
		roster.party.size() >= roster.get_party_slots()
		and roster.memorial.size() >= roster.get_memorial_slots()
	)


func _try_move(source: Dictionary, dest: Dictionary) -> StringName:
	var preview := roster.preview(source, dest)
	if not bool(preview["ok"]):
		_set_outcome("Cannot move: %s" % String(preview["reason"]))
		return RESULT_REJECTED
	var lost_id := String(preview["lost_id"])
	var text := _describe_move(source, dest, lost_id)
	if not lost_id.is_empty():
		_pending = {
			"kind": KIND_MOVE,
			"source": source,
			"dest": dest,
			"text": text,
			"lost_id": lost_id,
			"lost_name": _name_for_id(lost_id),
		}
		_set_outcome(
			"%s — %s will be lost for good.\nPress the same row again or %s to confirm, %s to cancel."
			% [text, _pending["lost_name"], InputPrompt.by_device("Enter", "Start"), InputPrompt.by_device("Esc", "B")]
		)
		return RESULT_PENDING
	var result := roster.move(source, dest)
	if not bool(result["ok"]):
		_set_outcome("Cannot move: %s" % String(result["reason"]))
		return RESULT_REJECTED
	_selected = {}
	_set_outcome("Done: %s" % text)
	roster_changed.emit()
	return RESULT_COMMITTED


func _commit_discard() -> StringName:
	var hero_name := roster.candidate.display_name if roster.candidate != null else ""
	var result := roster.discard_candidate(anchors)
	if not bool(result["ok"]):
		_set_outcome("Cannot discard: %s" % String(result["reason"]))
		return RESULT_REJECTED
	anchors = int(result["anchors_left"])
	_selected = {}
	_set_outcome("%s was discarded. 1 Echo Anchor spent." % hero_name)
	roster_changed.emit()
	return RESULT_COMMITTED


func _describe_move(source: Dictionary, dest: Dictionary, lost_id: String) -> String:
	var mover := _record_at(source)
	var occupant := _record_at(dest)
	var parts: Array[String] = ["%s → %s" % [mover.display_name, _place_label(dest)]]
	if occupant != null:
		if occupant.runtime_id == lost_id:
			parts.append("%s → LOST" % occupant.display_name)
		elif StringName(source["zone"]) == Roster.ZONE_CANDIDATE:
			parts.append("%s → %s" % [
				occupant.display_name,
				_place_label({"zone": Roster.ZONE_MEMORIAL, "index": roster.memorial.size()}),
			])
		else:
			parts.append("%s → %s" % [occupant.display_name, _place_label(source)])
	return " · ".join(parts)


func _place_label(location: Dictionary) -> String:
	var zone := StringName(location["zone"])
	var index := int(location["index"])
	if zone == Roster.ZONE_CANDIDATE:
		return "Candidate"
	var records := roster.party if zone == Roster.ZONE_PARTY else roster.memorial
	return "%s %d" % ["Party" if zone == Roster.ZONE_PARTY else "Memorial", mini(index, records.size()) + 1]


func _name_for_id(runtime_id: String) -> String:
	for record: HeroRecord in roster.party + roster.memorial:
		if record.runtime_id == runtime_id:
			return record.display_name
	return runtime_id


func _record_at(location: Dictionary) -> HeroRecord:
	var zone := StringName(location["zone"])
	var index := int(location["index"])
	if zone == Roster.ZONE_CANDIDATE:
		return roster.candidate if index == 0 else null
	var records := roster.party if zone == Roster.ZONE_PARTY else roster.memorial
	return records[index] if index >= 0 and index < records.size() else null


func _same_location(a: Dictionary, b: Dictionary) -> bool:
	return StringName(a["zone"]) == StringName(b["zone"]) and int(a["index"]) == int(b["index"])


func _row_index_of(location: Dictionary) -> int:
	for index in _row_locations.size():
		if _same_location(_row_locations[index], location):
			return index
	return -1


func _set_outcome(text: String) -> void:
	_outcome_text = text
	_refresh()


func _refresh() -> void:
	if roster == null:
		return
	_rebuild_row_locations()
	title_label.text = String(_context.get("title", "ROSTER RESOLUTION"))
	var summary := String(_context.get("summary", ""))
	if roster.candidate != null:
		summary = String(_context.get("waiting_summary", summary))
	summary_label.text = summary
	summary_label.visible = not summary_label.text.is_empty()
	for index in row_buttons.size():
		var button := row_buttons[index]
		button.visible = index < _row_locations.size()
		if button.visible:
			_refresh_row(index)
	outcome_label.text = _outcome_text
	var warning := not _pending.is_empty()
	outcome_label.theme_type_variation = &"LossNotice" if warning else &"Notice"
	if warning:
		var is_discard: bool = _pending["kind"] == KIND_DISCARD
		confirm_button.text = "%s %s" % ["Confirm discard" if is_discard else "Confirm loss", InputPrompt.by_device("[Enter]", "(Start)")]
	_refresh_coverage()
	_refresh_discard()
	details_button.text = "%s %s" % ["Hide details" if _details_open else "Details", InputPrompt.by_device("[D]", "(Y)")]
	cancel_button.text = "Cancel %s" % InputPrompt.by_device("[Esc]", "(B)")
	details_label.visible = _details_open
	details_label.text = _coverage
	capacity_label.text = ""
	var clears := int(_context.get("trial_clears", 0))
	var unlocks: Array = _context.get("unlocks", [])
	if not RosterCapacity.next_unlock(unlocks, clears).is_empty():
		capacity_label.text = RosterCapacity.hint_text(unlocks, clears)
	notes_row.visible = not missing_label.text.is_empty() or not capacity_label.text.is_empty()
	confirm_button.visible = warning
	cancel_button.disabled = _selected.is_empty() and _pending.is_empty()
	start_button.disabled = roster.candidate != null and not hub_mode
	start_button.text = "Start run %s" % InputPrompt.by_device("[Enter]", "(Start)") if roster.candidate == null else "Place hero first"
	if hub_mode:
		start_button.text = "Back to the hub %s" % InputPrompt.by_device("[Enter]", "(B)")


## The Discard button carries its cost, the Anchor count and the hero it is for;
## when no Anchor is held the note under it says where to get one.
func _refresh_discard() -> void:
	var candidate := roster.candidate
	discard_box.visible = candidate != null and _pending.is_empty()
	if candidate == null:
		return
	discard_button.text = "Discard %s · needs 1 Echo Anchor · %d held %s" % [candidate.display_name, anchors, InputPrompt.by_device("[X]", "(X)")]
	discard_button.disabled = anchors <= 0
	discard_note.text = "Clear a Trial to earn one" if anchors <= 0 else ""
	discard_note.visible = anchors <= 0


func _rebuild_row_locations() -> void:
	_row_locations.clear()
	_row_locations.append({"zone": Roster.ZONE_CANDIDATE, "index": 0})
	for index in roster.get_party_slots():
		_row_locations.append({"zone": Roster.ZONE_PARTY, "index": index})
	for index in roster.get_memorial_slots():
		_row_locations.append({"zone": Roster.ZONE_MEMORIAL, "index": index})
	if _row_locations.size() > MAX_ROWS:
		_row_locations.resize(MAX_ROWS)


func _refresh_row(row_index: int) -> void:
	var location := _row_locations[row_index]
	var button := row_buttons[row_index]
	var record := _record_at(location)
	var zone := StringName(location["zone"])
	var heading := "CANDIDATE"
	if zone == Roster.ZONE_PARTY:
		heading = "PARTY %d" % (int(location["index"]) + 1)
	elif zone == Roster.ZONE_MEMORIAL:
		heading = "MEMORIAL %d" % (int(location["index"]) + 1)
	var content := "— none —" if zone == Roster.ZONE_CANDIDATE else "— empty —"
	var job_id := &""
	var note := ""
	if record != null:
		var build := record.replay_progression()
		job_id = build.get_job_id()
		content = hero_label(record, build)
		if zone == Roster.ZONE_CANDIDATE:
			note = String(_context.get("candidate_note", ""))
	var selected := not _selected.is_empty() and _same_location(_selected, location)
	var losing: bool = (
		(_pending.get("kind") == KIND_MOVE and _same_location(_pending["dest"], location))
		or (_pending.get("kind") == KIND_DISCARD and zone == Roster.ZONE_CANDIDATE)
	)
	button.present(row_index + 1, heading, zone, content, job_id, selected, losing, note)


func _icon_texture(id: StringName) -> Texture2D:
	if ICON_FRAMES.has(id) and ResourceLoader.exists(ICONS):
		var frame := AtlasTexture.new()
		frame.atlas = load(ICONS)
		frame.region = Rect2(16 * int(ICON_FRAMES[id]), 0, 16, 16)
		return frame
	return null


func _icon(id: StringName) -> TextureRect:
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(32, 32)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = _icon_texture(id)
	return icon


func _build_trial() -> void:
	var encounter_id := StringName(_context.get("encounter_id", &"bell_court"))
	_needs = EncounterCatalog.get_needs(encounter_id)
	trial_label.text = "Next Trial: %s" % EncounterCatalog.get_display_name(encounter_id)
	_need_marks.clear()
	for child in needs_box.get_children():
		child.free()
	for need: StringName in _needs:
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override(&"separation", 6)
		chip.add_child(_icon(need))
		var label := Label.new()
		label.text = PartyNeeds.need_label(need)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip.add_child(label)
		var mark := Label.new()
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip.add_child(mark)
		needs_box.add_child(chip)
		_need_marks.append(mark)


## Ticks and crosses on the need chips, the short "Missing" line (only when a
## need is open), and the provider breakdown the Details toggle shows.
func _refresh_coverage() -> void:
	var jobs := roster.party_provider_ids()
	var covered := PartyNeeds.covered(jobs, _needs)
	var parts: Array[String] = []
	for index in _needs.size():
		var need := StringName(_needs[index])
		var mark := _need_marks[index]
		var found := covered.has(need)
		mark.theme_type_variation = &"Covered" if found else &"Missing"
		mark.text = "✓" if found else "✗"
		var part := "%s %s" % [PartyNeeds.need_label(need), mark.text]
		parts.append(part + " " + PartyNeeds.member_label(covered[need]) if found else part)
	_coverage = "Roster covers: " + (" · ".join(parts) if not parts.is_empty() else "no Trial needs")
	missing_label.text = _missing_text(PartyNeeds.uncovered(jobs, _needs))


static func _missing_text(uncovered: Array[StringName]) -> String:
	if uncovered.is_empty():
		return ""
	var parts: Array[String] = []
	for need in uncovered:
		var names: Array[String] = []
		for job_id in PartyNeeds.providers(need):
			names.append(JobCatalog.get_display_name(job_id))
		parts.append("%s: %s" % [PartyNeeds.need_label(need), " or ".join(names) if not names.is_empty() else "no job"])
	return "Missing " + " · ".join(parts)


func _draw_trim() -> void:
	var half := floori(title_label.size.x * 0.5)
	var span := half - ceili(title_label.get_minimum_size().x * 0.5) - 32
	if span <= 18:
		return
	for side in [-1, 1]:
		var x: int = half + side * (half - span)
		var line_x: int = 0 if side < 0 else x + 18
		title_label.draw_rect(Rect2(line_x, 17, span - 18, 2), title_label.get_theme_color(&"font_shadow_color"))
		for row in 7:
			var width := (4 - absi(3 - row)) * 2
			title_label.draw_rect(Rect2(x - width, 11 + row * 2, 2 * width, 2), title_label.get_theme_color(&"ornament"))


static func hero_label(record: HeroRecord, recorded: HeroProgression = null) -> String:
	if recorded == null:
		recorded = record.replay_progression()
	return "%s · %s · Lv %d" % [
		record.display_name,
		JobCatalog.get_display_name(recorded.get_job_id()),
		recorded.level,
	]


## "a Mender", "an Arcanist".
static func with_article(word: String) -> String:
	var vowel := not word.is_empty() and "AEIOUaeiou".contains(word.substr(0, 1))
	return "%s %s" % ["an" if vowel else "a", word]


## "Slinger dart" for the last enemy that hurt the hero; empty when unknown.
static func cause_label(enemy_id: StringName) -> String:
	if enemy_id.is_empty():
		return ""
	return String(CAUSE_LABELS.get(enemy_id, String(enemy_id).capitalize()))


## "Hero 10 fell as an Arcanist. Killed by Slinger dart."
static func fallen_line(hero_name: String, job_name: String, cause: String) -> String:
	var line := "%s fell as %s." % [hero_name, with_article(job_name)]
	if not cause.is_empty():
		line += " Killed by %s." % cause
	return line


## Why the candidate's recorded level is below the level the hero reached: only
## levels with a chosen attribute or job are recorded. Empty when equal.
static func reached_note(reached_level: int, recorded_level: int) -> String:
	if reached_level <= recorded_level:
		return ""
	var unspent := reached_level - recorded_level
	return "Reached %d · recorded %d · %d choice%s unspent" % [
		reached_level, recorded_level, unspent, "" if unspent == 1 else "s",
	]


func _record_state(record: HeroRecord) -> Dictionary:
	var recorded := record.replay_progression()
	return {
		"id": record.runtime_id,
		"name": record.display_name,
		"job_id": String(recorded.get_job_id()),
		"level": recorded.level,
	}


func _mcp_state() -> Dictionary:
	var party_state: Array[Dictionary] = []
	var memorial_state: Array[Dictionary] = []
	var row_texts: Array[String] = []
	var candidate_state := {}
	if roster != null:
		for record: HeroRecord in roster.party:
			party_state.append(_record_state(record))
		for record: HeroRecord in roster.memorial:
			memorial_state.append(_record_state(record))
		if roster.candidate != null:
			candidate_state = _record_state(roster.candidate)
		for index in _row_locations.size():
			row_texts.append(row_buttons[index].full_text())
	var selected_text := ""
	if not _selected.is_empty():
		selected_text = "%s:%d" % [String(_selected["zone"]), int(_selected["index"])]
	return {
		"visible": visible,
		"candidate": candidate_state,
		"party": party_state,
		"memorial": memorial_state,
		"party_slots": roster.get_party_slots() if roster != null else 0,
		"memorial_slots": roster.get_memorial_slots() if roster != null else 0,
		"anchors": anchors,
		"can_start": can_start(),
		"coverage_text": _coverage,
		"next_hero_text": missing_label.text,
		"capacity_text": capacity_label.text,
		"outcome_text": outcome_label.text,
		"summary_text": summary_label.text,
		"rows": row_texts,
		"selected": selected_text,
		"pending_kind": String(_pending.get("kind", "")),
		"pending_lost_name": String(_pending.get("lost_name", "")),
		"discard_enabled": discard_box.visible and not discard_button.disabled,
		"input_ready": input_ready(),
		"details_open": _details_open,
	}
