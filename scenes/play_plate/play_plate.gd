class_name PlayPlate
extends Node2D

const TILE_SIZE: int = 16
const GRID_SIZE: int = 10
const GRID_OFFSET: Vector2 = Vector2(2, 2)

@export var goal_plate_scene: PackedScene
@export var number_plate_scene: PackedScene
@export var start_plate_scene: PackedScene

@export_category("Puzzle data")
@export var walk_steps_min: int = 45
@export var walk_steps_max: int = 60

var grid: Array = []                 
var visit_counts: Array = []         

var goal_pos: Vector2i = Vector2i.ZERO
var start_pos: Vector2i = Vector2i.ZERO

@onready var tiles: Node2D = $Tiles


func _ready() -> void:
	randomize()
	create_empty_grid()
	create_empty_visit_grid()


func create_empty_grid() -> void:
	grid.clear()
	for y in range(GRID_SIZE):
		var row: Array = []
		for x in range(GRID_SIZE):
			row.append(null)
		grid.append(row)


func create_empty_visit_grid() -> void:
	visit_counts.clear()
	for y in range(GRID_SIZE):
		var row: Array[int] = []
		for x in range(GRID_SIZE):
			row.append(0)
		visit_counts.append(row)


func generate_puzzle() -> void:
	_clear_tiles()
	create_empty_grid()
	create_empty_visit_grid()

	# place goal plate (logic only)
	goal_pos = Vector2i(randi_range(0, GRID_SIZE - 1), randi_range(0, GRID_SIZE - 1))

	# build solution path as a random walk starting from goal_pos
	_build_solution_path()
	visit_counts[start_pos.y][start_pos.x] = 0

	# spawn the GoalPlate at goal_pos
	if goal_plate_scene == null:
		push_warning("Goal plate scene not assigned on PlayPlate.")
		return

	var goal_plate: BasePlate = goal_plate_scene.instantiate()
	goal_plate.grid_pos = goal_pos

	var local_pos: Vector2 = GRID_OFFSET + Vector2(goal_pos.x, goal_pos.y) * TILE_SIZE
	goal_plate.position = local_pos
	tiles.add_child(goal_plate)
	grid[goal_pos.y][goal_pos.x] = goal_plate

	if start_plate_scene == null:
		push_warning("Start plate scene not assigned on PlayPlate.")
	else:
		var start_plate: StartPlate = start_plate_scene.instantiate()
		start_plate.grid_pos = start_pos
		start_plate.value = 1  # 🔴 always 1-use logically

		var start_local_pos: Vector2 = GRID_OFFSET + Vector2(start_pos.x, start_pos.y) * TILE_SIZE
		start_plate.position = start_local_pos
		tiles.add_child(start_plate)
		grid[start_pos.y][start_pos.x] = start_plate

	_spawn_number_plates_from_visit_counts()

	debug_print_grid()


func _clear_tiles() -> void:
	if has_node("Tiles"):
		for child in tiles.get_children():
			child.queue_free()


func _build_solution_path() -> void:
	var steps_target: int = randi_range(walk_steps_min, walk_steps_max)
	var current: Vector2i = goal_pos
	var previous: Vector2i = current

	_mark_visit(current)

	for i in range(steps_target):
		var neighbors: Array[Vector2i] = _get_valid_neighbors_no_backtrack(current, previous)
		if neighbors.is_empty():
			# Dead-end – stop early
			break

		var next: Vector2i = neighbors[randi_range(0, neighbors.size() - 1)]
		previous = current
		current = next
		_mark_visit(current)

	start_pos = current


func _get_valid_neighbors_no_backtrack(current: Vector2i, previous: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0),
		Vector2i(-1, 0),
		Vector2i(0, 1),
		Vector2i(0, -1)
	]

	for d in dirs:
		var p: Vector2i = current + d
		if not is_valid_pos(p):
			continue

		# do not allow coming BACK to the goal 
		if p == goal_pos and current != goal_pos:
			continue

		# avoid immediate backtracking
		if p == previous:
			continue

		result.append(p)

	if result.is_empty() and is_valid_pos(previous):
		if not (previous == goal_pos and current != goal_pos):
			result.append(previous)

	return result


func _mark_visit(pos: Vector2i) -> void:
	var current: int = visit_counts[pos.y][pos.x]
	current += 1

	if current > 4:
		current = 4

	visit_counts[pos.y][pos.x] = current


func _spawn_number_plates_from_visit_counts() -> void:
	if number_plate_scene == null:
		push_warning("Number plate scene not assigned on PlayPlate.")
		return

	for y in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var pos := Vector2i(x, y)

			if pos == goal_pos:
				continue

			if pos == start_pos:
				continue

			var value: int = visit_counts[y][x]
			if value <= 0:
				continue

			var plate: NumberPlate = number_plate_scene.instantiate()
			plate.grid_pos = pos
			plate.value = value

			var local_pos: Vector2 = GRID_OFFSET + Vector2(pos.x, pos.y) * TILE_SIZE
			plate.position = local_pos
			tiles.add_child(plate)
			grid[pos.y][pos.x] = plate



func debug_print_grid() -> void:
	for y in range(GRID_SIZE):
		var line := ""
		for x in range(GRID_SIZE):
			var pos := Vector2i(x, y)

			if pos == goal_pos:
				line += "G "
			elif pos == start_pos:
				line += "S "
			else:
				line += str(visit_counts[y][x]) + " "
		print(line)


func is_valid_pos(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < GRID_SIZE \
		and pos.y >= 0 and pos.y < GRID_SIZE


func get_tile_at(pos: Vector2i):
	if not is_valid_pos(pos):
		return null
	return grid[pos.y][pos.x]


func grid_to_local(pos: Vector2i) -> Vector2:
	return GRID_OFFSET + Vector2(pos.x, pos.y) * TILE_SIZE


func get_start_world_position() -> Vector2:
	return to_global(grid_to_local(start_pos))


func is_tile_walkable(pos: Vector2i) -> bool:
	if not is_valid_pos(pos):
		return false

	var plate = grid[pos.y][pos.x]
	if plate == null:
		return false

	if plate is NumberPlate and plate.is_cleared:
		return false
	if plate is StartPlate and plate.is_cleared:
		return false

	return true


func apply_step_at(pos: Vector2i) -> void:
	if not is_valid_pos(pos):
		return

	var plate = grid[pos.y][pos.x]
	if plate == null:
		return

	plate.apply_step()


func get_required_step_count() -> int:
	var total := 0

	for y in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var plate = grid[y][x]

			if plate is NumberPlate:
				total += plate.value
			elif plate is StartPlate:

				total += 1

	return total


func are_all_number_plates_cleared() -> bool:
	for y in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var plate = grid[y][x]

			if plate is NumberPlate:

				if not plate.is_cleared and plate.value > 0:
					return false


	return true
