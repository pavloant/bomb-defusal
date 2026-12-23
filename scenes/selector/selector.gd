class_name Selector
extends Node2D
## The cursor. Its four corners are drawn separately and only ever move by whole
## pixels, so it can pulse, squash and stretch without scaling the sprite. The
## movement is a damped spring: however fast the moves come, it settles by itself.
## Its z_index is above Effects, so that no debris ever hides the player.

const TEXTURE := preload("res://assets/selector2.png")
const CORNER := Vector2(24, 24)
const MOVE_TIME := 0.08
const SPRING := 900.0
const DAMPING := 34.0
const MAX_SPREAD := 5.0
const GHOST_LIFE := 0.15
const SHRINK_TIME := 0.09
const PULSE_TIME := 0.9
const FOLDED := 9.0                   # corners this far in have closed the frame

var grid_pos: Vector2i = Vector2i.ZERO

var _tween: Tween
var _spread := Vector2.ZERO           # how far the corners are pushed out
var _spread_speed := Vector2.ZERO
var _fold := 0.0                      # 0 = open, 1 = closed to a point (teleport)
var _time := 0.0
var _ghosts: Array[Dictionary] = []   # {"at": global position, "left": seconds}
var _moving := false

@onready var glow: PointLight2D = $Glow


func _ready() -> void:
	glow.enabled = false


# --- Contract ----------------------------------------------------------------

func set_grid_pos(new_pos: Vector2i, play_plate: PlayPlate) -> void:
	_stop()
	grid_pos = new_pos
	global_position = _tile_center(new_pos, play_plate)
	_spread = Vector2.ZERO
	_spread_speed = Vector2.ZERO
	_ghosts.clear()
	queue_redraw()


func move_to_grid_pos(new_pos: Vector2i, play_plate: PlayPlate) -> void:
	_stop()
	grid_pos = new_pos
	var target := _tile_center(new_pos, play_plate)

	# Long along the way, narrow across it.
	var direction := (target - global_position).normalized().abs()
	_spread_speed += direction * 170.0 - Vector2(direction.y, direction.x) * 130.0

	_moving = true
	_tween = create_tween()
	_tween.tween_property(self, "global_position", target, MOVE_TIME) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_land.bind(direction))


## Shrinks away here and pops in there: portals and rewinds.
func teleport_to_grid_pos(new_pos: Vector2i, play_plate: PlayPlate) -> void:
	_stop()
	grid_pos = new_pos
	_tween = create_tween()
	_tween.tween_property(self, "_fold", 1.0, SHRINK_TIME)
	_tween.tween_callback(_arrive.bind(_tile_center(new_pos, play_plate)))


## A small kick outwards.
func apply_step() -> void:
	_spread_speed += Vector2(60, 60)


# --- For Effects -------------------------------------------------------------

## 0 = the room is lit, 1 = dark: a small light shows the plates around the player.
func set_light(dark: float) -> void:
	glow.enabled = dark > 0.0
	glow.energy = 0.65 * clampf(dark, 0.0, 1.0)


# --- Internals ---------------------------------------------------------------

func _tile_center(pos: Vector2i, play_plate: PlayPlate) -> Vector2:
	return play_plate.to_global(play_plate.grid_to_local(pos) + Vector2.ONE * PlayPlate.TILE_SIZE * 0.5)


## Ends whatever is running and leaves an open frame behind.
func _stop() -> void:
	if _tween:
		_tween.kill()
	_tween = null
	_moving = false
	_fold = 0.0


func _land(direction: Vector2) -> void:
	_moving = false
	# Squash against the edge of the new plate.
	_spread_speed += Vector2(direction.y, direction.x) * 110.0 - direction * 90.0


func _arrive(target: Vector2) -> void:
	_ghosts.clear()
	global_position = target
	_fold = 0.0
	_spread = Vector2(-FOLDED, -FOLDED)
	_spread_speed = Vector2(260, 260)


func _process(delta: float) -> void:
	_time += delta
	# Small steps keep the spring stable when a frame takes long.
	var left := minf(delta, 0.1)
	while left > 0.0:
		var step := minf(left, 1.0 / 120.0)
		left -= step
		_spread_speed += (-_spread * SPRING - _spread_speed * DAMPING) * step
		_spread += _spread_speed * step
	_spread = _spread.clamp(Vector2(-FOLDED, -FOLDED), Vector2(MAX_SPREAD, MAX_SPREAD))

	for i in range(_ghosts.size() - 1, -1, -1):
		_ghosts[i].left -= delta
		if _ghosts[i].left <= 0.0:
			_ghosts.remove_at(i)
	if _moving and (_ghosts.is_empty() or _ghosts[-1].at.distance_to(global_position) > 3.0):
		_ghosts.append({"at": global_position, "left": GHOST_LIFE})
	queue_redraw()


func _draw() -> void:
	for ghost in _ghosts:
		var strength: float = ghost.left / GHOST_LIFE
		var alpha := 0.55 if strength > 0.66 else (0.35 if strength > 0.33 else 0.18)
		_draw_frame(ghost.at, _spread - Vector2.ONE, Color(1, 1, 1, alpha))

	# The pulse is one pixel, and quiet while something else is going on.
	var pulse := 1.0 if fmod(_time, PULSE_TIME) > PULSE_TIME * 0.5 and not _moving else 0.0
	var spread := _spread + Vector2(pulse, pulse) - Vector2(FOLDED, FOLDED) * _fold
	if _fold < 0.95:
		_draw_frame(global_position, spread, Color.WHITE)


func _draw_frame(at: Vector2, spread: Vector2, color: Color) -> void:
	var out := spread.round()
	var center := at.round() - global_position
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var push := (corner * 2.0 - Vector2.ONE) * out
		draw_texture_rect_region(TEXTURE, Rect2(center - CORNER + corner * CORNER + push, CORNER),
				Rect2(corner * CORNER, CORNER), color)
