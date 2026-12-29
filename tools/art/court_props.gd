extends RefCounted

const Sheet := preload("res://tools/art/sheet.gd")
const Heroes := preload("res://tools/art/heroes.gd")
const Props := preload("res://src/main/court_props.gd")
const STONE := {
	"u": "l", "B": "s", "b": "d", "G": "s", "y": "l", "g": "d", "i": "l",
	"V": "s", "v": "d", "p": "l", "c": "l", "C": "l", "T": "s", "t": "d",
}


static func draw() -> Error:
	# These two props are also EnemyActors, with hit flash and defeat chips.
	for id in ["training_dummy", "hex_totem"]:
		var actor := Sheet.new(10)
		for i in 6:
			if id == "training_dummy":
				_dummy(actor)
			else:
				_totem(actor)
			actor.finish(i, 24, 13)
		actor.shatter("y", "G" if id == "training_dummy" else "P")
		if actor.save(id) != OK:
			return FAILED
	var s := Sheet.new(Props.IDS.size(), 64)
	for i in Props.IDS.size():
		var id: StringName = Props.IDS[i]
		var width := 26
		match id:
			&"echo_stones":
				for side: int in [-1, 0, 1]:
					_stone(s, side * 20, 8 if side else 0)
				width = 56
			&"armoury", &"board":
				_rack(s, id == &"board")
				width = 42
			&"pedestal":
				_pedestal(s)
				width = 34
			&"gate_guide":
				for x in [-12, 0, 12]:
					for y in range(-8, 8):
						var step := y if y >= 0 else -y - 1
						s.paint(x + 1 - step, y, ["gGGGG"])
				s.remap = {"outline": "r"}
				s.finish(i)
				s.remap = {}
				continue
			&"practice_mat":
				_practice_mat(s)
				s.finish(i, 50, 18)
				continue
			&"dummy":
				_dummy(s)
			&"lost_clapper":
				s.paint(-6, -8, [
					".....yyy",
					"....y..G",
					"....y..G",
					".....GG",
					".....Gg",
					".....Gg",
					"....yyyy",
					"...yiiyGG",
					"..yiiyyyGg",
					"..yyyyGGGg",
					"..yGGGGggg",
					"...GGGggg",
					"....gggg",
					".....yy",
				])
				s.paint(-11, -5, ["..C", ".CCC", "..C"])
				s.paint(7, -10, [
					"..C",
					"..C",
					"CCiCC",
					"..C",
					"..C",
				])
				s.finish(i, 12, 7)
				continue
			&"hex_totem":
				_totem(s)
			&"old_bell":
				_bell(s)
			_:
				s.remap = STONE
				s.offset.y = -5
				Heroes._boots(s, 0)
				Heroes._costume(s, String(id).trim_prefix("statue_"), 0, 0)
				s.offset.y = 0
				s.remap = {}
				_plinth(s)
		s.finish(i, width, 13)
	return s.save("court_props")


static func _plinth(s: Sheet) -> void:
	s.paint(-12, 7, [
		"..llllllllllllllllllll",
		".lsssssssssssssssssssssd",
		".sssssssssGyyGsssssssssd",
		"..sdddddddgiigdddddddsd",
		"..sdddddddGGGGdddddddsd",
		"llllllllllllllllllllllll",
		"sssssssssssssssssssssssd",
		"dddddddddddddddddddddddd",
	])


static func _stone(s: Sheet, x: int, y: int) -> void:
	s.paint(x - 7, y - 19, [
		".....llll",
		"....lilsss",
		"...lilssssd",
		"..lilssssssd",
		".lilssssssssd",
		"lilssssssssssd",
		"llssdddddddssd",
		"lssddtCCtdddsd",
		"lssdtcCCctddsd",
		"lssdccttccddsd",
		"lsddcttttcddsd",
		"lsddctCCtcddsd",
		"lsddctCCtcddsd",
		"lsddcttttcddsd",
		"lsddccttccddsd",
		"lsddtcCCctddsd",
		"lsdddtCCtdddsd",
		"lsddddccddddsd",
		"lsddddccddddsd",
		"lsddddTTddddsd",
		"lsddddddddddsd",
		"sssssssssssssd",
		"dddddddddddddd",
	])
	for i in range(y + 4, 12):
		s.paint(x - 6, i, ["lsddssddssdd"])
	s.paint(x - 8, 11, ["llllllllllllllll", "sssssssssssssssd", "dddddddddddddddd"])


static func _rack(s: Sheet, board: bool) -> void:
	for side: int in [-1, 1]:
		var x := side * 16 - 2
		for y in range(-15, 13):
			s.paint(x, y, ["Gggd"])
		s.paint(x - 1, 10, ["llllll", "sssssd", "sdddds"])
	for y in [-13, 4]:
		s.paint(-20, y, ["G".repeat(40), "g".repeat(40), "g".repeat(40), "d".repeat(40)])
	if board:
		for i in 15:
			s.paint(-16, i - 10, ["d".repeat(32)])
		for x in [-13, -4, 5]:
			for y in range(-9, 2 + x % 3):
				s.paint(x, y, ["liiiiil"])
			s.paint(x + 1, -9, [
				"..G",
				".....",
				"sssss",
				".....",
				"ssss",
				".....",
				"sss",
			])
			s.paint(x + 3, 0, ["VV", "pp", "Vv"])
	else:
		for x in [-11, -3, 6]:
			for y in range(-12, 3):
				s.paint(x, y, ["ils" if x < 0 else "Ggd"])
			s.paint(x - 2, 1, [
				"yyyyyyy",
				"gGGGGGg",
				"..sgs",
				"..sgs",
				"..GGG",
			])
			if x < 0:
				s.paint(x, -16, [".i", ".i", "ill", "ils"])
		s.paint(4, -16, [
			"..lll",
			".liils",
			"llsilss",
			"llsilss",
			".lslls",
			"..ggg",
		])


static func _dummy(s: Sheet) -> void:
	for y in range(-8, 14):
		s.paint(-2, y, ["Gggd"])
	s.paint(-15, -4, ["y".repeat(30), "G".repeat(30), "g".repeat(30), "d".repeat(30)])
	s.paint(-6, -15, [
		".y..yy...y",
		"..yyGGyyy",
		".yyGyyyGGGg",
		"yGGGGGGGGGGg",
		"yGG##GG##GGg",
		"GGG##GG##Ggg",
		"GGGGGGGGGggg",
		".GGg####ggg",
		"..gggggggg",
	])
	s.paint(-7, -6, [
		"...yyyyyyyy",
		".yyyGGGGGGGGg",
		".yGGiiiiiiGGg",
		"yGGiiBBBBiiGGg",
		"yGiiBBuuBBiiGg",
		"yGiBBuiiuBBiGg",
		"yGiBBuiiuBBiGg",
		"GGiiBBuuBBiiGg",
		"GGGiiBBBBiiGgg",
		".GGGiiiiiiGgg",
		".gGGGGGGGGggg",
		"...gggggggg",
	])
	s.paint(-8, 11, ["...GGGGGGGGGG", ".Gggggggggggggg", "gggggggggggggggg"])


static func _totem(s: Sheet) -> void:
	_plinth(s)
	for y in range(-6, 8):
		s.paint(-4, y, ["sddmMmds"])
	s.paint(-10, -15, [
		"P.................P",
		"PM......PPP......MP",
		"PMm....PMMMP....mMP",
		"PMmm..PMmmmMP..mmMP",
		".MMmMPMdd#ddMPMmmM",
		"..MPMMd##P##dMMPM",
		"...MMd##PPP##dMM",
		"....Md#PPiPP#dM",
		"....md##PPP##dm",
		".....md##P##dm",
		"....MMmd###dmMM",
		"...PM..mmMmm..MP",
		"...M....mmm....M",
	])


static func _bell(s: Sheet) -> void:
	_plinth(s)
	s.paint(-11, -16, [
		".........yyyy",
		"........y....G",
		"........G....g",
		"......yyyyyyGGGG",
		".....yiiyyyyyGGGg",
		"....yiiyyyGGgGGGgg",
		"....yyiyyyGGGgGGgg",
		"....yiyyyGGGgGGGgg",
		"....yiyyyGGgGGGGgg",
		"...yyyyyyyyyyyyyGGg",
		"...yGGGGGGGGGGGGGgg",
		"...yiyyyGGTccTGGGgg",
		"...yiyyyGGTccTGGGgg",
		"..yyyyGGccccccccGggg",
		"..yyyGGGGGTccTGGGggg",
		".yyyyGGGGGTccTGGGGggg",
		"yyyyyyyyyyyyyyyyyyGGGG",
		"GGGGGGGGGGGGGGGGGGGggg",
		".gggggggggggggggggggg",
		".........Gggg",
		"........yyyGGg",
		".........GGgg",
	])


static func _pedestal(s: Sheet) -> void:
	# A faceted prism suspended between two brass arms on a fluted stone stand.
	s.paint(-8, -19, [
		".......yy",
		"......yiiy",
		".....yiiiyy",
		"....yiiyyyGG",
		"...yiiyyyGGGG",
		"..yiiyyyyGGGGG",
		".yyyyyyyyGGGGGG",
		"yyyyyyyyyGGGGGGG",
		"gGGGGGGGyyyyyyyg",
		".gGGGGGGyyyyyGg",
		"..gGGGGGyyyyGg",
		"...gGGGGyyyGg",
		"....gGGGyyGg",
		".....gGGyGg",
		"......gGGg",
		".......gg",
	])
	s.paint(-16, -1, [
		"....llllllllllllllllllllllll",
		"..liiiiiilllllllllllllllllslsd",
		".lsssssddddddddddddddddddddsssd",
		"illlllllllllllllllllllllllllllls",
		"sssssssssssssssssssssssssssssssd",
		"dddddddddddddgyyyygddddddddddddd",
		"....GggggggggGyyyyGggggggggg",
		".....lsddlsdddgGGgdddssddsd",
		".....lsddlsddd#cc#dddssddsd",
		".....lsddlsddd#TT#dddssddsd",
		"....llllllllllllllllllllllls",
		"..llsssssssssssssssssssssssssd",
		".llllllllllllllllllllllllllllls",
		"sssssssssssssssssssssssssssssssd",
		"dddddddddddddddddddddddddddddddd",
	])
	for i in 6:
		var x := 13 - i
		s.paint(-x - 1, -9 + i * 2, ["yGg", "yGg"])
		s.paint(x - 2, -9 + i * 2, ["yGg", "yGg"])
	for x in [-15, 10]:
		s.paint(x, -13, ["..y", ".yiy", "yyiyG", ".yGG", "..g"])


static func _practice_mat(s: Sheet) -> void:
	for y in range(-3, 18):
		s.paint(-24, y, ["d".repeat(48)])
		if y in [-2, 16]:
			s.paint(-23, y, ["s".repeat(46)])
		else:
			s.paint(-23, y, ["s" + "t".repeat(44) + "s"])
	for x in [-22, 19]:
		s.paint(x, -1, ["GGG", "GgG", "GGG"])
		s.paint(x, 12, ["GGG", "GgG", "GGG"])
		for i in 4:
			s.paint(x + 1, 3 + i * 2, ["s"])
