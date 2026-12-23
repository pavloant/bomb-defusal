extends MenuPage
## Settings; used by the main menu and by the pause menu.

@onready var music_row: MenuRow = $Rows/Music
@onready var sound_row: MenuRow = $Rows/Sound
@onready var shake_row: MenuRow = $Rows/Shake
@onready var flashes_row: MenuRow = $Rows/Flashes
@onready var fullscreen_row: MenuRow = $Rows/Fullscreen


func _ready() -> void:
	super()
	MenuKit.link_vertical([music_row, sound_row, shake_row, flashes_row, fullscreen_row, back_button])
	music_row.changed.connect(func(value: float) -> void: Progress.music_volume = value)
	sound_row.changed.connect(func(value: float) -> void: Progress.sfx_volume = value)
	shake_row.changed.connect(func(value: float) -> void: Progress.screen_shake = value > 0.5)
	flashes_row.changed.connect(func(value: float) -> void: Progress.flashes = value > 0.5)
	fullscreen_row.changed.connect(func(value: float) -> void: Progress.set_fullscreen(value > 0.5))
	for row: MenuRow in $Rows.get_children():
		row.changed.connect(func(_value: float) -> void: Progress.notify_settings_changed())
	get_viewport().size_changed.connect(_refresh_fullscreen)


func _on_open() -> void:
	music_row.show_value(Progress.music_volume)
	sound_row.show_value(Progress.sfx_volume)
	shake_row.show_value(float(Progress.screen_shake))
	flashes_row.show_value(float(Progress.flashes))
	_refresh_fullscreen()


func _refresh_fullscreen() -> void:
	fullscreen_row.show_value(float(Progress.is_fullscreen()))
