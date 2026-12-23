extends Control
## Title screen. The pages (level select, settings, ...) are child scenes.

const GAME_SCENE := "res://scenes/game/game.tscn"

const FUSE_SECONDS: float = 45.0
const REFILL_BELOW: float = 0.3         # the fuse grows back before anything happens
const REFILL_SPEED: float = 0.9         # full fuses per second

const BUTTON_SIZE := Vector2(122, 19)
const BUTTON_X: float = 14.0
const BUTTONS_BOTTOM: float = 232.0
const BUTTON_GAP: float = 4.0

const BOMB_BALL := Vector2(32, 124)     # centre of the ball inside the bomb scene
const FUSE_HEIGHT: float = 96.0

var _buttons: Array[Button] = []
var _refilling: bool = false
var _last_button: Button

@onready var backdrop: Node2D = $Backdrop
@onready var bomb: Bomb = $Home/Bomb
@onready var home: Control = $Home
@onready var title: Control = $Home/Title
@onready var hint: PanelContainer = $Home/Hint
@onready var hint_label: Label = $Home/Hint/Text
@onready var level_select: MenuPage = $LevelSelect
@onready var how_to_play: MenuPage = $HowToPlay
@onready var settings_page: MenuPage = $SettingsPage
@onready var credits_page: MenuPage = $CreditsPage


func _ready() -> void:
	MenuKit.setup_input()
	Sfx.stop_fuse()
	Sfx.set_muffled(false)
	Sfx.play_music(&"menu")

	_setup_buttons()
	for page: MenuPage in [level_select, how_to_play, settings_page, credits_page]:
		page.closed.connect(_show_home)
	level_select.connect(&"level_chosen", _start.bind(Progress.Mode.CAMPAIGN))

	bomb.set_bomb_timer(FUSE_SECONDS)
	_play_entrance()
	MenuKit.focus(_buttons[0])


func _process(delta: float) -> void:
	if bomb.get_ratio() < REFILL_BELOW:
		_refilling = true
	if _refilling:
		bomb.add_time(FUSE_SECONDS * REFILL_SPEED * delta)
		_refilling = bomb.get_ratio() < 0.98

	backdrop.set(&"light_position", bomb.position + Vector2(BOMB_BALL.x, FUSE_HEIGHT * (1.0 - bomb.get_ratio())))
	if _last_button:
		bomb.look_at_point(_last_button.get_global_rect().get_center())


func _setup_buttons() -> void:
	var actions := {
		$Home/Buttons/Play: level_select.open,
		$Home/Buttons/NightShift: _start.bind(0, Progress.Mode.ENDLESS),
		$Home/Buttons/HowToPlay: how_to_play.open,
		$Home/Buttons/Settings: settings_page.open,
		$Home/Buttons/Credits: credits_page.open,
		$Home/Buttons/Quit: _quit,
	}
	if OS.has_feature("web"):
		actions.erase($Home/Buttons/Quit)
		$Home/Buttons/Quit.hide()

	for button: Button in actions:
		_buttons.append(button)
		MenuKit.wire(button)
		button.focus_entered.connect(_on_button_focused.bind(button))
		var action: Callable = actions[button]
		button.pressed.connect(func() -> void:
			if action.get_object() is MenuPage:
				home.hide()
				backdrop.set(&"light_strength", 0.0)
			action.call())

	var y := BUTTONS_BOTTOM - _buttons.size() * (BUTTON_SIZE.y + BUTTON_GAP) + BUTTON_GAP
	for button in _buttons:
		button.position = Vector2(BUTTON_X, y)
		button.size = BUTTON_SIZE
		y += BUTTON_SIZE.y + BUTTON_GAP
	MenuKit.link_vertical(_buttons)


func _on_button_focused(button: Button) -> void:
	_last_button = button
	match button.name:
		&"Play": hint_label.text = "%d bombs\n%d of %d stars" % [Levels.COUNT, Progress.total_stars(), Levels.COUNT * 3]
		&"NightShift":
			if Progress.endless_best > 0:
				hint_label.text = "One life, no end\nBest: %d" % Progress.endless_best
			else:
				hint_label.text = "One life, no end\nNo score yet"
		&"HowToPlay": hint_label.text = "The rules on\none page"
		&"Settings": hint_label.text = "Volume, shake,\nflashes, screen"
		&"Credits": hint_label.text = "Who made what"
		&"Quit": hint_label.text = "Leave it ticking"


func _show_home() -> void:
	home.show()
	backdrop.set(&"light_strength", 1.0)
	MenuKit.focus(_last_button if _last_button else _buttons[0])


func _start(level_index: int, mode: Progress.Mode) -> void:
	Progress.mode = mode
	Progress.level_index = level_index
	Transition.change_scene(GAME_SCENE)


func _quit() -> void:
	Sfx.stop_all()
	await get_tree().create_timer(0.15).timeout     # the audio thread lets go of the streams
	get_tree().quit()


## Title letters drop in like plates, then the buttons slide in one by one.
func _play_entrance() -> void:
	# A browser holds back all sound until the first click and would then play it at once.
	var with_sound := not OS.has_feature("web")
	var delay := 0.25
	for letter: Label in title.get_children():
		var goal := letter.position.y
		letter.position.y = goal - 110.0
		var tween := create_tween()
		tween.tween_interval(delay)
		tween.tween_method(func(y: float) -> void: letter.position.y = roundf(y), goal - 110.0, goal, 0.2) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if with_sound:
			tween.tween_callback(Sfx.play.bind(&"plate_land"))
		tween.tween_method(func(y: float) -> void: letter.position.y = roundf(y), goal - 3.0, goal, 0.08)
		delay += 0.055

	for button in _buttons:
		button.position.x = -BUTTON_SIZE.x - 10.0
		var tween := create_tween()
		tween.tween_interval(delay)
		tween.tween_method(func(x: float) -> void: button.position.x = roundf(x), button.position.x, BUTTON_X, 0.22) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		delay += 0.05

	hint.position.y += 60.0
	var hint_tween := create_tween()
	hint_tween.tween_interval(delay)
	hint_tween.tween_method(func(y: float) -> void: hint.position.y = roundf(y), hint.position.y, hint.position.y - 60.0, 0.2) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
