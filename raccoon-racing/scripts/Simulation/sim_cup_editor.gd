class_name SimCupEditor
extends Control
## Cup editor screen: create / edit / delete custom cups (name + ordered races).
## All persistence goes through SimCupStore; all map/vehicle data through SimBackend.

@export var row_scene: PackedScene
@export var slide_background: bool = true

@onready var background: TextureRect = %Background
@onready var cup_option: OptionButton = %CupOption
@onready var new_button: Button = %NewButton
@onready var delete_button: Button = %DeleteButton
@onready var name_edit: LineEdit = %NameEdit
@onready var rows_container: VBoxContainer = %RowsContainer
@onready var add_step_button: Button = %AddStepButton
@onready var status_label: Label = %StatusLabel
@onready var back_button: Button = %BackButton
@onready var save_button: Button = %SaveButton

const COLOR_ERROR := Color(1, 0.35, 0.35)
const COLOR_WARN := Color(1, 1, 0)

var _cup: SimCup
var _saved: Array[SimCup] = []
var _rows: Array[SimCupStepRow] = []
var _dirty: bool = false


func _ready() -> void:
	theme = SimTheme.build()
	name_edit.max_length = SimCup.MAX_NAME_LENGTH
	_connect_signals()
	_saved = SimCupStore.list_cups()

	# Start on the cup currently selected in the simulation screen, if it is a saved one.
	var start: SimCup = null
	if SimSession.config != null and SimSession.config.cup.is_saved():
		start = SimCupStore.get_cup(SimSession.config.cup.id)
	_open_cup(start if start != null else _make_new_cup())

	SimTheme.start_background_slide(self, background, slide_background)
	_restore_focus.call_deferred()


func _connect_signals() -> void:
	cup_option.item_selected.connect(_on_cup_selected)
	new_button.pressed.connect(_on_new_pressed)
	delete_button.pressed.connect(_on_delete_pressed)
	name_edit.text_changed.connect(_on_name_changed)
	add_step_button.pressed.connect(_on_add_step_pressed)
	back_button.pressed.connect(_on_back_pressed)
	save_button.pressed.connect(_on_save_pressed)
	for ctrl: Control in [cup_option, new_button, delete_button, add_step_button, back_button, save_button]:
		ctrl.mouse_entered.connect(func() -> void: SimSfx.play(self, "hover"))
		ctrl.focus_entered.connect(func() -> void: SimSfx.play(self, "hover"))


func _restore_focus() -> void:
	var input_mode := get_node_or_null("/root/InputModeManager")
	if input_mode != null:
		input_mode.call("ReApplyFocus")


# ---------------------------------------------------------------- state

func _make_new_cup() -> SimCup:
	var cup := SimCup.new()
	cup.add_step()
	return cup


func _open_cup(cup: SimCup) -> void:
	_cup = cup
	_dirty = false
	name_edit.text = cup.cup_name
	_rebuild_cup_option()
	_sync_rows()
	_refresh_status()


func _rebuild_cup_option() -> void:
	cup_option.clear()
	if not _cup.is_saved():
		cup_option.add_item("* New cup", 0)
	for i in _saved.size():
		cup_option.add_item(_saved[i].cup_name, i + 1)
		if _saved[i].id == _cup.id:
			cup_option.select(cup_option.item_count - 1)
	if not _cup.is_saved():
		cup_option.select(0)
	delete_button.disabled = not _cup.is_saved()


func _sync_rows() -> void:
	while _rows.size() < _cup.steps.size():
		var row := row_scene.instantiate() as SimCupStepRow
		rows_container.add_child(row)
		row.edited.connect(_on_row_edited)
		row.structure_changed.connect(_on_structure_changed)
		_rows.append(row)
	while _rows.size() > _cup.steps.size():
		var old_row: SimCupStepRow = _rows.pop_back()
		rows_container.remove_child(old_row)
		old_row.queue_free()
	for i in _rows.size():
		_rows[i].bind(_cup, i)
	add_step_button.disabled = _cup.steps.size() >= SimTypes.MAX_CUP_STEPS


func _refresh_status(message: String = "") -> void:
	var errors := _cup.validate()
	var text := ""
	var color := Color.WHITE
	if not errors.is_empty():
		text = errors[0]
		color = COLOR_ERROR
	elif message != "":
		text = message
	elif _dirty:
		text = "Unsaved changes"
		color = COLOR_WARN
	status_label.text = text
	status_label.add_theme_color_override("font_color", color)


func _mark_dirty() -> void:
	_dirty = true
	_refresh_status()


# ---------------------------------------------------------------- user actions

func _on_cup_selected(idx: int) -> void:
	SimSfx.play(self, "click")
	var id := cup_option.get_item_id(idx)
	if id == 0:
		return  # the unsaved "new cup" entry is already the open one
	var fresh := SimCupStore.get_cup(_saved[id - 1].id)
	if fresh == null:
		_saved = SimCupStore.list_cups()
		_open_cup(_make_new_cup())
	else:
		_open_cup(fresh)


func _on_new_pressed() -> void:
	SimSfx.play(self, "click")
	_open_cup(_make_new_cup())


func _on_delete_pressed() -> void:
	if not _cup.is_saved():
		SimSfx.play(self, "warning")
		return
	SimSfx.play(self, "click")
	SimCupStore.delete_cup(_cup.id)
	_saved = SimCupStore.list_cups()
	_open_cup(_make_new_cup())
	_refresh_status("Cup deleted")


func _on_name_changed(new_text: String) -> void:
	_cup.cup_name = new_text
	_mark_dirty()


func _on_add_step_pressed() -> void:
	if _cup.add_step() == null:
		SimSfx.play(self, "warning")
		return
	SimSfx.play(self, "click")
	_sync_rows()
	_mark_dirty()


func _on_row_edited() -> void:
	_mark_dirty()


func _on_structure_changed() -> void:
	_sync_rows()
	_mark_dirty()
	_restore_focus.call_deferred()


func _on_save_pressed() -> void:
	_cup.cup_name = name_edit.text.strip_edges()
	var errors := _cup.validate_for_save()
	if not errors.is_empty():
		SimSfx.play(self, "warning")
		status_label.text = errors[0]
		status_label.add_theme_color_override("font_color", COLOR_ERROR)
		return
	var err := SimCupStore.save_cup(_cup)
	if err != OK:
		SimSfx.play(self, "warning")
		status_label.text = "Could not save the cup (error %d)." % err
		status_label.add_theme_color_override("font_color", COLOR_ERROR)
		return
	SimSfx.play(self, "click")
	_saved = SimCupStore.list_cups()
	_dirty = false
	_rebuild_cup_option()
	_refresh_status("Saved")
	# Convenience: the cup you just saved becomes the one selected in the simulation.
	if SimSession.config != null:
		SimSession.config.select_saved_cup(_cup)


## B / Escape (ui_cancel) goes back, for controller users.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _on_back_pressed() -> void:
	SimSfx.play(self, "click")
	SimBackend.open_simulation()
