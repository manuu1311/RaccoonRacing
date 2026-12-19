class_name SimTheme
extends RefCounted
## Builds the look of the whole simulation UI in ONE place.
## Restyle the screen by editing this file only.

const FONT_PATH := "res://Assets/Fonts/2_Arial Black.ttf"

const COLOR_YELLOW := Color(1, 1, 0)
const COLOR_BLUE := Color(0, 0.554, 0.806)
const COLOR_OUTLINE := Color(0, 0, 0, 1)


static func accent_for(controller: int) -> Color:
	match controller:
		SimTypes.Controller.HUMAN:
			return Color(0.2, 0.7, 1.0)
		SimTypes.Controller.AI:
			return Color(1.0, 0.85, 0.0)
		SimTypes.Controller.RL_RACER:
			return Color(0.3, 1.0, 0.4)
		SimTypes.Controller.RL_DISRUPTOR:
			return Color(1.0, 0.3, 0.3)
	return Color.WHITE


static func card_panel(accent: Color) -> StyleBoxFlat:
	var sb := _flat(Color(0, 0, 0, 0.55), 10)
	sb.border_color = accent
	sb.set_border_width_all(2)
	return sb


## Same motion as the cup screen's "sliding" animation, shared by all sim screens.
static func start_background_slide(owner: Node, background: Control, enabled: bool = true) -> void:
	if not enabled:
		return
	var tween := owner.create_tween().set_loops()
	tween.tween_property(background, "position", Vector2(0, -20), 0.96667).from(Vector2(-20, 0))


static func build() -> Theme:
	var t := Theme.new()
	var font := load(FONT_PATH) as Font
	if font != null:
		t.default_font = font
	t.default_font_size = 12
	_style_buttons(t)
	_style_check_box(t)
	_style_labels(t)
	_style_line_edit(t)
	return t


static func _style_buttons(t: Theme) -> void:
	for type_name in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type_name, _flat(COLOR_BLUE, 8))
		t.set_stylebox("hover", type_name, _flat(COLOR_BLUE.lightened(0.25), 8))
		t.set_stylebox("pressed", type_name, _flat(COLOR_BLUE.darkened(0.25), 8))
		t.set_stylebox("disabled", type_name, _flat(Color(0.3, 0.3, 0.3, 0.8), 8))
		t.set_stylebox("focus", type_name, _focus_box(8))
		t.set_color("font_color", type_name, Color.WHITE)
		t.set_color("font_hover_color", type_name, COLOR_YELLOW)
		t.set_color("font_pressed_color", type_name, COLOR_YELLOW)
		t.set_color("font_focus_color", type_name, Color.WHITE)
		t.set_color("font_disabled_color", type_name, Color(0.7, 0.7, 0.7))
		t.set_color("font_outline_color", type_name, COLOR_OUTLINE)
		t.set_constant("outline_size", type_name, 3)


static func _style_check_box(t: Theme) -> void:
	t.set_color("font_color", "CheckBox", Color.WHITE)
	t.set_color("font_hover_color", "CheckBox", COLOR_YELLOW)
	t.set_color("font_pressed_color", "CheckBox", COLOR_YELLOW)
	t.set_color("font_hover_pressed_color", "CheckBox", COLOR_YELLOW)
	t.set_color("font_disabled_color", "CheckBox", Color(0.7, 0.7, 0.7))
	t.set_color("font_outline_color", "CheckBox", COLOR_OUTLINE)
	t.set_constant("outline_size", "CheckBox", 3)
	t.set_stylebox("focus", "CheckBox", _focus_box(4))


static func _style_labels(t: Theme) -> void:
	t.set_color("font_color", "Label", Color.WHITE)
	t.set_color("font_outline_color", "Label", COLOR_OUTLINE)
	t.set_constant("outline_size", "Label", 4)


static func _style_line_edit(t: Theme) -> void:
	var normal := _flat(Color(0, 0, 0, 0.5), 6)
	normal.content_margin_left = 4
	normal.content_margin_right = 4
	t.set_stylebox("normal", "LineEdit", normal)
	t.set_stylebox("read_only", "LineEdit", normal)
	t.set_stylebox("focus", "LineEdit", _focus_box(6))
	t.set_color("font_color", "LineEdit", COLOR_YELLOW)
	t.set_color("font_outline_color", "LineEdit", Color(1, 0, 0))
	t.set_constant("outline_size", "LineEdit", 4)


static func _flat(color: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


static func _focus_box(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = COLOR_YELLOW
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	return sb
