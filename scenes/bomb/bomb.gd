class_name Bomb
extends Node2D

signal bomb_exploded

@onready var fuse_bar: TextureProgressBar = $FuseBar
@onready var fuse_fire: CPUParticles2D = $FuseBar/FuseFire

# @export var default_duration: float = 10.0  # if Game doesn't override

var duration: float = 0.0
var time_left: float = 0.0
var running: bool = false
var burn_rate: float = 1.0


func _ready() -> void:
	fuse_bar.min_value = 0
	fuse_bar.max_value = 100
	fuse_bar.value = 100
	fuse_fire.emitting = false
	_update_fire_position()


## Full fuse, not burning yet.
func arm(seconds: float) -> void:
	duration = max(0.001, seconds)
	time_left = duration
	burn_rate = 1.0
	running = false
	fuse_bar.value = 100
	fuse_fire.emitting = false
	_update_fire_position()


func light_fuse() -> void:
	running = true
	fuse_fire.emitting = true


func set_bomb_timer(seconds: float) -> void:
	arm(seconds)
	light_fuse()


func add_time(seconds: float) -> void:
	time_left = clampf(time_left + seconds, 0.0, duration)


## The fuse races to zero in `seconds` (never slower than normal).
func burn_out(seconds: float) -> void:
	burn_rate = maxf(1.0, time_left / maxf(0.001, seconds))


func restore_time(new_time_left: float) -> void:
	burn_rate = 1.0
	time_left = clampf(new_time_left, 0.0, duration)


func get_ratio() -> float:
	return time_left / duration if duration > 0.0 else 1.0


func look_at_point(_global_pos: Vector2) -> void:
	pass


func play_defused() -> void:
	pass


func play_exploded() -> void:
	pass


func stop_bomb() -> void:
	running = false
	fuse_fire.emitting = false


func _process(delta: float) -> void:
	if not running:
		return

	if time_left <= 0.0:
		time_left = 0.0
		fuse_bar.value = fuse_bar.min_value
		_update_fire_position()
		fuse_fire.emitting = false
		running = false
		bomb_exploded.emit()
		return

	time_left -= delta * burn_rate
	if time_left < 0.0:
		time_left = 0.0

	var ratio := time_left / duration    # 1 → 0
	fuse_bar.value = ratio * fuse_bar.max_value

	_update_fire_position()


func _update_fire_position() -> void:
	var min_v := float(fuse_bar.min_value)
	var max_v := float(fuse_bar.max_value)
	var v = clamp(float(fuse_bar.value), min_v, max_v)

	var full_height := fuse_bar.size.y
	var t = (v - min_v) / max(0.0001, (max_v - min_v))  # normalized 0..1

	var tip_y = full_height * (1.0 - t)
	var tip_x := fuse_bar.size.x / 2.0

	fuse_fire.position = Vector2(tip_x, tip_y)
