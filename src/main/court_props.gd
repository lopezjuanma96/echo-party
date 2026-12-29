extends RefCounted

const IDS := [&"echo_stones", &"statue_novice", &"statue_vanguard", &"statue_arcanist",
	&"statue_mender", &"armoury", &"dummy", &"board", &"lost_clapper", &"hex_totem", &"old_bell",
	&"pedestal", &"gate_guide", &"practice_mat"]
const PATH := "res://assets/art/court_props.png"
static var _props: Texture2D
static var _court: Texture2D


static func has_art(id: StringName) -> bool:
	return IDS.has(id) and ResourceLoader.exists(PATH)


## False leaves the station's existing shape fallback in charge.
static func draw(c: CanvasItem, id: StringName, at := Vector2.ZERO, open := false) -> bool:
	if id == &"gate":
		if not _court:
			_court = preload("res://src/main/zone_art.gd").atlas(&"old_court")
		if not _court:
			return false
		c.draw_texture_rect_region(_court, Rect2(at.round() - Vector2(32, 96), Vector2(64, 192)),
			Rect2(128 if open else 96, 128, 32, 96))
		return true
	var frame := IDS.find(id)
	if frame < 0:
		return false
	if not _props and ResourceLoader.exists(PATH):
		_props = load(PATH)
	if not _props:
		return false
	c.draw_texture_rect_region(_props, Rect2(at.round() - Vector2(64, 64), Vector2(128, 128)),
		Rect2(64 * frame, 0, 64, 64))
	return true
