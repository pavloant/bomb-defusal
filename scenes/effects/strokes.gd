class_name Strokes
extends Node2D
## Short-lived line work drawn pixel by pixel: rings, portal streaks, coolant
## droplets, warning brackets and the defused path. Colours step, never blend.

signal droplet_landed(at: Vector2)
signal path_finished(at: Vector2)

const TILE := 16.0
const PATH_WHITE := Color(1, 0.98, 0.9)
const PATH_GOLD := Color(1, 0.8, 0.36)
const PATH_AMBER := Color(0.9, 0.5, 0.18)
const WARNING_COLOR := Color(0.93, 0.2, 0.12)
const COOLANT := [Color(0.93, 0.98, 1), Color(0.62, 0.85, 0.96), Color(0.36, 0.62, 0.8)]

var _squares: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _nudges: Array[Dictionary] = []
var _streaks: Array[Dictionary] = []
var _droplets: Array[Dictionary] = []
var _warnings: Array[Dictionary] = []

var _path := PackedVector2Array()
var _path_lengths := PackedFloat32Array()   # distance from the start, per point
var _path_time := 0.0
var _path_duration := 0.0
var _path_done := false


func _ready() -> void:
	set_process(false)


func clear() -> void:
	_squares.clear()
	_rings.clear()
	_nudges.clear()
	_streaks.clear()
	_droplets.clear()
	_warnings.clear()
	_path = PackedVector2Array()
	_path_lengths = PackedFloat32Array()
	set_process(false)
	queue_redraw()


## Tile-shaped ring growing out of a plate.
func square(at: Vector2, color: Color, from := 7.0, to := 13.0, time := 0.22, delay := 0.0, bold := false) -> void:
	_squares.append({"at": at.round(), "color": color, "bold": bold, "from": from, "to": to, "time": time, "t": -delay})
	_start()


## Round one-pixel ring. A negative growth makes it collapse.
func ring(at: Vector2, color: Color, from: float, to: float, time := 0.3, delay := 0.0) -> void:
	_rings.append({"at": at.round(), "color": color, "from": from, "to": to, "time": time, "t": -delay})
	_start()


## A bar bumping against one edge of a tile.
func nudge(at: Vector2, direction: Vector2, color: Color) -> void:
	_nudges.append({"at": at.round(), "direction": direction, "color": color, "time": 0.2, "t": 0.0})
	_start()


func streak(from: Vector2, to: Vector2, colors: Array[Color], time := 0.2) -> void:
	_streaks.append({"from": from, "to": to, "colors": colors, "time": time, "t": 0.0})
	_start()


func droplets(from: Vector2, to: Vector2, count: int, time: float) -> void:
	for i in count:
		var side := randf_range(-9.0, 9.0)
		var peak := Vector2((from.x + to.x) * 0.5 + side, minf(from.y, to.y) - randf_range(60.0, 120.0))
		_droplets.append({
			"from": from + Vector2(randf_range(-5, 5), randf_range(-5, 5)), "peak": peak,
			"to": to + Vector2(randf_range(-13, 13), randf_range(-14, 4)),
			"time": time * randf_range(0.75, 1.0), "t": -0.02 * i, "big": randf() < 0.55})
	_start()


func warning(at: Vector2, steady: bool) -> void:
	_warnings.append({"at": at.round(), "t": 0.0, "time": 0.75, "steady": steady})
	_start()


## Runs a bright line along the walked path.
func run_path(path: PackedVector2Array, duration: float) -> void:
	_path = path
	_path_lengths = PackedFloat32Array([0.0])
	for i in range(1, path.size()):
		_path_lengths.append(_path_lengths[i - 1] + minf(path[i - 1].distance_to(path[i]), TILE * 2.0))
	_path_time = 0.0
	_path_duration = duration
	_path_done = false
	_start()


func _start() -> void:
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_advance(_squares, delta)
	_advance(_rings, delta)
	_advance(_nudges, delta)
	_advance(_streaks, delta)
	_advance(_warnings, delta)
	for i in range(_droplets.size() - 1, -1, -1):
		var drop := _droplets[i]
		drop.t += delta
		if drop.t >= drop.time:
			_droplets.remove_at(i)
			droplet_landed.emit(drop.to)
	if not _path.is_empty():
		_path_time += delta
		if not _path_done and _path_time >= _path_duration:
			_path_done = true
			path_finished.emit(_path[_path.size() - 1])
		if _path_time > _path_duration + 0.65:
			_path = PackedVector2Array()
	if _squares.is_empty() and _rings.is_empty() and _nudges.is_empty() and _streaks.is_empty() \
			and _droplets.is_empty() and _warnings.is_empty() and _path.is_empty():
		set_process(false)
	queue_redraw()


func _advance(list: Array[Dictionary], delta: float) -> void:
	for i in range(list.size() - 1, -1, -1):
		list[i].t += delta
		if list[i].t >= list[i].time:
			list.remove_at(i)


static func _ease_out(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)


## Opacity in three steps.
static func _fade(t: float) -> float:
	return 1.0 if t < 0.45 else (0.65 if t < 0.75 else 0.3)


func _draw() -> void:
	_draw_path()
	for s in _squares:
		if s.t >= 0.0:
			var t: float = s.t / s.time
			var half := roundf(lerpf(s.from, s.to, _ease_out(t)))
			_frame(s.at, half, 2.0 if s.bold and t < 0.35 else 1.0, Color(s.color, _fade(t)))
	for r in _rings:
		if r.t >= 0.0:
			var t: float = r.t / r.time
			_circle(r.at, roundf(lerpf(r.from, r.to, _ease_out(t))), Color(r.color, _fade(t)))
	for n in _nudges:
		var t: float = n.t / n.time
		var along: Vector2 = n.direction.abs()
		var size := along * 2.0 + along.orthogonal().abs() * (12.0 - 4.0 * roundf(t * 2.0))
		var out := 9.0 + (2.0 if t < 0.4 else 0.0)
		draw_rect(Rect2((n.at + n.direction * out - size * 0.5).round(), size), Color(n.color, _fade(t)))
	for s in _streaks:
		_draw_streak(s)
	for w in _warnings:
		_draw_warning(w)
	for d in _droplets:
		if d.t >= 0.0:
			_draw_droplet(d)


func _dot(at: Vector2, size: float, color: Color) -> void:
	draw_rect(Rect2((at - Vector2(size, size) * 0.5).round(), Vector2(size, size)), color)


func _frame(at: Vector2, half: float, thick: float, color: Color) -> void:
	var size := half * 2.0
	draw_rect(Rect2(at.x - half, at.y - half, size, thick), color)
	draw_rect(Rect2(at.x - half, at.y + half - thick, size, thick), color)
	draw_rect(Rect2(at.x - half, at.y - half + thick, thick, size - thick * 2.0), color)
	draw_rect(Rect2(at.x + half - thick, at.y - half + thick, thick, size - thick * 2.0), color)


## Midpoint circle.
func _circle(at: Vector2, radius: float, color: Color) -> void:
	var x := int(radius)
	var y := 0
	var error := 1 - x
	while x >= y and x > 0:
		for p: Vector2 in [Vector2(x, y), Vector2(y, x)]:
			draw_rect(Rect2(at + p, Vector2.ONE), color)
			draw_rect(Rect2(at + Vector2(-p.x - 1.0, p.y), Vector2.ONE), color)
			draw_rect(Rect2(at + Vector2(p.x, -p.y - 1.0), Vector2.ONE), color)
			draw_rect(Rect2(at - p - Vector2.ONE, Vector2.ONE), color)
		y += 1
		if error < 0:
			error += 2 * y + 1
		else:
			x -= 1
			error += 2 * (y - x) + 1


func _draw_streak(s: Dictionary) -> void:
	var from: Vector2 = s.from
	var to: Vector2 = s.to
	var t: float = s.t / s.time
	var length := from.distance_to(to)
	if length < 1.0:
		return
	# The head arrives at 55 % of the time, the tail follows to the end.
	var head := minf(1.0, t / 0.55)
	var tail := maxf(0.0, (t - 0.3) / 0.7)
	var side := (to - from).orthogonal() / length
	var steps := int(length / 2.0)
	for i in range(int(tail * steps), int(head * steps) + 1):
		var along := float(i) / steps
		var glow := (along - tail) / maxf(0.001, head - tail)
		var level := 2 if glow < 0.4 else (1 if glow < 0.8 else 0)
		# Tapered at both ends, with a slow wave through the middle.
		var wave := sin(along * 14.0 - t * 16.0) * 2.5 * sin(along * PI)
		var at := from.lerp(to, along)
		_dot(at + side * wave, 4.0 if level == 0 else (3.0 if level == 1 else 2.0), s.colors[level])
		if i % 3 == 0:
			_dot(at - side * wave * 1.8, 1.0, s.colors[1])


func _draw_droplet(d: Dictionary) -> void:
	for i in range(3, -1, -1):
		var t: float = clampf((d.t - i * 0.022) / d.time, 0.0, 1.0)
		t = t * (0.55 + 0.45 * t)   # falls faster than it rises
		var from: Vector2 = d.from
		var at := from.lerp(d.peak, t).lerp(d.peak.lerp(d.to, t), t)
		var size := (3.0 if d.big else 2.0) if i == 0 else (2.0 if i == 1 and d.big else 1.0)
		_dot(at, size, COOLANT[mini(i, 2)])


func _draw_warning(w: Dictionary) -> void:
	var t: float = w.t
	var on: bool = w.steady or fmod(t, 0.18) < 0.11
	var red := WARNING_COLOR
	var at: Vector2 = w.at
	if on:
		_frame(at, 9.0, 2.0, red)
		_frame(at, 7.0, 1.0, Color(1, 0.86, 0.6))
	# Four wedges slam in from the sides and stay.
	var gap := roundf(lerpf(26.0, 13.0, minf(1.0, t / 0.12)))
	if t < 0.12 or on:
		for direction: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			for depth in 4:
				var half := depth
				var base := at + direction * (gap + depth)
				var across := direction.orthogonal().abs()
				var along := direction.abs()
				var size := across * (half * 2.0 + 2.0) + along
				draw_rect(Rect2((base - size * 0.5).round(), size), red)


func _draw_path() -> void:
	if _path.size() < 2:
		return
	var total := _path_lengths[_path_lengths.size() - 1]
	var head := total * minf(1.0, _path_time / maxf(0.001, _path_duration))
	var after := _path_time - _path_duration
	# After the run: one bright blink of the whole line, then out in steps.
	var alpha := 1.0
	if after > 0.3:
		alpha = 0.6 if after < 0.48 else 0.28
	var blink := after > 0.0 and after < 0.14
	for i in range(1, _path.size()):
		var start := _path_lengths[i - 1]
		if start > head:
			break
		var a := _path[i - 1]
		var b := _path[i]
		var length := maxf(0.001, _path_lengths[i] - start)
		b = a.lerp(b, minf(1.0, (head - start) / length))
		var age := head - start
		var color := PATH_WHITE if blink or age < 28.0 else (PATH_GOLD if age < 90.0 else PATH_AMBER)
		color.a = alpha
		if a.distance_to(_path[i]) > TILE * 1.5:
			_dashes(a, b, color)      # a portal jump
			continue
		var from := a.round().min(b.round()) - Vector2.ONE
		draw_rect(Rect2(from, (b.round() - a.round()).abs() + Vector2(2, 2)), color)
	if after <= 0.0:
		_dot(_path_point(head), 6.0, PATH_GOLD)
		_dot(_path_point(head), 4.0, Color.WHITE)


func _dashes(a: Vector2, b: Vector2, color: Color) -> void:
	var count := int(a.distance_to(b) / 5.0)
	for i in count:
		_dot(a.lerp(b, float(i) / count), 2.0, color)


## Position of the head of the running line.
func get_path_head() -> Vector2:
	if _path.size() < 2:
		return Vector2.ZERO
	return _path_point(_path_lengths[_path_lengths.size() - 1] * minf(1.0, _path_time / maxf(0.001, _path_duration)))


func is_path_running() -> bool:
	return not _path.is_empty() and not _path_done


func _path_point(distance: float) -> Vector2:
	for i in range(1, _path.size()):
		if distance <= _path_lengths[i]:
			var start := _path_lengths[i - 1]
			return _path[i - 1].lerp(_path[i], (distance - start) / maxf(0.001, _path_lengths[i] - start))
	return _path[_path.size() - 1]
