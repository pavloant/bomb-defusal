extends Node
## Headless tests:  godot --headless --path . res://tests/run_tests.tscn
## Prints PASS or FAIL and exits with 0 or 1.
## Group names after `--` run only those groups, so several processes can share the work:
##   godot --headless --path . res://tests/run_tests.tscn -- boards texts

const GAME_SCENE := preload("res://scenes/game/game.tscn")
const PLAY_PLATE_SCENE := preload("res://scenes/play_plate/play_plate.tscn")
const HUD_SCENE := preload("res://scenes/hud/hud.tscn")

const ENDLESS_RUNS: int = 8
const ENDLESS_BOMBS: int = 50
const STEP_TOLERANCE: int = 3
const TIME_SCALE: float = 6.0
const WAIT_SECONDS: float = 60.0

const ACTIONS: Dictionary[Vector2i, StringName] = {
	Vector2i.LEFT: &"move_left",
	Vector2i.RIGHT: &"move_right",
	Vector2i.UP: &"move_up",
	Vector2i.DOWN: &"move_down",
}

var _checks: int = 0
var _failures: int = 0
var _game: Game


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var save_before := _read_save()
	Progress.set_script(load("res://tests/progress_mock.gd"))
	Engine.time_scale = TIME_SCALE

	var groups: Dictionary[String, Callable] = {
		"boards": _test_boards,
		"texts": _test_texts,
		"keys": _test_win_with_keys,
		"plates": _test_portals_and_coolant,
		"mouse": _test_win_with_mouse,
		"rewind": _test_stuck_and_rewind,
		"stuck": _test_stuck_explodes,
		"restart": _test_timeout_and_restart,
		"pause": _test_pause,
		"finale": _test_finale,
		"endless": _test_endless,
	}
	var wanted := OS.get_cmdline_user_args()
	for group in wanted:
		_check(groups.has(group), "unknown group " + group)
	for group in groups:
		if wanted.is_empty() or wanted.has(group):
			await groups[group].call()

	_check(_read_save() == save_before, "the save file is unchanged")
	print("%s: %d checks, %d failed" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	await _silence()
	get_tree().quit(0 if _failures == 0 else 1)


## Sounds that still play at exit are reported as leaks. The audio thread needs a moment.
func _silence() -> void:
	for player: AudioStreamPlayer in Sfx.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
	Sfx.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().create_timer(0.3, true, false, true).timeout


func _read_save() -> String:
	return FileAccess.get_md5(Progress.SAVE_PATH) if FileAccess.file_exists(Progress.SAVE_PATH) else ""


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		print("  FAILED: ", what)


# --- boards ---

func _test_boards() -> void:
	print("Boards")
	var board: PlayPlate = PLAY_PLATE_SCENE.instantiate()
	add_child(board)

	for i in range(Levels.COUNT):
		var level := Levels.get_level(i)
		_check_board(board, level, "level %d" % (i + 1))
		print("  %2d %-20s %2d steps  %4.1f s" % [i + 1, level["name"], board.get_step_count(),
			Levels.get_fuse_time(level, board.get_step_count())])

	board.generate_puzzle(Levels.get_level(1))
	_check(board.visit_counts.any(func(row: Array) -> bool: return row.has(2)), "level 2 teaches with a real 2")

	var slowest := 0
	for run in range(ENDLESS_RUNS):
		for bomb in range(1, ENDLESS_BOMBS + 1):
			var started := Time.get_ticks_usec()
			_check_board(board, Levels.get_endless(bomb, run), "endless run %d bomb %d" % [run, bomb])
			slowest = maxi(slowest, Time.get_ticks_usec() - started)
	print("  %d endless boards, slowest check %d ms" % [ENDLESS_RUNS * ENDLESS_BOMBS, floori(slowest / 1000.0)])

	board.free()


func _check_board(board: PlayPlate, level: Dictionary, label: String) -> void:
	board.generate_puzzle(level)
	var solution := board.solution.duplicate()
	board.generate_puzzle(level)
	_check(solution == board.solution, label + ": same seed, same board")

	_check(absi(board.get_step_count() - int(level["steps"])) <= STEP_TOLERANCE,
		"%s: %d steps instead of %d" % [label, board.get_step_count(), level["steps"]])
	_check(solution[0] == board.start_pos and solution.count(board.start_pos) == 1, label + ": start visited once")
	_check(solution.back() == board.goal_pos and solution.count(board.goal_pos) == 1, label + ": goal visited last")
	_check(board.portals.size() == (2 if level["portals"] else 0), label + ": portal pair")
	_check(board.coolants.size() == int(level["coolants"]), label + ": coolant count")

	var counts_match := true
	for y in range(PlayPlate.GRID_SIZE):
		for x in range(PlayPlate.GRID_SIZE):
			var pos := Vector2i(x, y)
			var plate := board.get_tile_at(pos)
			var visits := solution.count(pos)
			if (plate != null) != (visits > 0):
				counts_match = false
			if plate is NumberPlate and (plate.value != visits or visits > int(level["max_visits"])):
				counts_match = false
	_check(counts_match, label + ": plate numbers match the solution")

	var pos := board.start_pos
	var legal := true
	for move in board.get_solution_moves():
		legal = legal and absi(move.x) + absi(move.y) == 1 and board.is_tile_walkable(pos + move)
		legal = legal and not board.is_solved_at(pos) and not board.is_stuck_at(pos)
		board.apply_step_at(pos)
		pos = board.get_landing_pos(pos + move)
	_check(legal, label + ": every move of the solution is legal")
	_check(board.is_solved_at(pos), label + ": the solution wins")


func _test_texts() -> void:
	print("Texts")
	var hud: Hud = HUD_SCENE.instantiate()
	add_child(hud)
	var texts: Array[String] = ["STUCK!\nREWIND WITH Z", "STUCK!\nNO REWINDS LEFT"]
	for i in range(Levels.COUNT):
		texts.append(Levels.get_level(i)["hint"])
		hud.set_bomb("", Levels.get_level(i)["name"])
		_check(hud.name_label.get_minimum_size().x <= hud.name_label.size.x, "name %d fits" % (i + 1))
	for text in texts:
		hud.set_hint(text)
		_check(hud.hint_label.get_line_count() <= 2, "hint fits: " + text)
	hud.free()


# --- the real scene ---

func _open_game(mode: int, level_index: int) -> void:
	Progress.mode = mode as Progress.Mode
	Progress.level_index = level_index
	_game = GAME_SCENE.instantiate()
	_game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_game)
	_check(_game.state == Game.GameState.INTRO, "starts with the intro")
	await _wait_for_state(Game.GameState.INSPECT)
	_check(not _game.bomb.running, "the fuse is not lit during the inspection")


func _close_game() -> void:
	_game.queue_free()
	await get_tree().process_frame


func _wait_until(condition: Callable, what: String) -> void:
	var waited := 0.0
	while not condition.call():
		await get_tree().process_frame
		waited += get_process_delta_time()
		if waited > WAIT_SECONDS:
			_check(false, "timed out waiting for " + what)
			return


func _wait_for_state(state: Game.GameState) -> void:
	await _wait_until(func() -> bool: return _game.state == state, "state " + Game.GameState.keys()[state])


func _wait_for_overlay() -> void:
	await _wait_until(func() -> bool: return _game.game_overlay.visible, "the overlay")


func _press(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	await get_tree().process_frame


func _mouse_button(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = pressed
	get_viewport().push_input(event, true)


func _mouse_move(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(event, true)


func _solve_with_keys() -> void:
	for move in _game.play_plate.get_solution_moves():
		await _press(ACTIONS[move])


## Random legal moves until the player is stuck. Restarts when it wins by accident.
func _play_until_stuck() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(2000):
		if _game.state == Game.GameState.STUCK:
			return
		if _game.state == Game.GameState.WON:
			await _wait_for_overlay()
			await _press(&"restart")
			await _wait_for_state(Game.GameState.INSPECT)
		var move: Vector2i = PlayPlate.DIRS[rng.randi_range(0, 3)]
		if _game.play_plate.is_tile_walkable(_game.player_pos + move):
			_game.bomb.add_time(100.0)
			await _press(ACTIONS[move])
	_check(false, "random play gets stuck")


func _test_win_with_keys() -> void:
	print("Win with keys")
	await _open_game(Progress.Mode.CAMPAIGN, 0)
	await _solve_with_keys()
	_check(_game.state == Game.GameState.WON, "the solution wins")
	_check(not _game.bomb.running, "the bomb is stopped")
	_check(Progress.get_stars(0) == 3, "a fast win earns 3 stars")
	_check(Progress.unlocked_levels == 2, "the next level is unlocked")
	await _wait_for_overlay()
	_check(_game.game_overlay.next_button.has_focus(), "NEXT has the focus")

	_game.game_overlay.next_button.pressed.emit()
	_check(Progress.level_index == 1 and _game.state == Game.GameState.INTRO, "NEXT starts the next bomb")
	_check(not _game.game_overlay.visible, "the overlay is hidden again")
	await _close_game()


func _test_portals_and_coolant() -> void:
	print("Portals and coolant")
	for index: int in [5, 6, 8, 14]:
		await _open_game(Progress.Mode.CAMPAIGN, index)
		await _solve_with_keys()
		_check(_game.state == Game.GameState.WON, "level %d is won" % (index + 1))
		await _close_game()

	# breaking coolant gives time, rewinding takes it back
	await _open_game(Progress.Mode.CAMPAIGN, 8)
	var gained := 0.0
	for move in _game.play_plate.get_solution_moves():
		_game.bomb.time_left = minf(_game.bomb.time_left, 10.0)
		var before := _game.bomb.time_left
		await _press(ACTIONS[move])
		gained = _game._history.back()["time_gained"]
		if gained > 0.0:
			_check(_game.bomb.time_left > before + 3.0, "coolant adds time")
			break
	_check(gained > 0.0, "the solution breaks the coolant plate")
	var time_before_rewind := _game.bomb.time_left
	await _press(&"rewind")
	_check(_game.bomb.time_left < time_before_rewind - 3.0, "rewinding takes the coolant time back")
	_check(_game.play_plate.get_tile_at(_game.player_pos) is CoolantPlate, "back on the coolant plate")
	await _close_game()


func _test_win_with_mouse() -> void:
	print("Win with the mouse")
	await _open_game(Progress.Mode.CAMPAIGN, 3)
	var board := _game.play_plate

	# a press far away does nothing
	_mouse_button(Vector2(250, 120), true)
	_mouse_button(Vector2(250, 120), false)
	_check(_game.state == Game.GameState.INSPECT, "pressing outside the board is ignored")

	# first half by single presses, the rest in one drag
	var moves := board.get_solution_moves()
	@warning_ignore("integer_division")
	var half := moves.size() / 2
	for i in range(half):
		var point := board.get_tile_center(_game.player_pos + moves[i])
		_mouse_button(point, true)
		_mouse_button(point, false)
		await get_tree().process_frame
	_check(_game._history.size() == half, "presses move the player")

	_mouse_button(board.get_tile_center(_game.player_pos), true)
	for i in range(half, moves.size()):
		_mouse_move(board.get_tile_center(_game.player_pos + moves[i]))
	_check(_game.state == Game.GameState.WON, "a drag finishes the board")
	_mouse_button(Vector2.ZERO, false)
	await _close_game()


func _test_stuck_and_rewind() -> void:
	print("Stuck and rewind")
	await _open_game(Progress.Mode.CAMPAIGN, 4)
	await _play_until_stuck()

	var time_when_stuck := _game._stuck_time_left
	var plates := _game.play_plate.get_plates_left()
	var position_before: Vector2i = _game._history.back()["from"]
	_check(_game.bomb.burn_rate >= 1.0 and _game.bomb.running, "the fuse races")
	for i in range(10):
		await get_tree().process_frame
	_check(_game.bomb.time_left < time_when_stuck, "time runs out while stuck")

	await _press(&"rewind")
	_check(_game.state == Game.GameState.PLAYING, "a rewind cancels stuck")
	_check(absf(_game.bomb.time_left - time_when_stuck) < 1.0, "the fuse is back to where it was")
	_check(is_equal_approx(_game.bomb.burn_rate, 1.0), "the fuse burns normally again")
	_check(_game.player_pos == position_before, "the player is one step back")
	_check(_game.play_plate.get_plates_left() >= plates, "the plate is back")
	_check(_game.rewinds_left == Game.START_REWINDS - 1, "one rewind is used")

	while _game._history.size() > 0 and _game.rewinds_left > 0:
		await _press(&"rewind")
	var steps := _game._history.size()
	await _press(&"rewind")
	_check(_game._history.size() == steps, "no rewind without charges")
	await _close_game()


func _test_stuck_explodes() -> void:
	print("Stuck and explosion")
	await _open_game(Progress.Mode.CAMPAIGN, 4)
	await _play_until_stuck()
	await _wait_for_state(Game.GameState.LOST)
	_check(not _game.game_overlay.visible, "the explosion is visible before the overlay")
	await _wait_for_overlay()
	_check(_game.game_overlay.restart_button.has_focus(), "RETRY has the focus")
	_check(not _game.game_overlay.next_button.visible, "no NEXT after a loss")
	await _close_game()


func _test_timeout_and_restart() -> void:
	print("Time out and restart")
	await _open_game(Progress.Mode.CAMPAIGN, 1)
	var solution := _game.play_plate.solution.duplicate()

	await _wait_for_state(Game.GameState.PLAYING)
	_check(_game.bomb.running, "the fuse lights by itself after the inspection")
	await _press(ACTIONS[_game.play_plate.get_solution_moves()[0]])
	await _press(&"restart")
	_check(_game.state == Game.GameState.INTRO, "R restarts in the middle of a bomb")
	_check(_game._history.is_empty() and _game.rewinds_left == Game.START_REWINDS, "the restart is clean")

	await _wait_for_state(Game.GameState.LOST)
	_check(is_zero_approx(_game.bomb.time_left), "it exploded at zero")
	await _wait_for_overlay()
	_game.game_overlay.restart_button.pressed.emit()
	_check(_game.state == Game.GameState.INTRO, "RETRY restarts")
	_check(_game.play_plate.solution == solution, "it is the same board")
	await _wait_for_state(Game.GameState.INSPECT)
	await _solve_with_keys()
	_check(_game.state == Game.GameState.WON, "the restarted board can be won")
	await _close_game()


func _test_pause() -> void:
	if not ResourceLoader.exists(Game.PAUSE_MENU_SCENE):
		print("Pause: skipped, there is no pause menu yet")
		return
	print("Pause")
	await _open_game(Progress.Mode.CAMPAIGN, 1)
	await _wait_for_state(Game.GameState.PLAYING)
	await _press(&"pause")
	_check(get_tree().paused, "the pause key pauses")
	var time_left := _game.bomb.time_left
	for i in range(10):
		await get_tree().process_frame
	_check(_game.bomb.time_left == time_left, "the fuse waits")
	await _press(&"pause")
	_check(not get_tree().paused, "the pause key also resumes")
	for i in range(3):
		await get_tree().process_frame
	_check(_game.bomb.time_left < time_left and _game.state == Game.GameState.PLAYING, "the fuse burns on")

	await _press(&"pause")
	_game._pause_menu.emit_signal("restart_requested")
	get_tree().paused = false
	_check(_game.state == Game.GameState.INTRO, "RESTART in the menu restarts")
	await _close_game()


func _test_finale() -> void:
	print("Finale")
	await _open_game(Progress.Mode.CAMPAIGN, Levels.COUNT - 1)
	await _solve_with_keys()
	await _wait_for_overlay()
	_check(_game.game_overlay.title_label.text == "ALL CLEAR!", "the last level has its own text")
	_check(not _game.game_overlay.next_button.visible, "there is no NEXT")
	_check(_game.game_overlay.exit_button.has_focus(), "MENU has the focus")
	_check(Progress.unlocked_levels == Levels.COUNT, "no level past the last one is unlocked")
	await _close_game()


func _test_endless() -> void:
	print("Endless")
	await _open_game(Progress.Mode.ENDLESS, 0)
	_check(not _game.hud.restart_button.visible, "no restart button")
	await _solve_with_keys()
	_check(_game.state == Game.GameState.WON, "bomb 1 is won")
	_check(_game.score >= _game._history.size() * Game.SCORE_PER_STEP, "steps are scored")
	_check(_game.rewinds_left == Game.START_REWINDS + 1, "a rewind is earned")
	_check(Progress.endless_best == _game.score and Progress.endless_best_bombs == 1, "the best score is recorded")
	await _wait_for_overlay()
	_game.game_overlay.next_button.pressed.emit()
	_check(_game.bomb_number == 2 and _game.rewinds_left == Game.START_REWINDS + 1, "rewinds carry over")

	await _wait_for_state(Game.GameState.PLAYING)
	await _press(&"restart")
	_check(_game.state == Game.GameState.PLAYING, "R does nothing in endless")
	await _wait_for_state(Game.GameState.LOST)
	await _wait_for_overlay()
	_check(_game.game_overlay.info_label.text.contains("NEW BEST!"), "a new best is announced")
	_game.game_overlay.restart_button.pressed.emit()
	_check(_game.bomb_number == 1 and _game.score == 0 and _game.rewinds_left == Game.START_REWINDS,
		"RETRY starts a new run")
	await _close_game()
