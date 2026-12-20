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
	_manage_game_data_variables(config)
	_create_players(config.slots)
	print('Starting game from simulation')
	print('Cup name: '+GameData.current_cup_name)
	_start()


static func go_back() -> void:
	_change_scene(BACK_SCENE)


static func open_simulation() -> void:
	_change_scene(SIMULATION_SCENE)


static func open_cup_editor() -> void:
	_change_scene(CUP_EDITOR_SCENE)


static func _change_scene(path: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.change_scene_to_file(path)

static func _start()->void:
	GameData.currentDifficulty=min(GameData.cupWon[GameData.currentCup]+1,3)
	GameData.currentStep=0
	GameData.UpdateInfo()
	UiOverAnimation.playanim()
	await UiOverAnimation.animated_sprite_2d.animation_finished
	MusicPlayer.FadeOutAndStop(2.5)
	NetworkTime.start()
	UiLoadingScreen.ChangeScene()

static func _manage_game_data_variables(config:SimConfig)->void:
	Game.is_simulation=true
	GameData.current_cup_info=config.cup.to_cup_info()
	GameData.current_cup_name=config.cup.cup_name
	GameData.AICanUseProp=config.ai_can_use_props
	if config.is_split_screen():
		Game.IsSplitScreen=true
		Game.split_screen_mask=config.camera_slots()
		Game.LocalPlayers=len(Game.split_screen_mask)
		GameData.OnlinePlayersCount=Game.LocalPlayers
	
static func _create_players(slots:Array[SimSlotConfig])->void:
	for i:int in range(len(slots)):
		var slot:=slots[i]
		var newplayer:Player
		match slot.controller:
			SimTypes.Controller.HUMAN:
				newplayer=Player.new(i,Player.control_type.HUMAN)
				newplayer.charid=slot.char_id
				newplayer.OnlineName=slot.display_name
				newplayer.input_device_type = slot.device_type
				newplayer.input_device_id = slot.device_id
				newplayer.input_device_key = slot.device_key
			SimTypes.Controller.AI:
				newplayer=AIPlayer.new(i,Player.control_type.AI)
				newplayer.charid=slot.char_id
				newplayer.OnlineName=slot.display_name
				match slot.ai_difficulty:
					1:
						newplayer.AiReflect=20
					2:
						newplayer.AiReflect=15
					3:
						newplayer.AiReflect=10
			SimTypes.Controller.RL_RACER:
				newplayer=RLPlayer.new(i,Player.control_type.RL)
				newplayer.charid=slot.char_id
				newplayer.OnlineName=slot.display_name
				(newplayer as RLPlayer).debug=slot.rl_debug
			SimTypes.Controller.RL_DISRUPTOR:
				newplayer=RLPlayer.new(i,Player.control_type.RL)
				newplayer.charid=slot.char_id
				newplayer.OnlineName=slot.display_name
				(newplayer as RLPlayer).disruptor_target=slot.target_slot
				(newplayer as RLPlayer).debug=slot.rl_debug
		GameData.PlayersArr.append(newplayer)
		GameData.OrderInfo.append(i)
		GameData.Ranking.append(i)
