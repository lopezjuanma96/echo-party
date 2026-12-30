class_name SkillTreeView
extends Control
## The Skills tab of a character sheet: the job's tree drawn from the catalog (cells and
## requirement lines), a node for each skill and what the focused one does now and at
## its next rank. A node can be reached by mouse, keys or controller; hovering or
## focusing it reads it, and clicking or accepting buys it.

signal buy_requested(skill_id: StringName)
signal node_focused

const GOLD := Color("ffe376")
const GLASS := Color("4ce2dc")
const STEEL := Color("adc7dc")
const IVORY := Color("fff4d6")
const INK := Color("101126")
const DIM := Color("505879")
const ORIGIN := Vector2(18, 47)
const CELL_STRIDE := Vector2(116, 110)
## Nothing on a sheet is smaller than this.
const TEXT_SIZE := 14
## The description under the tree: `BODY_LINES` lines of 14 px text, then the unit note.
const LINE_HEIGHT := 23
const BODY_LINES := 4
const BODY_TOP := 281
const UNIT_TOP := BODY_TOP + BODY_LINES * LINE_HEIGHT
const DIM_TEXT := Color("8ea3bd")

var nodes: Array[SkillNode] = []
var points := 0
var _plan: HeroProgression
## The attributes the words are told with: those of the build that casts now.
var _stats: HeroStats
var _can_buy := false
var _accent := GLASS
var _heading: Label
var _points_label: Label
var _note: Label
var _title: Label
var _body: Label
var _ids: Array[StringName] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## `plan` is the build whose points are spent; `live` the one whose ranks act now (the
## same for a hero, behind the record for an echo below its recorded level).
func present(plan: HeroProgression, live: HeroProgression, can_buy: bool, accent: Color, note: String) -> void:
	_plan = plan
	_stats = live.get_stats()
	_can_buy = can_buy
	_accent = accent
	points = SkillPoints.spendable(plan)
	var job := plan.get_job_id()
	_ids = SkillCatalog.for_job(job)
	_heading = _label(Rect2(20, 0, 220, 26), "%s tree" % JobCatalog.get_display_name(job) if not _ids.is_empty() else "No tree yet", 19, accent)
	_points_label = _label(Rect2(226, 0, 132, 26), "Points  %d" % points, 19, GOLD if points > 0 else STEEL, HORIZONTAL_ALIGNMENT_RIGHT)
	_note = _label(Rect2(20, 25, 336, 20), note if not _ids.is_empty() else "Choose a job at level %d to open its tree." % HeroProgression.ADVANCEMENT_LEVEL, TEXT_SIZE, STEEL)
	for id in _ids:
		var node := SkillNode.new()
		node.position = ORIGIN + Vector2(SkillCatalog.get_skill(id)["cell"]) * CELL_STRIDE
		add_child(node)
		node.present(id, live.get_skill_rank(id), plan.get_skill_rank(id), plan.get_skill_block(id), can_buy, accent)
		node.pressed.connect(_pressed.bind(node))
		node.focus_entered.connect(_describe.bind(node))
		node.focus_entered.connect(node_focused.emit)
		nodes.append(node)
	_title = _label(Rect2(20, BODY_TOP - 23, 336, 22), "", 16, GOLD)
	_body = _label(Rect2(20, BODY_TOP, 336, BODY_LINES * LINE_HEIGHT), "", TEXT_SIZE, IVORY)
	_body.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_title.text = "Hover or focus a skill to read it" if not nodes.is_empty() else ""
	var unit := _label(Rect2(20, UNIT_TOP, 336, 18), SkillText.STEP_NOTE, TEXT_SIZE, DIM_TEXT)
	unit.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	queue_redraw()


func _label(rect: Rect2, text: String, pixels: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", pixels)
	label.add_theme_color_override(&"font_color", color)
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.position = rect.position
	add_child(label)
	label.size = rect.size
	return label


func _describe(node: SkillNode) -> void:
	var lines := SkillText.describe(node.skill_id, node.rank + node.queued, node.reason if not node.reason.is_empty() else ("" if _can_buy else "Clear the room first"), _stats)
	if node.queued > 0:
		lines["now"] = "%s (recorded; %d more live at its level)" % [lines["now"], node.queued]
	_title.text = lines["title"]
	_body.text = "%s\n%s" % [lines["now"], lines["next"]] if not String(lines["next"]).is_empty() else lines["now"]


func _pressed(node: SkillNode) -> void:
	_describe(node)
	if node.state == SkillNode.State.CAN_BUY:
		buy_requested.emit(node.skill_id)


func focused_index() -> int:
	return nodes.find(get_viewport().gui_get_focus_owner()) if is_inside_tree() else -1


## Moves focus one cell, or returns false when there is nothing that way. Up and down
## wrap inside their column; left and right stop at the edge so the caller can move on
## to the next sheet.
func navigate(direction: Vector2i, from := -1) -> bool:
	if nodes.is_empty():
		return false
	var index := focused_index() if from < 0 else from
	if index < 0:
		nodes[0].grab_focus()
		return true
	var cell: Vector2i = SkillCatalog.get_skill(nodes[index].skill_id)["cell"]
	var best := -1
	var best_step := 99
	for other in nodes.size():
		var other_cell: Vector2i = SkillCatalog.get_skill(nodes[other].skill_id)["cell"]
		var offset := other_cell - cell
		if direction.x != 0:
			if offset.y != 0 or signi(offset.x) != direction.x:
				continue
			if absi(offset.x) < best_step:
				best = other
				best_step = absi(offset.x)
		else:
			if offset.x != 0 or offset.y == 0:
				continue
			var step := posmod(offset.y * direction.y, 8)
			if step < best_step:
				best = other
				best_step = step
	if best < 0:
		return false
	nodes[best].grab_focus()
	return true


func press_focused() -> bool:
	var index := focused_index()
	if index < 0:
		return false
	nodes[index].pressed.emit()
	return true


func _draw() -> void:
	draw_rect(Rect2(14, 45, 348, 209), Color(0.06, 0.06, 0.13))
	draw_rect(Rect2(14, BODY_TOP - 25, 348, 2), DIM)
	for node in nodes:
		var requires: Dictionary = SkillCatalog.get_skill(node.skill_id)["requires"]
		for needed: StringName in requires:
			_requirement(node, needed, int(requires[needed]))


## A line from the skill that must be held to the one it opens, with the rank it needs.
## Solid once met, dashed until then.
func _requirement(node: SkillNode, needed: StringName, rank: int) -> void:
	var other := _node_for(needed)
	if other == null:
		return
	var from := other.position + Vector2(SkillNode.WIDTH * 0.5, SkillNode.HEIGHT)
	var to := node.position + Vector2(SkillNode.WIDTH * 0.5, 0)
	if absf(from.x - to.x) > 1.0 or to.y < from.y:
		from = other.position + Vector2(SkillNode.WIDTH, SkillNode.HEIGHT * 0.5)
		to = node.position + Vector2(0, SkillNode.HEIGHT * 0.5)
	var met := _plan != null and _plan.get_skill_rank(needed) >= rank
	var color := _accent if met else DIM
	if met:
		draw_line(from, to, color, 3.0)
	else:
		var length := from.distance_to(to)
		var step := 8.0
		var at := 0.0
		while at < length:
			draw_line(from.lerp(to, at / length), from.lerp(to, minf(at + 4.0, length) / length), color, 3.0)
			at += step
	var mid := (from + to) * 0.5
	draw_rect(Rect2(mid - Vector2(10, 8), Vector2(20, 16)), INK)
	draw_rect(Rect2(mid - Vector2(10, 8), Vector2(20, 16)), color, false, 2.0)
	draw_string(get_theme_default_font(), mid + Vector2(-10, 5), str(rank), HORIZONTAL_ALIGNMENT_CENTER, 20, TEXT_SIZE, IVORY if met else STEEL)


func _node_for(skill_id: StringName) -> SkillNode:
	for node in nodes:
		if node.skill_id == skill_id:
			return node
	return null
