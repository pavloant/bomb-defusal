class_name Selector
extends Node2D

var grid_pos: Vector2i = Vector2i.ZERO
var _tween: Tween


func _grid_tile_center_local(pos: Vector2i) -> Vector2:
	var tile_origin_local: Vector2 = PlayPlate.GRID_OFFSET + Vector2(pos.x, pos.y) * PlayPlate.TILE_SIZE
	return tile_origin_local + Vector2(PlayPlate.TILE_SIZE / 2, PlayPlate.TILE_SIZE / 2)


func set_grid_pos(new_pos: Vector2i, play_plate: PlayPlate) -> void:
	grid_pos = new_pos

	var tile_center_local: Vector2 = _grid_tile_center_local(grid_pos)
	global_position = play_plate.to_global(tile_center_local)


func move_to_grid_pos(new_pos: Vector2i, play_plate: PlayPlate) -> void:
	grid_pos = new_pos

	var tile_center_local: Vector2 = _grid_tile_center_local(grid_pos)
	var target_global := play_plate.to_global(tile_center_local)

	if _tween:
		_tween.kill()

	_tween = create_tween()
	_tween.tween_property(self, "global_position", target_global, 0.08) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)


func apply_step() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.1, 1.1), 0.05)
	tween.tween_property(self, "scale", Vector2.ONE, 0.05)
