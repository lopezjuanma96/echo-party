extends Node2D
## Hand-lettered capitals. Each integer is one seven-pixel row, high bit left.

const LETTERS := {
	"E": [127, 99, 96, 100, 124, 100, 96, 99, 127],
	"C": [62, 99, 99, 96, 96, 96, 99, 99, 62],
	"H": [99, 99, 99, 99, 127, 99, 99, 99, 99],
	"O": [62, 99, 99, 99, 99, 99, 99, 99, 62],
	"P": [126, 99, 99, 99, 126, 96, 96, 96, 112],
	"A": [28, 54, 99, 99, 99, 127, 99, 99, 99],
	"R": [126, 99, 99, 99, 126, 108, 102, 99, 99],
	"T": [127, 107, 8, 8, 8, 8, 8, 8, 28],
	"Y": [99, 99, 99, 54, 28, 8, 8, 8, 28],
}


func _draw() -> void:
	_word("ECHO", 12, 0, Color("fff4d6"), Color("adc7dc"), Color("3467a0"))
	_word("PARTY", 11, 130, Color("ffe376"), Color("f4aa37"), Color("ad592f"))
	for x in [-202, 36]:
		draw_rect(Rect2(x, 275, 166, 4), Color("ad592f"))
		draw_rect(Rect2(x, 273, 166, 2), Color("ffe376"))
	for row in 7:
		var width := 4 - absi(3 - row)
		draw_rect(Rect2(-width * 4, 262 + row * 4, width * 8, 4), Color("4ce2dc"))
	draw_rect(Rect2(-4, 272, 8, 8), Color("c0ffef"))


func _word(word: String, unit: int, y: int, lit: Color, shade: Color, depth: Color) -> void:
	var left := -floori((word.length() * 8 - 1) * unit * 0.5)
	for layer in 3:
		for i in word.length():
			var rows: Array = LETTERS[word[i]]
			for row in rows.size():
				for col in 7:
					if not (rows[row] & (64 >> col)):
						continue
					var pixel := Rect2(left + (i * 8 + col) * unit, y + row * unit, unit, unit)
					if layer == 0:
						pixel.position.y += 10
						draw_rect(pixel.grow(5), Color("0b0c1f"))
					elif layer == 1:
						pixel.position.y += 8
						draw_rect(pixel, depth)
					else:
						draw_rect(pixel, lit if row < 6 else shade)
