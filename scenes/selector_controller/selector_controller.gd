class_name SelectorController
extends Node

signal move_requested(target_grid_pos: Vector2i)

var grid_pos: Vector2i = Vector2i.ZERO
var input_enabled: bool = true


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return

	var dir := Vector2i.ZERO

	if event.is_action_pressed("move_left"):
		dir = Vector2i(-1, 0)
	elif event.is_action_pressed("move_right"):
		dir = Vector2i(1, 0)
	elif event.is_action_pressed("move_up"):
		dir = Vector2i(0, -1)
	elif event.is_action_pressed("move_down"):
		dir = Vector2i(0, 1)

	if dir == Vector2i.ZERO:
		return

	var target := grid_pos + dir
	move_requested.emit(target)
