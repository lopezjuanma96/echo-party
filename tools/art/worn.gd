extends RefCounted

const Sheet := preload("res://tools/art/sheet.gd")
const Worn := preload("res://src/actor/worn_art.gd")


static func draw() -> Error:
	var ids := Worn.SETS + Worn.HATS
	var s := Sheet.new(ids.size())
	for i in ids.size():
		match ids[i]:
			&"iron_helm":
				s.paint(-3, -8, ["...ll", "..slls", "llsssss", "sdssdds"])
			&"bell_crown":
				s.paint(-3, -9, ["y..y..y", "GyGyGyG", "yyyiyyy", "GGGGGGG"])
			&"scout_hood":
				s.paint(-7, -10, [
					"CC",
					"cCc",
					".ccc",
					"..TcT",
					"...Tcc",
					"....Ty",
				])
			&"knife":
				s.paint(7, -2, [
					"...i",
					"..il",
					".il",
					"ys",
					".Gg",
					"sd",
				])
			&"sword_lance":
				s.paint(8, -11, [
					"..i",
					".ill",
					".ulB",
					"..G",
					"..g",
					"..G",
					"..g",
					"..G",
					"..g",
					"..G",
					"..g",
					"..G",
					"..g",
					"ssG",
					"ddg",
				])
			&"sword_shield":
				s.paint(7, -6, [
					"..i",
					".ill",
					".ilB",
					".ilB",
					".ilB",
					".ilB",
					".ilB",
					"yyyyy",
					"..G",
					".ss",
					".dd",
				])
			&"greatsword":
				s.paint(7, -12, [
					"....i",
					"...iil",
					"..iiull",
					"..ilBls",
					"..ilBls",
					"..ilBls",
					"..ilBls",
					"..ilBls",
					"..ilBls",
					"..ilBls",
					"..ilBls",
					"y.ilBls",
					"yyyyyyy",
					".GGGGG",
					"..Gg",
					".ssl",
					".ddd",
				])
			&"wand_staff":
				# The prism is already in the keeper’s hand.
				s.paint(10, 1, ["..C", ".C", "C"])
			&"storm_rod":
				s.paint(7, -8, [
					".....CC",
					"....CC",
					"...CC",
					"..CCCCc",
					"....cc",
					"...cc",
					"..c",
					"..G",
					"..G",
					".GGG",
					"llG",
					"ssG",
					"ddg",
				])
			&"orb_ward":
				s.paint(7, -5, [
					"..CCC",
					".Ciupc",
					"CiupVVc",
					"CupVVVc",
					"cpVVvvc",
					".cVVvc",
					"..ccc",
					"...T",
					"..TTT",
				])
			&"mace_sling":
				s.paint(7, -5, [
					"..lll",
					".lills",
					"llsssss",
					".lslsd",
					"..ddd",
					"...G",
					"...g",
					"...G",
					".slG",
					".dsg",
				])
			&"bell_staff":
				s.paint(7, -7, [
					"...y",
					"..yyy",
					".yiyGG",
					".yyGGg",
					".yGGgg",
					"yyyyyyG",
					"GGGGGGg",
					"...g",
					"...G",
					"...g",
					"..sG",
					"..dg",
				])
			&"censer":
				s.paint(6, -3, [
					"......c",
					".....C",
					"......c",
					".GGG..c",
					".sg.G.g",
					".dd..Gg",
					"....yyyy",
					"...yGyGGg",
					"...ccCccc",
					"....GGgg",
					".....gg",
				])
		s.finish(i)
	return s.save("worn")
