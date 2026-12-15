extends RefCounted

const Sheet := preload("res://tools/art/sheet.gd")
const ECHO_INK := {
	"outline": "t", "d": "t", "s": "T", "l": "c", "i": "C",
	"b": "b", "B": "T", "u": "c", "g": "T", "G": "c", "y": "C",
	"v": "b", "V": "T", "p": "c",
}


static func draw(job: String, ghost: bool) -> Error:
	var sheet := Sheet.new(6)
	if ghost:
		sheet.remap = ECHO_INK
	for frame in 6:
		var lift := [0, -1, -1, 0, -1, 0][frame] as int
		var stride := [0, 0, 1, 0, -1, 0][frame] as int
		if ghost:
			_wisps(sheet, lift, stride)
		else:
			_boots(sheet, stride)
		match job:
			"vanguard": _vanguard(sheet, lift, stride)
			"novice": _novice(sheet, lift, stride)
			"arcanist": _arcanist(sheet, lift, stride)
			"mender": _mender(sheet, lift, stride)
		sheet.finish(frame, 0 if ghost else 16, 11)
	return sheet.save(("echo_" if ghost else "") + job)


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


static func _arcanist(sheet: Sheet, lift: int, stride: int) -> void:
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
