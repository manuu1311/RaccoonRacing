class_name SimStepper
extends HBoxContainer
## Number picker made of  [-] value [+]  : works with mouse, touch AND controller
## (a SpinBox is a text field, which is awkward to drive with a gamepad).

signal value_changed(new_value: int)

@export var min_value: int = 1
@export var max_value: int = 20
@export var value: int = 3:
	set(v):
		value = clampi(v, min_value, max_value)
		_refresh()

var _minus: Button
var _plus: Button
var _label: Label


func _ready() -> void:
	add_theme_constant_override("separation", 2)
	_minus = _make_button("-", -1)
	_label = Label.new()
	_label.custom_minimum_size = Vector2(26, 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_plus = _make_button("+", 1)
	value = clampi(value, min_value, max_value)


## Changes the shown value without emitting value_changed.
func set_value_no_signal(new_value: int) -> void:
	value = new_value


func _make_button(text: String, delta: int) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(28, 24)
	button.pressed.connect(_step.bind(delta))
	button.mouse_entered.connect(func() -> void: SimSfx.play(self, "hover"))
	button.focus_entered.connect(func() -> void: SimSfx.play(self, "hover"))
	add_child(button)
	return button


func _step(delta: int) -> void:
	var new_value := clampi(value + delta, min_value, max_value)
	if new_value == value:
		SimSfx.play(self, "warning")
		return
	SimSfx.play(self, "click")
	value = new_value
	value_changed.emit(value)


## Buttons stay enabled (a disabled button would drop controller focus);
## they are only dimmed at the limits.
func _refresh() -> void:
	if _label == null:
		return
	_label.text = str(value)
	_minus.self_modulate = Color(1, 1, 1, 0.5) if value <= min_value else Color.WHITE
	_plus.self_modulate = Color(1, 1, 1, 0.5) if value >= max_value else Color.WHITE
