extends Node2D

signal bomb_exploded

@onready var fuse_bar: TextureProgressBar = $FuseBar
@onready var fuse_fire: CPUParticles2D = $FuseBar/FuseFire

# @export var default_duration: float = 10.0  # if Game doesn't override

var duration: float = 0.0
var time_left: float = 0.0
var running: bool = false


func _ready() -> void:
	fuse_bar.min_value = 0
	fuse_bar.max_value = 100
	fuse_bar.value = 100
	fuse_fire.emitting = false
	_update_fire_position()


func set_bomb_timer(seconds: float) -> void:
	duration = max(0.001, seconds)
	time_left = duration
	running = true

	# reset visuals
	fuse_bar.value = 100
	fuse_fire.emitting = true
	_update_fire_position()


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

	time_left -= delta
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
