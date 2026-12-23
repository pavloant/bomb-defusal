extends CanvasLayer
class_name GameOverlay

signal restart_requested
signal exit_requested

@onready var label_stuck: Label = $CenterContainer/VBoxContainer/LabelStuck
@onready var label_bomb: Label = $CenterContainer/VBoxContainer/LabelBomb
@onready var label_defused: Label = $CenterContainer/VBoxContainer/LabelDefused

@onready var restart_button: Button = $CenterContainer/VBoxContainer/Buttons/RestartButton
@onready var exit_button: Button = $CenterContainer/VBoxContainer/Buttons/ExitButton


func _ready() -> void:
	# Start hidden
	hide_all()

	# Wire buttons to signals
	restart_button.pressed.connect(func() -> void:
		restart_requested.emit()
	)
	exit_button.pressed.connect(func() -> void:
		exit_requested.emit()
	)


func hide_all() -> void:
	visible = false
	label_stuck.visible = false
	label_bomb.visible = false
	label_defused.visible = false
	_set_buttons_visible(false)


func show_stuck() -> void:
	visible = true
	label_stuck.visible = true
	label_bomb.visible = false
	label_defused.visible = false
	_set_buttons_visible(true)


func show_bomb_exploded() -> void:
	visible = true
	label_stuck.visible = false
	label_bomb.visible = true
	label_defused.visible = false
	_set_buttons_visible(true)


func show_bomb_defused() -> void:
	visible = true
	label_stuck.visible = false
	label_bomb.visible = false
	label_defused.visible = true
	_set_buttons_visible(true)


func set_buttons_enabled(enabled: bool) -> void:
	restart_button.disabled = not enabled
	exit_button.disabled = not enabled


func _set_buttons_visible(v: bool) -> void:
	restart_button.visible = v
	exit_button.visible = v
