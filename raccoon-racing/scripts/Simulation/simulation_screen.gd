class_name SimulationScreen
extends Control
## Simulation setup screen (local only).
##
## Architecture (each piece has one job):
##   SimConfig / SimSlotConfig  data + rules (no nodes)         -> what the user chose
##   SimCup / SimCupStep        what is raced (quick race or custom cup)
##   SimSlotCard                one participant column          -> shows/edits one slot
##   SimulationScreen (this)    glue: cards, course, start      -> owns nothing but the UI
##   SimSession                 keeps the SimConfig between screens
##   SimBackend / SimCupStore   YOUR hooks into the game / cup saving
##   SimTheme / SimSfx / SimCatalog / SimDevices   look, sounds, data, inputs

const COLOR_ERROR := Color(1, 0.35, 0.35)

@export var card_scene: PackedScene
@export var slide_background: bool = true

@onready var background: TextureRect = %Background
@onready var cards_container: HBoxContainer = %CardsContainer
@onready var add_button: Button = %AddButton
@onready var cup_option: OptionButton = %CupOption
@onready var edit_cups_button: Button = %EditCupsButton
@onready var props_check: CheckBox = %PropsCheck
@onready var quick_row: HBoxContainer = %QuickRaceRow
@onready var map_option: OptionButton = %MapOption
@onready var mode_option: OptionButton = %ModeOption
@onready var laps_stepper: SimStepper = %LapsStepper
@onready var cup_info_label: Label = %CupInfoLabel
@onready var status_label: Label = %StatusLabel
@onready var back_button: Button = %BackButton
@onready var start_button: Button = %StartButton

var config: SimConfig

var _cards: Array[SimSlotCard] = []
var _rl_models: Array[Dictionary] = []
var _saved_cups: Array[SimCup] = []


func _ready() -> void:
	theme = SimTheme.build()
	config = SimSession.get_config()
	_load_backend_data()
	_setup_controls()
	_connect_signals()
	_on_config_changed()
	_clear_old_variables()
	SimTheme.start_background_slide(self, background, slide_background)
	_restore_focus.call_deferred()

# clear split screen variables from previous game
func _clear_old_variables()->void:
	Game.IsSplitScreen=false
	Game.LocalPlayers=1
	GameData.OnlinePlayersCount=1
	Game.split_screen_mask=[0]
	GameData.ClearPlayers()

# ---------------------------------------------------------------- setup

func _load_backend_data() -> void:
	for m in SimBackend.get_maps():
		map_option.add_item(String(m["name"]), int(m["id"]))
	for v in SimTypes.VEHICLE_ORDER:
		mode_option.add_item(SimTypes.vehicle_label(v), v)

	# The saved cup may have been edited or deleted in the editor meanwhile.
	_saved_cups = SimCupStore.list_cups()
	if config.cup.is_saved():
		config.select_saved_cup(SimCupStore.get_cup(config.cup.id))
	_populate_cup_option()


func _setup_controls() -> void:
	laps_stepper.min_value = SimTypes.MIN_LAPS
	laps_stepper.max_value = SimTypes.MAX_LAPS
	props_check.set_pressed_no_signal(config.ai_can_use_props)


func _connect_signals() -> void:
	config.changed.connect(_on_config_changed)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)

	add_button.pressed.connect(_on_add_pressed)
	cup_option.item_selected.connect(_on_cup_selected)
	edit_cups_button.pressed.connect(_on_edit_cups_pressed)
	map_option.item_selected.connect(_on_map_selected)
	mode_option.item_selected.connect(_on_mode_selected)
	laps_stepper.value_changed.connect(_on_laps_changed)
	props_check.toggled.connect(_on_props_toggled)
	back_button.pressed.connect(_on_back_pressed)
	start_button.pressed.connect(_on_start_pressed)

	for ctrl: Control in [add_button, cup_option, edit_cups_button, map_option, mode_option,
			props_check, back_button, start_button]:
		ctrl.mouse_entered.connect(func() -> void: SimSfx.play(self, "hover"))
		ctrl.focus_entered.connect(func() -> void: SimSfx.play(self, "hover"))


func _populate_cup_option() -> void:
	cup_option.clear()
	cup_option.add_item(SimCup.QUICK_RACE_NAME, 0)
	for i in _saved_cups.size():
		cup_option.add_item(_saved_cups[i].cup_name, i + 1)


func _restore_focus() -> void:
	var input_mode := get_node_or_null("/root/InputModeManager")
	if input_mode != null:
		input_mode.call("ReApplyFocus")


# ---------------------------------------------------------------- reacting to config

func _on_config_changed() -> void:
	SimDevices.assign_missing(config)
	_sync_cards()
	_refresh_course()
	_refresh_status()


func _sync_cards() -> void:
	var removed_any := false
	while _cards.size() < config.slots.size():
		var new_card := card_scene.instantiate() as SimSlotCard
		cards_container.add_child(new_card)
		new_card.setup(config, _rl_models)
		_cards.append(new_card)
	while _cards.size() > config.slots.size():
		var old_card: SimSlotCard = _cards.pop_back()
		cards_container.remove_child(old_card)
		old_card.queue_free()
		removed_any = true
	for i in _cards.size():
		_cards[i].refresh(i)
	cards_container.move_child(add_button, -1)
	add_button.visible = config.slots.size() < SimTypes.MAX_SLOTS
	if removed_any:
		_restore_focus.call_deferred()


func _refresh_course() -> void:
	# cup dropdown: index 0 = quick race, then saved cups
	var cup_index := 0
	if config.cup.is_saved():
		for i in _saved_cups.size():
			if _saved_cups[i].id == config.cup.id:
				cup_index = i + 1
	cup_option.select(cup_option.get_item_index(cup_index))

	var quick := config.is_quick_race()
	quick_row.visible = quick
	cup_info_label.visible = not quick
	var step := config.quick_step()
	_select_id(map_option, step.map_id)
	_select_id(mode_option, step.vehicle)
	laps_stepper.set_value_no_signal(step.laps)
	if not quick:
		cup_info_label.text = config.cup.summary()


func _refresh_status() -> void:
	var errors := config.validate()
	start_button.disabled = not errors.is_empty()
	if errors.is_empty():
		var names: Array[String] = []
		for i in config.camera_slots():
			names.append("P%d" % (i + 1))
		var mode := "Split screen" if names.size() > 1 else "Single view"
		status_label.text = "%s: %s" % [mode, ", ".join(names)]
		status_label.add_theme_color_override("font_color", Color.WHITE)
		return
	var message := "\n".join(errors.slice(0, 2))
	if errors.size() > 2:
		message += "\n(+%d more)" % (errors.size() - 2)
	status_label.text = message
	status_label.add_theme_color_override("font_color", COLOR_ERROR)


func _select_id(option: OptionButton, id: int) -> void:
	var idx := option.get_item_index(id)
	if idx >= 0:
		option.select(idx)


func _on_joy_connection_changed(_device_id: int, _connected: bool) -> void:
	config.changed.emit()


# ---------------------------------------------------------------- user actions

func _on_add_pressed() -> void:
	if config.add_slot() == null:
		SimSfx.play(self, "warning")
	else:
		SimSfx.play(self, "click")


func _on_cup_selected(idx: int) -> void:
	SimSfx.play(self, "click")
	var id := cup_option.get_item_id(idx)
	if id == 0:
		config.select_quick_race()
	else:
		config.select_saved_cup(_saved_cups[id - 1])


func _on_edit_cups_pressed() -> void:
	SimSfx.play(self, "click")
	SimBackend.open_cup_editor()  # SimSession keeps the current setup alive


func _on_map_selected(idx: int) -> void:
	SimSfx.play(self, "click")
	config.set_quick_map(map_option.get_item_id(idx))


func _on_mode_selected(idx: int) -> void:
	SimSfx.play(self, "click")
	config.set_quick_vehicle(mode_option.get_item_id(idx))


func _on_laps_changed(value: int) -> void:
	config.set_quick_laps(value)


func _on_props_toggled(pressed: bool) -> void:
	SimSfx.play(self, "click")
	config.set_ai_can_use_props(pressed)


## B / Escape (ui_cancel) goes back, for controller users.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _on_back_pressed() -> void:
	SimSfx.play(self, "click")
	SimBackend.go_back()


func _on_start_pressed() -> void:
	if not config.validate().is_empty():
		SimSfx.play(self, "warning")
		return
	SimSfx.play(self, "click")
	SimBackend.launch(config)
