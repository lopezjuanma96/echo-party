class_name SkillNode
extends Button
## One skill on the tree: its icon, name, rank pips and what state it is in. A button, so
## the mouse, the keyboard and a controller all reach it the same way. Hovering it also
## focuses it, which is what makes the description follow the pointer.

## Wide enough for the longest name (Battle Rhythm) at 14 px, the smallest text on a sheet.
const WIDTH := 106
const HEIGHT := 94
const TEXT_SIZE := 14
const GOLD := Color("ffe376")
const GLASS := Color("4ce2dc")
const STEEL := Color("adc7dc")
const IVORY := Color("fff4d6")
const INK := Color("101126")
const PANEL := Color("242547")
const DIM := Color("505879")

enum State { OWNED, MAXED, CAN_BUY, LOCKED }

var skill_id: StringName
## Ranks held now, ranks the record holds beyond that (an echo not yet at its recorded
## level), and the most the skill has.
var rank := 0
var queued := 0
var max_rank := 1
var state := State.LOCKED
var reason := ""
var accent := GLASS


func _init() -> void:
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	size = Vector2(WIDTH, HEIGHT)
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for style in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())


func _ready() -> void:
	mouse_entered.connect(grab_focus)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func present(id: StringName, held: int, recorded: int, block: String, can_buy: bool, color: Color) -> void:
	skill_id = id
	rank = held
	queued = maxi(recorded - held, 0)
	max_rank = SkillCatalog.get_max_rank(id)
	reason = block
	accent = color
	if recorded >= max_rank:
		state = State.MAXED
	elif block.is_empty() and can_buy:
		state = State.CAN_BUY
	elif recorded > 0:
		state = State.OWNED
	else:
		state = State.LOCKED
	var words := {State.MAXED: "highest rank", State.CAN_BUY: "can be bought", State.OWNED: "owned", State.LOCKED: "locked"}
	accessibility_name = "%s, rank %d of %d, %s%s" % [
		SkillCatalog.get_display_name(id), recorded, max_rank, words[state],
		"" if block.is_empty() else ": " + block,
	]
	queue_redraw()


func _draw() -> void:
	var border := DIM
	var fill := PANEL
	match state:
		State.CAN_BUY:
			border = GOLD
		State.OWNED:
			border = accent
		State.MAXED:
			border = IVORY
	if state == State.LOCKED:
		fill = Color("1b1c37")
	draw_rect(Rect2(0, 0, WIDTH, HEIGHT), INK)
	draw_rect(Rect2(2, 2, WIDTH - 4, HEIGHT - 4), fill)
	draw_rect(Rect2(1, 1, WIDTH - 2, HEIGHT - 2), border, false, 3.0 if state == State.CAN_BUY else 2.0)
	var center := Vector2(WIDTH * 0.5, 25)
	var faded := state == State.LOCKED
	CourtIcon.draw_spell(self, skill_id, center, 2.0)
	if faded:
		draw_rect(Rect2(center - Vector2(18, 18), Vector2(36, 36)), Color(0.07, 0.07, 0.15, 0.62))
	var display := SkillCatalog.get_display_name(skill_id)
	draw_string(get_theme_default_font(), Vector2(3, 57), display,
		HORIZONTAL_ALIGNMENT_CENTER, WIDTH - 6, TEXT_SIZE, STEEL if faded else IVORY)
	_pips()
	var hint := SkillText.short_reason(reason) if state in [State.LOCKED, State.OWNED] and not reason.is_empty() else ""
	if state == State.CAN_BUY:
		hint = "Buy"
	elif state == State.MAXED:
		hint = "Max"
	draw_string(get_theme_default_font(), Vector2(3, 88), hint, HORIZONTAL_ALIGNMENT_CENTER, WIDTH - 6, TEXT_SIZE,
		GOLD if state == State.CAN_BUY else STEEL)
	_corner_mark()
	if has_focus():
		draw_rect(Rect2(-3, -3, WIDTH + 6, HEIGHT + 6), IVORY, false, 3.0)


## Filled for a live rank, ringed with a dot for a recorded one an echo has yet to
## reach, hollow for the rest.
func _pips() -> void:
	var gap := 5
	var total := max_rank * 10 + (max_rank - 1) * gap
	var x := (WIDTH - total) * 0.5
	for index in max_rank:
		var box := Rect2(x + index * (10 + gap), 63, 10, 10)
		draw_rect(box.grow(1), INK)
		if index < rank:
			draw_rect(box, GOLD)
		elif index < rank + queued:
			draw_rect(box, GOLD, false, 2.0)
			draw_rect(Rect2(box.position + Vector2(3, 3), Vector2(4, 4)), GOLD)
		else:
			draw_rect(box, DIM, false, 2.0)


## A lock for what cannot be bought yet, a plus for what can: a shape, not just a colour.
func _corner_mark() -> void:
	var at := Vector2(WIDTH - 20, 6)
	if state == State.LOCKED:
		draw_rect(Rect2(at + Vector2(3, 0), Vector2(8, 7)), STEEL, false, 2.0)
		draw_rect(Rect2(at + Vector2(0, 5), Vector2(14, 9)), STEEL)
		draw_rect(Rect2(at + Vector2(6, 8), Vector2(2, 4)), INK)
	elif state == State.CAN_BUY:
		draw_rect(Rect2(at + Vector2(0, 0), Vector2(14, 14)), GOLD)
		draw_rect(Rect2(at + Vector2(6, 3), Vector2(2, 8)), INK)
		draw_rect(Rect2(at + Vector2(3, 6), Vector2(8, 2)), INK)
	elif state == State.MAXED:
		draw_polyline(PackedVector2Array([at + Vector2(1, 8), at + Vector2(5, 12), at + Vector2(13, 2)]), IVORY, 3.0)
