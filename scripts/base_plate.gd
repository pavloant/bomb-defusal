class_name BasePlate
extends Node

var grid_pos: Vector2i = Vector2i.ZERO

@onready var sprite: Sprite2D = $Sprite
@onready var value_label: Label = $Label


func _ignore_set(_v) -> void:
	pass


func apply_step() -> void:
	pass
