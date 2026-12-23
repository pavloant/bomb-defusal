extends Node
## Save data, settings and "what to play next". Autoload: Progress.

signal settings_changed

enum Mode { CAMPAIGN, ENDLESS }

const SAVE_PATH := "user://save.cfg"

# What the Game scene should run when it loads.
var mode: Mode = Mode.CAMPAIGN
var level_index: int = 0

# Persistent progress.
var unlocked_levels: int = 1
var stars: Dictionary = {}          # level index (int) -> 1..3
var endless_best: int = 0           # best endless score
var endless_best_bombs: int = 0     # most bombs defused in one endless run

# Settings.
var music_volume: float = 0.7       # 0..1
var sfx_volume: float = 0.9         # 0..1
var screen_shake: bool = true
var flashes: bool = true            # false = no full-screen flashes (photosensitivity)


func _ready() -> void:
	load_game()


func get_stars(level: int) -> int:
	return int(stars.get(level, 0))


func total_stars() -> int:
	var total := 0
	for value in stars.values():
		total += int(value)
	return total


## Stores a campaign result. Returns true when it beats the previous one.
func record_level(level: int, earned_stars: int, level_count: int) -> bool:
	var improved := earned_stars > get_stars(level)
	if improved:
		stars[level] = earned_stars
	unlocked_levels = clampi(maxi(unlocked_levels, level + 2), 1, level_count)
	save_game()
	return improved


## Stores an endless result. Returns true on a new best score.
func record_endless(score: int, bombs: int) -> bool:
	var improved := score > endless_best
	endless_best = maxi(endless_best, score)
	endless_best_bombs = maxi(endless_best_bombs, bombs)
	save_game()
	return improved


func notify_settings_changed() -> void:
	settings_changed.emit()
	save_game()


func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked_levels", unlocked_levels)
	cfg.set_value("progress", "stars", stars)
	cfg.set_value("progress", "endless_best", endless_best)
	cfg.set_value("progress", "endless_best_bombs", endless_best_bombs)
	cfg.set_value("settings", "music_volume", music_volume)
	cfg.set_value("settings", "sfx_volume", sfx_volume)
	cfg.set_value("settings", "screen_shake", screen_shake)
	cfg.set_value("settings", "flashes", flashes)
	cfg.save(SAVE_PATH)


func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	unlocked_levels = cfg.get_value("progress", "unlocked_levels", unlocked_levels)
	stars = cfg.get_value("progress", "stars", stars)
	endless_best = cfg.get_value("progress", "endless_best", endless_best)
	endless_best_bombs = cfg.get_value("progress", "endless_best_bombs", endless_best_bombs)
	music_volume = cfg.get_value("settings", "music_volume", music_volume)
	sfx_volume = cfg.get_value("settings", "sfx_volume", sfx_volume)
	screen_shake = cfg.get_value("settings", "screen_shake", screen_shake)
	flashes = cfg.get_value("settings", "flashes", flashes)
