extends BasePlate
class_name PortalPlate
## Never breaks. Stepping on it puts the player on `other_pos`.

var other_pos: Vector2i = Vector2i.ZERO


func _ready() -> void:
	if value_label:
		value_label.visible = false
