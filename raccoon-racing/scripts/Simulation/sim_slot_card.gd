class_name SimSlotCard
extends PanelContainer
## One participant column. Contains NO game logic: it shows the state of one
## SimSlotConfig and forwards every user action to SimConfig setters.
## The screen calls refresh(index) after every SimConfig.changed.

@onready var slot_label: Label = %SlotLabel
@onready var remove_button: Button = %RemoveButton
@onready var portrait: TextureRect = %Portrait
@onready var name_edit: LineEdit = %NameEdit
@onready var type_option: OptionButton = %TypeOption
@onready var char_option: OptionButton = %CharOption
@onready var difficulty_option: OptionButton = %DifficultyOption
@onready var model_option: OptionButton = %ModelOption
@onready var device_option: OptionButton = %DeviceOption
@onready var target_option: OptionButton = %TargetOption
@onready var camera_check: CheckBox = %CameraCheck

var _config: SimConfig
var _rl_models: Array[Dictionary] = []
var _index: int = -1
var _accent_controller: int = -1


func setup(config: SimConfig, rl_models: Array[Dictionary]) -> void:
	_config = config
	_rl_models = rl_models


func _ready() -> void:
	for c in SimTypes.CONTROLLER_ORDER:
		type_option.add_item(SimTypes.controller_label(c), c)
	for id in SimCatalog.character_ids():
		char_option.add_item(SimCatalog.character_name(id), id)
	for d in SimTypes.DIFFICULTY_ORDER:
		difficulty_option.add_item(SimTypes.difficulty_label(d), d)

	portrait.resized.connect(_update_manu_transform)
	remove_button.pressed.connect(_on_remove_pressed)
	name_edit.text_submitted.connect(_on_name_submitted)
	name_edit.focus_exited.connect(_submit_name)
	type_option.item_selected.connect(_on_type_selected)
	char_option.item_selected.connect(_on_char_selected)
	difficulty_option.item_selected.connect(_on_difficulty_selected)
	model_option.item_selected.connect(_on_model_selected)
	device_option.item_selected.connect(_on_device_selected)
	target_option.item_selected.connect(_on_target_selected)
	camera_check.toggled.connect(_on_camera_toggled)

	for ctrl: Control in [remove_button, type_option, char_option, difficulty_option, model_option,
			device_option, target_option, camera_check]:
		ctrl.mouse_entered.connect(func() -> void: SimSfx.play(self, "hover"))
		ctrl.focus_entered.connect(func() -> void: SimSfx.play(self, "hover"))


## Re-reads slot `index` of the config and updates every widget (no signals fire).
func refresh(index: int) -> void:
	if _config == null or index < 0 or index >= _config.slots.size():
		return
	_index = index
	var slot: SimSlotConfig = _config.slots[index]

	slot_label.text = "P%d" % (index + 1)
	portrait.texture = SimCatalog.portrait(slot.char_id)
	if not name_edit.has_focus():
		name_edit.text = slot.display_name
	remove_button.disabled = _config.slots.size() <= SimTypes.MIN_SLOTS
	camera_check.set_pressed_no_signal(slot.on_camera)
	camera_check.disabled = not _config.can_toggle_camera(index)

	_select_id(type_option, slot.controller)
	type_option.set_item_disabled(type_option.get_item_index(SimTypes.Controller.HUMAN), not _config.can_be_human(index))
	_refresh_manu(slot)
	_refresh_characters(slot)
	difficulty_option.visible = slot.is_ai()
	_select_id(difficulty_option, slot.ai_difficulty)
	_refresh_models(slot)
	_refresh_device(slot)
	_refresh_target(slot)
	_refresh_accent(slot)


# ---------------------------------------------------------------- refresh parts

func _refresh_characters(slot: SimSlotConfig) -> void:
	for i in char_option.item_count:
		var taken := _config.is_character_taken(char_option.get_item_id(i), _index)
		char_option.set_item_disabled(i, taken)
	_select_id(char_option, slot.char_id)


func _refresh_models(slot: SimSlotConfig) -> void:
	model_option.visible = slot.is_rl()
	if not slot.is_rl():
		return
	model_option.clear()
	for i in _rl_models.size():
		var model_id := String(_rl_models[i]["id"])
		model_option.add_item(String(_rl_models[i]["name"]), i)
		model_option.set_item_metadata(i, model_id)
		if model_id == slot.rl_model_id:
			model_option.select(i)
	if model_option.item_count == 0:
		model_option.add_item("No model found")
		model_option.set_item_disabled(0, true)


func _refresh_device(slot: SimSlotConfig) -> void:
	device_option.visible = slot.is_human() and SimPlatform.can_pick_device()
	if not device_option.visible:
		return
	device_option.clear()
	var taken := _config.taken_device_keys(_index)
	# Entry 0 is the blank one: pick it to release your device so another player can take it.
	device_option.add_item(String(SimDevices.none_device()["label"]))
	device_option.set_item_metadata(0, SimDevices.none_device())
	if slot.device_key == "":
		device_option.select(0)
	for d in SimDevices.list_available():
		var idx := device_option.item_count
		device_option.add_item(String(d["label"]))
		device_option.set_item_metadata(idx, d)
		device_option.set_item_disabled(idx, taken.has(String(d["key"])))
		if String(d["key"]) == slot.device_key:
			device_option.select(idx)


# Easter egg: same hat as the lobby, parented to the portrait so it follows its size.
func _refresh_manu(slot: SimSlotConfig) -> void:
	var existing := portrait.get_node_or_null(SimCatalog.MANU_NODE_NAME)
	var wants_hat := slot.display_name == SimCatalog.MANU_NAME
	if wants_hat and existing == null and ResourceLoader.exists(SimCatalog.MANU_SCENE):
		var hat := (load(SimCatalog.MANU_SCENE) as PackedScene).instantiate()
		portrait.add_child(hat)
		hat.name = SimCatalog.MANU_NODE_NAME
		if hat is Node2D:
			(hat as Node2D).z_index = 100
	elif not wants_hat and existing != null:
		portrait.remove_child(existing)
		existing.queue_free()
	_update_manu_transform()


func _update_manu_transform() -> void:
	var hat := portrait.get_node_or_null(SimCatalog.MANU_NODE_NAME) as Node2D
	if hat == null:
		return
	# The portrait draws a centered square of side min(w, h); the hat is authored for 100x100.
	var side := minf(portrait.size.x, portrait.size.y)
	hat.scale = Vector2.ONE * (side / SimCatalog.MANU_REFERENCE_SIZE)
	hat.position = (portrait.size - Vector2(side, side)) * 0.5


func _refresh_target(slot: SimSlotConfig) -> void:
	target_option.visible = slot.is_disruptor()
	if not slot.is_disruptor():
		return
	target_option.clear()
	for i in _config.slots.size():
		if i == _index:
			continue
		target_option.add_item("Target P%d %s" % [i + 1, _config.slots[i].display_name], i)
		if i == slot.target_slot:
			target_option.select(target_option.item_count - 1)
	if target_option.item_count == 0:
		target_option.add_item("No target")
		target_option.set_item_disabled(0, true)


func _refresh_accent(slot: SimSlotConfig) -> void:
	if _accent_controller == slot.controller:
		return
	_accent_controller = slot.controller
	add_theme_stylebox_override("panel", SimTheme.card_panel(SimTheme.accent_for(slot.controller)))


func _select_id(option: OptionButton, id: int) -> void:
	var idx := option.get_item_index(id)
	if idx >= 0:
		option.select(idx)


# ---------------------------------------------------------------- user actions

func _bound() -> bool:
	return _config != null and _index >= 0 and _index < _config.slots.size()


func _on_remove_pressed() -> void:
	SimSfx.play(self, "click")
	if _bound():
		_config.remove_slot(_index)


func _on_name_submitted(_text: String) -> void:
	_submit_name()
	name_edit.release_focus()


func _submit_name() -> void:
	if not _bound():
		return
	if name_edit.text.strip_edges() == _config.slots[_index].display_name:
		return
	_config.set_player_name(_index, name_edit.text)
	# The config may have normalised the text (trimmed / reset to default).
	name_edit.text = _config.slots[_index].display_name


func _on_type_selected(idx: int) -> void:
	SimSfx.play(self, "click")
	if _bound():
		_config.set_controller(_index, type_option.get_item_id(idx))


func _on_char_selected(idx: int) -> void:
	SimSfx.play(self, "click")
	if _bound():
		_config.set_character(_index, char_option.get_item_id(idx))


func _on_difficulty_selected(idx: int) -> void:
	SimSfx.play(self, "click")
	if _bound():
		_config.set_ai_difficulty(_index, difficulty_option.get_item_id(idx))


func _on_model_selected(idx: int) -> void:
	SimSfx.play(self, "click")
	if _bound():
		_config.set_rl_model(_index, String(model_option.get_item_metadata(idx)))


func _on_device_selected(idx: int) -> void:
	SimSfx.play(self, "click")
	var device: Variant = device_option.get_item_metadata(idx)
	if _bound() and device is Dictionary:
		_config.set_device(_index, device)


func _on_target_selected(idx: int) -> void:
	SimSfx.play(self, "click")
	if _bound():
		_config.set_target(_index, target_option.get_item_id(idx))


func _on_camera_toggled(pressed: bool) -> void:
	SimSfx.play(self, "click")
	if _bound():
		_config.set_on_camera(_index, pressed)
