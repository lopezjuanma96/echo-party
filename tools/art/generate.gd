extends SceneTree
## Run from the project root. See assets/art/README.md for the import step.

const Sheet := preload("res://tools/art/sheet.gd")
const Court := preload("res://tools/art/court.gd")
const Heroes := preload("res://tools/art/heroes.gd")
const Enemies := preload("res://tools/art/enemies.gd")
const RosterIcons := preload("res://tools/art/roster_icons.gd")
const SpellIcons := preload("res://tools/art/spell_icons.gd")


func _initialize() -> void:
	if Court.new().draw() != OK:
		push_error("Could not write court atlas")
		quit(1)
		return
	if RosterIcons.draw() != OK:
		push_error("Could not write roster icons")
		quit(1)
		return
	if SpellIcons.draw() != OK:
		push_error("Could not write spell icons")
		quit(1)
		return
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
	var staff := Sheet.new(2, 12)
	var sling := Sheet.new(2, 12)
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
		staff.paint(-5, -5, [
			"....cc",
			"...cCCc",
			"..cCppCc",
			".cCpVVpCc",
			"cCpViCVpCc" if frame == 0 else "cCpVCiVpCc",
			"cCpVCiVpCc" if frame == 0 else "cCpViCVpCc",
			".cCpVVpCc",
			"..cCppCc",
			"...cCCc",
			"....cc",
		])
		sling.paint(-5, -3, [
			"....yyy",
			"...yiiyG",
			"cc.ylyGG" if frame == 0 else "..cylyGG",
			"...GyyGg",
			".c.GGGgg" if frame == 0 else "cc.GGGgg",
			"....ggg",
		])
		staff.finish(frame)
		sling.finish(frame)
		dart.paint(-4, -2, [
			"R..ff" if frame == 0 else "...ff",
			".fROOOf",
			"RfoOiyyOo",
			".fROOOf",
			"...ff" if frame == 0 else "R..ff",
		])
		bolt.finish(frame)
		dart.finish(frame)
	if (
		bolt.save("bolt") != OK or dart.save("dart") != OK
		or staff.save("staff_bolt") != OK or sling.save("sling_stone") != OK
	):
		push_error("Could not write projectile art")
		quit(1)
		return
	quit()
