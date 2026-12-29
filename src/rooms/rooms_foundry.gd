class_name FoundryRooms
extends RefCounted
## The Ember Foundry: vents that flare on a beat, heavier rooms, and one room of
## every objective. Slot XP: 130, 140, 150, 160. A vent is `points` and a
## `radius`; each one flares every `period` seconds, staggered along the list.

const PILLAR := Vector2(64.0, 64.0)
const BLOCK := Vector2(96.0, 96.0)

const ROOMS := {
	&"slag_yard": {
		"display_name": "Slag Yard",
		"zone": &"ember_foundry",
		"kind": &"combat",
		"size": Vector2(2000.0, 1200.0),
		"xp": 130,
		"par": 55.0,
		"entry_heal_fraction": 0.5,
		"obstacles": [
			Rect2(Vector2(-80.0, -32.0), PILLAR),
			Rect2(Vector2(560.0, -380.0), PILLAR),
			Rect2(Vector2(560.0, 316.0), PILLAR),
		],
		"hazards": [
			{"kind": &"vents", "points": [Vector2(-60.0, -260.0), Vector2(-60.0, 260.0), Vector2(420.0, 0.0)],
				"radius": 110.0, "period": 7.0},
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"brute", Vector2(500.0, -200.0), 1],
				[&"cinderling", Vector2(640.0, 220.0), 4],
			], "per_echo": [
				[[&"cinderling", Vector2(420.0, 0.0), 3]],
				[[&"shieldbearer", Vector2(520.0, 120.0), 1]],
			]},
			{"max_alive": 1, "spawns": [
				[&"shieldbearer", Vector2(300.0, -100.0), 2],
				[&"bellringer", Vector2(760.0, 120.0), 1],
			]},
			{"max_alive": 1, "spawns": [
				[&"cinderling", Vector2(700.0, -250.0), 5],
				[&"twin_wisp", Vector2(780.0, 280.0), 1],
				[&"chanter", Vector2(820.0, 0.0), 1],
			]},
		],
	},
	&"crucible_run": {
		"display_name": "Crucible Run",
		"zone": &"ember_foundry",
		"kind": &"combat",
		"size": Vector2(2000.0, 1400.0),
		"exit_side": &"north",
		"xp": 130,
		"entry_heal_fraction": 0.5,
		"obstacles": [Rect2(Vector2(-350.0, -200.0), Vector2(700.0, 400.0))],
		"hazards": [
			{"kind": &"vents", "points": [
				Vector2(-640.0, -400.0), Vector2(640.0, -400.0), Vector2(0.0, -470.0),
				Vector2(-640.0, 400.0), Vector2(640.0, 400.0),
			], "radius": 100.0, "period": 6.0},
		],
		"objective": {"kind": &"survive", "seconds": 55.0},
		"stream": {
			"enemies": [[&"cinderling", 3.0], [&"shieldbearer", 1.0], [&"bellringer", 1.0]],
			"interval": 3.4, "cap": 5, "first": 2.0,
			"edges": [&"west", &"east", &"north"],
		},
	},
	&"cinder_works": {
		"display_name": "Cinder Works",
		"zone": &"ember_foundry",
		"kind": &"combat",
		"size": Vector2(2300.0, 1300.0),
		"exit_side": &"south",
		"xp": 140,
		"par": 75.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-600.0, 0.0), PILLAR),
			Rect2(Vector2(536.0, 100.0), PILLAR),
		],
		"hazards": [
			{"kind": &"vents", "points": [Vector2(-760.0, 280.0), Vector2(100.0, 340.0), Vector2(860.0, -120.0)],
				"radius": 110.0, "period": 7.0},
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"shieldbearer", Vector2(-300.0, 250.0), 1],
				[&"bellringer", Vector2(700.0, 400.0), 1],
			]},
		],
		"objective": {
			"kind": &"destroy", "health": 380.0,
			"totems": [Vector2(-800.0, 360.0), Vector2(100.0, 280.0), Vector2(820.0, -200.0)],
		},
		"stream": {
			"enemies": [[&"cinderling", 3.0], [&"shieldbearer", 1.0], [&"twin_wisp", 0.5]],
			"interval": 4.4, "cap": 5, "first": 3.0,
			"edges": [&"west", &"east", &"north"],
		},
	},
	&"cold_forge": {
		"display_name": "Cold Forge",
		"zone": &"ember_foundry",
		"kind": &"combat",
		"size": Vector2(3000.0, 800.0),
		"xp": 140,
		"par": 60.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-300.0, -200.0), PILLAR),
			Rect2(Vector2(500.0, 136.0), PILLAR),
			Rect2(Vector2(1100.0, -200.0), PILLAR),
		],
		"hazards": [
			{"kind": &"vents", "points": [Vector2(100.0, 0.0), Vector2(800.0, 0.0), Vector2(1250.0, 0.0)],
				"radius": 100.0, "period": 6.0},
		],
		"objective": {
			"kind": &"hunt", "enemy_id": &"brute", "modifier": &"swift", "position": Vector2(1250.0, 100.0),
			"health": 1.4, "damage": 1.0,
		},
		"stream": {
			"enemies": [[&"cinderling", 3.0], [&"shieldbearer", 1.0]],
			"interval": 4.2, "cap": 4, "first": 3.0,
			"edges": [&"west", &"east", &"north", &"south"],
		},
	},
	&"bell_foundry": {
		"display_name": "Bell Foundry",
		"zone": &"ember_foundry",
		"kind": &"combat",
		"size": Vector2(1300.0, 1300.0),
		"exit_side": &"north",
		"xp": 150,
		"entry_heal_fraction": 0.25,
		"hazards": [
			{"kind": &"vents", "points": [
				Vector2(-300.0, -300.0), Vector2(300.0, -300.0), Vector2(-300.0, 300.0), Vector2(300.0, 300.0),
			], "radius": 100.0, "period": 8.0},
		],
		"objective": {
			"kind": &"defend", "position": Vector2(0.0, 0.0), "seconds": 65.0, "bell_health": 720.0,
		},
		"stream": {
			"enemies": [[&"cinderling", 3.0], [&"shieldbearer", 1.0]],
			"interval": 3.8, "cap": 5, "first": 5.0,
			"edges": [&"west", &"east"],
		},
	},
	&"ash_warrens": {
		"display_name": "Ash Warrens",
		"zone": &"ember_foundry",
		"kind": &"combat",
		"size": Vector2(2900.0, 1700.0),
		"xp": 150,
		"par": 85.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-600.0, -200.0), BLOCK),
			Rect2(Vector2(100.0, 300.0), BLOCK),
			Rect2(Vector2(700.0, -300.0), BLOCK),
			Rect2(Vector2(1000.0, 400.0), BLOCK),
		],
		"hazards": [
			{"kind": &"vents", "points": [Vector2(-200.0, -400.0), Vector2(450.0, 100.0), Vector2(1100.0, -50.0)],
				"radius": 110.0, "period": 7.0},
		],
		"objective": {
			"kind": &"find", "count": 3,
			"candidates": [
				Vector2(-1150.0, 550.0), Vector2(-1000.0, -600.0), Vector2(-100.0, 640.0),
				Vector2(-200.0, -650.0), Vector2(600.0, 620.0), Vector2(1150.0, -600.0),
				Vector2(1250.0, 250.0), Vector2(350.0, -100.0),
			],
		},
		"stream": {
			"enemies": [[&"cinderling", 3.0], [&"bellringer", 1.0]],
			"interval": 4.5, "cap": 5, "first": 5.0,
			"edges": [&"west", &"east", &"north", &"south"],
		},
	},
	&"furnace_row": {
		"display_name": "Furnace Row",
		"zone": &"ember_foundry",
		"kind": &"combat",
		"size": Vector2(1500.0, 950.0),
		"exit_side": &"south",
		"xp": 160,
		"par": 60.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [
			Rect2(Vector2(-200.0, -60.0), PILLAR),
			Rect2(Vector2(136.0, 60.0), PILLAR),
		],
		"hazards": [
			{"kind": &"vents", "points": [
				Vector2(-420.0, -100.0), Vector2(420.0, -100.0), Vector2(0.0, 150.0),
			], "radius": 100.0, "period": 6.0},
		],
		"waves": [
			{"max_alive": 0, "spawns": [
				[&"brute", Vector2(-200.0, 100.0), 1],
				[&"cinderling", Vector2(340.0, -60.0), 4],
			]},
			{"max_alive": 1, "spawns": [
				[&"shieldbearer", Vector2(-300.0, 80.0), 1],
				[&"bellringer", Vector2(520.0, 150.0), 1],
			]},
			{"max_alive": 1, "spawns": [
				[&"cinderling", Vector2(500.0, 100.0), 4],
				[&"twin_wisp", Vector2(540.0, -150.0), 1],
			]},
			{"max_alive": 1, "spawns": [
				[&"brute", Vector2(60.0, 200.0), 1, &"splitting"],
				[&"chanter", Vector2(-400.0, 150.0), 1],
			]},
		],
	},
	&"ladle_hall": {
		"display_name": "Ladle Hall",
		"zone": &"ember_foundry",
		"kind": &"combat",
		"size": Vector2(2200.0, 1500.0),
		"xp": 160,
		"par": 70.0,
		"entry_heal_fraction": 0.25,
		"obstacles": [Rect2(Vector2(-340.0, -220.0), Vector2(680.0, 440.0))],
		"hazards": [
			{"kind": &"vents", "points": [Vector2(-700.0, -500.0), Vector2(700.0, -500.0), Vector2(700.0, 500.0), Vector2(-700.0, 500.0)],
				"radius": 110.0, "period": 8.0},
		],
		"objective": {
			"kind": &"hunt", "enemy_id": &"brute", "position": Vector2(700.0, 0.0),
			"health": 1.5, "damage": 1.0,
			"guard": [
				[&"shieldbearer", Vector2(560.0, -160.0), 1],
				[&"shieldbearer", Vector2(560.0, 160.0), 1],
				[&"cinderling", Vector2(620.0, 0.0), 4],
			],
		},
		"stream": {
			"enemies": [[&"cinderling", 3.0], [&"shieldbearer", 1.0], [&"twin_wisp", 1.0]],
			"interval": 5.0, "cap": 4, "first": 6.0,
			"edges": [&"east"], "near_elite": true,
		},
	},
}
