extends Node2D

const TILE_SIZE: int = 16
const GRID_SIZE: int = 10
const GRID_OFFSET: Vector2 = Vector2(2, 2)


func _ready() -> void:
	queue_redraw()


func _draw() -> void:
	var line_color: Color = Color(0.0, 0.0, 0.0, 0.1)
	
	# vertical
	for x in range(GRID_SIZE + 1):
		var px := GRID_OFFSET.x + x * TILE_SIZE
		draw_line(
		Vector2(px, GRID_OFFSET.y),
		Vector2(px, GRID_OFFSET.y + GRID_SIZE * TILE_SIZE),
		line_color,
		1.0)
	
	# horizontal
	for y in range(GRID_SIZE + 1):
		var py := GRID_OFFSET.y + y * TILE_SIZE
		draw_line(
			Vector2(GRID_OFFSET.x, py),
			Vector2(GRID_OFFSET.x + GRID_SIZE * TILE_SIZE, py),
			line_color,
			1.0)
