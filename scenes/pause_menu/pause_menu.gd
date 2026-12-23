class_name PauseMenu
extends CanvasLayer
## Pause menu, instanced by Game. `open()` pauses the tree; whatever the player
## chooses closes the menu, unpauses the tree and then emits one signal.

signal resumed
signal restart_requested
signal menu_requested

## False hides RESTART (endless mode).
@export var can_restart: bool = true:
	set(value):
		can_restart = value
		if is_node_ready():
			_update_buttons()

var is_open: bool = false

var _was_muffled: bool = false
var _opened_frame: int = -1

@onready var root: Control = $Root
@onready var dim: ColorRect = $Root/Dim
@onready var box: PanelContainer = $Root/Box
@onready var resume_button: Button = $Root/Box/Buttons/Resume
@onready var restart_button: Button = $Root/Box/Buttons/Restart
@onready var settings_button: Button = $Root/Box/Buttons/Settings
@onready var menu_button: Button = $Root/Box/Buttons/Menu
@onready var title: Label = $Root/Title
@onready var settings_page: MenuPage = $Root/SettingsPage


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	MenuKit.setup_input()
	for button: Button in [resume_button, restart_button, settings_button, menu_button]:
		MenuKit.wire(button)
	resume_button.pressed.connect(_close_with.bind(resumed))
	restart_button.pressed.connect(_close_with.bind(restart_requested))
	menu_button.pressed.connect(_close_with.bind(menu_requested))
	settings_button.pressed.connect(_open_settings)
	settings_page.closed.connect(_close_settings)
	_update_buttons()


func open() -> void:
	if is_open or Transition.is_busy:
		return
	is_open = true
	_opened_frame = Engine.get_process_frames()
	_was_muffled = Sfx.is_muffled
	Sfx.set_muffled(true)
	Sfx.play(&"ui_back")
	get_tree().paused = true
	_show_main(true)
	show()
	MenuKit.focus(resume_button)


## Closes the menu as if RESUME was chosen.
func close() -> void:
	if is_open:
		Sfx.play(&"ui_accept")
		_close_with(resumed)


func _unhandled_input(event: InputEvent) -> void:
	# The key press that opened the menu may still be on its way here.
	if not is_open or settings_page.visible or Engine.get_process_frames() == _opened_frame:
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _close_with(chosen: Signal) -> void:
	if not is_open:
		return
	is_open = false
	hide()
	Sfx.set_muffled(_was_muffled)
	get_tree().paused = false
	chosen.emit()


func _open_settings() -> void:
	_show_main(false)
	settings_page.open()


func _close_settings() -> void:
	_show_main(true)
	MenuKit.focus(settings_button)


func _show_main(shown: bool) -> void:
	box.visible = shown
	title.visible = shown
	dim.color.a = 0.72 if shown else 0.88


func _update_buttons() -> void:
	restart_button.visible = can_restart
	var visible_buttons: Array = [resume_button, settings_button, menu_button]
	if can_restart:
		visible_buttons.insert(1, restart_button)
	MenuKit.link_vertical(visible_buttons)
	box.reset_size.call_deferred()
