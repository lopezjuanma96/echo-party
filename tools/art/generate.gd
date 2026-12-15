extends SceneTree
## Run from the project root. See assets/art/README.md for the import step.

const Sheet := preload("res://tools/art/sheet.gd")
const Heroes := preload("res://tools/art/heroes.gd")
const Enemies := preload("res://tools/art/enemies.gd")


func _initialize() -> void:
	for job: String in ["novice", "vanguard", "arcanist", "mender"]:
		for ghost: bool in [false, true]:
			if Heroes.draw(job, ghost) != OK:
				push_error("Could not write %s art" % job)
				quit(1)
				return
	for id: String in ["drifter", "skitter", "slinger", "brute", "hexcaller"]:
		if Enemies.draw(id) != OK:
			push_error("Could not write %s art" % id)
			quit(1)
			return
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
