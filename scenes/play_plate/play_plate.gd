class_name PlayPlate
extends Node2D

signal plate_landed(center: Vector2)
signal intro_finished

const TILE_SIZE: int = 16
const GRID_SIZE: int = 10
const GRID_OFFSET: Vector2 = Vector2(2, 2)

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
const NO_POS: Vector2i = Vector2i(-1, -1)

const MAX_ATTEMPTS: int = 400
# Portals further apart than this never share a neighbour.
const MIN_PORTAL_DISTANCE: int = 4
const MAX_PORTAL_JUMPS: int = 2
const DROP_STAGGER: float = 0.035

@export var goal_plate_scene: PackedScene
@export var number_plate_scene: PackedScene
@export var start_plate_scene: PackedScene
@export var portal_plate_scene: PackedScene
@export var coolant_plate_scene: PackedScene

@export_category("Puzzle data")
@export var default_steps: int = 45
@export var default_max_visits: int = 4

var grid: Array = []
var visit_counts: Array = []

var goal_pos: Vector2i = Vector2i.ZERO
var start_pos: Vector2i = Vector2i.ZERO
var portals: Array[Vector2i] = []        # empty or exactly two
var coolants: Array[Vector2i] = []

## Every tile the player stands on, start to goal. A portal jump appears as both portals.
var solution: Array[Vector2i] = []

var _rng := RandomNumberGenerator.new()
var _region: Rect2i = Rect2i(0, 0, GRID_SIZE, GRID_SIZE)
var _wall_x: int = -1
var _max_visits: int = 4

@onready var tiles: Node2D = $Tiles


func _ready() -> void:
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


## Builds a solvable board. The same config always gives the same board. Keys, all optional:
## `seed` int (random when missing), `steps` target number of moves, `max_visits` 1..4,
## `size` Vector2i used part of the grid (centred), `portals` bool,
## `split` bool two rooms joined only by the portals, `coolants` int.
func generate_puzzle(config: Dictionary = {}) -> void:
	_clear_tiles()
	create_empty_grid()

	if config.has("seed"):
		_rng.seed = config["seed"]
	else:
		_rng.randomize()

	_max_visits = clampi(config.get("max_visits", default_max_visits), 1, 4)
	var size: Vector2i = config.get("size", Vector2i(GRID_SIZE, GRID_SIZE))
	size = size.clamp(Vector2i(2, 2), Vector2i(GRID_SIZE, GRID_SIZE))
	@warning_ignore("integer_division")
	_region = Rect2i((Vector2i(GRID_SIZE, GRID_SIZE) - size) / 2, size)

	_find_best_layout(config)
	_spawn_plates()


func _find_best_layout(config: Dictionary) -> void:
	var steps_target: int = config.get("steps", default_steps)
	var coolant_count: int = config.get("coolants", 0)
	var use_portals: bool = config.get("portals", false)
	var split: bool = use_portals and config.get("split", false)

	var best := {}
	var best_error := 1 << 30

	for i in range(MAX_ATTEMPTS):
		_wall_x = -1
		if split:
			@warning_ignore("integer_division")
			_wall_x = _region.position.x + _region.size.x / 2

		goal_pos = _random_cell()
		portals.clear()
		if use_portals and not _place_portals():
			continue

		_build_solution_path(steps_target)
		if use_portals and not solution.has(portals[0]):
			continue

		_pick_coolants(coolant_count)
		if coolants.size() < coolant_count:
			continue

		var error := absi(get_step_count() - steps_target)
		if error < best_error:
			best_error = error
			best = {
				"goal": goal_pos,
				"portals": portals.duplicate(),
				"coolants": coolants.duplicate(),
				"solution": solution.duplicate(),
			}
		if best_error <= 1:
			break

	if best.is_empty():
		push_warning("No board fits this config, falling back to a plain one.")
		_find_best_layout({"steps": steps_target})
		return

	goal_pos = best["goal"]
	portals = best["portals"]
	coolants = best["coolants"]
	solution = best["solution"]
	_center_layout()
	start_pos = solution[0]
	_count_visits()


## The walk rarely fills its whole region, so centre what it really used.
func _center_layout() -> void:
	var used := Rect2i(solution[0], Vector2i.ONE)
	for pos in solution:
		used = used.merge(Rect2i(pos, Vector2i.ONE))

	@warning_ignore("integer_division")
	var offset := (Vector2i(GRID_SIZE, GRID_SIZE) - used.size) / 2 - used.position
	goal_pos += offset
	for list: Array[Vector2i] in [solution, portals, coolants]:
		for i in range(list.size()):
			list[i] += offset


func _random_cell() -> Vector2i:
	var pos := NO_POS
	while not _is_in_region(pos):
		pos = Vector2i(
			_rng.randi_range(_region.position.x, _region.end.x - 1),
			_rng.randi_range(_region.position.y, _region.end.y - 1))
	return pos


func _is_in_region(pos: Vector2i) -> bool:
	return _region.has_point(pos) and pos.x != _wall_x


## Away from each other and from the goal, so that no permanent plates touch.
func _place_portals() -> bool:
	for i in range(20):
		var a := _random_cell()
		var b := _random_cell()
		if _wall_x >= 0 and (a.x < _wall_x) == (b.x < _wall_x):
			continue
		if _distance(a, b) < MIN_PORTAL_DISTANCE:
			continue
		if _distance(a, goal_pos) < 2 or _distance(b, goal_pos) < 2:
			continue
		portals = [a, b]
		return true
	return false


func _distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Random walk from the goal back to the start. Never enters a tile that is already at
## the maximum, never returns to the goal and ends on a tile it visited exactly once.
func _build_solution_path(steps_target: int) -> void:
	create_empty_visit_grid()

	var current := goal_pos
	var previous := NO_POS
	var walk: Array[Vector2i] = [goal_pos]
	var steps := 0

	while steps < steps_target + 3:
		if steps >= steps_target and visit_counts[current.y][current.x] == 1 and not portals.has(current):
			break

		var neighbors := _get_valid_neighbors_no_backtrack(current, previous)
		if neighbors.is_empty():
			break

		var next := neighbors[_rng.randi_range(0, neighbors.size() - 1)]
		previous = current
		current = next
		steps += 1
		_mark_visit(current)
		walk.append(current)

		if portals.has(current):
			previous = current
			current = _other_portal(current)
			_mark_visit(current)
			walk.append(current)

	# The start can only be left once, so it must not be revisited later on.
	while walk.size() > 1:
		var last: Vector2i = walk.back()
		if visit_counts[last.y][last.x] == 1 and not portals.has(last):
			break
		visit_counts[last.y][last.x] -= 1
		walk.pop_back()

	walk.reverse()
	solution = walk
	start_pos = solution[0]


func _get_valid_neighbors_no_backtrack(current: Vector2i, previous: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []

	for d in DIRS:
		var p := current + d
		if not _is_in_region(p) or p == goal_pos or p == previous:
			continue

		var visits: int = visit_counts[p.y][p.x]
		if visits >= (MAX_PORTAL_JUMPS if portals.has(p) else _max_visits):
			continue

		result.append(p)
		# fresh tiles are twice as likely, which spreads the board out
		if visits == 0:
			result.append(p)

	return result


func _mark_visit(pos: Vector2i) -> void:
	visit_counts[pos.y][pos.x] += 1


func _count_visits() -> void:
	create_empty_visit_grid()
	for pos in solution:
		_mark_visit(pos)


## Coolant goes on single-visit tiles in the middle part of the walk.
func _pick_coolants(count: int) -> void:
	coolants.clear()
	var candidates: Array[Vector2i] = []
	var last := solution.size() - 1
	for i in range(ceili(last * 0.25), floori(last * 0.85)):
		var pos := solution[i]
		if visit_counts[pos.y][pos.x] == 1 and not portals.has(pos):
			candidates.append(pos)

	while coolants.size() < count and not candidates.is_empty():
		var index := _rng.randi_range(0, candidates.size() - 1)
		coolants.append(candidates[index])
		candidates.remove_at(index)


func _clear_tiles() -> void:
	for child in tiles.get_children():
		tiles.remove_child(child)
		child.queue_free()


func _spawn_plates() -> void:
	for y in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var pos := Vector2i(x, y)
			if visit_counts[y][x] <= 0:
				continue
			_spawn_plate(pos)


func _spawn_plate(pos: Vector2i) -> void:
	var plate: BasePlate

	if pos == goal_pos:
		plate = goal_plate_scene.instantiate()
	elif pos == start_pos:
		plate = start_plate_scene.instantiate()
	elif portals.has(pos):
		plate = portal_plate_scene.instantiate()
		(plate as PortalPlate).other_pos = _other_portal(pos)
	elif coolants.has(pos):
		plate = coolant_plate_scene.instantiate()
	else:
		plate = number_plate_scene.instantiate()
		(plate as NumberPlate).value = visit_counts[pos.y][pos.x]

	plate.grid_pos = pos
	plate.position = grid_to_local(pos)
	tiles.add_child(plate)
	grid[pos.y][pos.x] = plate


func _other_portal(pos: Vector2i) -> Vector2i:
	return portals[1] if pos == portals[0] else portals[0]


## Plates fall in as a wave running away from the start.
func play_intro(start_delay: float = 0.0) -> void:
	var last_plate: BasePlate = null
	var last_delay := -1.0

	for plate: BasePlate in tiles.get_children():
		var delay := start_delay + _distance(plate.grid_pos, start_pos) * DROP_STAGGER
		plate.landed.connect(func() -> void:
			plate_landed.emit(get_tile_center(plate.grid_pos))
		)
		plate.drop_in(delay)
		if delay > last_delay:
			last_delay = delay
			last_plate = plate

	if last_plate:
		last_plate.landed.connect(intro_finished.emit)


func is_valid_pos(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < GRID_SIZE \
		and pos.y >= 0 and pos.y < GRID_SIZE


func get_tile_at(pos: Vector2i) -> BasePlate:
	if not is_valid_pos(pos):
		return null
	return grid[pos.y][pos.x]


func grid_to_local(pos: Vector2i) -> Vector2:
	return GRID_OFFSET + Vector2(pos.x, pos.y) * TILE_SIZE


func local_to_grid(local_pos: Vector2) -> Vector2i:
	return Vector2i(((local_pos - GRID_OFFSET) / TILE_SIZE).floor())


## Global centre of a tile, the position every effect expects.
func get_tile_center(pos: Vector2i) -> Vector2:
	return to_global(grid_to_local(pos) + Vector2.ONE * TILE_SIZE / 2.0)


func is_tile_walkable(pos: Vector2i) -> bool:
	var plate := get_tile_at(pos)
	if plate == null:
		return false

	if plate is NumberPlate and plate.is_cleared:
		return false
	if plate is StartPlate:
		return false

	return true


## Where the player ends up after stepping on `pos`.
func get_landing_pos(pos: Vector2i) -> Vector2i:
	var plate := get_tile_at(pos)
	if plate is PortalPlate:
		return plate.other_pos
	return pos


func apply_step_at(pos: Vector2i) -> void:
	var plate := get_tile_at(pos)
	if plate:
		plate.apply_step()


func undo_step_at(pos: Vector2i) -> void:
	var plate := get_tile_at(pos)
	if plate:
		plate.undo_step()


func is_solved_at(pos: Vector2i) -> bool:
	return pos == goal_pos and are_all_number_plates_cleared()


## No legal move, or only moves between permanent plates that lead nowhere.
func is_stuck_at(pos: Vector2i) -> bool:
	if get_tile_at(pos) is NumberPlate:
		return not _has_any_walkable_neighbor(pos)

	var all_cleared := are_all_number_plates_cleared()
	var seen: Array[Vector2i] = [pos]
	var index := 0
	while index < seen.size():
		for d in DIRS:
			var target := seen[index] + d
			if not is_tile_walkable(target):
				continue
			if get_tile_at(target) is NumberPlate:
				return false
			if all_cleared and target == goal_pos:
				return false
			target = get_landing_pos(target)
			if not seen.has(target):
				seen.append(target)
		index += 1
	return true


func _has_any_walkable_neighbor(pos: Vector2i) -> bool:
	for d in DIRS:
		if is_tile_walkable(pos + d):
			return true
	return false


## Number of moves in the generated solution.
func get_step_count() -> int:
	return get_solution_moves().size()


## The solution as directions to press.
func get_solution_moves() -> Array[Vector2i]:
	var moves: Array[Vector2i] = []
	var i := 1
	while i < solution.size():
		moves.append(solution[i] - solution[i - 1])
		# the tile after a portal is its twin, reached without a move
		i += 2 if portals.has(solution[i]) else 1
	return moves


func get_plates_left() -> int:
	var total := 0
	for plate in tiles.get_children():
		if plate is NumberPlate and not plate.is_cleared:
			total += 1
	return total


func are_all_number_plates_cleared() -> bool:
	return get_plates_left() == 0


## Plates that are still standing.
func get_standing_plates() -> Array[Node2D]:
	var result: Array[Node2D] = []
	for plate: BasePlate in tiles.get_children():
		if plate.visible:
			result.append(plate)
	return result
