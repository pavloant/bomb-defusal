@tool
class_name MenuRow
extends Control
## One settings line: a ten-step bar or an ON/OFF switch.

signal changed(value: float)

const STEPS: int = 10
const BAR_CELL := Vector2(7, 8)
const BAR_RIGHT_MARGIN: float = 8.0

@export var text: String = "MUSIC":
	set(value):
		text = value
		queue_redraw()
@export var is_switch: bool = false:
	set(value):
		is_switch = value
		queue_redraw()

## 0..1; switches use 0 and 1.
var value: float = 1.0

var _dragging: bool = false


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(200, 19)
	if Engine.is_editor_hint():
		return
	MenuKit.wire(self)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## Without the `changed` signal.
func show_value(new_value: float) -> void:
	value = new_value
	queue_redraw()


func _set_value(new_value: float) -> void:
	new_value = clampf(snappedf(new_value, 1.0 / STEPS), 0.0, 1.0)
	if is_equal_approx(new_value, value):
		return
	value = new_value
	queue_redraw()
	changed.emit(value)
	Sfx.play(&"ui_accept" if is_switch else &"ui_move", 0.8 + 0.4 * value)


func _gui_input(event: InputEvent) -> void:
	if is_switch:
		var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		if clicked or event.is_action_pressed(&"ui_accept") \
				or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
			accept_event()
			_set_value(1.0 - value)
		return

	if event.is_action_pressed(&"ui_left", true):
		accept_event()
		_set_value(value - 1.0 / STEPS)
	elif event.is_action_pressed(&"ui_right", true):
		accept_event()
		_set_value(value + 1.0 / STEPS)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed and event.position.x > _bar_left() - 6.0
		if _dragging:
			_set_value_at(event.position.x)
	elif event is InputEventMouseMotion and _dragging:
		_set_value_at(event.position.x)


func _set_value_at(x: float) -> void:
	_set_value(ceilf((x - _bar_left()) / BAR_CELL.x) / STEPS)


func _bar_left() -> float:
	return size.x - BAR_RIGHT_MARGIN - BAR_CELL.x * STEPS


func _draw() -> void:
	var hot := has_focus()
	draw_style_box(get_theme_stylebox(&"hover" if hot else &"normal", &"Button"), Rect2(Vector2.ZERO, size))

	var font := get_theme_font(&"font", &"Button")
	var ink := get_theme_color(&"font_focus_color" if hot else &"font_color", &"Button")
	draw_string(font, Vector2(8, 13), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
	if is_switch:
		draw_string(font, Vector2(_bar_left(), 13), "ON" if value > 0.5 else "OFF",
			HORIZONTAL_ALIGNMENT_RIGHT, BAR_CELL.x * STEPS, 16, ink if value > 0.5 else Color(ink, 0.55))
		return
	for i in STEPS:
		var cell := Rect2(Vector2(_bar_left() + i * BAR_CELL.x + 1, 5), BAR_CELL - Vector2(1, 0))
		var lit := i < roundi(value * STEPS)
		draw_rect(cell, (MenuKit.EMBER if hot else MenuKit.PLATE) if lit else MenuKit.OUTLINE)
