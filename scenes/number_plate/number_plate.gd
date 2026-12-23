extends BasePlate
class_name NumberPlate

@export var value: int = 1

var is_cleared: bool = false


func _ready() -> void:
	update_visual()


func update_visual() -> void:
	if not is_instance_valid(value_label):
		return

	if is_cleared:
		value_label.visible = false
	else:
		value_label.visible = true
		value_label.text = str(value)


func apply_step() -> void:
	if is_cleared:
		return

	value = max(value - 1, 0)
	update_visual()

	if value == 0:
		_clear_plate()


func _clear_plate() -> void:
	is_cleared = true

	var tween := create_tween()
	tween.tween_property(self, "scale", self.scale * 0.2, 0.2)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.2)

	update_visual()
