class_name SimPlatform
extends RefCounted
## The ONE place that knows what the current platform supports.
## Mobile: 1 human, 1 camera (no split screen), touch controls that can't be changed.
## To preview the mobile rules on desktop set `SimPlatform.simulate_mobile = true`
## (e.g. at the top of SimulationScreen._ready) before the screen is built.

static var simulate_mobile: bool = false


static func is_mobile() -> bool:
	return simulate_mobile or OS.has_feature("mobile")


static func max_humans() -> int:
	return 1 if is_mobile() else SimTypes.MAX_SLOTS


static func max_cameras() -> int:
	return 1 if is_mobile() else SimTypes.MAX_SLOTS


static func can_pick_device() -> bool:
	return not is_mobile()
