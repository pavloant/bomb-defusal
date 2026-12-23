class_name Hud
extends CanvasLayer

signal rewind_pressed
signal restart_pressed
signal pause_pressed

const COLOR_CALM := Color("fafafa")
const COLOR_DIM := Color("acacac")
const COLOR_WARM := Color("f8d878")
const COLOR_HOT := Color("f09a3c")
const COLOR_BURNING := Color("ec5a34")
const BLINK_TIME: float = 0.2

@onready var number_label: Label = $NumberLabel
@onready var name_label: Label = $NameLabel
@onready var plates_label: Label = $PlatesLabel
@onready var time_label: Label = $TimeLabel
@onready var hint_label: Label = $HintLabel
@onready var rewind_button: Button = $RewindButton
@onready var restart_button: Button = $RestartButton
@onready var pause_button: Button = $PauseButton

var _hint: String = ""
var _alert: bool = false
var _alert_time: float = 0.0


func _ready() -> void:
	rewind_button.pressed.connect(rewind_pressed.emit)
	restart_button.pressed.connect(restart_pressed.emit)
	pause_button.pressed.connect(pause_pressed.emit)


func _process(delta: float) -> void:
	if not _alert:
		return
	_alert_time += delta
	var bright := fmod(_alert_time, BLINK_TIME * 2.0) < BLINK_TIME
	hint_label.self_modulate = COLOR_BURNING if bright else COLOR_WARM
	if not rewind_button.disabled:
		rewind_button.self_modulate = COLOR_HOT if bright else Color.WHITE


func set_bomb(number: String, bomb_name: String) -> void:
	number_label.text = number
	name_label.text = bomb_name


func set_plates(count: int) -> void:
	plates_label.text = str(count)


func set_time(seconds: float) -> void:
	time_label.text = "%.1f" % seconds
	if seconds <= 3.0:
		time_label.self_modulate = COLOR_BURNING
	elif seconds <= 6.0:
		time_label.self_modulate = COLOR_HOT
	else:
		time_label.self_modulate = COLOR_CALM


## Shown instead of the time while the fuse is not lit yet.
func set_countdown(seconds: float) -> void:
	time_label.text = "LIT IN %d" % ceili(seconds)
	time_label.self_modulate = COLOR_DIM


func set_rewinds(count: int) -> void:
	rewind_button.text = str(count)
	rewind_button.disabled = count <= 0


func set_can_restart(can_restart: bool) -> void:
	restart_button.visible = can_restart


func set_hint(text: String) -> void:
	_hint = text
	if not _alert:
		hint_label.text = text


## Blinks `text` in place of the hint and points at the rewind button. "" turns it off.
func set_alert(text: String) -> void:
	_alert = text != ""
	_alert_time = 0.0
	hint_label.text = text if _alert else _hint
	hint_label.self_modulate = Color.WHITE
	rewind_button.self_modulate = Color.WHITE
