class_name FieldDrop
extends Node2D
## One drop on the floor, drawn in pixels with no text: a sea-glass heart with an
## ember core, or a cobalt bell. Both bob in whole-pixel steps over a short
## shadow, and blink for the last seconds of their life. Collection rules live in
## `FieldDrops`.


## One art pixel covers 2x2 world pixels (docs/art-direction.md).
const PIXEL := 2
const BOB_STEP_SECONDS := 0.25
const BLINK_RATE := 5.0
const BLINK_ALPHA := 0.25
const SHADOW := Color(0.09, 0.09, 0.18, 0.4)
const INK := Color("17172d")
const HEART := [
	"..KKKK...KKKK..",
	".KLLAAKKKAAAAK.",
	"KLLAAAAAAAAAAAK",
	"KLAAAAAAAAAAADK",
	"KLAAAAAAEAAAADK",
	"KAAAAAEEEAAAADK",
	"KAAAAAAAEAAAADK",
	".KAAAAAAAAAADK.",
	"..KAAAAAAAADK..",
	"...KAAAAAADK...",
	"....KAAAADK....",
	".....KAADK.....",
	"......KDK......",
	".......K.......",
]
const HEART_COLORS := {
	"K": INK, "A": Color("4ce2dc"), "L": Color("c0ffef"), "D": Color("188c9b"), "E": Color("ffe376"),
}
const BELL := [
	".....KKK.....",
	"....KSSSK....",
	"....KKKKK....",
	"...KLLBBBK...",
	"..KLLBBBBBK..",
	"..KLBBBBBBK..",
	"..KLBBBBBCK..",
	".KLBBBBBBCCK.",
	".KLBBBBBBCCK.",
	".KLBBBBBCCCK.",
	"KLBBBBBBBCCDK",
	"KBBBBBBBBCCDK",
	"KKKKKKKKKKKKK",
	".....KCK.....",
	".....KKK.....",
]
const BELL_COLORS := {
	"K": INK, "B": Color("71b9ff"), "L": Color("c0ffef"), "C": Color("3467d6"),
	"D": Color("243d89"), "S": Color("adc7dc"),
}

var definition: FieldDropDefinition
var time_left := FieldDropTable.LIFETIME_SECONDS
var _age := 0.0
var _bob_phase := -1
var _blink_on := true


func setup(drop: FieldDropDefinition) -> void:
	definition = drop


func _ready() -> void:
	z_index = 1
	queue_redraw()


## Ages the drop by a step. True when it has run out.
func age_by(delta: float) -> bool:
	_age += delta
	time_left = maxf(time_left - delta, 0.0)
	var phase := int(_age / BOB_STEP_SECONDS) % 4
	var on := not is_blinking() or int(time_left * BLINK_RATE) % 2 == 0
	if phase != _bob_phase or on != _blink_on:
		_bob_phase = phase
		_blink_on = on
		modulate.a = 1.0 if on else BLINK_ALPHA
		queue_redraw()
	return time_left <= 0.0


func is_blinking() -> bool:
	return time_left <= FieldDropTable.BLINK_SECONDS


## Art pixels of the picture: the widest row and the row count.
func art_size() -> Vector2i:
	var rows: Array = HEART if definition.id == &"ember_heart" else BELL
	return Vector2i(String(rows[0]).length(), rows.size())


func _draw() -> void:
	if definition == null:
		return
	var is_heart := definition.id == &"ember_heart"
	var rows: Array = HEART if is_heart else BELL
	var colors: Dictionary = HEART_COLORS if is_heart else BELL_COLORS
	var size := art_size()
	var lift: int = [0, 2, 4, 2][maxi(_bob_phase, 0)]
	var origin := Vector2(-size.x * PIXEL / 2.0, -size.y * PIXEL / 2.0 - 4.0 - lift)
	# A pale ring marks the spot from across the room and pulses with the bob.
	var ring_color: Color = HEART_COLORS["A"] if is_heart else BELL_COLORS["B"]
	PixelFX.ring(self, 26.0, 4.0, Color(ring_color, 0.28 if _bob_phase % 2 == 0 else 0.5), Vector2(0.0, 4.0))
	# A short stepped shadow on the floor, which stays put as the drop bobs.
	var floor_y := size.y * PIXEL / 2.0 - 2.0
	draw_rect(Rect2(-size.x * PIXEL / 2.0 + 2.0, floor_y, size.x * PIXEL - 4.0, 4.0), SHADOW)
	draw_rect(Rect2(-size.x * PIXEL / 2.0 + 6.0, floor_y + 4.0, size.x * PIXEL - 12.0, 2.0), SHADOW)
	for row in rows.size():
		var line: String = rows[row]
		var column := 0
		while column < line.length():
			var key := line[column]
			if key == ".":
				column += 1
				continue
			var run := 1
			while column + run < line.length() and line[column + run] == key:
				run += 1
			var rect := Rect2(origin + Vector2(column, row) * PIXEL, Vector2(run, 1) * PIXEL)
			draw_rect(rect, colors[key])
			column += run
