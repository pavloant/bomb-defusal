extends Node2D
class_name Game

enum GameState { PLAYING, WON, LOST }

var state: GameState = GameState.PLAYING

@onready var play_plate: PlayPlate = $PlayPlate
@onready var selector: Selector = $Selector
@onready var selector_controller: SelectorController = $SelectorController
@onready var bomb: Node2D = $Bomb
@onready var game_overlay: GameOverlay = $GameOverlay


func _ready() -> void:
	play_plate.generate_puzzle()

	var start_pos: Vector2i = play_plate.start_pos
	selector.set_grid_pos(start_pos, play_plate)

	selector_controller.grid_pos = start_pos
	selector_controller.move_requested.connect(_on_selector_move_requested)
	
	var total_steps := play_plate.get_required_step_count()
	print("Required steps for this puzzle: ", total_steps)

	# WARNING Game time formula
	var timer_seconds: float = float(total_steps) * 0.5 + 3.0
	print("Setting bomb timer to ", timer_seconds, " seconds")

	bomb.set_bomb_timer(timer_seconds)
	bomb.bomb_exploded.connect(_on_bomb_exploded)
	
	game_overlay.restart_requested.connect(_on_overlay_restart_requested)
	game_overlay.exit_requested.connect(_on_overlay_exit_requested)
	

func _on_selector_move_requested(target_grid_pos: Vector2i) -> void:
	if state != GameState.PLAYING:
		return
	
	var current_pos: Vector2i = selector.grid_pos

	if not play_plate.is_tile_walkable(target_grid_pos):
		return

	play_plate.apply_step_at(current_pos)

	selector.move_to_grid_pos(target_grid_pos, play_plate)

	selector.apply_step()

	selector_controller.grid_pos = target_grid_pos

	_check_win_or_stuck(target_grid_pos)


func _check_win_or_stuck(current_pos: Vector2i) -> void:
	if state != GameState.PLAYING:
		return

	if play_plate.are_all_number_plates_cleared() and current_pos == play_plate.goal_pos:
		_handle_win()
		return

	if not _has_any_walkable_neighbor(current_pos) and current_pos != play_plate.goal_pos:
		_handle_stuck()
		return


func _has_any_walkable_neighbor(pos: Vector2i) -> bool:
	var dirs := [
		Vector2i.LEFT,
		Vector2i.RIGHT,
		Vector2i.UP,
		Vector2i.DOWN,
	]

	for d in dirs:
		var neighbor = pos + d
		if play_plate.is_tile_walkable(neighbor):
			return true

	return false


func _handle_win() -> void:
	state = GameState.WON
	selector_controller.input_enabled = false
	print(">>> WIN: Bomb defused!")

	if "stop_bomb" in bomb:
		bomb.stop_bomb()

	game_overlay.show_bomb_defused()



func _handle_stuck() -> void:
	state = GameState.LOST
	selector_controller.input_enabled = false
	print(">>> STUCK: No moves left. Bomb will explode soon.")

	game_overlay.show_stuck()

	# shorten the fuse (2 sec)
	bomb.set_bomb_timer(2.0)


func _on_bomb_exploded() -> void:
	print(">>> LOSE: Bomb exploded!")
	state = GameState.LOST
	selector_controller.input_enabled = false

	game_overlay.show_bomb_exploded()
	# TODO: later add screen shake


func _on_overlay_restart_requested() -> void:
	game_overlay.set_buttons_enabled(false)
	await get_tree().create_timer(1.2).timeout
	_restart_game()


func _on_overlay_exit_requested() -> void:
	get_tree().quit()


func _restart_game() -> void:
	# eeset state
	state = GameState.PLAYING
	selector_controller.input_enabled = true

	# generate a new puzzle
	play_plate.generate_puzzle()

	# place selector at new start
	var start_pos: Vector2i = play_plate.start_pos
	selector.set_grid_pos(start_pos, play_plate)
	selector_controller.grid_pos = start_pos

	# recalculate bomb timer from new step count
	var total_steps := play_plate.get_required_step_count()
	var timer_seconds: float = float(total_steps) * 0.5 + 3.0
	bomb.set_bomb_timer(timer_seconds)

	# hide overlay
	game_overlay.hide_all()
	game_overlay.set_buttons_enabled(true)
