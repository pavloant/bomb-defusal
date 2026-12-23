class_name BombFace
extends Node2D
## Pixel eyes. The origin is the centre of the ball.

const WHITE := Color(0.83, 0.85, 0.88)
const SHADE := Color(0.57, 0.545, 0.55)
const PUPIL := Color(0.055, 0.05, 0.04)
const LID := Color(0.14, 0.13, 0.1)
const SWEAT := Color(0.75, 0.88, 0.95)
const EYE_X := 7.0
const EYE_Y := 1.0
const BLINK_TIME := 0.13

var look_target := Vector2.INF
var flame_target := Vector2.ZERO
var watch_flame := false        # stares at the racing fuse
var panic := 0.0
var awake := false              # false = dozing until the fuse is lit
var happy := false

var _time := 0.0
var _blink := 0.0               # seconds left of the current blink
var _next_blink := 2.0
var _glance := 0.0              # seconds left of a look at the flame
var _next_glance := 3.0
var _relief := 0.0
var _gaze := Vector2.ZERO       # -1..1
var _gaze_drawn := Vector2.ZERO
var _jitter := Vector2.ZERO


func reset() -> void:
	awake = false
	happy = false
	watch_flame = false
	panic = 0.0
	_blink = 0.0
	_glance = 0.0
	_relief = 0.0
	_gaze = Vector2.ZERO
	queue_redraw()


## Wide awake, staring at the flame that has just been lit.
func startle() -> void:
	_glance = 0.7
	_blink = 0.0


func relax() -> void:
	_relief = 0.7


func _process(delta: float) -> void:
	_time += delta
	_blink = maxf(0.0, _blink - delta)
	_glance = maxf(0.0, _glance - delta)
	_relief = maxf(0.0, _relief - delta)

	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink = BLINK_TIME
		# Sometimes twice in a row; faster when nervous.
		_next_blink = 0.25 if randf() < 0.2 else randf_range(1.6, 4.2) * lerpf(1.0, 0.45, panic)
	_next_glance -= delta
	if _next_glance <= 0.0:
		_glance = randf_range(0.35, 0.7)
		_next_glance = randf_range(3.5, 6.5) * lerpf(1.0, 0.35, panic)

	var target := look_target
	if awake and (watch_flame or _glance > 0.0):
		target = flame_target
	var wanted := Vector2(0, 0.4)
	if awake and target != Vector2.INF:
		wanted = ((target - global_position) / 40.0).limit_length(1.0)
	_gaze = _gaze.lerp(wanted, 1.0 - exp(-delta * 16.0))
	_jitter = Vector2(randi_range(-1, 1), 0) if panic > 0.7 and randf() < 0.3 else Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	if happy or _relief > 0.0:
		_draw_happy()
		return
	for side: float in [-1.0, 1.0]:
		_draw_eye(Vector2(side * EYE_X, EYE_Y), side)
	if panic > 0.55:
		_draw_sweat()


func _draw_eye(at: Vector2, side: float) -> void:
	var half := Vector2(4, 5)
	if panic > 0.6:
		half = Vector2(5, 6)
	var lid := 0.0                                # rows covered from above
	if not awake:
		lid = 6.0 + (1.0 if sin(_time * 1.6) > 0.3 else 0.0)
	elif panic < 0.3 and _glance <= 0.0:
		lid = 2.0
	if _blink > 0.0:
		lid = half.y * 2.0 - (2.0 if _blink < BLINK_TIME * 0.75 else 5.0)

	var top := at.y - half.y + lid
	var bottom := at.y + half.y
	# Dark socket first, so that the white reads on a red-hot or frosted ball too.
	draw_rect(Rect2(at.x - half.x - 1, top, half.x * 2 + 2, bottom - top), LID)
	draw_rect(Rect2(at.x - half.x, top - 1, half.x * 2, bottom - top + 2), LID)
	if lid > 0.0:
		draw_rect(Rect2(at.x - half.x, top - 1, half.x * 2, 1), SHADE)
	var rows := bottom - top
	draw_rect(Rect2(at.x - half.x + 1, top, half.x * 2 - 2, rows), WHITE)
	if rows > 2.0:
		draw_rect(Rect2(at.x - half.x, top + (0.0 if lid > 0.0 else 1.0), half.x * 2,
				rows - (1.0 if lid > 0.0 else 2.0)), WHITE)

	# Fear makes small pupils.
	var pupil := 4.0 if panic < 0.35 else (3.0 if panic < 0.7 else 2.0)
	if rows >= 3.0:
		var reach := Vector2(half.x - pupil * 0.5 - 1.0, half.y - pupil * 0.5 - 1.0)
		var center := at + (_gaze * reach + _jitter).round()
		var box := Rect2((center - Vector2(pupil, pupil) * 0.5).round(), Vector2(pupil, pupil))
		box = box.intersection(Rect2(at.x - half.x, top, half.x * 2, rows))
		if box.has_area():
			draw_rect(box, PUPIL)
			if pupil >= 3.0 and box.size.y >= 3.0:
				draw_rect(Rect2(box.position, Vector2.ONE), WHITE)

	# Worried brows: high in the middle, low outside.
	if panic > 0.45:
		var lift := 3.0 if panic > 0.7 else 2.0
		for i in 3:
			var x := at.x + side * (i * 3.0 - 4.0)
			draw_rect(Rect2(minf(x, x + side * 3.0), at.y - half.y - lift - 2.0 + i, 3, 2), SHADE)


func _draw_happy() -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * EYE_X
		draw_rect(Rect2(x - 5, EYE_Y - 2, 10, 5), LID)
		draw_rect(Rect2(x - 4, EYE_Y - 4, 8, 7), LID)
		draw_rect(Rect2(x - 2, EYE_Y - 3, 4, 2), WHITE)
		draw_rect(Rect2(x - 3, EYE_Y - 2, 2, 2), WHITE)
		draw_rect(Rect2(x + 1, EYE_Y - 2, 2, 2), WHITE)
		draw_rect(Rect2(x - 4, EYE_Y - 1, 2, 3), WHITE)
		draw_rect(Rect2(x + 2, EYE_Y - 1, 2, 3), WHITE)
	# A small smile.
	draw_rect(Rect2(-3, EYE_Y + 7, 6, 1), WHITE)
	draw_rect(Rect2(-4, EYE_Y + 6, 1, 1), WHITE)
	draw_rect(Rect2(3, EYE_Y + 6, 1, 1), WHITE)


func _draw_sweat() -> void:
	for i in 2:
		var t := fmod(_time * (1.1 + 0.25 * i) + i * 0.5, 1.0)
		if t > 0.8:
			continue
		var side := -1.0 if i == 0 else 1.0
		var at := Vector2(side * (17.0 + t * 3.0), roundf(-13.0 + t * t * 26.0))
		draw_rect(Rect2(roundf(at.x), at.y, 1, 1), SWEAT)
		draw_rect(Rect2(roundf(at.x) - 1, at.y + 1, 2, 2), SWEAT)
