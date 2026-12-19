class_name SimBackend
extends RefCounted
## =====================================================================
##  THE API YOU WIRE UP.  Everything the simulation screens need from the
##  game lives here; the UI never touches GameData / NetworkManager directly.
##  (Cup saving/loading is the other "endpoint" file: sim_cup_store.gd.)
## =====================================================================

const BACK_SCENE := "res://Assets/Scenes/Screens/ui_cup.tscn"
const SIMULATION_SCENE := "res://Assets/Scenes/Screens/ui_simulation.tscn"
const CUP_EDITOR_SCENE := "res://Assets/Scenes/Screens/ui_sim_cup_editor.tscn"

## ASSUMPTION: ids are the map ids used in GameData.cupInfo (1-4) in the order
## you listed them. Check this against your map scenes.
const MAPS: Array[Dictionary] = [
	{"id": 1, "name": "Raccoon City"},
	{"id": 2, "name": "Pirate Island"},
	{"id": 3, "name": "North Pole"},
	{"id": 4, "name": "Hudson's Harbor"},
]


## Maps the user can pick. Each entry: { "id": int, "name": String }
static func get_maps() -> Array[Dictionary]:
	var maps: Array[Dictionary] = []
	maps.assign(MAPS)
	return maps


static func has_map(id: int) -> bool:
	for m in MAPS:
		if int(m["id"]) == id:
			return true
	return false


static func map_name(id: int) -> String:
	for m in MAPS:
		if int(m["id"]) == id:
			return String(m["name"])
	return "Unknown map"


## Trained agents available. Each entry: { "id": String, "name": String }
## `id` is handed back as SimSlotConfig.rl_model_id.
static func get_rl_models() -> Array[Dictionary]:
	# TODO: return your two trained agents (or scan a folder of models).
	var models: Array[Dictionary] = []
	models.append({"id": "rl_agent_a", "name": "Agent A"})
	models.append({"id": "rl_agent_b", "name": "Agent B"})
	return models


## Called when the user presses START and config.validate() is empty.
##
## What you can read from `config`:
##   config.cup.to_cup_info()   -> [[mapid, laps, vehicle], ...]  (GameData.cupInfo format!)
##   config.cup.cup_name, config.ai_can_use_props
##   config.camera_slots()      -> Array[int] slot indices that get a viewport
##   config.is_split_screen()
##   for slot in config.slots:
##       slot.controller (SimTypes.Controller), slot.char_id, slot.display_name
##       slot.device_type / device_id / device_key   (humans)
##       slot.ai_difficulty    1 easy / 2 normal / 3 hard  (AI)
##       slot.rl_model_id                              (RL racer / disruptor)
##       slot.target_slot      index into config.slots (disruptor)
##
## Suggested flow (see the chat for details): set a "simulation" flag, hand
## config.cup.to_cup_info() to GameData (do NOT append it to cupInfo), build
## GameData.PlayersArr from the slots, then go to the loading screen.
static func launch(config: SimConfig) -> void:
	# TODO: replace with the real start logic.
	push_warning("[SimBackend] launch() is not wired up yet. Config:\n" + JSON.stringify(config.to_dict(), "\t"))


static func go_back() -> void:
	_change_scene(BACK_SCENE)


static func open_simulation() -> void:
	_change_scene(SIMULATION_SCENE)


static func open_cup_editor() -> void:
	_change_scene(CUP_EDITOR_SCENE)


static func _change_scene(path: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.change_scene_to_file(path)
