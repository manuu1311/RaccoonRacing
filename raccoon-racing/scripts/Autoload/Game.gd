extends Node

var players: Array[Player]
var ready_players: Dictionary = {}
signal PlayersReady(tick:int)
##split screen mode
var IsSplitScreen:bool=false
var LocalPlayers:int=1
var split_screen_mask:Array[int]=[]

# if training
var is_training:bool=false
# if in simulation
# set to true when a game is started from the simulation screen
# reverted to false once a simulation cup ends
var is_simulation:=false

@rpc("any_peer", "reliable")
func server_receive_ready(peer_id: int)->void:
	if GameData.IsMultiplayer and not NetworkManager.is_host:
		return

	ready_players[peer_id] = true
	# Check if everyone in the lobby has loaded
	if ready_players.size() == GameData.OnlinePlayersCount:
		start_race_countdown()
		ready_players={}

func start_race_countdown()->void:
	# Pick a safe tick in the future
	var target_tick:int = NetworkTime.tick + NetworkTime.seconds_to_ticks(3)
	if GameData.OnlinePlayersCount>Game.LocalPlayers:
		target_tick+= NetworkTime.tickrate*2
	prints('Current tick:',NetworkTime.tick,'Target start tick:',str(target_tick))
	rpc("broadcast_start_tick", target_tick)

@rpc("authority", "call_local", "reliable")
func broadcast_start_tick(target_tick: int)->void:
	print("[%s] Received broadcast_start_tick=%s at my_tick=%s synced=%s time=%s" % [multiplayer.get_unique_id(), target_tick, NetworkTime.tick, NetworkTime.is_initial_sync_done(), Time.get_ticks_msec()])
	PlayersReady.emit(target_tick)

func register(player:Player)->void:
	players.append(player)
