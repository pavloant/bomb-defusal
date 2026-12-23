extends MenuPage
## Credits that scroll by themselves; up/down, the wheel or a finger moves them.

const AUTO_SPEED: float = 14.0
const HAND_SPEED: float = 90.0
const WHEEL_STEP: float = 14.0
const RESUME_AFTER: float = 1.5

var _scroll: float = 0.0
var _hold: float = 0.0
var _dragging: bool = false

@onready var window: Control = $Panel/Window
@onready var lines: VBoxContainer = $Panel/Window/Lines


func _ready() -> void:
	super()
	for line: Array in CreditsText.LINES:
		var label := Label.new()
		label.text = line[1]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		match line[0]:
			CreditsText.Style.TITLE:
				label.theme_type_variation = &"LightLabel"
				label.add_theme_color_override(&"font_color", MenuKit.GLOW)
			CreditsText.Style.LINK:
				label.theme_type_variation = &"SmallLightLabel"
				label.add_theme_color_override(&"font_color", MenuKit.PLATE)
			_:
				label.theme_type_variation = &"SmallLightLabel"
		lines.add_child(label)
	window.gui_input.connect(_on_window_input)


func _on_open() -> void:
	_scroll = 0.0
	_hold = RESUME_AFTER
	_dragging = false
	Sfx.play_music(&"credits")


func close() -> void:
	if visible:
		Sfx.play_music(&"menu")
	super()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var direction := Input.get_axis(&"ui_up", &"ui_down")
	if direction != 0.0:
		_scroll = minf(_scroll + direction * HAND_SPEED * delta, maxf(_scroll, lines.size.y - window.size.y / 2.0))
		_hold = RESUME_AFTER
	elif not _dragging:
		_hold -= delta
		if _hold <= 0.0:
			_scroll += AUTO_SPEED * delta
	# after the last line everything comes in again from below
	if _scroll > lines.size.y:
		_scroll = -window.size.y
	_scroll = maxf(_scroll, -window.size.y)
	lines.position.y = -roundf(_scroll)


func _on_window_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll += WHEEL_STEP
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll -= WHEEL_STEP
		_hold = RESUME_AFTER
	elif event is InputEventMouseMotion and _dragging:
		_scroll -= event.relative.y
		_hold = RESUME_AFTER
