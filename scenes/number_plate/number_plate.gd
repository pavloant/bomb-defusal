extends BasePlate
class_name NumberPlate

# Hotter with every visit still to make: white, straw, orange, red-orange.
const HEAT_COLORS: Array[Color] = [
	Color("fafafa"),
	Color("f8d878"),
	Color("f09a3c"),
	Color("ec5a34"),
]

@export var value: int = 1

var is_cleared: bool = false


func _ready() -> void:
	update_visual()


func update_visual() -> void:
	visible = not is_cleared

	if not is_instance_valid(value_label):
		return

	value_label.text = str(value)
	value_label.self_modulate = HEAT_COLORS[clampi(value, 1, HEAT_COLORS.size()) - 1]


func apply_step() -> void:
	if is_cleared:
		return

	value = max(value - 1, 0)
	is_cleared = value == 0
	update_visual()


func undo_step() -> void:
	value += 1
	is_cleared = false
	update_visual()
