class_name SimSfx
extends RefCounted
## Thin wrapper around the ButtonSounds autoload so the simulation UI keeps
## working (silently) if that autoload is missing, e.g. in isolated tests.


static func play(from: Node, sound: String) -> void:
	var player := from.get_node_or_null("/root/ButtonSounds")
	if player != null:
		player.call("PlaySound", sound)
