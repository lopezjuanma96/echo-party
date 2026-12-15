extends SceneTree
## Run from the project root. See assets/art/README.md for the import step.

const Sheet := preload("res://tools/art/sheet.gd")


func _initialize() -> void:
	var bolt := Sheet.new(2, 12)
	var dart := Sheet.new(2, 12)
	for frame in 2:
		bolt.paint(-5, -4, [
			"....cc" if frame == 0 else ".....c",
			"..TccCcc",
			"...cCCCCC",
			".TcCCiiCc",
			"TccCiiiCC",
			"..TcCiiCc",
			"...TccCcT",
			".T..TccT" if frame == 0 else "....TccT",
			".....T",
		])
		dart.paint(-4, -2, [
			"R..ff" if frame == 0 else "...ff",
			".fROOOf",
			"RfoOiyyOo",
			".fROOOf",
			"...ff" if frame == 0 else "R..ff",
		])
		bolt.finish(frame)
		dart.finish(frame)
	if bolt.save("bolt") != OK or dart.save("dart") != OK:
		push_error("Could not write projectile art")
		quit(1)
		return
	quit()
