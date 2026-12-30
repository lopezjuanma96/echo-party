class_name CameraDistance
extends Node
## How much of the court the camera shows, as a child of the camera: the one place
## that sets its zoom and limits. Runs are seen from farther off, the hub at 1.0,
## and a room smaller than the view sits in the middle of it. Text and small marks
## in the world keep their screen size with the helpers here. Presentation only.

## The zoom changed, so whatever was laid out on screen is stale.
signal changed

## The design picture that `canvas_items` stretches over the window.
const BASE := Vector2(1280.0, 720.0)
## World pixels in one drawn art pixel.
const ART_PIXEL := 2.0
const FAR_ZOOM := 2.0 / 3.0
const FAR_LIMITS := Vector2(0.6, 0.8)
const NEAR_ZOOM := 1.0
const NEAR_LIMITS := Vector2(0.75, 1.25)
## Canvas items that draw readable marks but only redraw when something changes.
const REDRAW_GROUP := &"readable_marks"

## The player's "Camera: Near" option.
var near := false:
	set(value):
		if near != value:
			near = value
			apply()
var zoom := 1.0
var _room := Rect2(-RoomCatalog.DEFAULT_SIZE / 2.0, RoomCatalog.DEFAULT_SIZE)
## The picture the camera is held to while in the hub, or empty.
var _held := Rect2()


func _ready() -> void:
	get_window().size_changed.connect(apply)
	apply()


static func of(hero: Node) -> CameraDistance:
	return hero.get_node_or_null("Camera2D/Distance") as CameraDistance


## The zoom at which one art pixel covers a whole number of screen pixels, nearest
## to the wanted distance; of two equally near, the closer view. A window that offers no
## such step inside the limits (1280×720 when far) takes the wanted zoom as it is:
## seeing the room matters more than perfectly even pixels.
static func zoom_for(window_size: Vector2, wants_near: bool) -> float:
	var target := NEAR_ZOOM if wants_near else FAR_ZOOM
	var limits := NEAR_LIMITS if wants_near else FAR_LIMITS
	var stretch := minf(window_size.x / BASE.x, window_size.y / BASE.y)
	if stretch <= 0.0:
		return target
	var step := 1.0 / (ART_PIXEL * stretch)
	var best := target
	var best_distance := INF
	for pixels: float in [floorf(target / step), floorf(target / step) + 1.0]:
		var candidate := pixels * step
		if pixels < 1.0 or candidate < limits.x - 0.0001 or candidate > limits.y + 0.0001:
			continue
		if absf(candidate - target) < best_distance + 0.0001:
			best = candidate
			best_distance = absf(candidate - target)
	return best


## Camera limits for a room seen through `view` world pixels: the room's own walls,
## widened evenly on an axis where the room is smaller than the view.
static func limits_for(room: Rect2, view: Vector2) -> Rect2i:
	# Snapped first, so 1920.0001 does not become a pixel of play in the limits.
	var size := room.size.max(view.snappedf(0.01))
	var from := room.get_center() - size / 2.0
	var start := Vector2i(from.floor())
	return Rect2i(start, Vector2i((from + size).ceil()) - start)


## The camera zoom the world is drawn at, asked from any node of the scene.
static func zoom_of(node: Node) -> float:
	return node.get_viewport().get_canvas_transform().get_scale().x


## The scale that gives a label or a small mark in the world the size it had at
## zoom 1.0. Never for shapes that show a real distance.
static func readable(node: Node) -> float:
	return clampf(1.0 / zoom_of(node), 1.0 / NEAR_LIMITS.y, 1.0 / FAR_LIMITS.x)


## Stands a label or a node of marks `offset` screen pixels from the world point
## `anchor`, at its readable size. Both are in the node's parent's space.
static func pin(node: CanvasItem, anchor: Vector2, offset: Vector2) -> void:
	var grow := readable(node)
	node.set(&"scale", Vector2.ONE * grow)
	node.set(&"position", anchor + offset * grow)


## The same for `_draw`: what follows is drawn in screen pixels about `anchor`.
## Return to `draw_set_transform(Vector2.ZERO)` afterwards.
static func draw_at(item: CanvasItem, anchor: Vector2) -> void:
	item.draw_set_transform(anchor, 0.0, Vector2.ONE * readable(item))


func frame_room(bounds: Rect2) -> void:
	_room = bounds
	apply()


## The hub's picture is drawn for exactly one screen at zoom 1.0.
func hold(view: Rect2) -> void:
	_held = view
	apply()
	(get_parent() as Camera2D).reset_smoothing()


func release() -> void:
	_held = Rect2()
	apply()


func apply() -> void:
	var camera := get_parent() as Camera2D
	if camera == null or not is_inside_tree():
		return
	var previous := zoom
	zoom = 1.0 if _held.has_area() else zoom_for(Vector2(get_window().size), near)
	var limits := limits_for(_held if _held.has_area() else _room, camera.get_viewport_rect().size / zoom)
	camera.zoom = Vector2.ONE * zoom
	camera.limit_left = limits.position.x
	camera.limit_top = limits.position.y
	camera.limit_right = limits.end.x
	camera.limit_bottom = limits.end.y
	if is_equal_approx(previous, zoom):
		return
	camera.reset_smoothing()
	get_tree().call_group(REDRAW_GROUP, &"queue_redraw")
	changed.emit()
