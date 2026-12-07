extends Node2D
class_name ObservationHandler

#region export variables
@export var car:Car
@export var sensors:CustomRaycastObs
@export_group("Observation Tuning")
## offset to account for car shape in raycast sensors
@export var raycast_sensors_offset:=30
## maximum forward and lateral speed
@export var max_speed:=Vector2(15,25)
## maximum inverse speed (higher resolution)
@export var max_speed_reverse:=9.0
## maximum car detection range (after which observation is saturated)
@export var car_detection_range:=1200
## offset to account for car shape in car distance calculation
@export var car_detection_offset:=0
#@export var car_detection_offset:=60
## buffer size for static hazards
@export var static_hazard_buffer_length:=4
## maximum static hazard detection range (after which observation is saturated)
@export var static_hazard_detection_range:=1000
## prop box buffer size
@export var prop_box_buffer_length:=5
## max jump height
@export var max_jump_height:=30.0
## next checkpoints range
@export var checkpoints_detection_range:=2000
@export_group("Debug Settings")
@export var debug:bool=true
@export var debug_refresh_observation:bool=true
@export var debug_wall_color:Color=Color.RED
@export var debug_jumpwall_color:Color=Color.YELLOW
@export var debug_empty_color:Color=Color.GREEN
@export var debug_ray_width:int=2
@export var debug_rays_flag:bool=true
@export var debug_stats_flag:bool=true
@export var debug_opponent_flag:bool=true
@export var debug_map_events_flag:bool=true
@export var debug_internal_indexes:PackedInt32Array=[]
#endregion

#region agent input variables
# input observation
var observation_vector:PackedFloat32Array
# current target opponent
var target_player:int=-1
var _ray_partner := PackedInt32Array()
#endregion
var rl_player:RLPlayer
const OPP_SIZE := 46
const MAX_OPPONENTS := 3
const GAME_OFFSET := 0
const RAY_OFFSET := GAME_OFFSET + 8
const INTERNAL_OFFSET := RAY_OFFSET + 21
const OPP_OFFSET := INTERNAL_OFFSET + 49
const HAZARD_OFFSET := OPP_OFFSET + OPP_SIZE * MAX_OPPONENTS
const STATIC_OFFSET := HAZARD_OFFSET
const MISSILE_OFFSET := STATIC_OFFSET + 40
const FURBALL_OFFSET := MISSILE_OFFSET + 28
const ICETRAIL_OFFSET := FURBALL_OFFSET + 18
const PROPBOX_OFFSET := ICETRAIL_OFFSET + 11
const PAD_OFFSET := PROPBOX_OFFSET + 30
const CHECKPOINT_OFFSET := PAD_OFFSET + 28
const OBS_SIZE := CHECKPOINT_OFFSET + 13

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	rl_player=car.player as RLPlayer
	observation_vector.resize(OBS_SIZE)
	_build_ray_partners()
	if not debug:
		set_process(false)

func _process(_delta: float) -> void:
	if debug_refresh_observation:
		get_observation()
	if debug_rays_flag or debug_stats_flag:
		queue_redraw()

#region API
## Computes and returns the observation vector for the agent.
## [br]
## Returns a [code][PackedFloat32Array][/code] of size [b]457[/b]
## structured into the following observation groups:
## [br]
## •[b]General game state (Indices 0–7, size 8)[/b]
## [br]
## •[b]Raycast sensors (Indices 8-28, size 21)[/b]
## [br]
## •[b]Internal state (Indices 29-77, size 49)[/b]
## [br]
## •[b]Opponent state (Indices 78-215, size 138 (46*3)[/b]
## [br]
## •[b]Events in map (Indices 216-371, size 155)[/b]
## [br]
## •[b]Checkpoint information (Indices 372-383, size 13)[/b]
func get_observation()->PackedFloat32Array:
	observation_vector.fill(0.0) 
	# general game info
	_get_game_observation(observation_vector,GAME_OFFSET)
	# raycast sensors observation, appends in function
	_get_raycast_sensor_aggregate(observation_vector,RAY_OFFSET)
	# own car observation
	_get_internal_state(observation_vector, INTERNAL_OFFSET, car)
	# opponent aggregate observation, appends in function
	_get_opponent_aggregate(observation_vector,OPP_OFFSET)
	# events in map
	_get_hazards_state(observation_vector,HAZARD_OFFSET)
	# checkpoint observation
	_get_checkpoint_state(observation_vector, CHECKPOINT_OFFSET)
	_normalisation_filter(observation_vector)
	return observation_vector
#endregion

#region Observation

func _normalize_dist(dist: float, max_dist: float,offset:int,zero_range:bool, inverse:bool=true) -> float:
	var clamped_dist:float
	var log_0_to_1: float
	if zero_range:
		var sign_factor: float = signf(dist)
		if sign_factor == 0.0:
			sign_factor = 1.0
		var abs_dist: float = absf(dist)
		clamped_dist = clampf(abs_dist - offset, 0.0, max_dist)
		log_0_to_1 = log(1.0 + clamped_dist) / log(1.0 + max_dist)
		var magnitude: float = (1.0 - log_0_to_1) if inverse else log_0_to_1
		return magnitude * sign_factor
	# Remap from [0.0, 1.0] to [-1.0, 1.0]
	else:
		clamped_dist = clampf(dist-offset, 0.0, max_dist)
		log_0_to_1 = log(1.0 + clamped_dist) / log(1.0 + max_dist)
		return (log_0_to_1 * 2.0) - 1.0


func _normalize_raycast(dist: float, max_dist: float,offset:int,zero_range:bool, inverse:bool=true) -> float:
	var clamped_dist:float
	var log_0_to_1: float
	if zero_range:
		clamped_dist = clampf(dist-offset, 0.0, max_dist)
		log_0_to_1 = log(1.0 + clamped_dist) / log(1.0 + max_dist)
		if inverse:
			return 1-log_0_to_1
		else:
			return log_0_to_1
	# Remap from [0.0, 1.0] to [-1.0, 1.0]
	else:
		clamped_dist = clampf(dist-offset, 0.0, max_dist)
		log_0_to_1 = log(1.0 + clamped_dist) / log(1.0 + max_dist)
		return (log_0_to_1 * 2.0) - 1.0

## Computes and appends the flattened observation array for the opponents
## Appends a [PackedFloat32Array] of size [b]138 (46*3)[/b]
func _get_opponent_aggregate(vectorized: PackedFloat32Array,offset:int) -> void:
	var players:= GameData.PlayersArr.duplicate()
	var my_pos: Vector2 = car.global_position
	
	# Sort players by squared distance from own car
	players.sort_custom(func(a:Player, b:Player)->bool:
		if a.PlayerID==target_player:
			return true
		if b.PlayerID==target_player:
			return false
		var dist_a: float = my_pos.distance_squared_to(a.car.global_position)
		var dist_b: float = my_pos.distance_squared_to(b.car.global_position)
		return dist_a < dist_b
	)
	
	for player:Player in players:
		if player.car != car:
			_get_opponent_state(vectorized,offset,player.car)
			offset+=OPP_SIZE


## Computes and appends the flattened observation array for the raycast 
## sensors. One float for each: 18 for solid walls, 3 for jump walls
## [br]
## Appends a [PackedFloat32Array] of size [b]21(number of raycasts)[/b]
func _get_raycast_sensor_aggregate(vectorized:PackedFloat32Array,offset:int)->void:
	var sensor_output:=sensors.get_observation()
	for i in range(0, sensor_output.size(), 5):
		var ray_idx: int = i / 5
		var slot: int = offset + ray_idx
		if slot >= INTERNAL_OFFSET:
			push_error("More rays than slots in the RAY block")
			break
		var src: int = _ray_partner[ray_idx] if _mirror_sign() < 0.0 else ray_idx
		var s := src * 5
		if sensor_output[s] < 0.5:
			vectorized[slot] = 0.0
			continue
		vectorized[slot] = _normalize_raycast(
			sensor_output[s + 1], sensor_output[s + 2], raycast_sensors_offset, true, true)


## Computes and returns the flattened observation array for the game state.
## [br]
## Returns a [PackedFloat32Array] containing 8 normalized feature elements, 
## structured into the following observation groups:
## [br]
## [b]Map (one hot encoding, 4 elements) (Indices 0–3)[/b]
## [br]
## [b]Game mode (one hot encoding, car/hovercraft) (Indices 4-5)[/b]
## [br]
## [b]Lap progress (0-1) (Indices 6)[/b]
## • [code][6][/code]: (current lap)/(total laps) + (current lap progress)
## [br]
## [b]Is car playering (0-1) (Indices 7)[/b]
## Useful for when an agent finished the race and is waiting for other
## agents to finish
## [br]
## @return PackedFloat32Array of size 8, containing flattened float features.
func _get_game_observation(vectorized:PackedFloat32Array,offset:int)->void:
	
	# current map goes from 1-4 -> set corresponding value to 1
	vectorized[offset+GameData.currentMap-1] = 1.0
	
	# game mode
	if car.isHovercraft():
		vectorized[offset+5]=1.0
	else:
		vectorized[offset+4]=1.0
		
	# lap progress
	var current_lap_progress:=float(
		rl_player.current_point_id
		)/(rl_player.ai_points.size()-1)
	vectorized[offset+6] = (car.player.Laps+current_lap_progress)/GameData.currentLaps
	if car.player.IsPlayering():
		vectorized[offset+7] = 1.0
	else:
		vectorized[offset+7]=0.0

## Computes and returns the flattened observation array for the opponent kart.
## [br]
## Returns a [PackedFloat32Array] containing 46 normalized feature elements, 
## structured into the following observation groups:
## [br]
## [b]Speed & Physics (Indices 0–2)[/b]
## • [code][0,1][/code]: Relative speed vector
## [br]
## [b]Airborne & Car State (Indices 3–8)[/b]
## • [code][2,3][/code]: Current and previous jump height 
## • [code][4][/code]: Is jumping flag 
## • [code][5,6][/code]: Bs and its direction flags
## • [code][7,8][/code]: Bsx flag and its magnitude
## [br]
## [b]Surface Properties (Indices 9–15)[/b]
## • [code][9][/code]: Is at ice flag
## • [code][10][/code]: Friction (how close car is to bs)
## [br]
## [b]Status & Power-Ups (Indices 11–42)[/b]
## • [code][11..26][/code]: Currently active props, and its duration. Nominally: 
## [br]
## • [b]Sleep[/b] [code][11,12][/code], [b]Boost[/b] [code][13,14][/code], [b]Star[/b] [code][15,16][/code], 
## [b]Shield[/b] [code][17,18][/code], [b]Small state[/b] [code][19,20][/code], 
## [b]Ice trail[/b] [code][21,22][/code], [b]Bone[/b] [code][23,24][/code], [b]Bone position[/b],
## relative to the car, expressed in sin,cos [code][25,26][/code]
## [br]
## • [code][27][/code]: Can use prop flag
## [br]
## • [code][28,29][/code]: Relative rotation (sin, cos)
## [br]
## • [code][30,31][/code]: Relative sin,cos
## [br]
## • [code][32][/code]: Relative scalar distance
## [br]
## • [code][33][/code]: Flag: is distance saturated (car out of range)
## [br]
## • [code][34,35][/code]: Scalar velocity of opponent to the agent, 
## lateral and perpendicular (is opponent approaching/dodging me?)
## [br]
## • [code][36,37][/code]: Scalar velocity of agent to the opponent, 
## lateral and perpendicular (am i approaching/dodging opponent?)
## [br]
## [b]Character id (indices 38-43)[/b]
## • [code][38..43][/code]: one hot encoding for the character id
## [br]
## [b]Current position (indices 44)[/b]
## • [code][44][/code]: current order defined as [code](order-1)/3[/code]
## [br]
## [b]Is this car a target (indices 46)[/b]
## • [code][45][/code]: boolean value: whether agent will get reward
## targeting this car
## [br]
## @return PackedFloat32Array of size 46, containing flattened float features.
func _get_opponent_state(vectorized:PackedFloat32Array,offset:int,car_inst:Car)->void:
	var speed:=_speed_to_relative(car_inst.speed)
	# since opponent can move at maximum speed in any axis, relative to own car
	vectorized[offset+0]=clampf(speed.x/max_speed[1],-1,1)
	vectorized[offset+1]=clampf(-speed.y/max_speed[1],-1,1)
	vectorized[offset+2]=clampf(car_inst.jumpCurrheight/max_jump_height,-1,1)
	vectorized[offset+3]=clampf(car_inst.jumpPrevheight/max_jump_height,-1,1)
	# is jumping flag
	if car_inst.jumpCurrheight>1:
		vectorized[offset+4]=1.0
	else:
		vectorized[offset+4]=0.0
	if car_inst.bs:
		vectorized[offset+5]=1.0
		var drift_right: bool = car_inst.bsf != (_mirror_sign() < 0.0)
		vectorized[offset+6] = 1.0 if drift_right else 0.0
	else:
		vectorized[offset+5]=0.0
		vectorized[offset+6]=0.0
	if car_inst.bsex>0:
		vectorized[offset+7]=1.0
		vectorized[offset+8]=car_inst.bsex/100.0
	else:
		vectorized[offset+7]=0.0
		vectorized[offset+8]=0.0
	if car_inst.isAtIce:
		vectorized[offset+9]=1.0
	else:
		vectorized[offset+9]=0.0
	# car friction
	vectorized[offset+10]=car_inst.friction/90
	# sleep
	_process_prop(vectorized,offset+11,car_inst.player.prop.get_prop_by_type(2))
	# boost
	_process_prop(vectorized,offset+13,car_inst.player.prop.get_prop_by_type(8))
	# invincibility star
	_process_prop(vectorized,offset+15,car_inst.player.prop.get_prop_by_type(1))
	# shield
	_process_prop(vectorized,offset+17,car_inst.player.prop.get_prop_by_type(3))
	# laser small state
	_process_prop(vectorized,offset+19,car_inst.player.prop.get_prop_by_type(10))
	# ice trail state
	_process_prop(vectorized,offset+21,car_inst.player.prop.get_prop_by_type(12))
	# bone state
	if _process_prop(vectorized,offset+23,car_inst.player.prop.get_prop_by_type(11)):
		#give bone rotation
		vectorized[offset+25]=sin(car_inst.prop_effector.bone_wrapper.rotation*_mirror_sign())
		vectorized[offset+26]=cos(car_inst.prop_effector.bone_wrapper.rotation)
	else:
		vectorized[offset+25]=0.0
		vectorized[offset+26]=0.0
	
	# can use prop flag
	vectorized[offset+27]=1.0 if car_inst.player.can_use_prop_check() else 0.0
	
	# rotation relative to own car 
	vectorized[offset+28]=sin(_heading(car_inst)-_heading(car))
	vectorized[offset+29]=cos(_heading(car_inst)-_heading(car))
	# are relative coordinates better, or direction and magnitude?
	# with magnitude, i have to calculate a square root (length calculation)
	var relative_coords : Vector2 = _position_to_relative(
				car_inst.global_position)
	var bearing := atan2(relative_coords[1], relative_coords[0])
	vectorized[offset+30] = cos(bearing)
	vectorized[offset+31] = sin(bearing)
	#vectorized[30] = _normalize_dist(
				#relative_coords[0],car_detection_range,car_detection_offset,true
				#)
	#vectorized[31] = _normalize_dist(
				#relative_coords[1],car_detection_range,car_detection_offset,true
				#)
	# scalar distance
	vectorized[offset+32]=_normalize_dist(
				relative_coords.length(),car_detection_range,
				car_detection_offset,true
				)
	# one axis out of range: car not present in range (saturated signal)
	if abs(relative_coords.x) > car_detection_range or abs(relative_coords.y) > car_detection_range:
		vectorized[offset+33]=0.0
	# car present in range
	else:
		vectorized[offset+33]=1.0
	var closing_speed := 0.0
	var lateral_speed := 0.0
	var ego_approach_speed := 0.0
	var ego_lateral_speed := 0.0

	var dist_len := relative_coords.length()
	if dist_len > 0.0001:
		var dir_to_opponent := relative_coords / dist_len
		var perp_dir := Vector2(-dir_to_opponent.y, dir_to_opponent.x)

		closing_speed = -speed.dot(dir_to_opponent)
		lateral_speed = speed.dot(perp_dir)
		vectorized[offset+34] = clampf(closing_speed / max_speed[1], -1.0, 1.0)
		vectorized[offset+36] = clampf(lateral_speed / max_speed[1], -1.0, 1.0)

		var ego_relative_speed := _speed_to_relative(car.speed)
		ego_approach_speed = ego_relative_speed.dot(dir_to_opponent)
		ego_lateral_speed = ego_relative_speed.dot(perp_dir)
		vectorized[offset+35] = clampf(ego_approach_speed / max_speed[1], -1.0, 1.0)
		vectorized[offset+37] = clampf(ego_lateral_speed / max_speed[1], -1.0, 1.0) 
	else:
		vectorized[offset+34] = 0.0
		vectorized[offset+35] = 0.0
		vectorized[offset+36] = 0.0
		vectorized[offset+37] = 0.0
	# one hot encoding for character id, 38-43
	vectorized[offset+37+car_inst.CharID]=1.0
	
	# current order
	vectorized[offset+44]=float(car_inst.player.OrderId)/(len(GameData.PlayersArr)-1)
	# boolean car target, 45
	if car_inst.playerID==target_player:
		vectorized[offset+45]=1.0
	else:
		vectorized[offset+45]=0.0

## Computes and returns the flattened observation array for the agent kart.
## [br]
## Returns a [PackedFloat32Array] containing 49 normalized feature elements, 
## structured into the following observation groups:
## [br]
## [b]Speed & Physics (Indices 0–2)[/b]
## • [code][0,1][/code]: Relative speed vector
## [br]
## [b]Airborne & Car State (Indices 3–8)[/b]
## • [code][2,3][/code]: Current and previous jump height 
## • [code][4][/code]: Is jumping flag 
## • [code][5,6][/code]: Bs and its direction flags
## • [code][7,8][/code]: Bsx flag and its magnitude
## [br]
## [b]Surface Properties (Indices 9–15)[/b]
## • [code][9][/code]: Is at ice flag
## • [code][10][/code]: Friction (how close car is to bs)
## [br]
## [b]Status & Power-Ups (Indices 11–42)[/b]
## • [code][11..26][/code]: Currently active props, and its duration. Nominally: 
## [br]
## • [b]Sleep[/b] [code][11,12][/code], [b]Boost[/b] [code][13,14][/code], [b]Star[/b] [code][15,16][/code], 
## [b]Shield[/b] [code][17,18][/code], [b]Small state[/b] [code][19,20][/code], 
## [b]Ice trail[/b] [code][21,22][/code], [b]Bone[/b] [code][23,24][/code], [b]Bone position[/b],
## relative to the car, expressed in sin,cos [code][25,26][/code]
## [br]
## • [code][27][/code]: Can use prop flag
## [br]
## [b]One hot encoding of all possible props (Indices 28-41)[/b]
## [br]
## [b]Character id (indices 42-47)[/b]
## • [code][42..47][/code]: one hot encoding for the character id
## [br]
## [b]Current position (indices 48)[/b]
## • [code][48][/code]: current order defined as [code](order-1)/3[/code]
## [br]
## @return PackedFloat32Array containing 49 flattened float features.
func _get_internal_state(vectorized:PackedFloat32Array,offset:int,car_inst:Car)->void:
	var speed:=_speed_to_relative(car_inst.speed)
	vectorized[offset+0]=speed.x/max_speed[0]
	# moving backwards
	if speed.y>0:
		vectorized[offset+1]=-speed.y/max_speed_reverse
	# moving forward
	else:
		vectorized[offset+1]=-speed.y/max_speed[0]
	vectorized[offset+1]=clampf(vectorized[offset+1],-1,1)
	vectorized[offset+2]=clampf(car_inst.jumpCurrheight/max_jump_height,-1,1)
	vectorized[offset+3]=clampf(car_inst.jumpPrevheight/max_jump_height,-1,1)
	# STATUS FLAGS
	# is jumping flag
	if car_inst.jumpCurrheight>1:
		vectorized[offset+4]=1.0
	else:
		vectorized[offset+4]=0.0
		
	if car_inst.bs:
		vectorized[offset+5]=1.0
		var drift_right: bool = car_inst.bsf != (_mirror_sign() < 0.0)
		vectorized[offset+6] = 1.0 if drift_right else 0.0
	else:
		vectorized[offset+5]=0.0
		vectorized[offset+6]=0.0
	if car_inst.bsex>0:
		vectorized[offset+7]=1.0
		vectorized[offset+8]=car_inst.bsex/100.0
	else:
		vectorized[offset+7]=0.0
		vectorized[offset+8]=0.0
	if car_inst.isAtIce:
		vectorized[offset+9]=1.0
	else:
		vectorized[offset+9]=0.0
	# car friction
	vectorized[offset+10]=car_inst.friction/90
	# sleep
	_process_prop(vectorized,offset+11,car_inst.player.prop.get_prop_by_type(2))
	# boost
	_process_prop(vectorized,offset+13,car_inst.player.prop.get_prop_by_type(8))
	# invincibility star
	_process_prop(vectorized,offset+15,car_inst.player.prop.get_prop_by_type(1))
	# shield
	_process_prop(vectorized,offset+17,car_inst.player.prop.get_prop_by_type(3))
	# laser small state
	_process_prop(vectorized,offset+19,car_inst.player.prop.get_prop_by_type(10))
	# ice trail state
	_process_prop(vectorized,offset+21,car_inst.player.prop.get_prop_by_type(12))
	# bone state
	if _process_prop(vectorized,offset+23,car_inst.player.prop.get_prop_by_type(11)):
		#give bone rotation
		vectorized[offset+25]=sin(car_inst.prop_effector.bone_wrapper.rotation*_mirror_sign())
		vectorized[offset+26]=cos(car_inst.prop_effector.bone_wrapper.rotation)
	else:
		vectorized[offset+25]=0.0
		vectorized[offset+26]=0.0
	
	
	# can use prop flag
	vectorized[offset+27]=1.0 if car_inst.player.can_use_prop_check() else 0.0
	# vectorized 28 - 41: which prop am i holding?
	# 14 available props: 8 base props + 6 special props (1 for each char)
	# is it faster to change values individually, or create an array of 0s?
	var id:int=car_inst.NowPorpId
	# if special prop: add character id, to map special to the correct char
	if id!=0:
		if id==9:
			id+=car_inst.CharID-1
		vectorized[offset+27+id]=1.0
	
	# char id
	vectorized[offset+41+car.CharID] = 1.0
	
	# current order, 48
	vectorized[offset+48]=float(car.player.OrderId)/max((GameData.PlayersArr.size()-1),1)



## Computes and returns the flattened observation array for all events
## in map.
## [br]
## Returns a [PackedFloat32Array] containing [b]155[/b] normalized feature elements, 
## structured into the following observation groups:
## [br]
## [b]Static hazards (Indices 0–39)[/b]
## [br]
## [b]Missiles (Indices 40-67)[/b]
## [br]
## [b]Furballs (Indices 68-85)[/b]
## [br]
## [b]Ice trail (Indices 86-96)[/b]
## [br]
## [b]Prop boxes (Indices 97-126)[/b]
## [br]
## [b] Jump and Speed Pads (Indices 127-154)[/b]
## @return PackedFloat32Array containing flattened float features.
func _get_hazards_state(vectorized:PackedFloat32Array, _offset:int)->void:
	_get_static_hazards(vectorized, STATIC_OFFSET)
	_get_missiles(vectorized, MISSILE_OFFSET)
	_get_furballs(vectorized, FURBALL_OFFSET)
	_get_icetrail(vectorized, ICETRAIL_OFFSET)
	_get_prop_boxes(vectorized, PROPBOX_OFFSET)
	_get_map_pads(vectorized, PAD_OFFSET)


## Computes and returns the flattened observation array for missiles  
## in the map (blue and red).
## [br]
## For each missile: [code]0[/code]: present or not ([code]1/0[/code]),
## [code]1,2[/code]: relative cos,sin, 
## [code]3,4[/code]: scalar distance and closing speed, 
## relative to the aimed player
## [code]5[/code]: is targeting me flag, 
## [br]
## [code]6[/code]: which player the missile is aimed at, as 
## a difference between orderid of the agent and the aimed car
## [br]
## Takes a [PackedFloat32Array] as input, 
## to which it will write [code]7 * buffer_size (2+2)[/code]
## the values, starting from an offset position
func _get_missiles(vectorized:PackedFloat32Array,offset:int)->void:
	for group:String in ['missile','missile_kn']:
		var missiles:=_get_nearest_in_group(
			group,2
		)
		for i in range(2):
			if i<missiles.size():
				var missile:MissileInMap=missiles[i] as MissileInMap
				# missile is present
				vectorized[offset]=1.0
				var relative_coords:=_position_to_relative(missile.global_position)
				var bearing := atan2(relative_coords[1], relative_coords[0])
				vectorized[offset+1] = cos(bearing)
				vectorized[offset+2] = sin(bearing)
				#vectorized[offset+1]=_normalize_dist(
						#relative_coords[0],static_hazard_detection_range,0,true
						#)
				#vectorized[offset+2]=_normalize_dist(
						#relative_coords[1],static_hazard_detection_range,0,true
						#)

				# for missile, only closing speed is relevant (impossible to dodge)
				var target_car :Car= GameData.PlayersArr[(missile.AimPlayer.PlayerID)].car
				var target_relative_pos := target_car.global_position - missile.global_position
				var target_relative_vel := car.map.global_transform.basis_xform(missile.speed) - car.map.global_transform.basis_xform(target_car.speed)
				var closing_speed_to_target :=0.0
				vectorized[offset+3]=_normalize_dist(
						target_relative_pos.length(),static_hazard_detection_range,
						0,true
						)

				var target_dist := target_relative_pos.length()
				if target_dist > 0.0001:
					var dir_to_hazard := target_relative_pos / target_dist
					closing_speed_to_target = target_relative_vel.dot(dir_to_hazard)
					vectorized[offset+4] = clampf(
							closing_speed_to_target / max_speed[1], -1.0, 1.0
							)
				else:
					vectorized[offset+4] = 0.0
				# is it targeting me
				if missile.AimPlayer.PlayerID==car.playerID:
					vectorized[offset+5]=1.0
				else:
					vectorized[offset+5]=0.0
				# which player is it targeting
				# always consider 4 racers
				vectorized[offset+6]=(
					float(missile.AimPlayer.OrderId - car.player.OrderId)/(3))
			else:
				vectorized[offset+0]=0.0
				vectorized[offset+1]=0.0
				vectorized[offset+2]=0.0
				vectorized[offset+3]=0.0
				vectorized[offset+4]=0.0
				vectorized[offset+5]=0.0
				vectorized[offset+6]=0.0
			offset+=7


## Computes and returns the flattened observation array for prop boxes  
## in the map.
## [br]
## For each propbox: [code]0[/code]: present or not ([code]1/0[/code]),
## [code]1,2[/code]: relative cos,sin, 
## [code]3[/code]: scalar distance
## [code]4[/code]: is active flag, 
## [code]5[/code]: how long until is active (0: just got inactive, 
## 1: will be active soon)
## [br]
## Takes a [PackedFloat32Array] as input, 
## to which it will write [code]6 * buffer_size[/code] 
## values, starting from an offset position
func _get_prop_boxes(vectorized:PackedFloat32Array,offset:int)->void:
	var boxes:=_get_nearest_in_group('propbox',prop_box_buffer_length)
	for instance:Node in boxes:
		var box:=instance as PropInMap
		# is present flag
		vectorized[offset]=1.0
		var relative_coords:=_position_to_relative(box.global_position)
		var bearing := atan2(relative_coords[1], relative_coords[0])
		vectorized[offset+1] = cos(bearing)
		vectorized[offset+2] = sin(bearing)
		#vectorized[offset+1]=_normalize_dist(
				#relative_coords[0],static_hazard_detection_range,0,true
				#)
		#vectorized[offset+2]=_normalize_dist(
				#relative_coords[1],static_hazard_detection_range,0,true
				#)
		vectorized[offset+3]=_normalize_dist(
			relative_coords.length(),static_hazard_detection_range,0,true
		)
		if box.IsActivated:
			vectorized[offset+4]=1.0
			vectorized[offset+5]=1.0
		else:
			vectorized[offset+4]=0.0
			vectorized[offset+5]=1-clampf(float(
				box.hide_tick-NetworkTime.tick
				)/box.respawn_ticks,0,1)
		offset+=6

## Computes and returns the flattened observation array for pads   
## in the map (speed pad, jump pad). Two different buffers of size 2 each.
## [br]
## For each pad: [code]0[/code]: present or not ([code]1/0[/code]),
## [code]1,2[/code]: relative cos,sin, 
## [code]3,4[/code]: scalar distance, closing speed 
## [code]5,6[/code]: sin, cos of angle between to agent orientation 
## and the pad effect orientation
## [br]
## Takes a [PackedFloat32Array] as input, 
## to which it will write [code]7 * buffer_size(4)[/code] 
## values, starting from an offset position
func _get_map_pads(vectorized:PackedFloat32Array,offset:int)->void:
	for group:String in ['speed_pad','jump_pad']:
		var instances:=_get_nearest_in_group(group,2)
		for i in range(2):
			if i<instances.size():
				var pad:=instances[i] as Node2D
				# is present flag
				vectorized[offset]=1.0
				var relative_coords:=_position_to_relative(pad.global_position)
				var bearing := atan2(relative_coords[1], relative_coords[0])
				vectorized[offset+1] = cos(bearing)
				vectorized[offset+2] = sin(bearing)
				#vectorized[offset+1]=_normalize_dist(
						#relative_coords[0],static_hazard_detection_range,0,true
						#)
				#vectorized[offset+2]=_normalize_dist(
						#relative_coords[1],static_hazard_detection_range,0,true
						#)
				vectorized[offset+3]=_normalize_dist(
					relative_coords.length(),static_hazard_detection_range,
					0,true
					)
				var ego_approach_speed := 0.0
				var speed:=car.speed

				var dist_len := relative_coords.length()
				if dist_len > 0.0001:
					var dir_to_hazard := relative_coords / dist_len
					var ego_relative_speed := _speed_to_relative(car.speed)
					#closing speed
					ego_approach_speed = ego_relative_speed.dot(dir_to_hazard)
					vectorized[offset+4] = clampf(
							ego_approach_speed / max_speed[1], -1.0, 1.0
							)
				# angle
				var relative_rotation := wrapf(
					_heading(pad) - _heading(car), -PI, PI
					)
				vectorized[offset+5] = sin(relative_rotation)
				vectorized[offset+6] = cos(relative_rotation)
			else:
				# pad slot with default zeros if fewer than 2 pads exist
				vectorized[offset] = 0.0 
				vectorized[offset+1] = 0.0
				vectorized[offset+2] = 0.0
				vectorized[offset+3] = 0.0
				vectorized[offset+4] = 0.0
				vectorized[offset+5] = 0.0
				vectorized[offset+6] = 0.0
			offset+=7

## Computes and returns the flattened observation array for furballs  
## hazards in the map.
## [br]
## For each hazard: [code]0[/code]: present or not ([code]1/0[/code]),
## [code]1,2[/code]: relative cos,sin, 
## [code]3,4,5[/code]: scalar distance and speed (lateral, perpendicular)
## [br]
## Takes a [PackedFloat32Array] as input, 
## to which it will write [code]6 * 3[/code]
## values, starting from an offset position
func _get_furballs(vectorized:PackedFloat32Array,offset:int)->void:
	var hazards:=_get_nearest_in_group(
			'furball',3
		)
	for hazard in hazards:
		# prop is present
		vectorized[offset]=1.0
		var relative_coords:=_position_to_relative(hazard.global_position)
		var bearing := atan2(relative_coords[1], relative_coords[0])
		vectorized[offset+1] = cos(bearing)
		vectorized[offset+2] = sin(bearing)
		#vectorized[offset+1]=_normalize_dist(
				#relative_coords[0],static_hazard_detection_range,0,true
				#)
		#vectorized[offset+2]=_normalize_dist(
				#relative_coords[1],static_hazard_detection_range,0,true
				#)
		vectorized[offset+3]=_normalize_dist(
				relative_coords.length(),static_hazard_detection_range,
				0,true
				)
		var target_relative_pos := car.global_position - hazard.global_position
		var target_relative_vel := car.map.global_transform.basis_xform((hazard as FurballsInMap).speed) - car.map.global_transform.basis_xform(car.speed)
		var target_lateral_vel := 0.0
		var closing_speed_to_target :=0.0
		vectorized[offset+3]=_normalize_dist(
				target_relative_pos.length(),static_hazard_detection_range,
				0,true
				)

		var target_dist := target_relative_pos.length()
		if target_dist > 0.0001:
			var dir_to_hazard := target_relative_pos / target_dist
			var perp_dir := Vector2(-dir_to_hazard.y, dir_to_hazard.x)
			closing_speed_to_target = target_relative_vel.dot(dir_to_hazard)
			target_lateral_vel = target_relative_vel.dot(perp_dir)
			vectorized[offset+4] = clampf(
					closing_speed_to_target / max_speed[1], -1.0, 1.0
					)
			vectorized[offset+5] = clampf(
					target_lateral_vel / max_speed[1], -1.0, 1.0
					) 
		else:
			vectorized[offset+4] = 0.0
			vectorized[offset+5] = 0.0
		
		offset+=6
	

## Computes and returns the flattened observation array for icetrail   
## in the map.
## [br]
## For the icetrail: [code]0[/code]: present or not ([code]1/0[/code]),
## [code]1,2,3,4,5,6,7,8,9[/code]: relative cos,sin and scalar
## distance to agent for each point (start, mid, end) 
## [br]
## [code]10[/code]: how much time left for it to disappear 
## (1: maximum time, 0: about to disappear)
## [br]
## Takes a [PackedFloat32Array] as input, 
## to which it will write [code]11[/code]
## values, starting from an offset position
func _get_icetrail(vectorized:PackedFloat32Array,offset:int)->void:
	var icetrails:=_get_nearest_in_group(
			'icetrail',1
		)
	for prop in icetrails:
		var icetrail:=prop as IceTrailInMap
		# prop is present
		vectorized[offset]=1.0
		var points:=icetrail.get_trail_points()
		for point in points:
			var relative_coords:=_position_to_relative(point)
			var bearing := atan2(relative_coords[1], relative_coords[0])
			vectorized[offset+1] = cos(bearing)
			vectorized[offset+2] = sin(bearing)
			#vectorized[offset+1]=_normalize_dist(
					#relative_coords[0],static_hazard_detection_range,0,true
					#)
			#vectorized[offset+2]=_normalize_dist(
					#relative_coords[1],static_hazard_detection_range,0,true
					#)
			vectorized[offset+3]=_normalize_dist(
					relative_coords.length(),static_hazard_detection_range,
					0,true
					)
			offset+=3
		# remaining duration
		vectorized[offset+1]=float(
				icetrail.fadetick-NetworkTime.tick
				)/icetrail.lifetime

## Computes and returns the flattened observation array for static 
## hazards in the map (bs, mines, honey bombs).
## [br]
## For each hazard: [code]0[/code]: present or not ([code]1/0[/code]),
## [code]1,2[/code]: relative cos,sin, 
## [code]3,4,5[/code]: scalar distance and speed (lateral, perpendicular), 
## [code]6,7,8[/code]: type (bs,mine,honey mine), 
## [br]
## [code]9[/code]: duration (1:full, 0:disappearing), mines are always 1 
## [br]
## Takes a [PackedFloat32Array] as input, 
## to which it will write [code]10 * buffer_size[/code]
## the values, starting from an offset position
func _get_static_hazards(vectorized:PackedFloat32Array,offset:int)->void:
	# TODO: optionally give isactive as flag
	var hazards:=_get_nearest_in_group(
			'static_hazard',static_hazard_buffer_length
		)
	for hazard in hazards:
		# prop is present
		vectorized[offset]=1.0
		var relative_coords:=_position_to_relative(hazard.global_position)
		var bearing := atan2(relative_coords[1], relative_coords[0])
		vectorized[offset+1] = cos(bearing)
		vectorized[offset+2] = sin(bearing)
		#vectorized[offset+1]=_normalize_dist(
				#relative_coords[0],static_hazard_detection_range,0,true
				#)
		#vectorized[offset+2]=_normalize_dist(
				#relative_coords[1],static_hazard_detection_range,0,true
				#)
		vectorized[offset+3]=_normalize_dist(
				relative_coords.length(),static_hazard_detection_range,
				0,true
				)
		# saturated
		if (abs(relative_coords.x) > static_hazard_detection_range or 
				abs(relative_coords.y) > static_hazard_detection_range):
			vectorized[offset+3]=0.0
		var ego_approach_speed := 0.0
		var ego_lateral_speed := 0.0
		var speed:=car.speed

		var dist_len := relative_coords.length()
		if dist_len > 0.0001:
			var dir_to_hazard := relative_coords / dist_len
			var perp_dir := Vector2(-dir_to_hazard.y, dir_to_hazard.x)

			var ego_relative_speed := _speed_to_relative(car.speed)
			#closing speed
			ego_approach_speed = ego_relative_speed.dot(dir_to_hazard)
			ego_lateral_speed = ego_relative_speed.dot(perp_dir)
			vectorized[offset+4] = clampf(
					ego_approach_speed / max_speed[1], -1.0, 1.0
					)
			vectorized[offset+5] = clampf(
					ego_lateral_speed / max_speed[1], -1.0, 1.0
					) 
		else:
			vectorized[offset+4] = 0.0
			vectorized[offset+5] = 0.0
		if hazard.is_in_group('bs'):
			vectorized[offset+6]=1.0
			var bs:=hazard as BsInMap
			if bs.lifetimeticks!=0:
				vectorized[offset+9]=1-wrapf(
					(float(bs.currtick)/bs.lifetimeticks),0,1)
			else:
				vectorized[offset+9]=1
		elif hazard.is_in_group('mine'):
			vectorized[offset+7]=1.0
			vectorized[offset+9]=1
		elif hazard.is_in_group('honeymine'):
			vectorized[offset+8]=1.0
			vectorized[offset+9]=1
			
		offset+=10

## Computes and returns the flattened observation array for checkpoint 
## information in the map. Contains information relative to the next 3 
## checkpoints: scalar distance (linearly scaled with the given range), 
## sin,cos of the relative angle, sin,cos of the angle between the two 
## consecutive checkpoints (useful for choosing racing line).
## [br]
## [b]Returns an array of size [code]13[/code][/b]
func _get_checkpoint_state(vectorized:PackedFloat32Array,offset:int)->void:
	var currpoint:Vector2=car.map.to_global(rl_player.ai_points[rl_player.current_point_id])
	var nextpoint:Vector2=car.map.to_global(rl_player.ai_points[rl_player.next_point_id])
	var nextpoint_2:Vector2=car.map.to_global(rl_player.ai_points[rl_player.next_point_id_2])
	var distance:Vector2
	var angle:float
	# checkpoint distance and angle
	for point:Vector2 in [currpoint,nextpoint,nextpoint_2]:
		distance=_position_to_relative(point)
		vectorized[offset]=1-clampf(
			distance.length()/checkpoints_detection_range,
			-1,1
			)
		angle=distance.angle()
		vectorized[offset+1]=sin(angle)
		vectorized[offset+2]=cos(angle)
		offset+=3
	# angle between the first two checkpoints
	distance=(nextpoint-currpoint).rotated(-_heading(car))
	angle=distance.angle()
	vectorized[offset+0]=sin(angle)
	vectorized[offset+1]=cos(angle)
	#angle between checkpoint 2-3
	distance=(nextpoint_2-nextpoint).rotated(-_heading(car))
	angle=distance.angle()
	vectorized[offset+2]=sin(angle)
	vectorized[offset+3]=cos(angle)

func _heading(n: Node2D) -> float:
	return n.global_transform.basis_xform(Vector2.UP).angle() + PI / 2.0

func _mirror_sign() -> float:
	return -1.0 if car.global_transform.determinant() < 0.0 else 1.0

func _to_global_vec(v: Vector2) -> Vector2:
	return car.map.global_transform.basis_xform(v)

func _speed_to_relative(speed: Vector2) -> Vector2:
	return _to_global_vec(speed).rotated(-_heading(car))

func _position_to_relative(pos: Vector2) -> Vector2:
	return (pos - car.global_position).rotated(-_heading(car))

func _process_prop(vectorized:PackedFloat32Array, offset:int, prop:Prop)->bool:
	if prop!=null:
		# flag
		vectorized[offset]=1.0
		# time until reset
		vectorized[offset+1]=(float(prop.tick_end-NetworkTime.tick)/
				NetworkTime.seconds_to_ticks(prop.use_time/Engine.time_scale))
		return true
	else:
		# reset flag
		vectorized[offset]=0.0
		vectorized[offset+1]=0.0
		return false

## Finds the [code]n[/code] nearest nodes in the given [code]group[/code],
## and returns them sorted by the closest.
func _get_nearest_in_group(group: String, n: int) -> Array[Node2D]:
	var best_dist := PackedFloat32Array()
	var best_node: Array[Node2D] = []
	best_dist.resize(n)
	best_node.resize(n)
	for i in n:
		best_dist[i] = INF
		best_node[i] = null

	var origin := car.global_position
	for h in get_tree().get_nodes_in_group(group):
		var d := origin.distance_squared_to((h as Node2D).global_position)
		if d >= best_dist[n - 1]:
			continue
		var idx := n - 1
		while idx > 0 and best_dist[idx - 1] > d:
			best_dist[idx] = best_dist[idx - 1]
			best_node[idx] = best_node[idx - 1]
			idx -= 1
		best_dist[idx] = d
		best_node[idx] = h
	return best_node.filter(func(node:Node)->bool: return node != null)


func _normalisation_filter(observation:PackedFloat32Array)->void:
	for i in range(len(observation)):
		observation[i]=clampf(observation[i],-1,1)
		

func _build_ray_partners() -> void:
	var nodes: Array = sensors.rays + sensors.jump_rays
	var n_wall := sensors.rays.size()
	var inv := car.global_transform.affine_inverse()
	var dirs: Array[Vector2] = []
	for r: RayCast2D in nodes:
		dirs.append(inv.basis_xform(r.global_transform.basis_xform(r.target_position)).normalized())
	_ray_partner.resize(nodes.size())
	for i in nodes.size():
		var from := 0 if i < n_wall else n_wall
		var to := n_wall if i < n_wall else nodes.size()
		var best := i
		var best_err := INF
		for j in range(from, to):
			var err := (dirs[j] - Vector2(-dirs[i].x, dirs[i].y)).length_squared()
			if err < best_err:
				best_err = err
				best = j
		_ray_partner[i] = best
		
#endregion

#region debug
func _draw() -> void:
	if not debug:
		return
	var font: Font = ThemeDB.fallback_font
	var font_size: int = 12
	if debug_rays_flag:
		_draw_raycasts(font, font_size)
	if debug_stats_flag:
		_draw_internal_stats(font, font_size)
	if debug_opponent_flag:
		_draw_opponents(font, font_size)
	if debug_map_events_flag:
		_draw_map_events(font)

func _draw_internal_stats(font: Font, font_size: int) -> void:
	var text_position := car.position + Vector2(5, -25)
	for i in debug_internal_indexes:
		var text_val := "[%d] %.2f" % [i, observation_vector[INTERNAL_OFFSET + i]]
		draw_string(font, text_position, text_val,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.BLUE)
		text_position += Vector2(0, -15)

func _draw_opponents(font: Font, font_size: int) -> void:
	var count := mini(GameData.PlayersArr.size() - 1, MAX_OPPONENTS)
	for slot in count:
		var base := OPP_OFFSET + slot * OPP_SIZE
		var raw_dist := _denormalize_dist(
			observation_vector[base + 32], car_detection_range,
			car_detection_offset, true
		)
		var rel := Vector2(
			observation_vector[base + 30], observation_vector[base + 31]
		) * raw_dist
		var center = _rel_to_local(rel)
		var is_target := observation_vector[base + 45] > 0.5
		var in_range := observation_vector[base + 33] > 0.5
		var color := Color.GOLD if in_range else Color.GRAY
		if is_target:
			color = Color.RED
		draw_rect(Rect2(center - Vector2(25, 25), Vector2(50, 50)), color, false, 2.0)
		var vel = _dir_to_local(
			Vector2(observation_vector[base + 0], -observation_vector[base + 1]
		).rotated(_heading(car))) * max_speed[1] * 15
		_draw_arrow(center, center + vel, Color.CRIMSON)
		draw_string(font, center + Vector2(-25, -33),
				"Opp %d%s" % [slot, " (target)" if is_target else ""],
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.BLACK)

func _draw_raycasts(font: Font, font_size: int) -> void:
	# order matches the sensor buffer: walls first, then jump rays
	var ray_nodes: Array = sensors.rays + sensors.jump_rays
	var angles: Array = sensors.rays_angles + sensors.rays_jump_angles
	var wall_count := sensors.rays.size()
	for i in ray_nodes.size():
		var slot := RAY_OFFSET + i
		if slot >= INTERNAL_OFFSET:
			break # this ray is not in the vector
		var value := observation_vector[slot]
		var is_jump := i >= wall_count
		var ray_len: float = (ray_nodes[i] as RayCast2D).target_position.length()
		var dir := Vector2.RIGHT.rotated(
			_heading(car) + deg_to_rad(float(angles[i]) - 90.0)
		)
		if value <= 0.0:
			if not is_jump:
				draw_line(car.position, car.position + dir * ray_len,
						debug_empty_color, debug_ray_width)
			continue
		var dist := _denormalize_raycast(value, ray_len, raycast_sensors_offset)
		var color := debug_jumpwall_color if is_jump else debug_wall_color
		var ray := ray_nodes[i] as RayCast2D
		var start := to_local(ray.global_position)
		var end_point := to_local(ray.to_global(ray.target_position.normalized() * dist))
		draw_line(start, end_point, color, debug_ray_width)
		draw_string(font, end_point + dir * 8.0, "%.2f" % value,
				HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, color)


func _draw_map_events(font:Font)->void:
	_draw_hazard_detection_range()
	_draw_static_hazards(observation_vector, STATIC_OFFSET, font)
	_draw_missiles(observation_vector, MISSILE_OFFSET, font)
	_draw_furballs(observation_vector, FURBALL_OFFSET, font)
	_draw_icetrail(observation_vector, ICETRAIL_OFFSET, font)
	_draw_prop_boxes(observation_vector, PROPBOX_OFFSET, font)
	_draw_pads(observation_vector, PAD_OFFSET, font)
	_draw_checkpoints(observation_vector, CHECKPOINT_OFFSET, font)


func _draw_hazard_detection_range()->void:
	draw_set_transform(car.position, 0, Vector2.ONE)
	draw_circle(
		Vector2.ZERO,static_hazard_detection_range,Color.CADET_BLUE,false,10
		)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_checkpoints(vectorized:PackedFloat32Array,offset:int,font:Font)->void:
	# for each checkpoint
	for i in range(offset,offset+9,3):
		# get original distance
		var scalar_distance := (
				1.0 - vectorized[i]
				) * checkpoints_detection_range
		# get original angle
		var dir := Vector2(
			vectorized[i+2], vectorized[i+1]
			).rotated(_heading(car))
		var pos:=dir*scalar_distance
		draw_set_transform(_rel_to_local(Vector2(vectorized[i+2], vectorized[i+1]) * scalar_distance), 0, Vector2.ONE)
			# draw a 100x100 box centered at (0, 0) relative to the new canvas origin
		var local_rect: Rect2 = Rect2(Vector2(-20, -20), Vector2(40, 40))
		draw_rect(local_rect, Color.GREEN_YELLOW, false, 2.0)
		var label:='Checkpoint'
		draw_string(
			font, Vector2(-50, -23), label, HORIZONTAL_ALIGNMENT_LEFT, 
			-1, 12, Color.BLACK
			)
		# reset transform so other draw calls aren't affected
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_static_hazards(vectorized:PackedFloat32Array,offset:int,font:Font)->void:
	for i in range(offset,offset+(10*static_hazard_buffer_length),10):
		#if prop is present
		if vectorized[i]>0.5:
			var cos_b: float = vectorized[i+1]
			var sin_b: float = vectorized[i+2]
			var raw_dist: float = _denormalize_dist(
				vectorized[i+3], static_hazard_detection_range, 0, true
				)
			var relative_coords := Vector2(cos_b, sin_b) * raw_dist
			draw_set_transform(_rel_to_local(relative_coords), 0, Vector2.ONE)
			# draw a 100x100 box centered at (0, 0) relative to the new canvas origin
			var local_rect: Rect2 = Rect2(Vector2(-35, -35), Vector2(70, 70))
			draw_rect(local_rect, Color.AQUAMARINE, false, 2.0)
			# get name of hazard
			var label:=_get_hazard_name(vectorized,i)
			# draw label
			draw_string(
				font, Vector2(-35, -40), label, HORIZONTAL_ALIGNMENT_LEFT, 
				-1, 12, Color.BLACK
				)
			draw_string(
				font, Vector2(0, -38), 
				"%0.1f, %0.1f, %0.1f" % [
					vectorized[i+4], vectorized[i+5], vectorized[i+9],
					], 
				HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.BLACK
			)

			# reset transform so other draw calls aren't affected
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_missiles(vectorized:PackedFloat32Array,offset:int,font:Font)->void:
	for i in range(offset,offset+28,7):
		#if prop is present
		if vectorized[i]>0.5:
			var cos_b: float = vectorized[i+1]
			var sin_b: float = vectorized[i+2]
			var raw_dist: float = _denormalize_dist(
				vectorized[i+3], static_hazard_detection_range, 0, true
				)
			var relative_coords := Vector2(cos_b, sin_b) * raw_dist
			draw_set_transform(_rel_to_local(relative_coords), 0, Vector2.ONE)
			var color:=Color.DARK_GREEN
			if vectorized[i+5]>0.5:
				color=Color.ORANGE_RED
			# draw a 100x100 box centered at (0, 0) relative to the new canvas origin
			var local_rect: Rect2 = Rect2(Vector2(-50, -50), Vector2(100, 100))
			draw_rect(local_rect, color, false, 2.0)
			draw_string(
				font, Vector2(-25, -56), "Missile %0.1f" % vectorized[i+6], 
				HORIZONTAL_ALIGNMENT_LEFT, 
				-1, 12, Color.BLACK
				)
			# reset transform so other draw calls aren't affected
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_prop_boxes(vectorized:PackedFloat32Array,offset:int,font:Font)->void:
	for i in range(offset,offset+30,6):
		#if prop is present
		if vectorized[i]>0.5:
			var cos_b: float = vectorized[i+1]
			var sin_b: float = vectorized[i+2]
			var raw_dist: float = _denormalize_dist(
				vectorized[i+3], static_hazard_detection_range, 0, true
				)
			var relative_coords := Vector2(cos_b, sin_b) * raw_dist
			draw_set_transform(_rel_to_local(relative_coords), 0, Vector2.ONE)
			# draw a 100x100 box centered at (0, 0) relative to the new canvas origin
			var local_rect: Rect2 = Rect2(Vector2(-25, -25), Vector2(50, 50))
			draw_rect(local_rect, Color.AQUAMARINE, false, 2.0)
			draw_string(
				font, Vector2(-25, -28), "Propbox", HORIZONTAL_ALIGNMENT_LEFT, 
				-1, 6, Color.BLACK
				)
			draw_string(
				font, Vector2(0, -28), "%0.1f" % vectorized[i+4], HORIZONTAL_ALIGNMENT_LEFT, 
				-1, 6, Color.BLACK
			)
			draw_string(
				font, Vector2(17, -28), "%0.1f" % vectorized[i+5], HORIZONTAL_ALIGNMENT_LEFT, 
				-1, 6, Color.BLACK
			)
			# reset transform so other draw calls aren't affected
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_furballs(vectorized:PackedFloat32Array,offset:int,_font:Font)->void:
	for i in range(offset,offset+18,6):
		#if prop is present
		if vectorized[i]>0.5:
			var cos_b: float = vectorized[i+1]
			var sin_b: float = vectorized[i+2]
			var raw_dist: float = _denormalize_dist(
				vectorized[i+3], static_hazard_detection_range, 0, true
				)
			var relative_coords := Vector2(cos_b, sin_b) * raw_dist
			draw_set_transform(_rel_to_local(relative_coords), 0, Vector2.ONE)
			# draw a 100x100 box centered at (0, 0) relative to the new canvas origin
			var local_rect: Rect2 = Rect2(Vector2(-15, -15), Vector2(25, 25))
			draw_rect(local_rect, Color.DEEP_PINK, false, 2.0)
			
			# reset transform so other draw calls aren't affected
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_icetrail(vectorized:PackedFloat32Array,offset:int,font:Font)->void:
	#if prop is present
	if vectorized[offset]>0.5:
		for i in range(offset,offset+9,3):
			var cos_b: float = vectorized[i+1]
			var sin_b: float = vectorized[i+2]
			var raw_dist: float = _denormalize_dist(
				vectorized[i+3], static_hazard_detection_range, 0, true
				)
			var relative_coords := Vector2(cos_b, sin_b) * raw_dist
			draw_set_transform(_rel_to_local(relative_coords), 0, Vector2.ONE)
			# draw a 100x100 box centered at (0, 0) relative to the new canvas origin
			var local_rect: Rect2 = Rect2(Vector2(-50, -50), Vector2(100, 100))
			draw_rect(local_rect, Color.ALICE_BLUE, false, 2.0)
			draw_string(
				font, Vector2(0, -56), "%0.1f" % vectorized[offset+10], 
				HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color.BLACK
			)
			# reset transform so other draw calls aren't affected
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_pads(vectorized:PackedFloat32Array,offset:int,font:Font)->void:
	# swap between speed and jump pad
	var index:=0
	for i in range(offset,offset+28,7):
		#if prop is present
		if vectorized[i]>0.5:
			var cos_b: float = vectorized[i+1]
			var sin_b: float = vectorized[i+2]
			var raw_dist: float = _denormalize_dist(
				vectorized[i+3], static_hazard_detection_range, 0, true
				)
			var relative_coords: Vector2 = Vector2(cos_b, sin_b) * raw_dist
			var pos: Vector2=_rel_to_local(relative_coords)
			var angle_radians := atan2(
					vectorized[i+5], vectorized[i+6]
					)+_heading(car)
			var d := _dir_to_local(Vector2.UP.rotated(angle_radians))
			draw_set_transform(
				pos+car.global_position, d.angle(), 
				Vector2.ONE
				)
			# draw a 100x100 box centered at (0, 0) relative to the new canvas origin
			var local_rect: Rect2 = Rect2(Vector2(-50, -50), Vector2(100, 100))
			draw_rect(local_rect, Color.AQUAMARINE, false, 2.0)
			var label:='Speed pad'
			if index>=14:
				label='Jump pad'
			draw_string(
				font, Vector2(-20, -56), label, HORIZONTAL_ALIGNMENT_LEFT, 
				-1, 12, Color.BLACK
				)
			# reset transform so other draw calls aren't affected
			draw_set_transform(pos + car.position, angle_radians - 3.14/2, Vector2.ONE)
		index+=7

func _draw_arrow(start: Vector2, end: Vector2, color: Color, width: float = 2.0) -> void:
	# Main vector line
	draw_line(start, end, color, width)
	
	# Arrowhead geometry
	var dir: Vector2 = (end - start).normalized()
	var arrowhead_size: float = 8.0
	var left_wing: Vector2 = end - dir.rotated(deg_to_rad(30)) * arrowhead_size
	var right_wing: Vector2 = end - dir.rotated(deg_to_rad(-30)) * arrowhead_size
	
	draw_line(end, left_wing, color, width)
	draw_line(end, right_wing, color, width)


func _rel_to_local(rel: Vector2) -> Vector2:
	return to_local(car.global_position + rel.rotated(_heading(car)))

func _dir_to_local(d: Vector2) -> Vector2:
	return global_transform.affine_inverse().basis_xform(d)


func _denormalize_raycast(value: float, max_dist: float, offset: int) -> float:
	# inverse of _normalize_raycast(zero_range=true, inverse=true)
	return exp((1.0 - value) * log(1.0 + max_dist)) - 1.0 + offset

func _denormalize_dist(norm_val: float, max_dist: float, offset: int, zero_range: bool, inverse: bool = true) -> float:
	if zero_range:
		var sign_factor: float = signf(norm_val)
		if sign_factor == 0.0:
			sign_factor = 1.0
		var magnitude: float = absf(norm_val)
		
		# reverse the inverse flag
		var log_0_to_1: float = (1.0 - magnitude) if inverse else magnitude
		
		# reverse log compression using exponentiation: e^(log_0_to_1 * ln(1 + max_dist)) - 1
		var clamped_dist: float = exp(log_0_to_1 * log(1.0 + max_dist)) - 1.0
		
		# reverse offset and restore sign
		var dist: float = (clamped_dist + offset) * sign_factor
		return dist
	else:
		# remap [-1.0, 1.0] back to [0.0, 1.0]
		var log_0_to_1: float = (norm_val + 1.0) / 2.0
		
		# reverse log compression
		var clamped_dist: float = exp(log_0_to_1 * log(1.0 + max_dist)) - 1.0
		
		# reverse offset
		var dist: float = clamped_dist + offset
		return dist

func _get_hazard_name(vectorized:PackedFloat32Array,offset:int)->String:
	if vectorized[offset+6]>0.5:
		return 'Bs'
	elif vectorized[offset+7]>0.5:
		return 'Mine'
	elif vectorized[offset+8]>0.5:
		return 'HMine'
	else:
		return 'ERROR'

#endregion
