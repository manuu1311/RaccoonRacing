class_name SimConfig
extends RefCounted
## The whole simulation setup: 1-4 slots + map + laps + options.
## This is the ONLY object the UI mutates, and the ONLY object the backend reads.
## It is pure data (no nodes), so it is trivially serialisable (to_dict/from_dict),
## which is what would make a future LAN version cheap.

## Emitted after ANY change (also after refused changes, so the UI can revert itself).
signal changed

var slots: Array[SimSlotConfig] = []
## What will be raced: either the quick race (one race) or a saved custom cup.
var cup: SimCup
var ai_can_use_props: bool = true

var _quick_cup: SimCup
var _rl_model_ids: Array[String] = []
## Camera the user just ticked; kept when the platform allows fewer cameras.
var _preferred_camera: int = -1


func _init() -> void:
	_quick_cup = SimCup.make_quick_race()
	cup = _quick_cup
	add_slot(SimTypes.Controller.HUMAN)


# ---------------------------------------------------------------- queries

func camera_slots() -> Array[int]:
	var out: Array[int] = []
	for s in slots:
		if s.on_camera:
			out.append(s.slot_index)
	return out


func is_split_screen() -> bool:
	return camera_slots().size() > 1


func is_quick_race() -> bool:
	return cup == _quick_cup


## The single race edited by the quick-race controls (kept while a saved cup is selected).
func quick_step() -> SimCupStep:
	return _quick_cup.steps[0]


## Can slot `index` become/stay a human? (mobile allows only one)
func can_be_human(index: int) -> bool:
	var others := 0
	for s in slots:
		if s.slot_index != index and s.is_human():
			others += 1
	return others < SimPlatform.max_humans()


## Can the user flip the camera checkbox of slot `index`?
func can_toggle_camera(index: int) -> bool:
	if not _valid_index(index):
		return false
	var s := slots[index]
	if s.must_be_on_camera():
		return false
	if s.on_camera:
		return camera_slots().size() > 1
	return not (camera_slots().size() >= SimPlatform.max_cameras() and _forced_camera_count(index) >= SimPlatform.max_cameras())


func is_character_taken(char_id: int, except_slot: int = -1) -> bool:
	for s in slots:
		if s.slot_index != except_slot and s.char_id == char_id:
			return true
	return false


func taken_device_keys(except_slot: int = -1) -> Array[String]:
	var keys: Array[String] = []
	for s in slots:
		if s.slot_index != except_slot and s.is_human() and s.device_key != "":
			keys.append(s.device_key)
	return keys


## Returns a list of human readable problems. Empty list == can start.
func validate() -> Array[String]:
	var errors: Array[String] = []
	if slots.size() < SimTypes.MIN_SLOTS or slots.size() > SimTypes.MAX_SLOTS:
		errors.append("Players must be between %d and %d." % [SimTypes.MIN_SLOTS, SimTypes.MAX_SLOTS])
	errors.append_array(cup.validate())
	if camera_slots().is_empty():
		errors.append("At least one player must be on camera.")

	var racers := 0
	var seen_chars: Array[int] = []
	var seen_devices: Array[String] = []
	for s in slots:
		var tag := "P%d" % (s.slot_index + 1)
		if not s.is_disruptor():
			racers += 1
		if seen_chars.has(s.char_id):
			errors.append("%s: character already used." % tag)
		seen_chars.append(s.char_id)
		if s.is_human():
			if s.device_key == "":
				errors.append("%s: no input device." % tag)
			elif seen_devices.has(s.device_key):
				errors.append("%s: device already used." % tag)
			seen_devices.append(s.device_key)
		if s.is_disruptor() and (s.target_slot < 0 or s.target_slot >= slots.size() or s.target_slot == s.slot_index):
			errors.append("%s: disruptor needs a target." % tag)
	if racers == 0:
		errors.append("At least one player must be a racer.")
	return errors


# ---------------------------------------------------------------- mutations
# Every setter validates, applies what is valid, then ALWAYS commits so that
# widgets whose change was refused snap back to the real state.


func add_slot(controller: int = SimTypes.Controller.AI) -> SimSlotConfig:
	if slots.size() >= SimTypes.MAX_SLOTS:
		return null
	var slot := SimSlotConfig.new()
	slot.controller = controller
	slot.char_id = _first_free_character()
	slots.append(slot)
	_commit()
	return slot


func remove_slot(index: int) -> bool:
	if slots.size() <= SimTypes.MIN_SLOTS or not _valid_index(index):
		return false
	slots.remove_at(index)
	# Keep disruptor targets pointing at the same players after re-indexing.
	for s in slots:
		if s.target_slot == index:
			s.target_slot = -1
		elif s.target_slot > index:
			s.target_slot -= 1
	_commit()
	return true


func set_controller(index: int, controller: int) -> void:
	if _valid_index(index) and (controller != SimTypes.Controller.HUMAN or can_be_human(index)):
		slots[index].controller = controller
	_commit()


func set_character(index: int, char_id: int) -> void:
	if _valid_index(index) and not is_character_taken(char_id, index):
		slots[index].char_id = char_id
	_commit()


## Empty text (or the character's own name) goes back to the automatic name.
func set_player_name(index: int, text: String) -> void:
	if _valid_index(index):
		var s := slots[index]
		var clean := text.strip_edges()
		# if clean == SimCatalog.MANU_NAME and _name_in_use(clean, index):
		if _name_in_use(clean, index):
			# only unique names
			pass  
		elif clean.is_empty() or clean == SimCatalog.character_name(s.char_id):
			s.name_is_custom = false
		else:
			s.name_is_custom = true
			s.display_name = clean
	_commit()


## An empty key (SimDevices.none_device()) releases the device on purpose.
func set_device(index: int, device: Dictionary) -> void:
	if _valid_index(index) and slots[index].is_human():
		var key := String(device.get("key", ""))
		if key == "":
			slots[index].set_no_device()
		elif not taken_device_keys(index).has(key):
			slots[index].set_device(device)
	_commit()


func set_rl_model(index: int, model_id: String) -> void:
	if _valid_index(index) and slots[index].is_rl() and _rl_model_ids.has(model_id):
		slots[index].rl_model_id = model_id
		#slots[index].rl_model_id = 'pappa'
	_commit()


func set_target(index: int, target: int) -> void:
	if _valid_index(index) and slots[index].is_disruptor() and target != index and _valid_index(target):
		slots[index].target_slot = target
	_commit()


func set_on_camera(index: int, value: bool) -> void:
	if _valid_index(index):
		if value and not slots[index].on_camera:
			var limit := SimPlatform.max_cameras()
			var blocked := camera_slots().size() >= limit and _forced_camera_count(index) >= limit
			if not blocked:
				slots[index].on_camera = true
				_preferred_camera = index  # on mobile this replaces the previous camera
		elif not value and can_toggle_camera(index):
			slots[index].on_camera = false
	_commit()


func set_ai_difficulty(index: int, difficulty: int) -> void:
	if _valid_index(index) and slots[index].is_ai():
		slots[index].ai_difficulty = clampi(difficulty, 1, 3)
	_commit()


func select_quick_race() -> void:
	cup = _quick_cup
	_commit()


func select_saved_cup(saved: SimCup) -> void:
	cup = saved if saved != null else _quick_cup
	_commit()


func set_quick_map(map_id: int) -> void:
	quick_step().map_id = map_id
	_commit()


func set_quick_vehicle(vehicle: int) -> void:
	quick_step().vehicle = vehicle
	_commit()


func set_quick_laps(value: int) -> void:
	quick_step().laps = clampi(value, SimTypes.MIN_LAPS, SimTypes.MAX_LAPS)
	_commit()


func set_ai_can_use_props(value: bool) -> void:
	ai_can_use_props = value
	_commit()

func set_rl_debug(index: int, value: bool) -> void:
	if _valid_index(index) and slots[index].is_rl():
		slots[index].rl_debug = value
	_commit()

# ---------------------------------------------------------------- serialisation

func to_dict() -> Dictionary:
	var slot_dicts: Array[Dictionary] = []
	for s in slots:
		slot_dicts.append(s.to_dict())
	return {
		"cup": cup.to_dict(),
		"cup_info": cup.to_cup_info(),
		"ai_can_use_props": ai_can_use_props,
		"split_screen": is_split_screen(),
		"camera_slots": camera_slots(),
		"slots": slot_dicts,
	}


static func from_dict(d: Dictionary) -> SimConfig:
	var cfg := SimConfig.new()
	cfg.slots.clear()
	for sd:Variant in d.get("slots", []):
		cfg.slots.append(SimSlotConfig.from_dict(sd))
	if d.has("cup"):
		var loaded := SimCup.from_dict(d["cup"])
		if not loaded.is_saved():
			cfg._quick_cup = loaded
		cfg.cup = loaded
	cfg.ai_can_use_props = bool(d.get("ai_can_use_props", true))
	cfg._normalize()
	return cfg


# ---------------------------------------------------------------- internals

func _valid_index(index: int) -> bool:
	return index >= 0 and index < slots.size()


func _commit() -> void:
	_normalize()
	changed.emit()


func _first_free_character() -> int:
	for id in SimCatalog.character_ids():
		if not is_character_taken(id):
			return id
	return SimCatalog.character_ids()[0]


func _first_other_slot(index: int) -> int:
	for i in slots.size():
		if i != index:
			return i
	return -1


func _name_in_use(player_name: String, except_slot: int) -> bool:
	for s in slots:
		if s.slot_index != except_slot and s.display_name == player_name:
			return true
	return false


func _forced_camera_count(except_slot: int) -> int:
	var count := 0
	for s in slots:
		if s.slot_index != except_slot and s.must_be_on_camera():
			count += 1
	return count


## Drops extra cameras (never humans', never the one just ticked) down to the platform limit.
func _enforce_camera_limit() -> void:
	var limit := SimPlatform.max_cameras()
	for i in range(slots.size() - 1, -1, -1):
		if camera_slots().size() <= limit:
			break
		var s := slots[i]
		if s.on_camera and not s.must_be_on_camera() and i != _preferred_camera:
			s.on_camera = false


## Re-establishes every invariant. Safe to call at any time.
func _normalize() -> void:
	var humans := 0
	for i in slots.size():
		var s := slots[i]
		s.slot_index = i
		if not s.name_is_custom:
			s.display_name = SimCatalog.character_name(s.char_id)

		s.ai_difficulty = clampi(s.ai_difficulty, 1, 3)
		if s.is_human():
			humans += 1
			if humans > SimPlatform.max_humans():
				s.controller = SimTypes.Controller.AI
		if not s.is_human():
			s.clear_device()
			s.device_unset_by_user = false
		else:
			s.on_camera = true

		if s.is_rl():
			if not _rl_model_ids.has(s.rl_model_id):
				s.rl_model_id = _rl_model_ids[0] if not _rl_model_ids.is_empty() else ""
		else:
			s.rl_model_id = ""
			s.rl_debug = false

		if s.is_disruptor():
			if not _valid_index(s.target_slot) or s.target_slot == i:
				s.target_slot = _first_other_slot(i)
		else:
			s.target_slot = -1

	_enforce_camera_limit()
	if not slots.is_empty() and camera_slots().is_empty():
		slots[0].on_camera = true
	_preferred_camera = -1
