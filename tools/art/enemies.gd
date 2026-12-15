extends RefCounted

const Sheet := preload("res://tools/art/sheet.gd")
const DULL := {
	"r": "d", "R": "s", "f": "s", "F": "l", "y": "l", "O": "s",
	"m": "d", "M": "s", "P": "l", "v": "d", "V": "s", "p": "l",
}


static func draw(id: String) -> Error:
	var count := 9 if id in ["brute", "hexcaller"] else 6
	var sheet := Sheet.new(count)
	for frame in count:
		var lift: int = [0, -1, -1, 0, -1, 0, 0, -1, 1][frame]
		var stride: int = [0, 0, 1, 0, -1, 0, 0, 0, 0][frame]
		if frame == 8:
			sheet.remap = DULL
		match id:
			"drifter":
				_drifter(sheet, lift, stride)
				sheet.finish(frame, 16, 9)
			"skitter":
				_skitter(sheet, lift, stride)
				sheet.finish(frame, 10, 5)
			"slinger":
				_slinger(sheet, lift, stride)
				sheet.finish(frame, 10, 7)
			"brute":
				_brute(sheet, lift, stride, frame)
				sheet.finish(frame, 22, 13)
			"hexcaller":
				_hexcaller(sheet, lift, stride, frame)
				sheet.finish(frame, 14, 11)
	return sheet.save(id)


static func _drifter(sheet: Sheet, lift: int, stride: int) -> void:
	sheet.paint(-2 - stride * 2, 5 + lift, [
		".rr",
		".gG",
		"gGyg",
		".gg",
	])
	sheet.paint(-8, -8 + lift, [
		"..FFFFFFFFFFFf",
		".FFfffffRfffffR",
		"FFfffffRrRfffffR",
		"FfffRfffRfffRffR",
		"FffRrRfffffRrRfR",
		"FffRrRRfffRrRRfR",
		"ffRr#########rfR",
		"ffR##rOyyyOr##RR",
		"ffR###OyiyO###RR",
		"ffR###rOOOr###RR",
		"fRRr#########rRR",
		"RrRfffRRrRRfffRr",
		"RfRffRrRRRfRffRr",
		"rRRRRrRRRRRrRRRr",
		"rrr..........rrr",
	])


static func _skitter(sheet: Sheet, lift: int, stride: int) -> void:
	# A low tripod stance and a single tall orange spine.
	for side: int in [-1, 1]:
		var x := -5 if side < 0 else 3
		sheet.paint(x, 1 + side * stride, ["oo", "r.", "r."] if side < 0 else ["oo", ".r", ".r"])
	sheet.paint(-4, -5 + lift, [
		"....O",
		"...OyO",
		"...Oyo",
		"..OyOOo",
		"..OooOo",
		".Oo###oo",
		".o##y##o",
		"oR#OyO#Ro",
		".Rr###rR",
	])


static func _slinger(sheet: Sheet, lift: int, stride: int) -> void:
	sheet.paint(-6, lift - 2 - stride, ["..T", ".Tt", "Tt#", ".Tt"])
	sheet.paint(3, lift - 2 + stride, ["T", "tT", "#tT", "tT"])
	sheet.paint(-4, lift - 6, [
		"....c",
		"...cTT",
		"...cTT",
		"..cTTtt",
		".cTt##tt",
		"TT#rOOorT",
		"Tt#fyyO#t",
		".tt#ff#t",
		"..Tt##t",
		"...Ttt",
		"....T",
		"....t",
	])


static func _brute(sheet: Sheet, lift: int, stride: int, frame: int) -> void:
	for side: int in [-1, 1]:
		sheet.paint(side * 5 - 3, 8 + mini(side * stride, 0) * 2, [
			"rRRRRr",
			"rffffR",
			"RrrrrR",
			"sdddsd",
			"dddddd",
		])
	# Red plate, a deep jaw and broken ivory horns.
	sheet.paint(-11, -11 + lift, [
		"i....................i",
		"li.....FFFFFFFF.....il",
		"lli..FFfffffRfFFf..ill",
		".llifffRRffrRfffffill",
		".slllfRRRfrRRRfffllls",
		"..sslsRffRrRffRRslss",
		".fRrssRfffffffRRssrRf",
		"FffRrrRRffffffRRrrRfff",
		"ffRrrrrRRffffRRrrrrRff",
		"fRr####rrRRRRrr####rRf",
		"RRr#rr##########rr#rRR",
		"Rrr###roOyyyyOor###rrR",
		"rrr####rOyiyyOr####rrr",
		".rr####rOOyyOOr####rr",
		".RRr#####roor#####rRR",
		".Rrsl#ll######ll#lsrR",
		"..rsl#ll#llll#ll#lsr",
		"..rrs#ss#llll#ss#srr",
		"...rrr##rssssr##rrr",
		"....RffRRrrrrRRffR",
		".....rRRRffffRRRr",
		".......rrrrrrrr",
	])
	var fists_y := 1 + lift
	if frame == 6:
		fists_y = -5
	elif frame == 7:
		fists_y = -10
	elif frame == 8:
		fists_y = 4
	for side: int in [-1, 1]:
		var x := -14 if side < 0 else 7
		sheet.paint(x, fists_y - side * stride, [
			"..FFFf",
			".FffffR",
			"FffRffR",
			"ffRrrRf",
			"RRrrrrR",
			"rdddddR",
			"fsfsfsR",
			"RrRrRrr",
			".rrrrr",
		])
	if frame == 7:
		sheet.paint(-4, -1 + lift, ["oOyyyyyOo", ".yyiiiyy", "..OyyyO"])


static func _hexcaller(sheet: Sheet, lift: int, stride: int, frame: int) -> void:
	# Split crown and crystal pendants around one large eye.
	sheet.paint(-8, -10 + lift, [
		"..P...........P",
		"..MP....P....PM",
		"..MPP..PMP..PPM",
		".PMMMP.MMM.PMMMP",
		".MmMMMMmpmMMMMmM",
		"PMvmMMMPpPMMMmvMP",
		"MmvvmmMMPMMmmvvmM",
		"mvVv#########vVvm",
		".vVp##PyyyP##pVv",
		".vVP#POyiyOP#PVv",
		".vVp##PyyyP##pVv",
		"..vV#########Vv",
		"..mMMmvvvvvmMMm",
		".mMPMMmvvvmMMPMm",
		"..mMvvMMMMMvvMm",
		"...vVvmMPMmvVv",
		"....pvvmMmvvp",
		"....V..vVv..V",
		".......vpv",
		"........V",
	])
	var hand_y := 1 + lift
	if frame == 6:
		hand_y = -4
	elif frame == 7:
		hand_y = -8
		sheet.paint(-3, -4, ["..PPP", ".PyyyP", "PyiiiyP", ".PyyyP", "..PPP"])
	elif frame == 8:
		hand_y = 4
	for side: int in [-1, 1]:
		var x := -11 if side < 0 else 8
		sheet.paint(x, hand_y - side * stride, ["P.P", "MpM", "mMm", ".v"])
