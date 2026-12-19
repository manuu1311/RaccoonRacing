class_name SimCupStepRow
extends HBoxContainer
## One race line in the cup editor. Edits its SimCupStep directly and tells the
## editor what happened through two signals.

signal edited             ## a value of the race changed
signal structure_changed  ## race removed / moved (rows must be re-synced)

@onready var index_label: Label = %IndexLabel
@onready var map_option: OptionButton = %MapOption
@onready var mode_option: OptionButton = %ModeOption
@onready var laps_stepper: SimStepper = %LapsStepper
@onready var up_button: Button = %UpButton
@onready var down_button: Button = %DownButton
@onready var remove_button: Button = %RemoveButton

var _cup: SimCup
var _index: int = -1


func _ready() -> void:
	for m in SimBackend.get_maps():
		map_option.add_item(String(m["name"]), int(m["id"]))
	for v in SimTypes.VEHICLE_ORDER:
		mode_option.add_item(SimTypes.vehicle_label(v), v)

	map_option.item_selected.connect(_on_map_selected)
	mode_option.item_selected.connect(_on_mode_selected)
	laps_stepper.value_changed.connect(_on_laps_changed)
	up_button.pressed.connect(_on_move_pressed.bind(-1))
	down_button.pressed.connect(_on_move_pressed.bind(1))
	remove_button.pressed.connect(_on_remove_pressed)

	for ctrl: Control in [map_option, mode_option, up_button, down_button, remove_button]:
		ctrl.mouse_entered.connect(func() -> void: SimSfx.play(self, "hover"))
		ctrl.focus_entered.connect(func() -> void: SimSfx.play(self, "hover"))


## Shows race `index` of `cup`. Safe to call repeatedly.
func bind(cup: SimCup, index: int) -> void:
	_cup = cup
	_index = index
	var step := cup.steps[index]
	index_label.text = str(index + 1)
	_select_id(map_option, step.map_id)
	_select_id(mode_option, step.vehicle)
	laps_stepper.set_value_no_signal(step.laps)
	up_button.disabled = index == 0
	down_button.disabled = index >= cup.steps.size() - 1
	remove_button.disabled = cup.steps.size() <= 1


func _select_id(option: OptionButton, id: int) -> void:
	var idx := option.get_item_index(id)
	if idx >= 0:
		option.select(idx)


func _bound() -> bool:
	return _cup != null and _index >= 0 and _index < _cup.steps.size()


func _on_map_selected(idx: int) -> void:
	SimSfx.play(self, "click")
	if _bound():
		_cup.steps[_index].map_id = map_option.get_item_id(idx)
		edited.emit()


func _on_mode_selected(idx: int) -> void:
	SimSfx.play(self, "click")
	if _bound():
		_cup.steps[_index].vehicle = mode_option.get_item_id(idx)
		edited.emit()


func _on_laps_changed(value: int) -> void:
	if _bound():
		_cup.steps[_index].laps = value
		edited.emit()


func _on_move_pressed(delta: int) -> void:
	SimSfx.play(self, "click")
	if _bound() and _cup.move_step(_index, delta):
		structure_changed.emit()


func _on_remove_pressed() -> void:
	SimSfx.play(self, "click")
	if _bound() and _cup.remove_step(_index):
		structure_changed.emit()
