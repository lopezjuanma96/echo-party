class_name CloisterRooms
extends RefCounted
## The Sunken Cloister: slow water, enemies that hold ground or call help, and one
## room of every objective. Slot XP: 100, 110, 120, 130.

const PILLAR := Vector2(64.0, 64.0)
const BLOCK := Vector2(96.0, 96.0)

const ROOMS := {
	# A river crosses the nave; the ford in the middle is dry.
	&"flooded_nave": {
		"display_name": "Flooded Nave",
		"zone": &"sunken_cloister",
		"kind": &"combat",
		"size": Vector2(2000.0, 1200.0),
		"xp": 100,
		"par": 55.0,
		"entry_heal_fraction": 0.5,
		"obstacles": [
			Rect2(Vector2(560.0, -360.0), PILLAR),
			Rect2(Vector2(560.0, 296.0), PILLAR),
		],
		"hazards": [
			{"kind": &"water", "rects": [
				Rect2(Vector2(-150.0, -600.0), Vector2(300.0, 520.0)),
				Rect2(Vector2(-150.0, 80.0), Vector2(300.0, 520.0)),
			]},
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"shieldbearer", Vector2(380.0, 0.0), 1],
				[&"slinger", Vector2(780.0, 0.0), 1],
			], "per_echo": [
				[[&"cinderling", Vector2(360.0, 0.0), 2]],
				[[&"cinderling", Vector2(420.0, -300.0), 2]],
			]},
			{"max_alive": 1, "spawns": [
				[&"cinderling", Vector2(780.0, 240.0), 4],
				[&"shieldbearer", Vector2(420.0, -200.0), 1],
			]},
			{"max_alive": 1, "spawns": [
				[&"burrower", Vector2(300.0, 40.0), 1],
				[&"cinderling", Vector2(820.0, -160.0), 3],
			]},
		],
	},
	# Hold the dry island; the rest of the room is slow water for everyone.
	&"reed_walk": {
		"display_name": "Reed Walk",
		"zone": &"sunken_cloister",
		"kind": &"combat",
		"size": Vector2(1500.0, 1000.0),
		"exit_side": &"south",
		"xp": 100,
		"entry_heal_fraction": 0.5,
		"hazards": [
			{"kind": &"water", "rects": [
				Rect2(Vector2(-750.0, -500.0), Vector2(450.0, 1000.0)),
				Rect2(Vector2(300.0, -500.0), Vector2(450.0, 1000.0)),
				Rect2(Vector2(-300.0, -500.0), Vector2(600.0, 250.0)),
				Rect2(Vector2(-300.0, 170.0), Vector2(600.0, 330.0)),
			]},
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"slinger", Vector2(-560.0, 300.0), 1],
				[&"slinger", Vector2(560.0, 300.0), 1],
			]},
		],
		"objective": {"kind": &"survive", "seconds": 45.0},
		"stream": {
			"enemies": [[&"cinderling", 3.0], [&"burrower", 1.0]],
			"interval": 3.6, "cap": 4, "first": 2.0,
			"edges": [&"west", &"east", &"south"],
		},
	},
	# A solid block in the middle makes a ring; the totems stand in the corridors.
	&"drowned_ossuary": {
		"display_name": "Drowned Ossuary",
		"zone": &"sunken_cloister",
		"kind": &"combat",
		"size": Vector2(2300.0, 1500.0),
		"xp": 110,
		"par": 75.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [Rect2(Vector2(-420.0, -230.0), Vector2(840.0, 460.0))],
		"hazards": [
			{"kind": &"water", "rects": [
				Rect2(Vector2(-340.0, -640.0), Vector2(480.0, 220.0)),
				Rect2(Vector2(-140.0, 420.0), Vector2(480.0, 220.0)),
			]},
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"bellringer", Vector2(800.0, -300.0), 1],
				[&"shieldbearer", Vector2(400.0, 500.0), 1],
			]},
		],
		"objective": {
			"kind": &"destroy", "health": 420.0,
			"totems": [Vector2(-100.0, -530.0), Vector2(780.0, 80.0)],
		},
		"stream": {
			"enemies": [[&"burrower", 2.0], [&"cinderling", 2.0], [&"shieldbearer", 1.0]],
			"interval": 4.2, "cap": 4, "first": 3.0,
			"edges": [&"west", &"east", &"north", &"south"],
		},
	},
	# The marked caster keeps to the far end and fights from the water.
	&"tide_vault": {
		"display_name": "Tide Vault",
		"zone": &"sunken_cloister",
		"kind": &"combat",
		"size": Vector2(1900.0, 1200.0),
		"exit_side": &"north",
		"xp": 110,
		"par": 60.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-500.0, -150.0), PILLAR),
			Rect2(Vector2(436.0, -150.0), PILLAR),
			Rect2(Vector2(-32.0, -300.0), PILLAR),
		],
		"hazards": [
			{"kind": &"water", "rects": [
				Rect2(Vector2(-700.0, -80.0), Vector2(520.0, 240.0)),
				Rect2(Vector2(180.0, -80.0), Vector2(520.0, 240.0)),
			]},
		],
		"objective": {
			"kind": &"hunt", "enemy_id": &"bellringer", "position": Vector2(0.0, -420.0),
			"health": 10.0, "damage": 1.0,
		},
		"stream": {
			"enemies": [[&"twin_wisp", 2.0], [&"cinderling", 2.0]],
			"interval": 3.4, "cap": 6, "first": 3.0,
			"edges": [&"west", &"east", &"north"],
		},
	},
	# The bell stands on a dry crossing; four pools hem it in.
	&"silent_belfry": {
		"display_name": "Silent Belfry",
		"zone": &"sunken_cloister",
		"kind": &"combat",
		"size": Vector2(1300.0, 1300.0),
		"exit_side": &"south",
		"xp": 120,
		"entry_heal_fraction": 0.25,
		"hazards": [
			{"kind": &"water", "rects": [
				Rect2(Vector2(-560.0, -560.0), Vector2(380.0, 380.0)),
				Rect2(Vector2(180.0, -560.0), Vector2(380.0, 380.0)),
				Rect2(Vector2(-560.0, 180.0), Vector2(380.0, 380.0)),
				Rect2(Vector2(180.0, 180.0), Vector2(380.0, 380.0)),
			]},
		],
		"objective": {
			"kind": &"defend", "position": Vector2(0.0, 0.0), "seconds": 60.0, "bell_health": 520.0,
		},
		"stream": {
			"enemies": [[&"burrower", 2.0], [&"cinderling", 3.0], [&"chanter", 1.0]],
			"interval": 3.4, "cap": 5, "first": 4.0,
			"edges": [&"west", &"east", &"north"],
		},
	},
	&"lantern_cloister": {
		"display_name": "Lantern Cloister",
		"zone": &"sunken_cloister",
		"kind": &"combat",
		"size": Vector2(2800.0, 1700.0),
		"xp": 120,
		"par": 80.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-500.0, -300.0), BLOCK),
			Rect2(Vector2(200.0, 200.0), BLOCK),
			Rect2(Vector2(800.0, -400.0), BLOCK),
		],
		"hazards": [
			{"kind": &"water", "rects": [
				Rect2(Vector2(-200.0, -850.0), Vector2(260.0, 700.0)),
				Rect2(Vector2(500.0, 100.0), Vector2(260.0, 750.0)),
				Rect2(Vector2(-1000.0, 300.0), Vector2(600.0, 200.0)),
			]},
		],
		"objective": {
			"kind": &"find", "count": 3,
			"candidates": [
				Vector2(-1100.0, -450.0), Vector2(-700.0, 640.0), Vector2(100.0, -620.0),
				Vector2(180.0, 620.0), Vector2(1100.0, 500.0), Vector2(1150.0, -550.0),
				Vector2(-300.0, 20.0), Vector2(650.0, -60.0),
			],
		},
		"stream": {
			"enemies": [[&"cinderling", 2.0], [&"bellringer", 1.0]],
			"interval": 5.0, "cap": 4, "first": 5.0,
			"edges": [&"west", &"east", &"north", &"south"],
		},
	},
	&"choir_steps": {
		"display_name": "Choir Steps",
		"zone": &"sunken_cloister",
		"kind": &"combat",
		"size": Vector2(3200.0, 800.0),
		"xp": 130,
		"par": 60.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-300.0, -200.0), PILLAR),
			Rect2(Vector2(300.0, 136.0), PILLAR),
			Rect2(Vector2(900.0, -200.0), PILLAR),
		],
		"hazards": [
			{"kind": &"water", "rects": [Rect2(Vector2(-100.0, -400.0), Vector2(360.0, 330.0))]},
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"chanter", Vector2(-120.0, -230.0), 1],
				[&"burrower", Vector2(100.0, 0.0), 2],
			]},
			{"max_alive": 1, "spawns": [
				[&"shieldbearer", Vector2(500.0, 0.0), 1],
				[&"bellringer", Vector2(1000.0, 200.0), 1],
			]},
			{"max_alive": 1, "spawns": [
				[&"cinderling", Vector2(1250.0, 0.0), 4],
				[&"twin_wisp", Vector2(1300.0, -230.0), 1],
			]},
			{"max_alive": 1, "spawns": [
				[&"shieldbearer", Vector2(1100.0, 0.0), 1, &"warding"],
				[&"chanter", Vector2(1300.0, -200.0), 1],
			]},
		],
	},
	# A Chanter wards the wall of guards it hides behind; more keep arriving beside it.
	&"sluice_gate": {
		"display_name": "Sluice Gate",
		"zone": &"sunken_cloister",
		"kind": &"combat",
		"size": Vector2(1300.0, 2400.0),
		"exit_side": &"north",
		"xp": 130,
		"par": 70.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-300.0, -100.0), PILLAR),
			Rect2(Vector2(236.0, -100.0), PILLAR),
			Rect2(Vector2(-300.0, 400.0), PILLAR),
			Rect2(Vector2(236.0, 400.0), PILLAR),
		],
		"hazards": [
			{"kind": &"water", "rects": [
				Rect2(Vector2(-650.0, 120.0), Vector2(460.0, 160.0)),
				Rect2(Vector2(190.0, 120.0), Vector2(460.0, 160.0)),
			]},
		],
		"objective": {
			"kind": &"hunt", "enemy_id": &"chanter", "position": Vector2(0.0, -800.0),
			"health": 9.0, "damage": 1.0,
			"guard": [
				[&"shieldbearer", Vector2(-160.0, -620.0), 1],
				[&"shieldbearer", Vector2(160.0, -620.0), 1],
				[&"cinderling", Vector2(0.0, -560.0), 3],
			],
		},
		"stream": {
			"enemies": [[&"shieldbearer", 1.0], [&"burrower", 2.0], [&"cinderling", 2.0]],
			"interval": 5.0, "cap": 4, "first": 6.0,
			"edges": [&"north"], "near_elite": true,
		},
	},
}
