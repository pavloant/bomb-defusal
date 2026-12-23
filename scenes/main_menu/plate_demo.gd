extends Node2D
## A tiny endless walkthrough for HOW TO PLAY: S 2 2 D, walked back and forth.

const TILE: int = 16
const GAP: int = 2
const STEP_TIME: float = 0.55
const PATH: Array[int] = [0, 1, 2, 1, 2, 3]
const VALUES: Array[int] = [1, 2, 2, 1]

const START_TEXTURE: Texture2D = preload("res://assets/start_plate.png")
const GOAL_TEXTURE: Texture2D = preload("res://assets/goal_plate.png")
const NUMBER_TEXTURE: Texture2D = preload("res://assets/number_plate.png")
const SELECTOR_TEXTURE: Texture2D = preload("res://assets/selector2.png")
const PLATE_LABEL: LabelSettings = preload("res://resources/plate_label.tres")

var _time: float = 0.0


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time = fmod(_time + delta, STEP_TIME * (PATH.size() + 3))
		queue_redraw()


func restart() -> void:
	_time = 0.0


func _draw() -> void:
	var step := mini(int(_time / STEP_TIME), PATH.size() - 1)
	var left := VALUES.duplicate()
	for i in step:                      # a plate counts down when it is left
		left[PATH[i]] -= 1

	for i in VALUES.size():
		var at := _tile(i)
		if left[i] <= 0:
			draw_rect(Rect2(at + Vector2(1, 1), Vector2(TILE - 2, TILE - 2)), Color(MenuKit.OUTLINE, 0.25))
			continue
		if i == 0 or i == VALUES.size() - 1:
			draw_texture(START_TEXTURE if i == 0 else GOAL_TEXTURE, at)
		else:
			draw_texture(NUMBER_TEXTURE, at)
			draw_string(PLATE_LABEL.font, at + Vector2(1, 12), str(left[i]), HORIZONTAL_ALIGNMENT_CENTER, TILE, 16, MenuKit.INK)

	var target := _tile(PATH[step])
	if step > 0:
		var progress := clampf((_time / STEP_TIME - step) * 5.0, 0.0, 1.0)
		target = _tile(PATH[step - 1]).lerp(target, progress).round()
	draw_texture(SELECTOR_TEXTURE, target + Vector2(TILE, TILE) / 2.0 - SELECTOR_TEXTURE.get_size() / 2.0)


func _tile(index: int) -> Vector2:
	return Vector2(index * (TILE + GAP), 0)
