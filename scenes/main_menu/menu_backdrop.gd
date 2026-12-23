extends Node2D
## The grey room behind the menus, lit in bands by the burning fuse.

const WALL := Color("918b8c")
const FLOOR := Color("7d7675")
const FLOOR_LINE := Color("6b615e")
const FLOOR_Y: float = 184.0
const BANDS: Array[Dictionary] = [      # outer to inner
	{"radius": 112.0, "color": Color("999190")},
	{"radius": 74.0, "color": Color("a59a94")},
	{"radius": 42.0, "color": Color("b8a899")},
	{"radius": 20.0, "color": Color("d6bd9b")},
]

var light_position: Vector2 = Vector2(218, 48)
var light_strength: float = 1.0         # 0 switches the light off

var _flicker: float = 0.0
var _next_flicker: float = 0.0


func _process(delta: float) -> void:
	_next_flicker -= delta
	if _next_flicker <= 0.0:
		_next_flicker = randf_range(0.06, 0.14)
		_flicker = randf_range(-1.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, view), WALL)
	for i in BANDS.size():
		var radius: float = (BANDS[i]["radius"] + _flicker * (1.0 + i)) * light_strength
		if radius > 1.0:
			_draw_disc(light_position.round(), roundf(radius), BANDS[i]["color"])
	draw_rect(Rect2(0, FLOOR_Y, view.x, view.y - FLOOR_Y), FLOOR)
	draw_rect(Rect2(0, FLOOR_Y, view.x, 1), FLOOR_LINE)


## A disc in 2 px rows, so its edge has the same pixels as everything else.
func _draw_disc(centre: Vector2, radius: float, color: Color) -> void:
	var y := -radius
	while y < radius:
		var half := roundf(sqrt(maxf(0.0, radius * radius - (y + 1.0) * (y + 1.0))) / 2.0) * 2.0
		if half > 0.0:
			draw_rect(Rect2(centre.x - half, centre.y + y, half * 2.0, 2.0), color)
		y += 2.0
