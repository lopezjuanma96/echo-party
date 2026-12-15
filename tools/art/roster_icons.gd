extends RefCounted

const Sheet := preload("res://tools/art/sheet.gd")


static func draw() -> Error:
	var icons := Sheet.new(5, 16)
	# Echo Anchor. Sea-glass eye, brass stock and flukes.
	icons.paint(-7, -7, [
		".....cccc",
		"....cCCcct",
		"....cC..ct",
		"....cc..Tt",
		".....cTTt",
		"...yyyyyyGG",
		"...GGGyGGgg",
		"......yG",
		".y....yG....y",
		"yyG...yG...yyG",
		"GyGG..yG..yGGg",
		".GG..cyGc..Gg",
		"..GyyGyyGyyg",
		"....gGGGGg",
	])
	icons.finish(0)
	# Interrupt, area, sustain and range.
	icons.paint(-5, -6, [
		".....yyyyy",
		"....yyiyG",
		"...yyiyG",
		"..yyiyG",
		".yyiyGGGGG",
		"yyyyyyyyG",
		"ggggGyyG",
		"....yyG",
		"...yyG",
		"..yyG",
		".yG",
		"G",
	])
	icons.finish(1)
	icons.paint(-7, -6, [
		"......pp",
		"..p...pV...p",
		"..Vp..pV..pV",
		"...V......V",
		".....pCCp",
		"....pCppCp",
		"..VVpCppCpVV",
		".pV..pCCp..Vp",
		"pV..........Vp",
		"pV..........Vp",
		".ppp......ppp",
		"...pppppppp",
	])
	icons.finish(2)
	icons.paint(-6, -6, [
		"....CCCC",
		"....Cccc",
		"....Cccc",
		"....Cccc",
		"CCCCCcccCCCC",
		"CccccccccccT",
		"CccccccccccT",
		"TTTTccccTTTT",
		"....cccT",
		"....cccT",
		"....cccT",
		"....TTTT",
	])
	icons.finish(3)
	icons.paint(-6, -6, [
		".....uu",
		"...uuCCuu",
		"..uB.uu.Bu",
		".uB......Bu",
		".u........u",
		"uCu..CC..uCu",
		"uCu..CC..uCu",
		".u........u",
		".uB......Bu",
		"..uB.uu.Bu",
		"...uuCCuu",
		".....uu",
	])
	icons.finish(4)
	return icons.save("roster_icons")
