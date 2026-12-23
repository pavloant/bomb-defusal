extends Node2D
## Test bench for the effects. Run the scene and press the keys shown above and
## below the board, or record it:
##
##   godot --path . res://scenes/effects/effects_demo.tscn --write-movie out.png \
##       --fixed-fps 60 --quit-after 1500 -- --autoplay
##
## User arguments: --autoplay, --effect=<name> (one effect, half a second in),
## --danger=<0..1>, --no-flashes, --no-shake. Settings are not saved.

const HELP_TOP := "1 LAND 2 STEP 3 CLEAR\n4 WARP 5 COOL 6 BLOCK"
const HELP_BOTTOM := "7 STUCK 8 REWIND 9 BOOM\n0 WIN R RESET F FUSE A ALL"
const EFFECTS := ["land", "step", "clear", "portal", "coolant", "blocked", "stuck", "rewind", "explode", "defused"]
const FUSE_SECONDS := 20.0
const NUMBER_PLATE := preload("res://assets/number_plate.png")
const START_PLATE := preload("res://assets/start_plate.png")
const GOAL_PLATE := preload("res://assets/goal_plate.png")
const LABEL := preload("res://resources/plate_label.tres")

# One walk over the board, start to goal.
const WALK: Array[Vector2i] = [
	Vector2i(1, 8), Vector2i(1, 7), Vector2i(1, 6), Vector2i(2, 6), Vector2i(3, 6), Vector2i(3, 7),
	Vector2i(4, 7), Vector2i(5, 7), Vector2i(5, 6), Vector2i(5, 5), Vector2i(4, 5), Vector2i(3, 5),
	Vector2i(3, 4), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(6, 4),
	Vector2i(7, 4), Vector2i(8, 4), Vector2i(8, 3), Vector2i(8, 2), Vector2i(7, 2), Vector2i(6, 2),
	Vector2i(5, 2), Vector2i(4, 2), Vector2i(3, 2), Vector2i(2, 2), Vector2i(2, 1)]

var _plates: Dictionary = {}          # Vector2i -> Node2D
var _step := 0
var _value := 3
var _run := 0                         # a new autoplay or reset ends the previous one
var _fixed_danger := -1.0

@onready var board: PlayPlate = $PlayPlate
@onready var plate_root: Node2D = $Plates
@onready var selector: Selector = $Selector
@onready var bomb: Bomb = $Bomb
@onready var effects: Effects = $Effects


func _ready() -> void:
	seed(7)
	($Hud/HelpTop as Label).text = HELP_TOP
	($Hud/HelpBottom as Label).text = HELP_BOTTOM
	bomb.bomb_exploded.connect(_explode)
	_reset()

	for argument in OS.get_cmdline_user_args():
		if argument == "--no-flashes":
			Progress.flashes = false
		elif argument == "--no-shake":
			Progress.screen_shake = false
		elif argument.begins_with("--danger="):
			_fixed_danger = argument.get_slice("=", 1).to_float()
			bomb.light_fuse()
			bomb.time_left = bomb.duration * (1.0 - _fixed_danger)
		elif argument == "--autoplay":
			_autoplay()
		elif argument.begins_with("--effect="):
			_play_later(argument.get_slice("=", 1))


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_R:
			_reset()
		KEY_F:
			bomb.light_fuse()
		KEY_A:
			_autoplay()
		_:
			if key.keycode >= KEY_0 and key.keycode <= KEY_9:
				play(EFFECTS[posmod(key.keycode - KEY_1, 10)])


func _process(_delta: float) -> void:
	bomb.look_at_point(selector.global_position)
	if _fixed_danger >= 0.0:
		bomb.time_left = maxf(0.05, bomb.duration * (1.0 - _fixed_danger))
	if bomb.running:
		effects.set_danger(1.0 - bomb.get_ratio())


func play(effect: String) -> void:
	var here := _center(WALK[_step])
	match effect:
		"land":
			_drop_plates()
		"step":
			_value = 3 if _value == 0 else _value - 1
			effects.plate_stepped(here, _value)
			selector.apply_step()
		"clear":
			_walk_on()
		"portal":
			var there := WALK[(_step + 11) % WALK.size()]
			effects.portal_jump(here, _center(there))
			selector.teleport_to_grid_pos(there, board)
			_step = (_step + 11) % WALK.size()
		"coolant":
			effects.coolant_released(here, bomb.global_position)
			await get_tree().create_timer(Effects.COOLANT_TIME, false).timeout
			bomb.add_time(5.0)
		"blocked":
			effects.move_blocked(here, Vector2i.LEFT)
		"stuck":
			effects.stuck_warning(here)
			bomb.burn_out(2.5)
		"rewind":
			effects.rewind()
			bomb.restore_time(bomb.duration * 0.6)
		"explode":
			_explode()
		"defused":
			bomb.play_defused()
			effects.defused(bomb.global_position, _walk_centers())


func _play_later(effect: String) -> void:
	bomb.light_fuse()
	await get_tree().create_timer(0.5, false).timeout
	play(effect)


func _autoplay() -> void:
	_reset()                          # ends a run that is still going
	var run := _run
	var steps: Array = [
		[0.2, "land"], [1.3, "light"], [0.6, "step"], [0.4, "step"], [0.4, "step"], [0.4, "step"], [0.5, "clear"]]
	for i in 7:
		steps.append([0.14, "clear"])
	steps.append_array([
		[0.4, "blocked"], [0.6, "portal"], [0.9, "coolant"], [1.6, "stuck"], [1.7, "rewind"],
		[1.2, "defused"], [2.8, "reset"], [0.3, "land"], [1.2, "light"], [0.3, "stuck"], [6.5, "reset"]])
	for step: Array in steps:
		await get_tree().create_timer(step[0], false).timeout
		if run != _run:
			return
		match step[1]:
			"reset":
				_reset(false)
			"light":
				bomb.light_fuse()
			_:
				play(step[1])


func _walk_on() -> void:
	var from := WALK[_step]
	var plate: Node2D = _plates.get(from)
	if plate != null:
		plate.hide()
		effects.plate_cleared(_center(from), (plate.get_child(0) as Sprite2D).texture)
	_step = (_step + 1) % WALK.size()
	selector.move_to_grid_pos(WALK[_step], board)
	selector.apply_step()
	effects.plate_stepped(_center(WALK[_step]), 2)


func _explode() -> void:
	bomb.play_exploded()
	var targets: Array[Node2D] = [selector]
	for plate: Node2D in _plates.values():
		targets.append(plate)
	effects.explode(bomb.global_position, targets)


func _reset(end_autoplay := true) -> void:
	if end_autoplay:
		_run += 1
	effects.reset()
	bomb.arm(FUSE_SECONDS)
	_step = 0
	_value = 3
	for plate: Node2D in _plates.values():
		plate.queue_free()
	_plates.clear()
	for i in WALK.size():
		var texture := START_PLATE if i == 0 else (GOAL_PLATE if i == WALK.size() - 1 else NUMBER_PLATE)
		_add_plate(WALK[i], texture, 1 + i % 4)
	selector.show()
	selector.set_grid_pos(WALK[0], board)


func _add_plate(at: Vector2i, texture: Texture2D, value: int) -> void:
	var plate := Node2D.new()
	plate.position = board.position + board.grid_to_local(at)
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	plate.add_child(sprite)
	if texture == NUMBER_PLATE:
		var label := Label.new()
		label.text = str(value)
		label.label_settings = LABEL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(1, 0)
		label.size = Vector2(16, 16)
		plate.add_child(label)
	plate_root.add_child(plate)
	_plates[at] = plate


func _drop_plates() -> void:
	var delay := 0.0
	for plate: Node2D in _plates.values():
		var rest := plate.position
		plate.position.y -= 30.0
		plate.modulate.a = 0.0
		var tween := plate.create_tween()
		tween.tween_interval(delay)
		tween.tween_property(plate, "modulate:a", 1.0, 0.01)
		tween.tween_property(plate, "position:y", rest.y, 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.tween_callback(effects.plate_landed.bind(rest + Vector2(8, 8)))
		delay += 0.025


func _center(at: Vector2i) -> Vector2:
	return board.to_global(board.grid_to_local(at)) + Vector2(8, 8)


func _walk_centers() -> PackedVector2Array:
	var path := PackedVector2Array()
	for at in WALK:
		path.append(_center(at))
	return path
