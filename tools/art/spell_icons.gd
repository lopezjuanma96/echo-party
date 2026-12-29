extends RefCounted
## 16×16, one clear pixel around every silhouette for Sheet's ink contour.

const Sheet := preload("res://tools/art/sheet.gd")


static func draw() -> Error:
	var icons := Sheet.new(6, 16)
	# Mend. Split the green enamel down the middle, with a small ivory glint.
	icons.paint(-7, -7, [
		".....CCCC",
		".....CccT",
		".....CccT",
		".....CccT",
		".....CccT",
		"CCCCCCccTCCCCc",
		"CccccciicccccT",
		"CccccciicccccT",
		"TTTTTcccTTTTTT",
		".....CccT",
		".....CccT",
		".....CccT",
		".....CccT",
		".....TTTT",
	])
	icons.finish(0)
	# Sanctuary. A sprouting cowl on a pool, with a tiny cross above.
	icons.paint(-7, -7, [
		"......yy",
		"....yyiiyy",
		"....yyiiyy",
		"......GG",
		"CC....GG....CC",
		"cCCc......cCCc",
		"TccCc....cCccT",
		".TcccC..CcccT",
		"..TTccCCccTT",
		"...tTTccTTt",
		".Cc...cc...cC",
		"cc..CccccC..cc",
		".Tcc......ccT",
		"...TTccccTT",
	])
	icons.finish(1)
	# Guard. A broad heater shield with a folded cobalt face and brass boss.
	icons.paint(-7, -7, [
		".....yyyy",
		"..yyyiiiiyyy",
		"yyiuuuuBBBByyG",
		"yiuuuuuBBBBbbG",
		"yiuuBBByBBbbbG",
		"yiuBBByiybbbbG",
		"yiuBByiiGybbbG",
		".yuBBByGGbbbG",
		".yuBBBbGbbbbG",
		"..yBBBbbbbbg",
		"...yBBbbbbG",
		"....yybbGG",
		".....yyGG",
		"......GG",
	])
	icons.finish(2)
	# Shield Bash. A side-on shield with speed lines and a flash at contact.
	icons.paint(-7, -7, [
		"...yyy......y",
		"...iiGG....y",
		"...iuBG...y",
		"...iuuBG....y",
		"uCCiuuBG...iy",
		"...iuBBG..iiyG",
		"...iuBBG.iiiyy",
		"uCCiuBBG.iiiyy",
		"...iuBBG..iiyG",
		"...iuBBG...iy",
		".uuiuBBG....y",
		"...iuBG...y",
		"...iyGG....y",
		"...GG.......y",
	])
	icons.finish(3)
	# Frost Ring. Forked ice crystal.
	icons.paint(-7, -7, [
		"......CC",
		"...c..CC..c",
		"....c.CC.c",
		".C...cccc...C",
		".CC...cc...CC",
		"..CC..CC..CC",
		"cccccCiiCccccc",
		"TTcccCiiCcccTT",
		"..cC..CC..Cc",
		".cc...cc...cc",
		".c...cccc...c",
		"....c.CC.c",
		"...T..CC..T",
		"......cc",
	])
	icons.finish(4)
	# Meteor. Three streaming tails, a dark amethyst stone, a bright leading arc.
	icons.paint(-7, -7, [
		".........c...C",
		"........c...Cc",
		".......c...Ccp",
		"......c...Ccp",
		".....c..pCcp.c",
		"...ccccpCcp.c",
		"..cCpppVcp.c",
		".cCpVVVpV.c",
		"CCpVVVvpVc",
		"CCpVVvvVc",
		"CicpvvvVc",
		".CiicVVc",
		"..CCCCc",
		"...ccT",
	])
	icons.finish(5)
	return icons.save("spell_icons")
