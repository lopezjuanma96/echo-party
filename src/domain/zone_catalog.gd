class_name ZoneCatalog
extends RefCounted
## The zones a run walks through, in order, by stable ID. Rooms name their zone in
## `RoomCatalog`. `trials` lists the encounters that can end the zone; the hero
## number picks one. `slots` are the four room pools of a zone, one per position:
## the run seed offers one or two rooms from the pool at that position, and the
## Trial follows the fourth. Rooms in one slot grant equal XP.
##
## `enemy_health` and `enemy_damage` scale every enemy the zone spawns; its Trial
## takes 60% of the extra (see `ZoneScaling`). `floor`, `accent` and `pattern` are
## the zone's look in the arena.

const SLOT_COUNT := 4
## A zone is its four slots and its Trial.
const ROOMS_PER_ZONE := SLOT_COUNT + 1

const ZONES := {
	&"old_court": {
		"name": "The Old Court",
		"trials": [&"bell_court", &"slinger_gallery"],
		"enemy_health": 1.0,
		"enemy_damage": 1.0,
		"floor": Color("f3f1f7"),
		"accent": Color("5a5f78"),
		"pattern": &"flagstones",
		"slots": [
			[&"gate_yard"],
			[&"slinger_walk", &"skitter_pens", &"cellar_stair"],
			[&"bell_vestry", &"brute_yard", &"hex_hall"],
			[&"archive_loft", &"pale_gallery"],
		],
	},
	&"sunken_cloister": {
		"name": "The Sunken Cloister",
		"trials": [&"drowned_choir"],
		"enemy_health": 1.25,
		"enemy_damage": 1.15,
		"floor": Color("d3ecee"),
		"accent": Color("2f7f8c"),
		"pattern": &"ripples",
		"slots": [
			[&"flooded_nave", &"reed_walk"],
			[&"drowned_ossuary", &"tide_vault"],
			[&"silent_belfry", &"lantern_cloister"],
			[&"choir_steps", &"sluice_gate"],
		],
	},
	&"ember_foundry": {
		"name": "The Ember Foundry",
		"trials": [&"foundry_heart"],
		"enemy_health": 1.5,
		"enemy_damage": 1.3,
		"floor": Color("f1dfd2"),
		"accent": Color("b0502a"),
		"pattern": &"grate",
		"slots": [
			[&"slag_yard", &"crucible_run"],
			[&"cinder_works", &"cold_forge"],
			[&"bell_foundry", &"ash_warrens"],
			[&"furnace_row", &"ladle_hall"],
		],
	},
}


static func has_zone(zone_id: StringName) -> bool:
	return ZONES.has(zone_id)


static func get_display_name(zone_id: StringName) -> String:
	return ZONES.get(zone_id, {}).get("name", String(zone_id))


## One word for tight places: "Court", "Cloister", "Foundry".
static func get_short_name(zone_id: StringName) -> String:
	return get_display_name(zone_id).get_slice(" ", 2) if has_zone(zone_id) else "Room"


## Zone IDs in the order a run visits them.
static func order() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(ZONES.keys())
	return ids


static func get_enemy_health(zone_id: StringName) -> float:
	return ZONES.get(zone_id, {}).get("enemy_health", 1.0)


static func get_enemy_damage(zone_id: StringName) -> float:
	return ZONES.get(zone_id, {}).get("enemy_damage", 1.0)


static func get_floor(zone_id: StringName) -> Color:
	return ZONES.get(zone_id, {}).get("floor", Color.WHITE)


static func get_accent(zone_id: StringName) -> Color:
	return ZONES.get(zone_id, {}).get("accent", Color.BLACK)


static func get_pattern(zone_id: StringName) -> StringName:
	return ZONES.get(zone_id, {}).get("pattern", &"")


## The room pool at a slot (0 to 3) of a zone.
static func get_slot(zone_id: StringName, slot: int) -> Array[StringName]:
	var pool: Array[StringName] = []
	var slots: Array = ZONES.get(zone_id, {}).get("slots", [])
	if slot >= 0 and slot < slots.size():
		pool.assign(slots[slot])
	return pool


## Every room a zone can offer, slot by slot.
static func rooms_of(zone_id: StringName) -> Array[StringName]:
	var rooms: Array[StringName] = []
	for slot in SLOT_COUNT:
		rooms.append_array(get_slot(zone_id, slot))
	return rooms


## The zone's Trial for a hero number, skipping encounters the game does not have
## yet. With none left it borrows an existing Trial, shifted by the zone's place so
## that a run does not meet the same one three times in a row.
static func trial_for(zone_id: StringName, hero_number: int) -> StringName:
	var known: Array[StringName] = []
	for trial_id: StringName in ZONES.get(zone_id, {}).get("trials", []):
		if EncounterCatalog.has_encounter(trial_id):
			known.append(trial_id)
	if not known.is_empty():
		return known[posmod(maxi(hero_number, 1) - 1, known.size())]
	return EncounterCatalog.trial_for_hero(hero_number + order().find(zone_id))
