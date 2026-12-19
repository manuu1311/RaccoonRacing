class_name SimCup
extends RefCounted
## A cup = a name + an ordered list of races. Also used (unsaved, id == "")
## for the "Quick race" option, which is simply a one-race cup.

const QUICK_RACE_NAME := "Quick race"
const MAX_NAME_LENGTH := 24

## "" = never saved. Otherwise the file name in SimCupStore (stable across renames).
var id: String = ""
var cup_name: String = ""
var steps: Array[SimCupStep] = []


static func make_quick_race() -> SimCup:
	var cup := SimCup.new()
	cup.cup_name = QUICK_RACE_NAME
	cup.add_step()
	return cup


func is_saved() -> bool:
	return id != ""


## Appends a race (copy of the last one, or a default). Returns null when full.
func add_step() -> SimCupStep:
	if steps.size() >= SimTypes.MAX_CUP_STEPS:
		return null
	var step: SimCupStep
	if not steps.is_empty():
		step = steps[-1].duplicate_step()
	else:
		step = SimCupStep.new()
		var maps := SimBackend.get_maps()
		if not maps.is_empty():
			step.map_id = int(maps[0]["id"])
	steps.append(step)
	return step


func remove_step(index: int) -> bool:
	if steps.size() <= 1 or index < 0 or index >= steps.size():
		return false
	steps.remove_at(index)
	return true


func move_step(index: int, delta: int) -> bool:
	var target := index + delta
	if index < 0 or index >= steps.size() or target < 0 or target >= steps.size():
		return false
	var tmp := steps[index]
	steps[index] = steps[target]
	steps[target] = tmp
	return true


func validate() -> Array[String]:
	var errors: Array[String] = []
	if steps.is_empty():
		errors.append("The cup needs at least one race.")
	if steps.size() > SimTypes.MAX_CUP_STEPS:
		errors.append("A cup can have at most %d races." % SimTypes.MAX_CUP_STEPS)
	for i in steps.size():
		var s := steps[i]
		if not SimBackend.has_map(s.map_id):
			errors.append("Race %d: unknown map." % (i + 1))
		if s.laps < SimTypes.MIN_LAPS or s.laps > SimTypes.MAX_LAPS:
			errors.append("Race %d: laps must be %d-%d." % [i + 1, SimTypes.MIN_LAPS, SimTypes.MAX_LAPS])
	return errors


func validate_for_save() -> Array[String]:
	var errors := validate()
	if cup_name.strip_edges().is_empty():
		errors.insert(0, "Give the cup a name.")
	return errors


## Short one-liner for labels.
func summary() -> String:
	var parts: Array[String] = []
	for i in mini(steps.size(), 4):
		var s := steps[i]
		parts.append("%s (%s, %d laps)" % [SimBackend.map_name(s.map_id), SimTypes.vehicle_label(s.vehicle, true), s.laps])
	var text := " > ".join(parts)
	if steps.size() > 4:
		text += " > +%d more" % (steps.size() - 4)
	return "%d race%s: %s" % [steps.size(), "" if steps.size() == 1 else "s", text]


## Exactly the format of one GameData.cupInfo entry: [[mapid, laps, type], ...]
func to_cup_info() -> Array[Array]:
	var info: Array[Array] = []
	for s in steps:
		info.append(s.to_info())
	return info


func to_dict() -> Dictionary:
	var step_dicts: Array[Dictionary] = []
	for s in steps:
		step_dicts.append(s.to_dict())
	return {"id": id, "name": cup_name, "steps": step_dicts}


static func from_dict(d: Dictionary) -> SimCup:
	var cup := SimCup.new()
	cup.id = String(d.get("id", ""))
	cup.cup_name = String(d.get("name", "")).left(MAX_NAME_LENGTH)
	for sd in d.get("steps", []):
		if sd is Dictionary and cup.steps.size() < SimTypes.MAX_CUP_STEPS:
			cup.steps.append(SimCupStep.from_dict(sd))
	if cup.steps.is_empty():
		cup.add_step()
	return cup
