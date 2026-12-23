extends BasePlate
class_name StartPlate

@export var value: int = 1

var is_cleared: bool = false


func _ready() -> void:
	if is_instance_valid(value_label):
		value_label.visible = false


func apply_step() -> void:
	if is_cleared:
		return

	# Logically it's always a 1-use plate:
	value = max(value - 1, 0)

	if value == 0:
		_clear_plate()


func _clear_plate() -> void:
	is_cleared = true

	var tween := create_tween()
	tween.tween_property(self, "scale", self.scale * 0.2, 0.2)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.2)
