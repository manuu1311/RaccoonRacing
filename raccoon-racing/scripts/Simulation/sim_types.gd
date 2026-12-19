class_name SimTypes
extends RefCounted
## Shared enums and limits for the simulation setup screen.

enum Controller { HUMAN, AI, RL_RACER, RL_DISRUPTOR }
## Order MUST match GameData.VehicleType (CAR, HOVERCRAFT).
enum Vehicle { CAR, HOVERCRAFT }
## Values match GameData.currentDifficulty (1 easy, 2 normal, 3 hard).
enum Difficulty { EASY = 1, NORMAL = 2, HARD = 3 }

const MIN_SLOTS := 1
const MAX_SLOTS := 4
const MIN_LAPS := 1
const MAX_LAPS := 20
const DEFAULT_LAPS := 3
## Max races inside one custom cup.
const MAX_CUP_STEPS := 8

const VEHICLE_ORDER: Array[int] = [Vehicle.CAR, Vehicle.HOVERCRAFT]
const DIFFICULTY_ORDER: Array[int] = [Difficulty.EASY, Difficulty.NORMAL, Difficulty.HARD]

## Order in which controllers appear in the dropdown.
const CONTROLLER_ORDER: Array[int] = [
	Controller.HUMAN,
	Controller.AI,
	Controller.RL_RACER,
	Controller.RL_DISRUPTOR,
]


static func controller_label(controller: int) -> String:
	match controller:
		Controller.HUMAN:
			return "Human"
		Controller.AI:
			return "AI"
		Controller.RL_RACER:
			return "RL Racer"
		Controller.RL_DISRUPTOR:
			return "RL Disruptor"
	return "Unknown"


static func vehicle_label(vehicle: int, short: bool = false) -> String:
	match vehicle:
		Vehicle.CAR:
			return "Kart"
		Vehicle.HOVERCRAFT:
			return "Hover" if short else "Hovercraft"
	return "?"


static func difficulty_label(difficulty: int) -> String:
	match difficulty:
		Difficulty.EASY:
			return "Easy"
		Difficulty.NORMAL:
			return "Normal"
		Difficulty.HARD:
			return "Hard"
	return "?"
