class_name FuseFlame
extends Node2D
## The burning end of the fuse, drawn column by column in three hard colours.

const OUTER := Color(0.86, 0.32, 0.11)
const MIDDLE := Color(1, 0.7, 0.24)
const INNER := Color(1, 0.97, 0.82)
const RATE := 16.0

## 0 = out, 1 = racing.
var power := 0.0

var _time := 0.0
var _frame := -1
var _drawn_power := 0.0


func _process(delta: float) -> void:
	_time += delta
	var frame := int(_time * RATE)
	if frame != _frame or (power == 0.0) != (_drawn_power == 0.0):
		_frame = frame
		if power > 0.0 or _drawn_power > 0.0:
			_drawn_power = power
			queue_redraw()


func _draw() -> void:
	if power <= 0.0:
		return
	# The glowing end of the cord.
	draw_rect(Rect2(-2, 0, 4, 1), INNER)
	draw_rect(Rect2(-2, 1, 4, 1), MIDDLE)
	draw_rect(Rect2(-2, 2, 4, 2 if power > 0.6 else 1), OUTER)

	var height := lerpf(6.0, 17.0, power) + randf_range(-1.5, 1.5)
	var half := roundf(lerpf(2.0, 5.0, power))
	var lean := randf_range(-1.0, 1.0)
	_tongue(half, height, lean, OUTER)
	_tongue(half - 1.0, height * 0.68, lean * 0.6, MIDDLE)
	_tongue(maxf(1.0, half - 2.0), height * 0.4, 0.0, INNER)


func _tongue(half: float, height: float, lean: float, color: Color) -> void:
	for x in range(int(-half), int(half)):
		var from_center := absf(x + 0.5 - lean) / half
		var column := roundf(height * (1.0 - from_center * from_center) + randf_range(-1.0, 1.0))
		if column > 0.0:
			draw_rect(Rect2(x, -column, 1, column), color)
