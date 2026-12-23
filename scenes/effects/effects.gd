class_name Effects
extends Node2D
## Every visual effect of the Game scene. Purely visual: no sound, no game state.
##
## All positions are global. Plate positions are the CENTRE of the tile.
## `bomb_pos` may be any point of the bomb: when a Bomb is in the tree the effects
## start from the centre of its ball.
##
## The full-screen passes live on CanvasLayer 5, above the board and below the HUD.
## Shake moves the root canvas by whole pixels, so no Camera2D is needed.

## Seconds the coolant droplets need to reach the bomb.
const COOLANT_TIME := 0.55

const PORTAL_COLORS: Array[Color] = [Color(0.95, 0.88, 1), Color(0.7, 0.46, 0.96), Color(0.38, 0.22, 0.6)]
const COOLANT_COLOR := Color(0.72, 0.9, 1)
const BLOCKED_COLOR := Color(1, 0.84, 0.45)

const ROOM_LIT := Color.WHITE
const ROOM_DANGER := Color(0.52, 0.46, 0.48)
const ROOM_BURNT := Color(0.5, 0.44, 0.44)

const TREMBLE_FROM := 0.7
const WAVE_SPEED := 430.0             # px/s, the shockwave and the plates it takes along
const WAVE_TIME := 0.75
const FIREBALL_TIME := 1.15
const SHAKE_TIME := 1.0
const HIT_STOP_TIME := 0.085
const HIT_STOP_SCALE := 0.05
const REWIND_TIME := 0.42
const PLATE_CHUNK_BUDGET := 440
const WARM_UP_FRAMES := 3

enum State { PLAYING, EXPLODED, DEFUSED }

var _state := State.PLAYING
var _time := 0.0

var _danger := 0.0
var _danger_target := 0.0
var _beat := 0.0                      # heartbeat phase, 0..1

var _shake_left := 0.0
var _shake_length := 1.0
var _shake_power := 0.0
var _shake_tick := 0.0
var _shake_offset := Vector2.ZERO

var _hit_stop_id := 0
var _hit_stopped := false

var _blast_pos := Vector2.ZERO
var _blast_time := 0.0                # stops during the hit-stop
var _impact_time := 0.0               # real time, runs through the hit-stop
var _doomed: Array[Dictionary] = []   # plates the shockwave has not reached yet
var _hidden: Array[Node2D] = []       # nodes hidden here, shown again by reset()
var _smoke_timer := 0.0

var _rewind_time := 0.0
var _steam_left := 0
var _steam_timer := 0.0
var _path_spark_timer := 0.0
var _drops_landed := 0
var _warm_frames := 0

@onready var room: CanvasModulate = $Room
@onready var blast_light: PointLight2D = $BlastLight
@onready var scorch: ColorRect = $Scorch
@onready var fireball: ColorRect = $Fireball
@onready var debris: Debris = $Debris
@onready var strokes: Strokes = $Strokes
@onready var bursts: BurstPool = $Bursts
@onready var ash: GPUParticles2D = $Ash
@onready var embers: GPUParticles2D = $Embers
@onready var vignette: ColorRect = $ScreenFx/Vignette
@onready var warp: ColorRect = $ScreenFx/Warp
@onready var tape: ColorRect = $ScreenFx/Tape
@onready var flash: ColorRect = $ScreenFx/Flash

@onready var _blast_textures: Array[Texture2D] = [
	preload("res://scenes/effects/light_0.png"),
	preload("res://scenes/effects/light_1.png"),
	preload("res://scenes/effects/light_2.png")]


func _ready() -> void:
	strokes.droplet_landed.connect(_on_droplet_landed)
	strokes.path_finished.connect(_on_path_finished)
	reset()
	_start_warm_up()


func _exit_tree() -> void:
	_end_hit_stop(_hit_stop_id)
	_set_shake_offset(Vector2.ZERO)


# --- Plates ------------------------------------------------------------------

func plate_landed(pos: Vector2) -> void:
	bursts.burst(BurstPool.Kind.DUST, pos + Vector2(0, 5))


## Hotter for lower remaining values.
func plate_stepped(pos: Vector2, value_left: int) -> void:
	var color := _heat_color(value_left)
	bursts.burst(BurstPool.Kind.PUFF, pos, color)
	strokes.square(pos, color)
	if value_left <= 1:
		bursts.burst(BurstPool.Kind.SPARK, pos)


func plate_cleared(pos: Vector2, texture: Texture2D) -> void:
	bursts.burst(BurstPool.Kind.DUST, pos)
	strokes.square(pos, _heat_color(0), 8.0, 14.0, 0.2)
	if texture != null:
		debris.shatter(texture, pos, pos + Vector2(0, 3), 62.0, {"lift": 120.0, "life": 0.75, "heat": 0.3})


static func _heat_color(value_left: int) -> Color:
	match value_left:
		0: return Color(1, 0.42, 0.18)
		1: return Color(1, 0.67, 0.27)
		2: return Color(1, 0.88, 0.58)
		_: return Color(0.93, 0.92, 0.9)


# --- Moves -------------------------------------------------------------------

func portal_jump(from: Vector2, to: Vector2) -> void:
	strokes.streak(from, to, PORTAL_COLORS, 0.24)
	# The way in falls together, the way out bursts open a moment later.
	strokes.ring(from, PORTAL_COLORS[0], 17.0, 2.0, 0.2)
	strokes.ring(from, PORTAL_COLORS[1], 23.0, 4.0, 0.26)
	strokes.ring(to, PORTAL_COLORS[0], 3.0, 19.0, 0.3, 0.1)
	strokes.ring(to, PORTAL_COLORS[1], 2.0, 13.0, 0.3, 0.16)
	bursts.burst(BurstPool.Kind.PUFF, from, PORTAL_COLORS[1])
	bursts.burst(BurstPool.Kind.PUFF, to, PORTAL_COLORS[0])
	bursts.burst(BurstPool.Kind.CHIP, to, PORTAL_COLORS[1])


func coolant_released(from: Vector2, bomb_pos: Vector2) -> void:
	_drops_landed = 0
	strokes.ring(from, COOLANT_COLOR, 3.0, 16.0, 0.28)
	bursts.burst(BurstPool.Kind.PUFF, from, COOLANT_COLOR)
	strokes.droplets(from, _ball_center(bomb_pos), 16, COOLANT_TIME)


func _on_droplet_landed(at: Vector2) -> void:
	_drops_landed += 1
	if _drops_landed % 2 == 1:
		bursts.burst(BurstPool.Kind.STEAM, at)
	if _drops_landed == 1:
		var bomb := _find_bomb()
		if bomb != null:
			bomb.chill()


func move_blocked(pos: Vector2, dir: Vector2i) -> void:
	var direction := Vector2(dir)
	strokes.nudge(pos, direction, BLOCKED_COLOR)
	bursts.burst(BurstPool.Kind.CHIP, pos + direction * 9.0, BLOCKED_COLOR, -direction, 75.0)


func stuck_warning(pos: Vector2) -> void:
	strokes.warning(pos, not Progress.flashes)
	strokes.square(pos, Strokes.WARNING_COLOR, 10.0, 30.0, 0.32, 0.0, true)
	strokes.square(pos, Strokes.WARNING_COLOR, 10.0, 46.0, 0.42, 0.09, true)
	bursts.burst(BurstPool.Kind.SPARK, pos)
	_shake(3.0, 0.3)


func rewind() -> void:
	_rewind_time = REWIND_TIME


# --- Danger ------------------------------------------------------------------

## 0 = calm, 1 = about to blow. Called every frame while the fuse burns.
func set_danger(amount: float) -> void:
	if _state == State.PLAYING:
		_danger_target = clampf(amount, 0.0, 1.0)


# --- Endings -----------------------------------------------------------------

## `plates`: any Node2D with a Sprite2D in it. Each one bursts and is hidden when
## the shockwave reaches it.
func explode(bomb_pos: Vector2, plates: Array[Node2D]) -> void:
	reset()
	_state = State.EXPLODED
	_blast_pos = _ball_center(bomb_pos).round()
	_blast_time = 0.0
	_impact_time = 0.0
	_smoke_timer = 0.12

	var bomb := _find_bomb()
	if bomb != null:
		bomb.play_exploded()
		debris.shatter(Bomb.BALL_TEXTURE, _blast_pos, _blast_pos + Vector2(0, 8), 175.0,
				{"lift": 190.0, "life": 2.1, "heat": 1.0, "floor_y": _blast_pos.y + 24.0})

	for plate in plates:
		if is_instance_valid(plate) and plate.is_visible_in_tree():
			var center := _center_of(plate)
			_doomed.append({"node": plate, "center": center, "distance": center.distance_to(_blast_pos)})

	fireball.position = _blast_pos - fireball.size * 0.5
	(fireball.material as ShaderMaterial).set_shader_parameter(&"seed", randf() * 40.0)
	scorch.position = (_blast_pos + Vector2(0, 19) - scorch.size * 0.5).round()
	blast_light.position = _blast_pos

	bursts.burst(BurstPool.Kind.FIRE, _blast_pos)
	bursts.burst(BurstPool.Kind.EMBER, _blast_pos)
	bursts.burst(BurstPool.Kind.EMBER, _blast_pos, Color.WHITE, Vector2.UP, 70.0)
	bursts.burst(BurstPool.Kind.FLARE, _blast_pos)

	_shake(9.0, SHAKE_TIME)
	_hit_stop(HIT_STOP_TIME, HIT_STOP_SCALE)
	_update_explosion(0.0)


## `path`: centres of the walked tiles, start to goal.
func defused(bomb_pos: Vector2, path: PackedVector2Array) -> void:
	_state = State.DEFUSED
	_danger_target = 0.0
	_steam_left = 6
	_steam_timer = 0.0
	var bomb := _find_bomb()
	var fuse_pos := bomb.get_flame_position() if bomb != null else bomb_pos
	bursts.burst(BurstPool.Kind.SPARK, fuse_pos)
	if path.size() >= 2:
		strokes.run_path(path, clampf(0.25 + path.size() * 0.016, 0.35, 1.1))
	elif path.size() == 1:
		_on_path_finished(path[0])


func _on_path_finished(at: Vector2) -> void:
	bursts.burst(BurstPool.Kind.FLARE, at)
	bursts.burst(BurstPool.Kind.FLARE, at, Color.WHITE, Vector2.UP, 50.0)
	strokes.square(at, Strokes.PATH_WHITE, 8.0, 22.0, 0.35, 0.0, true)
	strokes.ring(at, Strokes.PATH_GOLD, 6.0, 34.0, 0.45, 0.05)
	strokes.ring(at, Strokes.PATH_AMBER, 4.0, 26.0, 0.45, 0.13)


## Clears everything left over from the previous bomb, at any moment.
func reset() -> void:
	_state = State.PLAYING
	_end_hit_stop(_hit_stop_id)
	_danger = 0.0
	_danger_target = 0.0
	_beat = 0.0
	_shake_left = 0.0
	_set_shake_offset(Vector2.ZERO)
	_rewind_time = 0.0
	_steam_left = 0
	_blast_time = 0.0

	_doomed.clear()
	for node in _hidden:
		if is_instance_valid(node):
			node.show()
	_hidden.clear()

	debris.clear()
	strokes.clear()
	bursts.clear()
	room.color = ROOM_LIT
	blast_light.enabled = false
	scorch.hide()
	fireball.hide()
	ash.hide()
	ash.emitting = false
	embers.hide()
	embers.emitting = false
	vignette.hide()
	warp.hide()
	tape.hide()
	flash.hide()
	_light_helpers(0.0)
	if _warm_frames > 0:
		_show_for_warm_up()


# --- Frame by frame ----------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if _warm_frames > 0:
		_warm_frames -= 1
		if _warm_frames == 0:
			_finish_warm_up()
		return
	_update_danger(delta)
	if _state == State.EXPLODED:
		_update_explosion(delta)
	elif _state == State.DEFUSED:
		_update_defused(delta)
	_update_tape(delta)
	_update_shake(delta)


func _update_danger(delta: float) -> void:
	_danger = move_toward(_danger, _danger_target, delta * 2.6)
	if _state == State.EXPLODED:
		return
	var dark := smoothstep(0.2, 1.0, _danger)
	room.color = ROOM_LIT.lerp(ROOM_DANGER, dark)
	_light_helpers(dark)

	# Two thumps per beat, faster and faster.
	var panic := smoothstep(TREMBLE_FROM - 0.05, 1.0, _danger)
	_beat = fmod(_beat + delta * lerpf(1.1, 2.6, panic), 1.0)
	var thump := maxf(1.0 - _beat * 4.0, 0.75 * (1.0 - absf(_beat - 0.3) * 6.0))
	var pulse := maxf(0.0, thump) if Progress.flashes else 0.4
	vignette.visible = panic > 0.0
	if vignette.visible:
		var amount := panic * 0.62 + pulse * 0.38 * minf(1.0, panic * 2.5)
		(vignette.material as ShaderMaterial).set_shader_parameter(&"amount", amount)


func _update_explosion(delta: float) -> void:
	_blast_time += delta
	_impact_time += delta / maxf(Engine.time_scale, 0.001)
	var t := _blast_time

	# White, then one black and white picture, then the flash drops in steps.
	var impact := false
	if Progress.flashes:
		var white := 0.0
		if _impact_time < 0.03:
			white = 1.0
		elif _impact_time < HIT_STOP_TIME:
			impact = true
		elif _impact_time < 0.12:
			white = 0.85
		elif _impact_time < 0.16:
			white = 0.5
		elif _impact_time < 0.21:
			white = 0.22
		flash.visible = white > 0.0
		flash.color.a = white

	var radius := 14.0 + WAVE_SPEED * t
	var weaker := clampf(1.0 - t / WAVE_TIME, 0.0, 1.0)
	warp.visible = weaker > 0.0
	if warp.visible:
		var shader := warp.material as ShaderMaterial
		shader.set_shader_parameter(&"center", _blast_pos + _shake_offset)
		shader.set_shader_parameter(&"radius", radius)
		shader.set_shader_parameter(&"width", 26.0 + 40.0 * (1.0 - weaker))
		shader.set_shader_parameter(&"strength", 15.0 * weaker)
		shader.set_shader_parameter(&"chroma", 4.0 * weaker * weaker)
		shader.set_shader_parameter(&"impact", 1.0 if impact else 0.0)

	for i in range(_doomed.size() - 1, -1, -1):
		if _doomed[i].distance <= radius:
			_blow_up(_doomed[i])
			_doomed.remove_at(i)

	var burn := t / FIREBALL_TIME
	fireball.visible = burn < 1.0
	if fireball.visible:
		(fireball.material as ShaderMaterial).set_shader_parameter(&"progress", burn)

	scorch.visible = true
	var smoulder := 0.34 + 0.06 * sin(_time * 3.1)
	var scorch_shader := scorch.material as ShaderMaterial
	scorch_shader.set_shader_parameter(&"glow", maxf(1.25 - t * 0.28, smoulder))
	scorch_shader.set_shader_parameter(&"clock", _time * 0.6)

	# The blast lights the room, then only the embers do.
	blast_light.enabled = true
	var flicker := int(_time * 11.0) if Progress.flashes else 0
	blast_light.texture = _blast_textures[(flicker ^ (flicker >> 1)) % 3]
	var energy := 2.4 if t < 0.12 else maxf(2.4 * exp(-(t - 0.12) * 2.6), 0.62)
	blast_light.energy = energy if Progress.flashes else minf(energy, 1.2)
	room.color = ROOM_LIT.lerp(ROOM_BURNT, clampf(floorf(t * 14.0) / 8.0, 0.0, 1.0))

	if t > 0.35 and not ash.visible:
		ash.show()
		ash.restart()
		embers.show()
		embers.restart()
	if ash.visible:
		# Fades in, in four steps.
		var density := clampf(floorf((t - 0.35) * 3.0) / 4.0, 0.0, 1.0)
		ash.modulate.a = density
		embers.modulate.a = density

	_smoke_timer -= delta
	if _smoke_timer <= 0.0:
		var spread := lerpf(34.0, 13.0, clampf(t / 1.6, 0.0, 1.0))
		bursts.burst(BurstPool.Kind.SMOKE, _blast_pos + Vector2(
				randf_range(-spread, spread), randf_range(-spread * 0.6, spread * 0.5) + minf(16.0, t * 14.0)))
		if t > 1.2 and randf() < 0.3:
			bursts.burst(BurstPool.Kind.SPARK, _blast_pos + Vector2(randf_range(-26.0, 26.0), 18.0),
					Color.WHITE, Vector2.UP, 45.0)
		_smoke_timer = 0.08 if t < 1.1 else (0.18 if t < 2.6 else 0.34)


func _blow_up(doomed: Dictionary) -> void:
	# The game may have freed the plate since.
	if not is_instance_valid(doomed.node):
		return
	var node: Node2D = doomed.node
	var texture := _texture_of(node)
	node.hide()
	_hidden.append(node)
	if texture == null:
		return
	var big := texture.get_width() == 16 and randf() < 0.3
	var share := minf(1.0, float(PLATE_CHUNK_BUDGET) / maxf(1.0, 16.0 * (_doomed.size() + _hidden.size())))
	var near := clampf(1.0 - doomed.distance / 260.0, 0.15, 1.0)
	var push: Vector2 = (doomed.center - _blast_pos).normalized() * lerpf(60.0, 230.0, near)
	debris.shatter(texture, doomed.center, doomed.center, 46.0, {
		"cell": 8 if big else 4, "share": 1.0 if big else share, "push": push,
		"lift": lerpf(110.0, 200.0, near), "life": 1.7, "heat": 0.75 * near})
	if randf() < 0.4:
		bursts.burst(BurstPool.Kind.DUST, doomed.center)


func _update_defused(delta: float) -> void:
	if _steam_left > 0:
		_steam_timer -= delta
		if _steam_timer <= 0.0:
			_steam_timer = 0.14
			_steam_left -= 1
			var bomb := _find_bomb()
			if bomb != null:
				bursts.burst(BurstPool.Kind.STEAM, bomb.get_flame_position() + Vector2(0, -2))
	if strokes.is_path_running():
		_path_spark_timer -= delta
		if _path_spark_timer <= 0.0:
			_path_spark_timer = 0.05
			bursts.burst(BurstPool.Kind.CHIP, strokes.get_path_head(), Strokes.PATH_GOLD)


func _update_tape(delta: float) -> void:
	if _rewind_time <= 0.0:
		return
	_rewind_time -= delta
	tape.visible = _rewind_time > 0.0
	if tape.visible:
		var left := _rewind_time / REWIND_TIME
		var amount := 1.0 if left > 0.45 else (0.6 if left > 0.2 else 0.25)
		var shader := tape.material as ShaderMaterial
		shader.set_shader_parameter(&"amount", amount)
		shader.set_shader_parameter(&"clock", _time)
		shader.set_shader_parameter(&"noise_level", 1.0 if Progress.flashes else 0.0)


# --- Shake and hit-stop ------------------------------------------------------

func _shake(power: float, seconds: float) -> void:
	_shake_power = power
	_shake_length = seconds
	_shake_left = seconds
	_shake_tick = 0.0


func _update_shake(delta: float) -> void:
	_shake_left = maxf(0.0, _shake_left - delta)
	_shake_tick -= delta
	if _shake_tick > 0.0 and _shake_left > 0.0:
		return
	if _shake_tick > 0.0 and _shake_offset == Vector2.ZERO:
		return
	if not Progress.screen_shake:
		_set_shake_offset(Vector2.ZERO)
		return

	var offset := Vector2.ZERO
	if _shake_left > 0.0:
		_shake_tick = 0.022
		var left := _shake_left / _shake_length
		var reach := maxf(1.0, _shake_power * left * left)
		offset = (Vector2.from_angle(randf() * TAU) * reach).round()
	elif _state == State.PLAYING and _danger > TREMBLE_FROM:
		# Danger: now and then the picture jumps by a single pixel.
		_shake_tick = 0.05
		if randf() < remap(_danger, TREMBLE_FROM, 1.0, 0.12, 0.6):
			offset = Vector2(randi_range(-1, 1), randi_range(-1, 1))
	_set_shake_offset(offset)


func _set_shake_offset(offset: Vector2) -> void:
	if offset == _shake_offset:
		return
	_shake_offset = offset
	get_viewport().canvas_transform = Transform2D(0.0, offset)


func _hit_stop(seconds: float, time_scale: float) -> void:
	_hit_stop_id += 1
	_hit_stopped = true
	Engine.time_scale = time_scale
	# Runs in real time and through a paused tree.
	get_tree().create_timer(seconds, true, false, true).timeout.connect(_end_hit_stop.bind(_hit_stop_id))


func _end_hit_stop(id: int) -> void:
	if _hit_stopped and id == _hit_stop_id:
		_hit_stopped = false
		Engine.time_scale = 1.0


# --- Helpers -----------------------------------------------------------------

func _find_bomb() -> Bomb:
	return get_tree().get_first_node_in_group(&"bomb") as Bomb


func _ball_center(fallback: Vector2) -> Vector2:
	var bomb := _find_bomb()
	return bomb.get_ball_position() if bomb != null else fallback


## The flame and the cursor become light sources as the room gets dark.
func _light_helpers(dark: float) -> void:
	var bomb := _find_bomb()
	if bomb != null:
		bomb.set_light(dark)
	var selector := get_tree().get_first_node_in_group(&"selector") as Selector
	if selector != null:
		selector.set_light(dark)


static func _sprite_of(node: Node2D) -> Sprite2D:
	if node is Sprite2D:
		return node
	for child in node.get_children():
		if child is Sprite2D:
			return child
	return null


static func _texture_of(node: Node2D) -> Texture2D:
	if node is Selector:
		return Selector.TEXTURE
	var sprite := _sprite_of(node)
	return sprite.texture if sprite != null else null


static func _center_of(node: Node2D) -> Vector2:
	var sprite := _sprite_of(node)
	if sprite == null or sprite.centered or sprite.texture == null:
		return node.global_position if sprite == null else sprite.global_position
	return sprite.to_global(sprite.texture.get_size() * 0.5)


# --- Warm-up -----------------------------------------------------------------
# Every shader is drawn for a few frames without a visible result, so that the
# browser compiles it now and not during the first explosion.

func _start_warm_up() -> void:
	for texture: Texture2D in [
			Bomb.BALL_TEXTURE, Selector.TEXTURE, preload("res://assets/number_plate.png"),
			preload("res://assets/start_plate.png"), preload("res://assets/goal_plate.png")]:
		debris.prepare(texture, 4)
		if texture.get_width() == 16:
			debris.prepare(texture, 8)
	_warm_frames = WARM_UP_FRAMES
	_show_for_warm_up()


func _show_for_warm_up() -> void:
	(warp.material as ShaderMaterial).set_shader_parameter(&"strength", 0.0)
	(warp.material as ShaderMaterial).set_shader_parameter(&"chroma", 0.0)
	(warp.material as ShaderMaterial).set_shader_parameter(&"impact", 0.0)
	(tape.material as ShaderMaterial).set_shader_parameter(&"amount", 0.0)
	(vignette.material as ShaderMaterial).set_shader_parameter(&"amount", 0.0)
	(fireball.material as ShaderMaterial).set_shader_parameter(&"progress", 1.0)
	for item: CanvasItem in [warp, tape, vignette, fireball]:
		item.show()
	for item: CanvasItem in [scorch, ash, embers]:
		item.modulate.a = 0.01
		item.show()
	ash.emitting = true
	embers.emitting = true
	blast_light.enabled = true
	blast_light.energy = 0.01
	bursts.warm_up(Vector2(128, 120))


func _finish_warm_up() -> void:
	for item: CanvasItem in [warp, tape, vignette, fireball, scorch, ash, embers]:
		item.hide()
	scorch.modulate.a = 1.0
	ash.emitting = false
	embers.emitting = false
	blast_light.enabled = false
	bursts.clear()
