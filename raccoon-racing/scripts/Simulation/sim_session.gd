class_name SimSession
extends RefCounted
## Remembers the simulation setup while the player hops between the
## simulation screen, the cup editor and a running race, so coming back
## shows the same choices. Call reset() to start from scratch.

static var config: SimConfig = null


static func get_config() -> SimConfig:
	if config == null:
		config = SimConfig.new()
	return config


static func reset() -> void:
	config = null
