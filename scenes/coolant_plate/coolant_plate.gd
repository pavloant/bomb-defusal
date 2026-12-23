extends NumberPlate
class_name CoolantPlate
## A 1-visit plate that gives fuse time back when it breaks.


func _ready() -> void:
	super()
	if value_label:
		value_label.visible = false
