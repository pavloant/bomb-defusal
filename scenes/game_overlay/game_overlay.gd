extends CanvasLayer
class_name GameOverlay
## Results of a bomb.

signal next_requested
signal restart_requested
signal exit_requested

const STAR_DELAY: float = 0.25
const STAR_POP_TIME: float = 0.18
const SLIDE_DISTANCE: float = 24.0
const SLIDE_TIME: float = 0.2

const COLOR_DEFUSED := Color("f8d878")
const COLOR_LOST := Color("ec5a34")

@export var star_texture: Texture2D
@export var star_empty_texture: Texture2D

@onready var panel: Control = $Panel
@onready var title_label: Label = $Panel/TitleLabel
@onready var stars_row: Node2D = $Panel/Stars
@onready var info_label: Label = $Panel/InfoLabel
@onready var next_button: Button = $Panel/Buttons/NextButton
@onready var restart_button: Button = $Panel/Buttons/RestartButton
@onready var exit_button: Button = $Panel/Buttons/ExitButton

var _tween: Tween
var _panel_y: float = 0.0
var _silent_focus: bool = false


func _ready() -> void:
	_panel_y = panel.position.y
	title_label.label_settings = title_label.label_settings.duplicate()
	hide_all()

	# Wire buttons to signals
	_wire(next_button, next_requested)
	_wire(restart_button, restart_requested)
	_wire(exit_button, exit_requested)


func _wire(button: Button, target: Signal) -> void:
	button.pressed.connect(func() -> void:
		Sfx.play(&"ui_accept")
		target.emit()
	)
	button.mouse_entered.connect(button.grab_focus)
	button.focus_entered.connect(func() -> void:
		if not _silent_focus:
			Sfx.play(&"ui_move")
	)


# The arrows and the D-pad already move the focus, this adds WASD.
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("move_left"):
		_move_focus(-1)
	elif event.is_action_pressed("move_right"):
		_move_focus(1)


func _move_focus(step: int) -> void:
	var buttons := _get_visible_buttons()
	var index := buttons.find(get_viewport().gui_get_focus_owner())
	buttons[clampi(index + step, 0, buttons.size() - 1)].grab_focus()


func _get_visible_buttons() -> Array[Button]:
	var result: Array[Button] = []
	for button: Button in [next_button, restart_button, exit_button]:
		if button.visible:
			result.append(button)
	return result


func hide_all() -> void:
	if _tween:
		_tween.kill()
	visible = false


## Keys: `title`, `info` (up to three lines), `stars` (-1 hides the row), `next` (bool),
## `lost` (bool), `retry` (bool), `focus_menu` (bool), `sound` optional name played at the end.
func show_result(result: Dictionary) -> void:
	title_label.text = result["title"]
	title_label.label_settings.font_color = COLOR_LOST if result.get("lost", false) else COLOR_DEFUSED
	info_label.text = result["info"]
	next_button.visible = result.get("next", false)
	restart_button.visible = result.get("retry", true)

	var earned: int = result.get("stars", -1)
	stars_row.visible = earned >= 0
	info_label.position.y = 74.0 if earned >= 0 else 50.0
	for star: Sprite2D in stars_row.get_children():
		star.texture = star_empty_texture
		star.scale = Vector2.ONE

	visible = true
	panel.position.y = _panel_y - SLIDE_DISTANCE
	_silent_focus = true
	if result.get("focus_menu", false):
		exit_button.grab_focus()
	else:
		_get_visible_buttons()[0].grab_focus()
	_silent_focus = false

	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(panel, "position:y", _panel_y, SLIDE_TIME) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)

	for i in range(maxi(earned, 0)):
		_tween.tween_interval(STAR_DELAY)
		_tween.tween_callback(_light_star.bind(i))
		_tween.tween_property(stars_row.get_child(i), "scale", Vector2.ONE, STAR_POP_TIME) \
			.set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_IN)

	if result.has("sound"):
		_tween.tween_interval(STAR_DELAY)
		_tween.tween_callback(Sfx.play.bind(result["sound"]))


func _light_star(index: int) -> void:
	var star: Sprite2D = stars_row.get_child(index)
	star.texture = star_texture
	star.scale = Vector2(2, 2)
	Sfx.play(&"star", 1.0 + index * 0.12)
