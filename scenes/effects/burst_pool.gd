class_name BurstPool
extends Node2D
## Reusable one-shot CPUParticles2D bursts of square pixels.
## Colour ramps are constant-interpolated, so a particle changes in steps.

enum Kind { DUST, PUFF, SPARK, FLARE, STEAM, SMOKE, FIRE, EMBER, CHIP }

const HEAT_RAMP: Array[Color] = [
	Color(1, 1, 0.94), Color(1, 0.84, 0.45), Color(0.96, 0.52, 0.16),
	Color(0.78, 0.25, 0.11), Color(0.36, 0.13, 0.09)]

var _pools: Dictionary = {}     # Kind -> Array[CPUParticles2D]
var _next: Dictionary = {}      # Kind -> int
var _rising: Dictionary = {}    # kinds that go up unless told otherwise
var _unshaded := CanvasItemMaterial.new()


func _ready() -> void:
	_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	var dust: Array[Color] = [Color(0.78, 0.76, 0.74, 0.9), Color(0.68, 0.65, 0.64, 0.7), Color(0.6, 0.57, 0.56, 0.4)]
	var puff: Array[Color] = [Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.35)]
	var steam: Array[Color] = [Color(0.95, 0.97, 1, 0.9), Color(0.83, 0.85, 0.88, 0.7), Color(0.7, 0.68, 0.69, 0.4)]
	var smoke: Array[Color] = [
		Color(0.2, 0.17, 0.16, 0.95), Color(0.31, 0.27, 0.26, 0.9),
		Color(0.45, 0.41, 0.4, 0.75), Color(0.55, 0.51, 0.5, 0.4)]

	_add(Kind.DUST, 24, {"amount": 9, "life": 0.5, "speed": Vector2(26, 62), "size": Vector2(1, 2.6),
			"radius": 6.0, "ramp": dust, "damping": 85.0})
	_add(Kind.PUFF, 8, {"amount": 10, "life": 0.34, "speed": Vector2(40, 95), "size": Vector2(1, 2.2),
			"radius": 9.0, "rim": true, "ramp": puff, "damping": 140.0, "unshaded": true})
	_add(Kind.SPARK, 8, {"amount": 12, "life": 0.4, "speed": Vector2(50, 120), "size": Vector2(1, 1.4),
			"radius": 1.0, "ramp": HEAT_RAMP, "damping": 60.0, "gravity": 160.0, "unshaded": true})
	_add(Kind.FLARE, 3, {"amount": 44, "life": 0.7, "speed": Vector2(60, 190), "size": Vector2(1, 2.4),
			"radius": 2.0, "ramp": HEAT_RAMP, "damping": 130.0, "gravity": 90.0, "unshaded": true})
	_add(Kind.STEAM, 14, {"amount": 9, "life": 0.8, "speed": Vector2(26, 62), "size": Vector2(2, 5),
			"radius": 4.0, "ramp": steam, "damping": 30.0, "gravity": -12.0, "shrink": true, "rising": true})
	_add(Kind.SMOKE, 22, {"amount": 12, "life": 2.6, "speed": Vector2(34, 84), "size": Vector2(4, 10),
			"radius": 8.0, "ramp": smoke, "damping": 20.0, "gravity": -14.0, "shrink": true, "rising": true})
	_add(Kind.FIRE, 2, {"amount": 90, "life": 0.75, "speed": Vector2(60, 300), "size": Vector2(3, 8),
			"radius": 12.0, "ramp": HEAT_RAMP, "damping": 330.0, "gravity": -30.0, "shrink": true, "unshaded": true})
	_add(Kind.EMBER, 2, {"amount": 70, "life": 1.7, "speed": Vector2(70, 260), "size": Vector2(1, 2.2),
			"radius": 10.0, "ramp": HEAT_RAMP, "damping": 110.0, "gravity": 60.0, "unshaded": true})
	_add(Kind.CHIP, 8, {"amount": 6, "life": 0.34, "speed": Vector2(60, 125), "size": Vector2(1, 2.4),
			"radius": 1.0, "ramp": puff, "damping": 130.0, "unshaded": true})


## `direction` zero = all around; otherwise a cone of `spread` degrees.
func burst(kind: Kind, at: Vector2, color := Color.WHITE, direction := Vector2.ZERO, spread := 40.0) -> CPUParticles2D:
	var nodes: Array = _pools[kind]
	var index: int = _next[kind]
	_next[kind] = (index + 1) % nodes.size()
	var particles: CPUParticles2D = nodes[index]
	particles.position = at.round()
	particles.color = color
	if direction == Vector2.ZERO:
		particles.direction = Vector2.UP
		particles.spread = 38.0 if _rising.has(kind) else 180.0
	else:
		particles.direction = direction
		particles.spread = spread
	particles.modulate = Color.WHITE
	particles.show()
	particles.restart()
	return particles


func clear() -> void:
	for nodes: Array in _pools.values():
		for particles: CPUParticles2D in nodes:
			particles.restart()
			particles.emitting = false
			particles.hide()


## Draws every kind once, all but invisible, so that its shader is compiled.
func warm_up(at: Vector2) -> void:
	for kind: Kind in _pools:
		burst(kind, at).modulate.a = 0.01


static func make_ramp(colors: Array[Color]) -> Gradient:
	var gradient := Gradient.new()
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offsets := PackedFloat32Array()
	for i in colors.size():
		offsets.append(float(i) / colors.size())
	gradient.offsets = offsets
	gradient.colors = PackedColorArray(colors)
	return gradient


func _add(kind: Kind, copies: int, setup: Dictionary) -> void:
	var ramp := make_ramp(setup.ramp)
	if setup.get("rising", false):
		_rising[kind] = true
	var shrink: Curve = null
	if setup.get("shrink", false):
		shrink = Curve.new()
		shrink.add_point(Vector2(0.0, 0.6))
		shrink.add_point(Vector2(0.25, 1.0))
		shrink.add_point(Vector2(1.0, 0.35))

	var nodes: Array[CPUParticles2D] = []
	for i in copies:
		var particles := CPUParticles2D.new()
		particles.emitting = false
		particles.one_shot = true
		particles.explosiveness = 0.95
		particles.amount = setup.amount
		particles.lifetime = setup.life
		particles.lifetime_randomness = 0.55
		# From the rim only: the number on the plate stays readable.
		particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE if setup.get("rim", false) \
				else CPUParticles2D.EMISSION_SHAPE_SPHERE
		particles.emission_sphere_radius = setup.radius
		particles.initial_velocity_min = setup.speed.x
		particles.initial_velocity_max = setup.speed.y
		particles.damping_min = setup.damping * 0.7
		particles.damping_max = setup.damping
		particles.gravity = Vector2(0.0, setup.get("gravity", 0.0))
		particles.scale_amount_min = setup.size.x
		particles.scale_amount_max = setup.size.y
		particles.scale_amount_curve = shrink
		particles.color_ramp = ramp
		particles.hide()
		if setup.get("unshaded", false):
			particles.material = _unshaded
		add_child(particles)
		nodes.append(particles)
	_pools[kind] = nodes
	_next[kind] = 0
