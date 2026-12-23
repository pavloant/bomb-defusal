class_name Bomb
extends Node2D
## The bomb: a burning fuse (the timer) and a ball with a face.
## See docs/DESIGN.md for the contract.

signal bomb_exploded

const BALL_TEXTURE := preload("res://assets/bomb.png")
const FUSE_LENGTH := 96               # pixels
const REGROW_SPEED := 2.4             # full fuses per second, when time comes back
const FLICKER_RATE := 13.0
const HOP: Array[float] = [-2.0, -5.0, -7.0, -7.0, -5.0, -2.0, 0.0, 0.0, -2.0, -3.0, -3.0, -2.0, 0.0]

enum Mood { ARMED, BURNING, STOPPED, DEFUSED, EXPLODED }

var duration: float = 0.0
var time_left: float = 0.0
var running: bool = false
var burn_rate: float = 1.0

var _mood := Mood.ARMED
var _mood_time := 0.0
var _shown_ratio := 1.0               # the fuse on screen; lags behind only when time is added
var _dark := 0.0                      # how much of a light source the flame has to be
var _frost := 0.0
var _panic := 0.0                    # follows the fuse, never jumps
var _flicker_step := -1

@onready var fuse_bar: TextureProgressBar = $FuseBar
@onready var fuse_fire: CPUParticles2D = $FuseBar/FuseFire
@onready var fuse_rush: CPUParticles2D = $FuseBar/FuseRush
@onready var fuse_smoke: CPUParticles2D = $FuseBar/FuseSmoke
@onready var flame: FuseFlame = $FuseBar/Flame
@onready var flame_glow: PointLight2D = $FuseBar/Glow
@onready var flame_light: PointLight2D = $FuseBar/Light
@onready var ball: Sprite2D = $BombSprite
@onready var face: BombFace = $Face
@onready var _ball_rest: Vector2 = ball.position
@onready var _heat_shader: ShaderMaterial = ball.material

@onready var _light_textures: Array[Texture2D] = [
	preload("res://scenes/effects/light_0.png"),
	preload("res://scenes/effects/light_1.png"),
	preload("res://scenes/effects/light_2.png")]


func _ready() -> void:
	fuse_bar.min_value = 0
	fuse_bar.max_value = FUSE_LENGTH
	fuse_bar.step = 1
	_reset_look()


# --- Contract ----------------------------------------------------------------

## Full fuse, not burning yet.
func arm(seconds: float) -> void:
	duration = maxf(0.001, seconds)
	time_left = duration
	burn_rate = 1.0
	running = false
	_reset_look()


func light_fuse() -> void:
	running = true
	_set_mood(Mood.BURNING)
	face.startle()


func set_bomb_timer(seconds: float) -> void:
	arm(seconds)
	light_fuse()


func stop_bomb() -> void:
	running = false
	burn_rate = 1.0
	if _mood == Mood.BURNING:
		_set_mood(Mood.STOPPED)


## Clamped to `duration`; negative takes time away.
func add_time(seconds: float) -> void:
	time_left = clampf(time_left + seconds, 0.0, duration)


## The fuse races to zero in `seconds` (never slower than normal).
func burn_out(seconds: float) -> void:
	burn_rate = maxf(1.0, time_left / maxf(0.001, seconds))


## Cancels burn_out() and burns normally again from `new_time_left`.
func restore_time(new_time_left: float) -> void:
	burn_rate = 1.0
	time_left = clampf(new_time_left, 0.0, duration)


## 1 = full fuse, 0 = boom.
func get_ratio() -> float:
	return time_left / duration if duration > 0.0 else 1.0


func look_at_point(global_pos: Vector2) -> void:
	face.look_target = global_pos


func play_defused() -> void:
	running = false
	burn_rate = 1.0
	_set_mood(Mood.DEFUSED)


func play_exploded() -> void:
	running = false
	burn_rate = 1.0
	_set_mood(Mood.EXPLODED)


# --- For Effects -------------------------------------------------------------

## Centre of the ball.
func get_ball_position() -> Vector2:
	return to_global(_ball_rest)


## The burning end of the fuse.
func get_flame_position() -> Vector2:
	return fuse_bar.global_position + flame.position


## 0 = the room is lit, 1 = dark: the flame turns into the main light.
func set_light(dark: float) -> void:
	_dark = clampf(dark, 0.0, 1.0)


## A splash of coolant: frost on the ball for a moment and a relieved face.
func chill() -> void:
	_frost = 1.0
	face.relax()


# --- Every frame -------------------------------------------------------------

func _process(delta: float) -> void:
	if running:
		time_left = maxf(0.0, time_left - delta * burn_rate)
	_mood_time += delta
	_update_fuse(delta)
	_update_ball(delta)
	_update_lights()
	if running and time_left <= 0.0:
		running = false
		bomb_exploded.emit()


func _is_racing() -> bool:
	return running and burn_rate > 1.05


## 0 = cool, 1 = seconds from the end.
func _get_panic() -> float:
	if _mood != Mood.BURNING:
		return 0.0
	var panic := smoothstep(0.35, 1.0, 1.0 - get_ratio())
	return maxf(panic, 0.8) if _is_racing() else panic


func _update_fuse(delta: float) -> void:
	var ratio := get_ratio()
	_shown_ratio = minf(ratio, _shown_ratio + delta * REGROW_SPEED)
	var rows := ceilf(_shown_ratio * FUSE_LENGTH)
	fuse_bar.value = rows
	var tip := Vector2(fuse_bar.size.x * 0.5, FUSE_LENGTH - rows)
	flame.position = tip
	fuse_fire.position = tip
	fuse_rush.position = tip
	fuse_smoke.position = tip + Vector2(0, -4)
	flame_glow.position = tip
	flame_light.position = tip

	var racing := _is_racing()
	flame.power = 0.0 if not running else (1.0 if racing else 0.35 + 0.25 * _get_panic())
	fuse_rush.emitting = racing


func _update_ball(delta: float) -> void:
	if _mood == Mood.EXPLODED:
		return
	_panic = move_toward(_panic, _get_panic(), delta * 1.6)
	var panic := _panic
	var offset := Vector2.ZERO
	var swell := 0.0
	if panic > 0.4:
		# Shivers in whole pixels, more often as the end comes closer.
		if randf() < panic * 0.75:
			offset.x = randi_range(-1, 1)
			if panic > 0.8:
				offset.y = randi_range(-1, 0)
		swell = floorf(remap(panic, 0.4, 1.0, 0.0, 3.99) + 0.6 * sin(_mood_time * lerpf(6.0, 17.0, panic)))
		swell = maxf(0.0, swell)
	elif _mood == Mood.DEFUSED:
		var frame := int(_mood_time * 22.0) - 3
		if frame >= 0 and frame < HOP.size():
			offset.y = HOP[frame]

	# Growing by whole pixels on each side keeps the sprite on the grid.
	var texture_size := BALL_TEXTURE.get_size()
	ball.scale = (texture_size + Vector2(swell, swell) * 2.0) / texture_size
	ball.position = _ball_rest + offset + Vector2(0, -swell)
	face.position = ball.position
	face.panic = panic
	face.flame_target = get_flame_position()
	face.watch_flame = _is_racing()

	_frost = maxf(0.0, _frost - delta * 0.8)
	var pulse := 0.12 * sin(_mood_time * lerpf(5.0, 15.0, panic)) * panic
	_heat_shader.set_shader_parameter(&"heat", clampf(smoothstep(0.25, 1.0, panic) + pulse, 0.0, 1.0))
	_heat_shader.set_shader_parameter(&"frost", ceilf(_frost * 5.0) / 5.0)


func _update_lights() -> void:
	flame_glow.enabled = running
	flame_light.enabled = running and _dark > 0.0
	if not running:
		return
	var step := int(_mood_time * FLICKER_RATE)
	if step != _flicker_step:
		_flicker_step = step
		# Now and then the flame ducks for one step.
		var dip := 0
		if Progress.flashes:
			dip = randi_range(0, 1) if randf() < 0.85 else 2
		flame_light.texture = _light_textures[dip]
		flame_light.energy = _dark * (1.1 - 0.07 * dip) * (1.25 if _is_racing() else 1.0)
		flame_glow.energy = 0.42 - 0.08 * dip


func _set_mood(mood: Mood) -> void:
	if mood == _mood:
		return
	_mood = mood
	_mood_time = 0.0
	var burning := mood == Mood.BURNING
	var visible_ball := mood != Mood.EXPLODED
	ball.visible = visible_ball
	face.visible = visible_ball
	fuse_bar.self_modulate.a = 1.0 if visible_ball else 0.0
	fuse_fire.emitting = burning
	fuse_smoke.emitting = burning
	if not burning:
		fuse_rush.emitting = false
		flame.power = 0.0
	face.awake = burning or mood == Mood.STOPPED
	face.happy = mood == Mood.DEFUSED


func _reset_look() -> void:
	_mood = Mood.STOPPED      # forces _set_mood() to apply everything
	_set_mood(Mood.ARMED)
	_shown_ratio = get_ratio()
	_frost = 0.0
	_panic = 0.0
	_dark = 0.0
	face.reset()
	_update_fuse(0.0)
	_update_ball(0.0)
	_update_lights()
