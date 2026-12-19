class_name SimDevices
extends RefCounted
## Input device helpers (same device model as LobbyScene).

const KEYBOARD_DEVICES: Array[String] = ["Keyboard 1", "Keyboard 2"]


## ASSUMPTION: touch controls are identified by type "Touch" - adjust to whatever your
## game uses to mean "on-screen controls".
const TOUCH_DEVICE := {"key": "Touch", "label": "Touch", "type": "Touch", "id": -1}


## The blank entry of the dropdown: lets a player release a device so two humans can swap.
static func none_device() -> Dictionary:
	return {"key": "", "label": "(none)", "type": "", "id": -2}


## Each entry: { "key": String, "label": String, "type": String, "id": int }
static func list_available() -> Array[Dictionary]:
	var devices: Array[Dictionary] = []
	if SimPlatform.is_mobile():
		devices.append(TOUCH_DEVICE.duplicate())
		return devices
	for kb in KEYBOARD_DEVICES:
		devices.append({"key": kb, "label": kb, "type": kb, "id": -1})
	for joy_id in Input.get_connected_joypads():
		devices.append({
			"key": "Joypad %d" % joy_id,
			"label": "Joypad %d (%s)" % [joy_id, Input.get_joy_name(joy_id)],
			"type": "Joypad",
			"id": joy_id,
		})
	return devices


## Keeps valid assignments, drops disconnected/duplicated ones, then gives every
## human without a device the first free one. Mutates slots silently (no signal).
static func assign_missing(config: SimConfig) -> void:
	var devices := list_available()
	var valid_keys: Array[String] = []
	for d in devices:
		valid_keys.append(String(d["key"]))

	var used: Array[String] = []
	var orphans: Array[SimSlotConfig] = []
	for slot in config.slots:
		if not slot.is_human():
			continue
		if slot.device_key != "" and valid_keys.has(slot.device_key) and not used.has(slot.device_key):
			used.append(slot.device_key)
		else:
			slot.clear_device()
			if not slot.device_unset_by_user:
				orphans.append(slot)

	for orphan in orphans:
		for d in devices:
			var key := String(d["key"])
			if not used.has(key):
				orphan.set_device(d)
				used.append(key)
				break
