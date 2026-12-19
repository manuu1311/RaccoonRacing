class_name SimSlotConfig
extends RefCounted
## Plain data describing ONE participant of a simulation.
## Never edited directly by the UI: go through SimConfig setters so that
## invariants (camera rules, targets, devices...) are always enforced.

var slot_index: int = 0
var controller: int = SimTypes.Controller.HUMAN
var char_id: int = 1

var display_name: String = ""
## false -> display_name follows the character name automatically.
var name_is_custom: bool = false

## Input device (humans only). Same shape as the lobby: key/type/id.
var device_key: String = ""
var device_type: String = ""
var device_id: int = -1
## true = the player deliberately picked the blank entry (to free the device for a
## swap), so auto-assignment must leave this slot empty.
var device_unset_by_user: bool = false

## Which trained model drives this slot (RL controllers only).
var rl_model_id: String = ""
## Disruptor only: slot_index of the player to chase.
var target_slot: int = -1
# debug flag
var rl_debug: bool = false

## Whether this participant gets a viewport (split screen).
var on_camera: bool = true

## AI players only: 1 easy, 2 normal, 3 hard (same scale as GameData.currentDifficulty).
var ai_difficulty: int = SimTypes.Difficulty.NORMAL


func is_human() -> bool:
	return controller == SimTypes.Controller.HUMAN


func is_ai() -> bool:
	return controller == SimTypes.Controller.AI


func is_rl() -> bool:
	return controller == SimTypes.Controller.RL_RACER or controller == SimTypes.Controller.RL_DISRUPTOR


func is_disruptor() -> bool:
	return controller == SimTypes.Controller.RL_DISRUPTOR


## Humans always need a view, otherwise they could not play.
func must_be_on_camera() -> bool:
	return is_human()


func clear_device() -> void:
	device_key = ""
	device_type = ""
	device_id = -1


func set_no_device() -> void:
	clear_device()
	device_unset_by_user = true


func set_device(device: Dictionary) -> void:
	device_unset_by_user = false
	device_key = String(device["key"])
	device_type = String(device["type"])
	device_id = int(device["id"])


func to_dict() -> Dictionary:
	return {
		"slot_index": slot_index,
		"controller": controller,
		"char_id": char_id,
		"display_name": display_name,
		"name_is_custom": name_is_custom,
		"device_key": device_key,
		"device_type": device_type,
		"device_id": device_id,
		"device_unset_by_user": device_unset_by_user,
		"rl_model_id": rl_model_id,
		"target_slot": target_slot,
		"on_camera": on_camera,
		"ai_difficulty": ai_difficulty,
	}


static func from_dict(d: Dictionary) -> SimSlotConfig:
	var s := SimSlotConfig.new()
	s.slot_index = int(d.get("slot_index", 0))
	s.controller = int(d.get("controller", SimTypes.Controller.AI))
	s.char_id = int(d.get("char_id", 1))
	s.display_name = String(d.get("display_name", ""))
	s.name_is_custom = bool(d.get("name_is_custom", false))
	s.device_key = String(d.get("device_key", ""))
	s.device_type = String(d.get("device_type", ""))
	s.device_id = int(d.get("device_id", -1))
	s.device_unset_by_user = bool(d.get("device_unset_by_user", false))
	s.rl_model_id = String(d.get("rl_model_id", ""))
	s.target_slot = int(d.get("target_slot", -1))
	s.on_camera = bool(d.get("on_camera", true))
	s.ai_difficulty = clampi(int(d.get("ai_difficulty", 2)), 1, 3)
	return s
