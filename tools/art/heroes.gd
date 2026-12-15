extends RefCounted

const Sheet := preload("res://tools/art/sheet.gd")
const ECHO_INK := {
	"outline": "t", "d": "t", "s": "T", "l": "c", "i": "C",
	"b": "b", "B": "T", "u": "c", "g": "T", "G": "c", "y": "C",
	"v": "b", "V": "T", "p": "c",
}


static func draw(job: String, ghost: bool) -> Error:
	var attacks: Array
	match job:
		"novice": attacks = ["knife"]
		"vanguard": attacks = ["sword", "lance"]
		"arcanist": attacks = ["wand", "staff"]
		"mender": attacks = ["mace", "sling", "mend"]
	var roll_start := 6 + 2 * attacks.size()
	var sheet := Sheet.new(roll_start + (0 if ghost else 4) + 4)
	if ghost:
		sheet.remap = ECHO_INK
	for frame in 6:
		var lift := [0, -1, -1, 0, -1, 0][frame] as int
		var stride := [0, 0, 1, 0, -1, 0][frame] as int
		if ghost:
			_wisps(sheet, lift, stride)
		else:
			_boots(sheet, stride)
		_costume(sheet, job, lift, stride)
		sheet.finish(frame, 0 if ghost else 16, 11)
	for slot in attacks.size():
		for phase in 2:
			_action(sheet, job, ghost, attacks[slot], phase == 1)
			sheet.finish(6 + slot * 2 + phase, 0 if ghost else 18, 11)
	if not ghost:
		for step in 4:
			_roll(sheet, job, step)
			sheet.finish(roll_start + step, 14, 11)
	sheet.shatter("C" if ghost else "i", "c" if ghost else "y")
	return sheet.save(("echo_" if ghost else "") + job)


static func _costume(sheet: Sheet, job: String, lift: int, stride: int, prop := true) -> void:
	match job:
		"vanguard": _vanguard(sheet, lift, stride)
		"novice": _novice(sheet, lift, stride)
		"arcanist": _arcanist(sheet, lift, stride, prop)
		"mender": _mender(sheet, lift, stride)


static func _roll(sheet: Sheet, job: String, step: int) -> void:
	# Pull the boots up under the cloak, then turn the tucked body in the air.
	# The shadow is stamped separately and never rotates with the keeper.
	sheet.offset = Vector2i(0, 2 if step == 0 else 0)
	_costume(sheet, job, 0, -1, false)
	sheet.paint(-5, 5, ["sssl..sssl", "dbbd..dbbd", "ddss..ddss"])
	sheet.offset = Vector2i.ZERO
	sheet.turn(step)
	sheet.paint(-14, 5, ["...cC", "cc"] if step % 2 == 0 else ["ccC", "....c"])


static func _action(sheet: Sheet, job: String, ghost: bool, weapon: String, back: bool) -> void:
	var ranged := weapon in ["wand", "staff", "sling", "mend"]
	var lean := -1 if ranged else 2
	if ghost:
		_wisps(sheet, 0, -1)
	else:
		_boots(sheet, 0 if back else 1)
	sheet.offset = Vector2i(0 if back else lean, 0)
	_costume(sheet, job, 0 if back else (1 if not ranged else -1), -1, false)
	sheet.offset = Vector2i.ZERO
	# A gauntlet at full extension, then drawn back to the clasp.
	var hand := 5 if back else 8
	sheet.paint(hand - 2, 2, ["..lliil", "ssGllls", "ddGsssd", "..gddd"])
	match weapon:
		"knife", "sword", "mace":
			_swing(sheet, weapon, back)
		"lance":
			sheet.paint(-5 if back else -2, 2, [
				"...........y..C",
				"GGGGGGGGGGGyCCiCC",
				"gggggggggggGccCc",
				"...........G..c",
			])
		"wand", "staff":
			var gem := "p" if weapon == "staff" else "C"
			var x := 7 if back else 10
			sheet.paint(x, -5 if back else -4, [
				"..c", ".c" + gem + "c", "c" + gem + "i" + gem + "c",
				".c" + gem + "c", "..c", ".GyG", "..g", "..G", "..g",
			])
			if not back:
				sheet.paint(8, -8, ["..c...C", "....C", "c"])
		"sling":
			if back:
				sheet.paint(8, 4, [".G..G", ".g..g", ".G..g", "..GG", "..gg"])
			else:
				sheet.paint(6, -9, [
					"...ggGG", "..G....G", ".G......G", "g.......G",
					"g.......g", ".G......g", "..gg...G", "....G..G",
					".....G.g", "......G", "......G", "......g",
				])
		"mend":
			for x in [-12, 8]:
				sheet.paint(x, -3 if back else -7, [
					"..c", "..C", "cCiCc", "..C", "..c", "..G", ".lli", ".ssd",
				])


static func _swing(sheet: Sheet, weapon: String, back: bool) -> void:
	var x := 5 if back else 8
	if weapon == "mace":
		sheet.paint(x, 3, [
			".GG......", "..GG", "...G.l", "....lll", "...liil", "....lls", ".....s",
		])
	elif back:
		sheet.paint(x, 3, ["..G", ".GGg", "G..li", "....li", ".....l"])
	else:
		sheet.paint(x, 2, ["....G", "..GG", "..Gii", ".G.liC", "....liC"])
		if weapon == "sword":
			sheet.paint(13, 7, ["lC", ".C"])
	if not back:
		sheet.paint(2, 9, [".........cc", "......ccC", "..Tcc"])


static func _boots(sheet: Sheet, stride: int) -> void:
	for side: int in [-1, 1]:
		var step := stride * side
		var x := -2 + side * (3 + absi(stride))
		sheet.paint(x, 7 + mini(step, 0) * 2, [
			"dddd",
			"sssd",
			"dbbd",
			".dds" if step < 0 else "ddss",
		])


static func _wisps(sheet: Sheet, lift: int, stride: int) -> void:
	sheet.paint(-6 + stride, 6 + lift, [
		"TTTTccccTTTc",
		".cTTTTTTcTc",
		"c..cTTcc.c",
		"...cTc...C",
		"..cc...c",
		".C",
	])
	sheet.paint(-9, 3 - lift, ["c", "..C"])
	sheet.paint(7, 8 + lift, ["C", "..c"])


static func _vanguard(sheet: Sheet, lift: int, stride: int) -> void:
	# Split tabard and far gauntlet.
	sheet.paint(-7, lift, [
		".bbBBBBBBbdslls",
		"bBBuuBBBBbsiiils",
		"bBBBbyybbbdsslls",
		"bBBbBGgBBbdGGGGg",
		"bBbbBGgBBb#dssd",
		"bbgggyGggg#dlls",
		"bBBBGGgBBb.ddsd",
		"bBBbg.gbbB..dd",
		"bbg.....gb",
	])
	# Combed plume, brass brow and barred faceplate.
	sheet.paint(-7, -11 + lift, [
		".GGyyyyGG",
		"GyGGGGGGyg",
		"Gg...ggGg",
		"...ssliiill",
		"..sllliiGils",
		".sllslliGllls",
		".slsllssGllls",
		".slssGGGyGGGGg",
		".ssd########d",
		".sld#yy##yy#s",
		"..sd#GG##GG#s",
		"...dsl#l#l#l",
		"....ds#s#s#s",
		".....ddssss",
	])
	# Raised kite shield with a diamond boss.
	sheet.paint(-9, 1 + lift + stride, [
		"...GGy",
		".GGyyyGG",
		"GyuuuuuGG",
		"GuBBBbBBg",
		"GuBByBBbg",
		"GBByiGbbg",
		"gBBbGbbbG",
		".GbbbbbG",
		"..GbbbG",
		"...gGg",
	])


static func _novice(sheet: Sheet, lift: int, stride: int) -> void:
	# Trailing scarf and tucked sleeves.
	sheet.paint(-9, 2 + lift - stride, [
		".....gGG",
		"yGGGGGg",
		".GGGgg",
		"Ggg..",
	])
	sheet.paint(-6, 1 + lift, [
		"..bBBBBBbb",
		".uBBGBuBBBbu",
		"uBBbBGGBBbbB",
		"BBbbBBBGGbbB",
		"gggbbbbbGggg",
		"dsdggggyygds",
		"dddBBuBbbbd",
		"..bbbbbbbb",
	])
	sheet.paint(-7, -10 + lift, [
		"....uuuuuu",
		"..uuuBBBBBBu",
		".uuBBBBBBBBBB",
		".uBBBBBbbbbBBb",
		"uBBBbb#####dbBb",
		"uBBb#ddddddd#bb",
		"BBB#d#########b",
		"BBb###ii###ii#b",
		"bBb###ii###ii#b",
		"bBb###uu###uu#b",
		".bbd#########b",
		"..bGGggggggGG",
		"..GyyyyyGGGGg",
		"...gGGGGGGgg",
	])
	sheet.paint(6, 3 + lift + stride, ["yl", "Gg", "ds", "dd"])


static func _arcanist(sheet: Sheet, lift: int, stride: int, prop: bool) -> void:
	sheet.paint(-7, lift, [
		"..vvv#####vv",
		"..VppppGGppV",
		".VVVvVGyGyvv",
		".VpvVVvGvVvV",
		"pVvVVVvGvVvvV",
		"VVvVVVvGvVvvV",
		"dsvVVVvGvVvvs",
		".vVpppvGvppVv",
		"vvGGGGGyGGGGvv",
	])
	sheet.paint(-10, -11 + lift, [
		"....ppppVV",
		"...pVvvVVVV",
		"...Vv.VVpVVV",
		"..v..VVpVVVVv",
		".....VppVVVVvv",
		"....vVVVVVVVvv",
		"....yGGGGGGyyGG",
		"..ppVVVVVVVVVVVVv",
		"pVVVVpppppppppVVVVv",
		"vvvVVvvvvvvvvvvVVvv",
		"...vv##########v",
		"....v###ii###ii#",
		"....vv##cc###cc#",
		".....v#########",
	])
	if not prop:
		return
	sheet.paint(6, 1 + lift - stride, [
		"..C",
		".CCc",
		"CCicc",
		".cct",
		"..T",
		".GyG",
		"..g",
		"..G",
	])


static func _mender(sheet: Sheet, lift: int, stride: int) -> void:
	sheet.paint(-7, lift, [
		"..tTTTTTTTTT",
		".icccTTyycTTl",
		"iicTTTGyGTtTil",
		"ilTTTTTgTttTll",
		"llTccTTiTTtTll",
		"ggTTTiiiiittgg",
		"sdTTTTTiTtttds",
		".tTcccTiTccTt",
		".tGGGGGyGGGGt",
	])
	# Paired sprout, then a petal-shaped veil.
	sheet.paint(-6 + stride, -11 + lift, [
		"ccT.......cc",
		"Tccc....ccTc",
		".TTcc..cTTT",
		"..ttTcTTtt",
		"....tGT",
	])
	sheet.paint(-7, -8 + lift, [
		".....iiiii",
		"...iiiiGiiiil",
		"..iiiiyGyiiiil",
		".iiilllGllliil",
		".iilscTTTccsill",
		"iilt########tll",
		"iit##ii###ii#tl",
		"ilt##ii###ii#tl",
		"ils##cc###cc#tl",
		"llst########tll",
		"lsltTccccccTtll",
		"ls..tTTyyTTt..l",
	])
