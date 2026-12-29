extends RefCounted

const SHEET := "res://assets/art/elite_marks.png"
const IDS := [&"swift", &"armoured", &"splitting", &"warding"]
static var _texture: Texture2D


static func draw(canvas: CanvasItem, id: StringName, at: Vector2, charged := true) -> bool:
	var frame := IDS.find(id)
	if frame < 0:
		return false
	if not _texture and ResourceLoader.exists(SHEET):
		_texture = load(SHEET)
	if not _texture:
		return false
	if id == &"warding" and not charged:
		frame += 1
	canvas.draw_texture_rect_region(_texture, Rect2(at.round() - Vector2(16, 16), Vector2(32, 32)),
		Rect2(frame * 16, 0, 16, 16))
	return true
