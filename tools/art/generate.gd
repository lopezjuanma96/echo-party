extends SceneTree
## Run from the project root. See assets/art/README.md for the import step.

const Sheet := preload("res://tools/art/sheet.gd")
const Court := preload("res://tools/art/court.gd")
const Heroes := preload("res://tools/art/heroes.gd")
const Enemies := preload("res://tools/art/enemies.gd")
const RosterIcons := preload("res://tools/art/roster_icons.gd")
const SpellIcons := preload("res://tools/art/spell_icons.gd")


func _initialize() -> void:
	if preload("res://tools/art/court_props.gd").draw() != OK:
		quit(1)
		return
	if preload("res://tools/art/hub_hall.gd").new().draw() != OK:
		quit(1)
		return
	for zone: StringName in [&"sunken_cloister", &"ember_foundry"]:
		if preload("res://tools/art/zone_tiles.gd").new().generate(zone) != OK:
			quit(1)
			return
	if preload("res://tools/art/armoury.gd").draw() != OK:
		quit(1)
		return
	if preload("res://tools/art/depth_icons.gd").draw() != OK:
		quit(1)
		return
	if preload("res://tools/art/depth_enemies.gd").draw() != OK:
		quit(1)
		return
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
	var storm := Sheet.new(2, 12)
	var orb := Sheet.new(2, 12)
	for frame in 2:
		storm.paint(-5, -3, [
			".....C" if frame else ".C..CC",
			"...CCi",
			".CCiiCCCC",
			"cuuiiiiCCc",
			"....CCcc",
			"...cc" if frame else "..cc....c",
		])
		orb.paint(-5, -5, [
			"...CCCC", ".CCcuuucC", ".CipppVVc", "CcippVVvuc",
			"CuVpCCVVuc", "CuVVCCVvuc", "cuVVvvvBuc",
			".cuuBBuuc", ".TcccuccT", "...TccT",
		])
		if frame:
			orb.paint(-3, -3, ["pppVV", "pCCVV", "VCCVV", "VVVvi", "vvvii"])
		storm.finish(frame)
		orb.finish(frame)
	if storm.save("storm_bolt") != OK or orb.save("orb") != OK:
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
