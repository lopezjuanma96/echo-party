extends RefCounted
## A quiet suit of armour behind the three live sockets. Mirror each half-row
## about the centre seam. The face, breastplate and shins sit under the buttons.

const Sheet := preload("res://tools/art/sheet.gd")
const HALF := [
	".................s",
	"..............sssl",
	"............ssllss",
	"...........sllssdd",
	"..........slssdddd",
	".........slsdddddd",
	".........ssddddddd",
	"........slsddddddd",
	"........ssdddddddd",
	"........ssdd######",
	"........sdd#######",
	"........sdd#######",
	"........sdd#######",
	"........sdd#######",
	"........sdd#######",
	"........ssd#######",
	"........dsdd######",
	".......gGgddd#####",
	"......gGggdddd####",
	".....sssgggdddd###",
	"....sllsssgggddddd",
	"...sllssdsssgggggg",
	"..slsssddddssddddd",
	".slsdddddddddddddd",
	".ssddddddddddddddd",
	"ssdddddddsdddddddd",
	"sdddddddssdddddddd",
	"ggggggggsddddddddd",
	".dssssdd#ddddddddd",
	".sddddd##ddddddddd",
	".sdddds##ddddddddd",
	".sdddsd##ddddddddd",
	".dddsdd##ddddddddd",
	"sssssdd##ddddddddd",
	"sdddddd##ddddddddd",
	"sddddd###ddddddddd",
	"gggggg##sggggggggg",
	".sddd###sgdddddddd",
	"sdddds#ssddddddddd",
	"sdddsd#sdddddddddd",
	"sdddsd#sdddddddddd",
	".dddd#ssdddssddddd",
	"......sdddssdddddd",
	".....ssdddssdddddd",
	".....sdddssddddddd",
	"....ssdddssddddddd",
	"....sdddssdddddddd",
	"...ssdddssdddddddd",
	"...sdddssddddddddd",
	"..sggggggggggggggg",
	"..ggdddddddddddddd",
	".......#ssdddddddd",
	"........sddddddddd",
	"........sddddddddd",
	"........sddddddddd",
	".......ssddddddddd",
	"......sssddddddddd",
	".....ssddddddddddd",
	"....sddddddddddddd",
	"....dddddddddddddd",
]


static func draw() -> Error:
	var sheet := Sheet.new(2, 64)
	var rows: Array[String] = []
	for half: String in HALF:
		rows.append(half + half.reverse())
	for frame in 2:
		if frame == 1:
			sheet.remap = {"g": "T", "G": "c", "s": "t", "l": "T"}
		sheet.paint(-18, -30, rows)
		sheet.finish(frame)
	return sheet.save("armoury")
