class_name OldCourtRooms
extends RefCounted
## The Old Court: today's rooms, plus one room of each objective that a first run
## can meet. Slot XP: 200, 90, 150, 70, so level 4 comes with the Gate Yard, the job
## early in the second room and level 6 by the end of the third.

const PILLAR := Vector2(64.0, 64.0)
const BLOCK := Vector2(96.0, 96.0)

const ROOMS := {
	&"gate_yard": {
		"display_name": "Gate Yard",
		"zone": &"old_court",
		"kind": &"combat",
		"xp": 200,
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"drifter", Vector2(60.0, -180.0), 1],
				[&"drifter", Vector2(60.0, 180.0), 1],
			], "per_echo": [
				[[&"drifter", Vector2(200.0, 0.0), 1]],
				[[&"skitter", Vector2(300.0, -60.0), 2]],
			]},
			{"max_alive": 0, "spawns": [
				[&"drifter", Vector2(220.0, -60.0), 1],
				[&"drifter", Vector2(220.0, 60.0), 1],
			], "per_echo": [
				[[&"drifter", Vector2(320.0, 180.0), 1]],
				[[&"skitter", Vector2(320.0, -180.0), 2]],
			]},
		],
	},
	&"slinger_walk": {
		"display_name": "Slinger Walk",
		"zone": &"old_court",
		"kind": &"combat",
		"xp": 90,
		"par": 40.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-96.0, -192.0), PILLAR),
			Rect2(Vector2(-96.0, 128.0), PILLAR),
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"slinger", Vector2(220.0, -120.0), 1],
			], "per_echo": [
				[[&"skitter", Vector2(240.0, 60.0), 2]],
				[[&"slinger", Vector2(260.0, 180.0), 1]],
			]},
			{"max_alive": 0, "spawns": [
				[&"skitter", Vector2(180.0, 140.0), 4],
				[&"slinger", Vector2(420.0, -160.0), 1],
			], "per_echo": [
				[[&"skitter", Vector2(260.0, -120.0), 2]],
				[[&"slinger", Vector2(340.0, 20.0), 1]],
			]},
			{"max_alive": 1, "spawns": [
				[&"drifter", Vector2(300.0, -60.0), 1],
				[&"drifter", Vector2(300.0, 60.0), 1],
				[&"skitter", Vector2(520.0, 0.0), 3],
			]},
			{"max_alive": 1, "spawns": [
				[&"slinger", Vector2(520.0, -220.0), 1],
				[&"slinger", Vector2(520.0, 220.0), 1],
				[&"skitter", Vector2(300.0, 0.0), 3],
			]},
			{"max_alive": 0, "spawns": [
				[&"hexcaller", Vector2(480.0, -20.0), 1],
				[&"skitter", Vector2(260.0, 180.0), 3],
				[&"drifter", Vector2(260.0, -180.0), 2],
			]},
			{"max_alive": 2, "spawns": [
				[&"skitter", Vector2(520.0, -100.0), 5],
				[&"slinger", Vector2(540.0, 160.0), 1],
			]},
			{"max_alive": 1, "spawns": [
				[&"hexcaller", Vector2(540.0, 0.0), 1],
				[&"skitter", Vector2(300.0, -200.0), 4],
				[&"slinger", Vector2(480.0, 220.0), 1],
			]},
		],
	},
	&"skitter_pens": {
		"display_name": "Skitter Pens",
		"zone": &"old_court",
		"kind": &"combat",
		"xp": 90,
		"par": 40.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(40.0, -32.0), PILLAR),
			Rect2(Vector2(360.0, -224.0), PILLAR),
			Rect2(Vector2(360.0, 160.0), PILLAR),
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"skitter", Vector2(220.0, 100.0), 4],
			], "per_echo": [
				[[&"skitter", Vector2(220.0, -100.0), 2]],
				[[&"slinger", Vector2(240.0, -220.0), 1]],
			]},
			{"max_alive": 0, "spawns": [
				[&"slinger", Vector2(240.0, -80.0), 1],
				[&"drifter", Vector2(260.0, 200.0), 2],
			], "per_echo": [
				[[&"skitter", Vector2(240.0, 60.0), 2]],
				[[&"slinger", Vector2(240.0, 180.0), 1]],
			]},
			{"max_alive": 1, "spawns": [
				[&"skitter", Vector2(500.0, -60.0), 4],
				[&"slinger", Vector2(520.0, 200.0), 1],
			]},
			{"max_alive": 1, "spawns": [
				[&"slinger", Vector2(540.0, -180.0), 1],
				[&"drifter", Vector2(300.0, 0.0), 2],
			]},
			{"max_alive": 0, "spawns": [
				[&"skitter", Vector2(300.0, -100.0), 4],
				[&"hexcaller", Vector2(520.0, 40.0), 1],
			]},
			{"max_alive": 2, "spawns": [
				[&"skitter", Vector2(520.0, 270.0), 5],
				[&"slinger", Vector2(540.0, -200.0), 1],
				[&"drifter", Vector2(300.0, 100.0), 1],
			]},
			{"max_alive": 1, "spawns": [
				[&"slinger", Vector2(560.0, 0.0), 2],
				[&"drifter", Vector2(260.0, -330.0), 2],
				[&"skitter", Vector2(500.0, 290.0), 4],
			]},
		],
	},
	&"cellar_stair": {
		"display_name": "Cellar Stair",
		"zone": &"old_court",
		"kind": &"combat",
		"size": Vector2(1300.0, 1300.0),
		"exit_side": &"north",
		"xp": 90,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-260.0, -260.0), PILLAR),
			Rect2(Vector2(196.0, -260.0), PILLAR),
			Rect2(Vector2(-260.0, 196.0), PILLAR),
			Rect2(Vector2(196.0, 196.0), PILLAR),
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"slinger", Vector2(-400.0, -120.0), 1],
				[&"slinger", Vector2(400.0, -120.0), 1],
			]},
		],
		"objective": {"kind": &"survive", "seconds": 45.0},
		"stream": {
			"enemies": [[&"drifter", 3.0], [&"skitter", 2.0]],
			"interval": 3.0, "cap": 5, "first": 2.0,
			"edges": [&"west", &"east", &"north"],
		},
	},
	&"bell_vestry": {
		"display_name": "Bell Vestry",
		"zone": &"old_court",
		"kind": &"combat",
		"xp": 150,
		"par": 50.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-140.0, -200.0), PILLAR),
			Rect2(Vector2(-140.0, 136.0), PILLAR),
			Rect2(Vector2(260.0, -200.0), PILLAR),
			Rect2(Vector2(260.0, 136.0), PILLAR),
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"hexcaller", Vector2(140.0, -20.0), 1],
				[&"skitter", Vector2(360.0, 0.0), 3],
			], "per_echo": [
				[[&"skitter", Vector2(200.0, 50.0), 2]],
				[[&"slinger", Vector2(400.0, 0.0), 1]],
			]},
			{"max_alive": 0, "spawns": [
				[&"brute", Vector2(140.0, 40.0), 1],
				[&"drifter", Vector2(180.0, -120.0), 1],
			], "per_echo": [
				[[&"skitter", Vector2(200.0, -60.0), 2]],
				[[&"hexcaller", Vector2(400.0, 0.0), 1]],
			]},
			{"max_alive": 1, "spawns": [
				[&"slinger", Vector2(430.0, 110.0), 1],
				[&"skitter", Vector2(420.0, -120.0), 4],
			]},
			{"max_alive": 1, "spawns": [
				[&"drifter", Vector2(200.0, -20.0), 2],
				[&"slinger", Vector2(480.0, -20.0), 1],
			]},
			{"max_alive": 0, "spawns": [
				[&"hexcaller", Vector2(470.0, 60.0), 1],
				[&"skitter", Vector2(380.0, -60.0), 3],
				[&"drifter", Vector2(180.0, 100.0), 1],
			]},
			{"max_alive": 2, "spawns": [
				[&"slinger", Vector2(520.0, 140.0), 1],
				[&"skitter", Vector2(400.0, -100.0), 4],
			]},
			{"max_alive": 1, "spawns": [
				[&"drifter", Vector2(150.0, 240.0), 2],
				[&"slinger", Vector2(560.0, -160.0), 1],
				[&"skitter", Vector2(420.0, 0.0), 4],
			]},
		],
	},
	&"brute_yard": {
		"display_name": "Brute Yard",
		"zone": &"old_court",
		"kind": &"combat",
		"xp": 150,
		"par": 50.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [Rect2(Vector2(-48.0, -48.0), BLOCK)],
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"brute", Vector2(200.0, -160.0), 1],
				[&"skitter", Vector2(360.0, 160.0), 3],
			], "per_echo": [
				[[&"skitter", Vector2(220.0, 60.0), 2]],
				[[&"slinger", Vector2(320.0, 0.0), 1]],
			]},
			{"max_alive": 0, "spawns": [
				[&"hexcaller", Vector2(220.0, 160.0), 1],
				[&"slinger", Vector2(420.0, -100.0), 1],
			], "per_echo": [
				[[&"skitter", Vector2(200.0, -100.0), 2]],
				[[&"brute", Vector2(280.0, -40.0), 1]],
			]},
			{"max_alive": 1, "spawns": [
				[&"drifter", Vector2(300.0, -120.0), 2],
				[&"skitter", Vector2(460.0, 80.0), 4],
			]},
			{"max_alive": 1, "spawns": [
				[&"slinger", Vector2(520.0, -200.0), 1],
				[&"drifter", Vector2(320.0, 220.0), 2],
			]},
			{"max_alive": 0, "spawns": [
				[&"hexcaller", Vector2(480.0, 0.0), 1],
				[&"skitter", Vector2(300.0, -200.0), 3],
				[&"brute", Vector2(400.0, 160.0), 1],
			]},
			{"max_alive": 1, "spawns": [
				[&"hexcaller", Vector2(560.0, 200.0), 1],
				[&"drifter", Vector2(300.0, -120.0), 2],
			]},
		],
	},
	&"hex_hall": {
		"display_name": "Hex Hall",
		"zone": &"old_court",
		"kind": &"combat",
		"size": Vector2(3000.0, 800.0),
		"xp": 150,
		"par": 70.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-400.0, -200.0), PILLAR),
			Rect2(Vector2(300.0, 136.0), PILLAR),
			Rect2(Vector2(1000.0, -200.0), PILLAR),
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"drifter", Vector2(-200.0, -200.0), 1],
				[&"drifter", Vector2(-200.0, 200.0), 1],
				[&"skitter", Vector2(200.0, 0.0), 3],
			]},
		],
		"objective": {"kind": &"destroy", "totems": [Vector2(600.0, -180.0), Vector2(1250.0, 170.0)], "health": 360.0},
		"stream": {
			"enemies": [[&"drifter", 2.0], [&"skitter", 2.0], [&"slinger", 1.0]],
			"interval": 3.0, "cap": 7, "first": 3.0,
			"edges": [&"west", &"east", &"north", &"south"],
		},
	},
	&"archive_loft": {
		"display_name": "Archive Loft",
		"zone": &"old_court",
		"kind": &"combat",
		"size": Vector2(2600.0, 1500.0),
		"exit_side": &"south",
		"xp": 70,
		"par": 70.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-700.0, -100.0), PILLAR),
			Rect2(Vector2(100.0, 0.0), PILLAR),
			Rect2(Vector2(700.0, -200.0), PILLAR),
			Rect2(Vector2(-200.0, 300.0), PILLAR),
			Rect2(Vector2(850.0, 300.0), PILLAR),
		],
		"objective": {
			"kind": &"find", "count": 3,
			"candidates": [
				Vector2(-1050.0, 350.0), Vector2(-1100.0, -250.0), Vector2(-500.0, 550.0),
				Vector2(450.0, -450.0), Vector2(1000.0, 200.0), Vector2(1050.0, -300.0),
				Vector2(300.0, 500.0), Vector2(-300.0, -60.0),
			],
		},
		"stream": {
			"enemies": [[&"skitter", 3.0], [&"drifter", 1.0]],
			"interval": 3.8, "cap": 5, "first": 4.0,
			"edges": [&"west", &"east", &"north"],
		},
	},
	&"pale_gallery": {
		"display_name": "Pale Gallery",
		"zone": &"old_court",
		"kind": &"combat",
		"size": Vector2(1300.0, 2400.0),
		"exit_side": &"north",
		"xp": 70,
		"par": 60.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-300.0, -500.0), PILLAR),
			Rect2(Vector2(236.0, -500.0), PILLAR),
			Rect2(Vector2(-120.0, 100.0), PILLAR),
			Rect2(Vector2(-300.0, 500.0), PILLAR),
			Rect2(Vector2(236.0, 500.0), PILLAR),
		],
		"objective": {
			"kind": &"hunt", "enemy_id": &"slinger", "position": Vector2(0.0, -800.0),
			"health": 22.0, "damage": 1.0,
		},
		"stream": {
			"enemies": [[&"drifter", 3.0], [&"skitter", 3.0], [&"slinger", 1.0]],
			"interval": 3.5, "cap": 5, "first": 3.0,
			"edges": [&"north", &"west", &"east"],
		},
	},
}
