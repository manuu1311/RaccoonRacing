class_name SimCupStep
extends RefCounted
## One race inside a cup: map + vehicle mode + laps.

var map_id: int = 1
var vehicle: int = SimTypes.Vehicle.CAR
var laps: int = SimTypes.DEFAULT_LAPS


func duplicate_step() -> SimCupStep:
	var copy := SimCupStep.new()
	copy.map_id = map_id
	copy.vehicle = vehicle
	copy.laps = laps
	return copy


## Same shape as one entry of GameData.cupInfo: [mapid, lapnum, type]
func to_info() -> Array:
	return [map_id, laps, vehicle]


func to_dict() -> Dictionary:
	return {"map_id": map_id, "vehicle": vehicle, "laps": laps}


static func from_dict(d: Dictionary) -> SimCupStep:
	var s := SimCupStep.new()
	s.map_id = int(d.get("map_id", 1))
	s.vehicle = int(d.get("vehicle", SimTypes.Vehicle.CAR))
	s.laps = clampi(int(d.get("laps", SimTypes.DEFAULT_LAPS)), SimTypes.MIN_LAPS, SimTypes.MAX_LAPS)
	return s
