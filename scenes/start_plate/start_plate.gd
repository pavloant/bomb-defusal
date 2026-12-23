extends BasePlate
class_name StartPlate

@export var value: int = 1

var is_cleared: bool = false


func _ready() -> void:
	if is_instance_valid(value_label):
		value_label.visible = false


func apply_step() -> void:
	# Logically it's always a 1-use plate
	value = 0
	is_cleared = true
	visible = false


func undo_step() -> void:
	value = 1
	is_cleared = false
	visible = true
