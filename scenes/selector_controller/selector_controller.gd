class_name SelectorController
extends Node
## Turns keys, D-pad and mouse / touch into move requests.

signal move_requested(target_grid_pos: Vector2i)

# A fast drag is sampled this often, so it cannot jump over a plate.
const DRAG_SAMPLE_DISTANCE: float = 4.0

const MOVE_ACTIONS: Dictionary[StringName, Vector2i] = {
	&"move_left": Vector2i.LEFT,
	&"move_right": Vector2i.RIGHT,
	&"move_up": Vector2i.UP,
	&"move_down": Vector2i.DOWN,
}

var grid_pos: Vector2i = Vector2i.ZERO
var input_enabled: bool = true
var play_plate: PlayPlate

var _dragging: bool = false
var _drag_point: Vector2 = Vector2.ZERO
var _drag_tile: Vector2i = PlayPlate.NO_POS


func _unhandled_input(event: InputEvent) -> void:
	# Touch arrives here too, emulated as the left mouse button.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			_press(_to_board(event))
		return

	if event is InputEventMouseMotion:
		if _dragging:
			_drag(_to_board(event))
		return

	if not input_enabled:
		return

	for action in MOVE_ACTIONS:
		if event.is_action_pressed(action):
			move_requested.emit(grid_pos + MOVE_ACTIONS[action])
			return


func _to_board(event: InputEventMouse) -> Vector2:
	return (play_plate.make_input_local(event) as InputEventMouse).position


func _press(point: Vector2) -> void:
	_drag_point = point
	_drag_tile = play_plate.local_to_grid(point)
	if input_enabled and _is_neighbor(_drag_tile):
		move_requested.emit(_drag_tile)


func _drag(point: Vector2) -> void:
	var samples := ceili(_drag_point.distance_to(point) / DRAG_SAMPLE_DISTANCE)
	var from := _drag_point
	_drag_point = point

	for i in range(1, samples + 1):
		var tile := play_plate.local_to_grid(from.lerp(point, float(i) / samples))
		if tile == _drag_tile:
			continue
		_drag_tile = tile
		# sliding over gaps is not a mistake, so only legal moves are reported
		if input_enabled and _is_neighbor(tile) and play_plate.is_tile_walkable(tile):
			move_requested.emit(tile)


func _is_neighbor(tile: Vector2i) -> bool:
	var offset := tile - grid_pos
	return absi(offset.x) + absi(offset.y) == 1
