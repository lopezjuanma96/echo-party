extends RefCounted

const Sheet := preload("res://tools/art/sheet.gd")
const IDS := ["shieldbearer", "cinderling", "bellringer", "chanter", "burrower", "twin_wisp"]


static func draw() -> Error:
	for id: String in IDS:
		var count: int = {"shieldbearer": 55, "burrower": 12}.get(id, 11)
		var s := Sheet.new(count + 4)
		for frame in count:
			var pose := frame % 11
			var lift: int = [0, -1, -1, 0, -1, 0, 1, -2, 1, -1, 0][pose]
			var stride: int = [0, 0, 1, 0, -1, 0, -1, 1, 0, 1, -1][pose]
			match id:
				"shieldbearer":
					_shieldbearer(s, lift, stride, pose, frame / 11)
					s.finish(frame, 22, 11)
				"cinderling":
					_cinder(s, lift, stride, pose)
					s.finish(frame, 10, 6)
				"bellringer":
					_ringer(s, lift, stride, pose)
					s.finish(frame, 18, 11)
				"chanter":
					_chanter(s, lift, stride, pose)
					s.finish(frame, 12, 10)
				"burrower":
					_digger(s, lift, stride, frame)
					s.finish(frame, 18, 7)
				"twin_wisp":
					_wisp(s, lift, stride, pose)
					s.finish(frame, 8, 7)
		s.shatter("y", "P" if id in ["chanter", "twin_wisp"] else "O",
			2 if id in ["cinderling", "twin_wisp"] else 3)
		if s.save(id) != OK:
			return FAILED
	var marks := Sheet.new(5, 16)
	marks.paint(-5, -5, [
		"yy...yy",
		"iyy..iyy",
		".iyy..iyy",
		"..iyy..iyy",
		"...iG...iG",
		"..yyG..yyG",
		".yyG..yyG",
		"yyG..yyG",
		"GG...GG",
	])
	marks.finish(0)
	marks.paint(-5, -5, [
		"yyyyyyyyyy",
		"yillllsssG",
		"ylssllssdG",
		"yssdiysddG",
		"yssdyydddG",
		"Gssddddddg",
		".Gssddddg",
		"..GGddgg",
		"....GG",
	])
	marks.finish(1)
	marks.paint(-7, -4, [
		"..yyyy..yyyy",
		".yi..GyGy..iG",
		"yi....Gy....iG",
		"y....GGGG....G",
		"y....GGGG....G",
		"yG....Gy....GG",
		".GG..GyGy..GG",
		"..GGGG..GGGG",
	])
	marks.finish(2)
	marks.paint(-6, -6, [
		"....yyyy",
		"..yy....yy",
		".yi......iy",
		".y...yy...y",
		"y...yiiy...y",
		"y..yiiyyG..y",
		"G..GyyyGG..G",
		"G...GyGG...G",
		".G...GG...G",
		".GG......GG",
		"..GG....GG",
		"....GGGG",
	])
	marks.finish(3)
	marks.paint(-6, -6, [
		"....ssss",
		"..ss....ss",
		".sl......ls",
		".s........s",
		"s..........s",
		"s..........s",
		"d..........d",
		"d..........d",
		".d........d",
		".dd......dd",
		"..dd....dd",
		"....dddd",
	])
	marks.finish(4)
	return marks.save("elite_marks")


static func _shieldbearer(s: Sheet, lift: int, stride: int, pose: int, direction: int) -> void:
	for side: int in [-1, 1]:
		s.paint(side * 5 - 3 + side * stride, 6, [
			"ssssd",
			"sddds",
			"ddddd",
			"llllll",
			"sssssd",
		])
	s.paint(-10, -10 + lift, [
		".....FFFFFf",
		"....FfffffRr",
		"...FffrrrRr",
		"..fRr.lllllls",
		"..rr.llssslssd",
		"....lslsddlsdd",
		".FFflssdddsddd",
		"Ffffrdd######d",
		"fRffRr##ryyyr#",
		"RrRffr##OyiyO#",
		"RRrRRrd##OOO##",
		"rrrRrldd####dd",
		".ddslssssdssdd",
		".ssdddddlsddds",
		".lddfRrrfRrrfr",
		".dddfRrrfRrrfRr",
		"...fRrrrRrrrRrr",
		"..Rrrr..r...rrr",
	])
	# Five views mirrored horizontally give eight compass points.
	var turns: int = [0, 0, 1, 3, 3][direction]
	s.turn((4 - turns) % 4)
	var push := 1 if pose == 7 else (-1 if pose == 6 else 0)
	if direction in [1, 3]:
		s.paint(-3 + push, -3 + push, [
			".............sl",
			"............slfy",
			"...........slfRy",
			"..........slffG",
			".........slfRG",
			"........slfRG",
			".......slrRyy",
			"......slrGyiy",
			".....slrGyiiO",
			"....slrRGyyO",
			"...slrRggg",
			"..slfrG",
			".slfrG",
			"slffG",
			"lfRG",
			".yy",
		])
		s.turn(turns)
		return
	s.paint(6 + push, -9, [
		"llls",
		"lyyys",
		".lRffG",
		".lfRfG",
		".sfrRG",
		".sRrfG",
		".sRffGy",
		".sRfGyyO",
		".sRGyiiO",
		".sRGyiiO",
		".sRrGyyO",
		".sRfRGg",
		".sffrG",
		".srRfG",
		".sfRRG",
		".srrRg",
		"syyyg",
		"sssd",
	])
	s.turn(turns)


static func _cinder(s: Sheet, lift: int, stride: int, pose: int) -> void:
	for side: int in [-1, 1]:
		s.paint(side * 4 + stride * side - 1, 3, ["RoR", "rRR", "rr"])
	s.paint(-6, -9 + lift, [
		"..ss",
		"...sgg",
		".....gy",
		"....lsss",
		"..FFffRrrr",
		".FffrRrdddf",
		".ofrodddRro",
		"ofrr####rRRo",
		"orR#OyyO#rRo",
		"fRr#OiiO#rRf",
		"Rrrr#OO#rrRR",
		".rddRrrRodr",
		"..rdorrrdr",
		"...rrrrrr",
	])
	if pose in [6, 7, 8]:
		s.paint(-9, -14 + lift / 2, [
			"...O..y",
			".o.y.O..O",
			"..OyOy.",
			"y.yiiyOoy",
			".OyiiiO",
			"ooOyyOoo",
			".RoooR",
		])
		s.paint(-6, -3 + lift, ["..yOo..oOy", ".yO...o...O", "O...o......y"])


static func _ringer(s: Sheet, lift: int, stride: int, pose: int) -> void:
	s.paint(-3 + stride * 2, 6 + lift, ["..gg", ".gyGg", "gyyGGg", ".GGgg"])
	s.paint(-10, -11 + lift, [
		"........yyyy",
		".......yG..Gg",
		".......Gg..gg",
		".....yyyGGGGGgg",
		"....yGGGggGgGGgg",
		"...yGGggGgGggGggg",
		"...GggrrRgrrrrRrg",
		"...grr########rrg",
		"...rr###OyyO###rr",
		"..Ggr###yiiy###rgG",
		"..Gggrr##OO##rrrgG",
		"..ggGRfrrrrrrfRggg",
		".gGgGRRfRrrRfRRgGGg",
		".GgGgRRRrRrRrRrgGgg",
		"yyGGyyGGGGGGGGGGGGgg",
		"GGgggggggggggggggggg",
		"rrr##############rrr",
	])
	for side: int in [-1, 1]:
		var y := (-7 if pose == 7 else -4) if pose in [6, 7] else 1 + stride * side
		var x := side * (10 if pose != 9 else 7) - 2
		s.paint(x, y, [
			".lls",
			"llsss",
			"lsssd",
			".ddd",
			"..g",
			"..g",
			".rRr",
			".rrr",
		])
	if pose == 8:
		s.paint(-3, -3, ["######", "#ssss#", "######"])


static func _chanter(s: Sheet, lift: int, stride: int, pose: int) -> void:
	s.paint(-8, -12 + lift, [
		".......PP",
		"......PPMM",
		".....PPMmmm",
		"....PPMmMVvm",
		"....PMmMMVvm",
		"...PMmMVVvmmm",
		"...Mm#####rmm",
		"..PM##OyyO##mm",
		"..MM##yiiy##mm",
		".MMmm##OO##mmvm",
		".mvvvmm##mmvvvm",
		"..vVVpVmmVpVVv",
		"...vvppVVppvv",
		"....mMmpVmmv",
		"....MMmvvmmv",
		"...PMMmvvvmmv",
		"..pMMmmvvvvmmv",
		"..MMmvvmvmvvvm",
		".mvvv..mvm..vvm",
		".......vv",
	])
	var y := -5 if pose in [6, 7] else 0
	s.paint(-10, y + stride, ["Ps", "Mm", "mm"])
	s.paint(8, y - stride, ["sP", "mM", "mm"])
	s.paint(-7, y, [
		"iiil......liii",
		"slllii..iillls",
		"lsssssllsssssl",
		"llilllddlliill",
		"ssssssddssssss",
		"vvvvvvvvvvvvvv",
		"....vvggvv",
	])


static func _digger(s: Sheet, lift: int, stride: int, pose: int) -> void:
	if pose not in [9, 11]:
		var y := 4 if pose == 8 else lift
		s.paint(-8, -7 + y, [
			"......OyyO",
			"....ooOyyOoo",
			"..OOooRooRooOO",
			".OooRgRooRgRooO",
			"OorRggrrrrggRroO",
			"oRggr######rggRo",
			"Rrgr##OyyO##rgrR",
			"rgrr##yiiy##rrgr",
			"rrrrrr#OO#rrrrrr",
			".Rrllrr##rrllrR",
			"..RlsrrrrrrslR",
			"...s..rrrr..s",
		])
		for side: int in [-1, 1]:
			var arm := -10 if pose == 10 else stride * side
			s.paint(side * 8 - 4, arm, [
				".gGGGgg",
				"gGggggrr",
				"gggrrrrr",
				"llsllsls",
				"ls.ls.ls",
				"s..s..s",
			])
	if pose >= 8:
		if pose == 11:
			s.paint(-14, 1, ["ls..ll...ss", "....sd..dds", ".sd"])
			s.offset = Vector2i(2, -1)
		s.paint(-11, 0, [
			"........llss",
			".....llssdsdsls",
			"....lsdssdsdssds",
			"..llsddsdssddssdsls",
			".ssdslssdddssdssddds",
			"dddsdsddddsddddsddddsd",
			"....dddddddddddddd",
		])
		for i in 3:
			s.paint(-13 + i * 9, -3 - (i % 2) * 3, ["ls", "sd"])
		s.offset = Vector2i.ZERO


static func _wisp(s: Sheet, lift: int, stride: int, pose: int) -> void:
	if pose == 8:
		s.paint(-6, -3, [
			".s........s",
			".sl......ls",
			"..slssssls",
			".sslillilss",
			"sssd####dsss",
			"ssd#mmmm#dss",
			".sdd####dds",
			"...ddssdd",
		])
		return
	s.paint(-6 + stride, -10 + lift, [
		".P.......P",
		".MP.....PM",
		".MMP...PMm",
		"..MPPPPPm",
		"..PMMMMmV",
		".PMm###mVV",
		"PMm#OyyO#Vv",
		"MMm#yiiy#Vv",
		"mVvm#OO#mVv",
		".vVVmmmVVv",
		"..vvVVVvv",
		"....pVp",
	])
	s.paint(-5, 2 + lift, ["..pV..Vp", ".pV....Vp", ".Vv....vV", "..v....v"])
