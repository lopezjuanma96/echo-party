class_name HubEntry
extends RefCounted
## How the title starts the game: `Main` with the hub on. Tests and scenarios
## instantiate `Main` themselves and keep its direct start.

const MAIN_SCENE := "res://src/main/main.tscn"


## Replaces `from` (the title) with the game, set to open in the hub.
static func start(from: Node) -> void:
	var tree := from.get_tree()
	var game := (load(MAIN_SCENE) as PackedScene).instantiate()
	game.set("hub_enabled", true)
	tree.root.add_child(game)
	tree.current_scene = game
	from.queue_free()


## "Hero 7 is waiting to be placed." when the save holds a roster decision, else "".
## A plain read of the file: opening, migrating or recovering a save stays Main's.
static func pending_line(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not (data as Dictionary).get("pending") is Dictionary:
		return ""
	var candidate: Variant = ((data as Dictionary)["pending"] as Dictionary).get("candidate")
	if not candidate is Dictionary or not (candidate as Dictionary).get("display_name") is String:
		return ""
	return "%s is waiting to be placed" % (candidate as Dictionary)["display_name"]
