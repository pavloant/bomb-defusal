extends MenuPage
## The rules on one page, illustrated with the real plates.

# Plates that may not exist yet are skipped.
const RULES: Array[Dictionary] = [
	{"plate": "res://assets/start_plate.png", "text": "Walk with arrows, WASD, gamepad or a finger. The start can only be left, once."},
	{"plate": "res://assets/number_plate.png", "digit": "3", "text": "Step on it that many times and it breaks. Break them all!"},
	{"plate": "res://assets/goal_plate.png", "text": "Finish here before the fuse burns out."},
	{"plate": "res://assets/portal_plate.png", "text": "Portals: enter one, come out of the other."},
	{"plate": "res://assets/coolant_plate.png", "text": "Coolant: breaking it wins back some time."},
	{"key": "Z", "text": "Stuck? Rewind one step (gamepad: X)."},
]
const TEXT_WIDTH: float = 186.0

@onready var rows: VBoxContainer = $Panel/Rows
@onready var demo: Node2D = $Demo


func _ready() -> void:
	super()
	for rule in RULES:
		if rule.has("plate") and not ResourceLoader.exists(rule["plate"]):
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 7)
		row.add_child(_make_icon(rule))
		var label := Label.new()
		label.theme_type_variation = &"SmallLightLabel"
		label.text = rule["text"]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
		label.custom_minimum_size.x = TEXT_WIDTH
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(label)
		rows.add_child(row)


func _on_open() -> void:
	demo.call(&"restart")


func _make_icon(rule: Dictionary) -> Control:
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(16, 16)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# the lambda keeps the texture alive; loaded while drawing it would be freed too early
	var texture: Texture2D = load(rule["plate"]) if rule.has("plate") else null
	icon.draw.connect(func() -> void:
		var font := icon.get_theme_font(&"font", &"Button")
		if texture:
			icon.draw_texture(texture, Vector2.ZERO)
		else:
			icon.draw_style_box(icon.get_theme_stylebox(&"normal", &"Button"), Rect2(0, 0, 16, 16))
		var letter: String = rule.get("digit", rule.get("key", ""))
		icon.draw_string(font, Vector2(1, 12), letter, HORIZONTAL_ALIGNMENT_CENTER, 16, 16,
			MenuKit.INK if texture else MenuKit.LIGHT))
	return icon
