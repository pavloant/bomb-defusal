class_name MenuKit
## Small helpers shared by every menu: colours, sounds, focus and pixel icons.

const INK := Color("24211a")
const OUTLINE := Color("0e0d0a")
const BOARD := Color("6b615e")
const PLATE := Color("acacac")
const LIGHT := Color("ede8e3")
const EMBER := Color("f28026")
const GLOW := Color("ffd480")

const STAR: PackedStringArray = [
	"...#...",
	"...#...",
	"#######",
	".#####.",
	"..###..",
	".##.##.",
	".#...#.",
]
const LOCK: PackedStringArray = [
	"..####..",
	".#....#.",
	".#....#.",
	"########",
	"########",
	"###..###",
	"###..###",
	"########",
]

static var _quiet: bool = false


## The built-in ui_* actions lack WASD and the gamepad's A and B buttons.
static func setup_input() -> void:
	var keys := {&"ui_up": KEY_W, &"ui_down": KEY_S, &"ui_left": KEY_A, &"ui_right": KEY_D}
	for action: StringName in keys:
		var event := InputEventKey.new()
		event.physical_keycode = keys[action]
		_add_event(action, event)
	var pad_buttons := {&"ui_accept": JOY_BUTTON_A, &"ui_cancel": JOY_BUTTON_B}
	for action: StringName in pad_buttons:
		var event := InputEventJoypadButton.new()
		event.button_index = pad_buttons[action]
		event.device = -1
		_add_event(action, event)


static func _add_event(action: StringName, event: InputEvent) -> void:
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


## Sounds, and the mouse moves the focus, so there is only ever one highlight.
static func wire(control: Control, accept_sound: StringName = &"ui_accept") -> void:
	control.focus_entered.connect(func() -> void:
		if not _quiet:
			Sfx.play(&"ui_move"))
	control.mouse_entered.connect(func() -> void:
		if not control.has_focus():
			control.grab_focus())
	if control is BaseButton and accept_sound != &"":
		(control as BaseButton).pressed.connect(func() -> void: Sfx.play(accept_sound))


## Moves the focus without the click sound.
static func focus(control: Control) -> void:
	_quiet = true
	control.grab_focus()
	_quiet = false


## Up/down through a list, around the ends.
static func link_vertical(controls: Array) -> void:
	for i in controls.size():
		var control: Control = controls[i]
		control.focus_neighbor_top = control.get_path_to(controls[i - 1])
		control.focus_neighbor_bottom = control.get_path_to(controls[(i + 1) % controls.size()])
		control.focus_previous = control.focus_neighbor_top
		control.focus_next = control.focus_neighbor_bottom


static func draw_icon(canvas: CanvasItem, rows: PackedStringArray, at: Vector2, color: Color) -> void:
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				canvas.draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), color)


static func draw_star(canvas: CanvasItem, at: Vector2, earned: bool) -> void:
	if earned:
		for offset: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_icon(canvas, STAR, at + offset, OUTLINE)
	draw_icon(canvas, STAR, at, Color("ffb13d") if earned else Color(OUTLINE, 0.35))
