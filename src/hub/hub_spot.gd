class_name HubSpot
extends Node2D
## One thing in the hub the hero can walk up to: a station, a memorial statue, or an
## echo or fallen hero standing about. Walking inside `radius` shows what it is;
## `interactive` ones can also be used. Drawing only; `HubController` owns the rules.

const CourtProps := preload("res://src/main/court_props.gd")
const KIND_GATE := &"gate"
const KIND_STONES := &"echo_stones"
const KIND_ARMOURY := &"armoury"
const KIND_DUMMY := &"dummy"
const KIND_PEDESTAL := &"pedestal"
const KIND_BOARD := &"board"
const KIND_STATUE := &"statue"
const KIND_ECHO := &"echo"
const KIND_FALLEN := &"fallen"
const GOLD := Color("ffe376")
const CYAN := Color("4ce2dc")
const INK := Color("101226")
const PALE := Color(1.7, 1.7, 1.9, 0.6)
const STONE := Color(0.7, 0.68, 0.84, 1.0)

var kind: StringName
var spot_id: StringName
var title := ""
var body := ""
var action := ""
var radius := 100.0
var interactive := true
## The hero this figure stands for, for statues, echoes and the fallen.
var record: HeroRecord
var open := true:
	set(value):
		open = value
		queue_redraw()
var _name_label: Label
var _sprite: CombatSprite
var _age := 0.0


func setup(new_kind: StringName, new_id: StringName, new_title: String, label_text: String) -> void:
	kind = new_kind
	spot_id = new_id
	title = new_title
	name = String(new_id).replace(":", "_")
	_name_label = Label.new()
	_name_label.text = label_text
	_name_label.theme_type_variation = &"Caption"
	_name_label.add_theme_font_size_override(&"font_size", 14)
	_name_label.add_theme_color_override(&"font_color", Color("fff4d6"))
	_name_label.add_theme_color_override(&"font_outline_color", INK)
	_name_label.add_theme_constant_override(&"outline_size", 5)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.size = Vector2(200.0, 22.0)
	_name_label.position = Vector2(-100.0, _label_height())
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.z_index = 4
	add_child(_name_label)


func _label_height() -> float:
	match kind:
		KIND_GATE:
			return -118.0
		KIND_STONES, KIND_ARMOURY, KIND_BOARD:
			return -64.0
		KIND_PEDESTAL:
			return -62.0
		KIND_DUMMY:
			return 44.0
		_:
			return -62.0


## The job a memorial statue is carved as, or empty when this is not a statue.
func _statue_id() -> StringName:
	if kind != KIND_STATUE or record == null:
		return &""
	return StringName("statue_%s" % record.replay_progression().get_job_id())


## A standing figure: a statue on a plinth, an echo, or the fallen hero.
func show_figure(art_id: String, tint: Color) -> void:
	# A carved statue draws itself, plinth included.
	if CourtProps.has_art(_statue_id()):
		return
	var polygon := Polygon2D.new()
	polygon.polygon = PackedVector2Array([Vector2(-18, -24), Vector2(18, -24), Vector2(18, 24), Vector2(-18, 24)])
	polygon.color = Color(0.6, 0.76, 0.92, 0.7)
	add_child(polygon)
	_sprite = CombatSprite.attach(polygon, art_id)
	_sprite.modulate = tint
	_sprite.flip_h = kind == KIND_ECHO and position.x > 0.0
	polygon.modulate = tint


func _process(delta: float) -> void:
	_age += delta
	if _sprite != null:
		_sprite.animate(Vector2.ZERO, Vector2.LEFT if _sprite.flip_h else Vector2.RIGHT)
	if kind in [KIND_FALLEN, KIND_STONES, KIND_PEDESTAL, KIND_GATE]:
		queue_redraw()


func _draw() -> void:
	if _draw_art():
		# Baked station sprites only change on setup or when the gate toggles.
		set_process(false)
		return
	match kind:
		KIND_GATE:
			_draw_gate()
		KIND_STONES:
			_draw_stones()
		KIND_ARMOURY:
			_draw_armoury()
		KIND_PEDESTAL:
			_draw_pedestal()
		KIND_BOARD:
			_draw_board()
		KIND_DUMMY:
			draw_arc(Vector2.ZERO, 40.0, 0.0, TAU, 24, Color(GOLD, 0.35), 3.0)
		KIND_STATUE:
			_draw_plinth()
		KIND_FALLEN:
			var pulse := 0.5 + 0.5 * sin(_age * 2.4)
			draw_arc(Vector2(0, 26), 30.0 + pulse * 4.0, 0.0, TAU, 24, Color(PALE, 0.55), 3.0)
		KIND_ECHO:
			draw_arc(Vector2(0, 28), 24.0, 0.0, TAU, 24, Color(CYAN, 0.5), 2.0)


## The court's own art. False leaves the shapes below in charge.
func _draw_art() -> bool:
	match kind:
		KIND_GATE:
			return CourtProps.draw(self, &"gate", Vector2(20.0, 0.0), open)
		KIND_DUMMY:
			return CourtProps.draw(self, &"practice_mat")
		KIND_STONES, KIND_ARMOURY, KIND_BOARD, KIND_PEDESTAL:
			return CourtProps.draw(self, kind)
		KIND_STATUE:
			return CourtProps.draw(self, _statue_id())
	return false


func _draw_gate() -> void:
	var portal := Rect2(-14.0, -92.0, 70.0, 184.0)
	draw_rect(Rect2(portal.position + Vector2(-10.0, -10.0), portal.size + Vector2(20.0, 20.0)), Color("3a3f48"))
	if open:
		var glow := 0.55 + 0.25 * sin(_age * 3.0)
		draw_rect(portal, Color(0.36, 0.85, 0.54, glow))
		for offset: float in [-52.0, 0.0, 52.0]:
			draw_polyline(PackedVector2Array([Vector2(8, offset - 16), Vector2(28, offset), Vector2(8, offset + 16)]), INK, 6.0)
	else:
		draw_rect(portal, Color("2a2d36"))
		for bar in 7:
			draw_rect(Rect2(portal.position.x, portal.position.y + 8.0 + bar * 26.0, portal.size.x, 8.0), Color("5a5f6c"))
		draw_line(Vector2(-6, -70), Vector2(48, 70), Color("ff8471"), 8.0)
		draw_line(Vector2(48, -70), Vector2(-6, 70), Color("ff8471"), 8.0)
	draw_rect(portal, INK, false, 4.0)


func _draw_stones() -> void:
	var pulse := 0.6 + 0.4 * sin(_age * 2.0)
	draw_circle(Vector2(0, 8), 62.0, Color(CYAN, 0.08 + 0.06 * pulse))
	for entry: Array in [[-52.0, 10.0, 54.0], [0.0, -6.0, 70.0], [52.0, 10.0, 54.0]]:
		var x: float = entry[0]
		var y: float = entry[1]
		var h: float = entry[2]
		var stone := PackedVector2Array([Vector2(x - 17, y + 20), Vector2(x - 17, y + 20 - h + 14), Vector2(x, y + 20 - h), Vector2(x + 17, y + 20 - h + 14), Vector2(x + 17, y + 20)])
		draw_colored_polygon(stone, STONE)
		draw_polyline(stone + PackedVector2Array([stone[0]]), INK, 3.0)
		draw_line(Vector2(x, y + 4), Vector2(x, y - h * 0.4), Color(CYAN, 0.5 + 0.5 * pulse), 3.0)


func _draw_armoury() -> void:
	draw_rect(Rect2(-58, -36, 116, 62), Color("5b3b2a"))
	draw_rect(Rect2(-58, -36, 116, 62), INK, false, 4.0)
	# A helm and a sword on the rack.
	draw_colored_polygon(PackedVector2Array([Vector2(-36, -2), Vector2(-36, -16), Vector2(-26, -26), Vector2(-14, -26), Vector2(-4, -16), Vector2(-4, -2)]), Color("c9d3e8"))
	draw_line(Vector2(22, -28), Vector2(22, 14), Color("e8eefc"), 5.0)
	draw_line(Vector2(12, -2), Vector2(32, -2), GOLD, 4.0)
	draw_rect(Rect2(-58, 26, 116, 8), Color(0, 0, 0, 0.25))


func _draw_pedestal() -> void:
	var bob := sin(_age * 2.2) * 3.0
	draw_colored_polygon(PackedVector2Array([Vector2(-30, 22), Vector2(-20, 6), Vector2(20, 6), Vector2(30, 22)]), STONE)
	draw_polyline(PackedVector2Array([Vector2(-30, 22), Vector2(-20, 6), Vector2(20, 6), Vector2(30, 22), Vector2(-30, 22)]), INK, 3.0)
	var gem := PackedVector2Array([Vector2(0, -26 + bob), Vector2(12, -12 + bob), Vector2(0, 2 + bob), Vector2(-12, -12 + bob)])
	draw_colored_polygon(gem, Color(GOLD, 0.9))
	draw_polyline(gem + PackedVector2Array([gem[0]]), INK, 2.0)


func _draw_board() -> void:
	draw_rect(Rect2(-46, -34, 92, 66), Color("6a4a30"))
	draw_rect(Rect2(-46, -34, 92, 66), INK, false, 4.0)
	draw_rect(Rect2(-36, -24, 72, 46), Color("e8dcc0"))
	for line in 4:
		draw_line(Vector2(-30, -16 + line * 11), Vector2(30 - line * 5, -16 + line * 11), Color("6a4a30"), 2.0)
	draw_rect(Rect2(-4, -32, 8, 8), Color("ff8471"))


func _draw_plinth() -> void:
	draw_rect(Rect2(-30, 22, 60, 20), STONE)
	draw_rect(Rect2(-30, 22, 60, 20), INK, false, 3.0)
