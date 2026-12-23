class_name LevelCell
extends Button
## One bomb in the level select: a plate with its number and its stars.

const COOL := Color("24211a")
const HOT := Color("a8321a")

var index: int = 0
var stars: int = 0
var locked: bool = false


func setup(level_index: int) -> void:
	index = level_index
	stars = Progress.get_stars(index)
	locked = index >= Progress.unlocked_levels
	queue_redraw()


func _ready() -> void:
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	for style: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())    # drawn below


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	var hot := has_focus()
	draw_rect(box, MenuKit.EMBER if hot else MenuKit.OUTLINE)
	if hot:
		draw_rect(box.grow(-1), MenuKit.OUTLINE)
	var face := box.grow(-2 if hot else -1)
	if locked:
		draw_rect(face, Color("4a4340"))
		MenuKit.draw_icon(self, MenuKit.LOCK, ((size - Vector2(8, 8)) / 2.0).floor(), Color("877c78") if hot else MenuKit.BOARD)
		return

	draw_rect(face, Color("8a8a8a"))
	draw_rect(Rect2(face.position, face.size - Vector2(0, 2)), Color("d2d0ce") if hot else MenuKit.PLATE)
	draw_rect(Rect2(face.position, Vector2(face.size.x, 1)), Color("e9e7e5") if hot else Color("c9c8c7"))
	var font := get_theme_font(&"font")
	var heat := float(index) / maxf(1.0, Levels.COUNT - 1)
	draw_string(font, Vector2(1, 17), str(index + 1), HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, COOL.lerp(HOT, heat))
	for i in 3:
		MenuKit.draw_star(self, Vector2(roundf(size.x / 2.0) - 15.0 + i * 11.0, 22), i < stars)
