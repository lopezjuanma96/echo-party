@tool
extends FontFile
## Nine-pixel capitals based on the title lettering. Use 12 px multiples.

const Logo := preload("res://src/ui/title_logo.gd")
const EXTRA := {
	"B": [126, 99, 99, 99, 126, 99, 99, 99, 126],
	"D": [124, 102, 99, 99, 99, 99, 99, 102, 124],
	"F": [127, 99, 96, 100, 124, 100, 96, 96, 112],
	"G": [62, 99, 99, 96, 111, 99, 99, 99, 62],
	"I": [62, 8, 8, 8, 8, 8, 8, 8, 62],
	"J": [31, 6, 6, 6, 6, 6, 102, 102, 60],
	"K": [99, 99, 102, 108, 120, 108, 102, 99, 99],
	"L": [112, 96, 96, 96, 96, 96, 96, 99, 127],
	"M": [99, 119, 127, 107, 107, 99, 99, 99, 99],
	"N": [99, 99, 115, 115, 107, 103, 103, 99, 99],
	"Q": [62, 99, 99, 99, 99, 107, 102, 62, 3],
	"S": [62, 99, 96, 112, 62, 7, 3, 99, 62],
	"U": [99, 99, 99, 99, 99, 99, 99, 99, 62],
	"V": [99, 99, 99, 99, 99, 99, 54, 54, 28],
	"W": [99, 99, 99, 99, 107, 107, 127, 119, 99],
	"X": [99, 99, 54, 28, 8, 28, 54, 99, 99],
	"Z": [127, 99, 6, 12, 24, 48, 96, 99, 127],
	"0": [62, 99, 99, 103, 107, 115, 99, 99, 62],
	"1": [8, 24, 56, 24, 24, 24, 24, 24, 126],
	"2": [62, 99, 3, 6, 12, 24, 48, 99, 127],
	"3": [62, 99, 3, 3, 30, 3, 3, 99, 62],
	"4": [6, 14, 30, 54, 102, 127, 6, 6, 15],
	"5": [127, 96, 96, 126, 3, 3, 3, 99, 62],
	"6": [30, 48, 96, 126, 99, 99, 99, 99, 62],
	"7": [127, 99, 3, 6, 12, 24, 24, 24, 24],
	"8": [62, 99, 99, 99, 62, 99, 99, 99, 62],
	"9": [62, 99, 99, 99, 99, 63, 3, 6, 60],
	" ": [],
}


func _init() -> void:
	var letters := Logo.LETTERS.duplicate()
	letters.merge(EXTRA)
	var atlas := Image.create_empty(letters.size() * 8, 12, false, Image.FORMAT_RGBA8)
	fixed_size = 12
	fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	allow_system_fallback = false
	set_cache_ascent(0, 12, 10)
	set_cache_descent(0, 12, 2)
	var size := Vector2i(12, 0)
	var x := 0
	for letter: String in letters:
		var rows: Array = letters[letter]
		for y in rows.size():
			for col in 7:
				if rows[y] & (64 >> col):
					atlas.set_pixel(x + col, y, Color.WHITE)
		var code := letter.unicode_at(0)
		set_glyph_advance(0, 12, code, Vector2(5 if letter == " " else 8, 0))
		set_glyph_offset(0, size, code, Vector2(0, -9))
		set_glyph_size(0, size, code, Vector2(7, 9))
		set_glyph_uv_rect(0, size, code, Rect2(x, 0, 7, 9))
		set_glyph_texture_idx(0, size, code, 0)
		x += 8
	set_texture_image(0, size, 0, atlas)
