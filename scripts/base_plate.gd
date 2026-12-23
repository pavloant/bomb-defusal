class_name BasePlate
extends Node2D

signal landed

const DROP_HEIGHT: float = 22.0
const DROP_TIME: float = 0.16

var grid_pos: Vector2i = Vector2i.ZERO

@onready var sprite: Sprite2D = $Sprite
@onready var value_label: Label = $Label


## The player leaves this plate.
func apply_step() -> void:
	pass


## Takes back one apply_step().
func undo_step() -> void:
	pass


## Falls into place after `delay` seconds, then emits `landed`.
func drop_in(delay: float) -> void:
	var rest_y := position.y
	position.y = rest_y - DROP_HEIGHT
	visible = false

	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(show)
	tween.tween_property(self, "position:y", rest_y, DROP_TIME) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_IN)
	tween.tween_callback(landed.emit)
