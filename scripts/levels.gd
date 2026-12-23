class_name Levels
## Campaign and endless level data.
##
## Keys used by PlayPlate.generate_puzzle(): seed, steps, max_visits, size, portals, split, coolants.
## Keys used by Game: name, hint, base_time, step_time (seconds per step), coolant_time.

const COUNT: int = 15

const DEFAULTS: Dictionary = {
	"name": "",
	"hint": "",
	"seed": 1,
	"steps": 20,
	"max_visits": 2,
	"size": Vector2i(5, 5),
	"portals": false,
	"split": false,
	"coolants": 0,
	"coolant_time": 4.0,
	"base_time": 4.0,
	"step_time": 1.0,
}

const CAMPAIGN: Array[Dictionary] = [
	{"name": "THE DUD", "seed": 1004, "steps": 8, "max_visits": 1, "size": Vector2i(4, 4),
		"step_time": 1.3, "hint": "VISIT EVERY PLATE, THEN FINISH ON D"},
	{"name": "WET FIRECRACKER", "seed": 2020, "steps": 11, "max_visits": 2, "size": Vector2i(4, 4),
		"step_time": 1.3, "hint": "A 2 MUST BE VISITED TWICE"},
	{"name": "ALARM CLOCK", "seed": 3025, "steps": 14, "max_visits": 2, "size": Vector2i(5, 4),
		"step_time": 1.28, "hint": "STUCK? PRESS Z TO REWIND ONE STEP"},
	{"name": "LUNCHBOX", "seed": 4075, "steps": 18, "max_visits": 2, "size": Vector2i(5, 5),
		"step_time": 1.25, "hint": "MORE FUSE LEFT, MORE STARS"},
	{"name": "RUDE PARCEL", "seed": 5011, "steps": 22, "max_visits": 3, "size": Vector2i(5, 5),
		"step_time": 1.06},
	{"name": "DOUBLE TROUBLE", "seed": 6002, "steps": 22, "max_visits": 2, "size": Vector2i(6, 5),
		"step_time": 1.03, "portals": true, "hint": "IN ONE PORTAL,\nOUT THE OTHER"},
	{"name": "LONG-DISTANCE CALL", "seed": 7018, "steps": 27, "max_visits": 3, "size": Vector2i(7, 5),
		"step_time": 0.97, "portals": true, "split": true},
	{"name": "GRANDMA'S CAKE", "seed": 8022, "steps": 32, "max_visits": 3, "size": Vector2i(6, 6),
		"step_time": 0.9},
	{"name": "COLD FEET", "seed": 9033, "steps": 32, "max_visits": 3, "size": Vector2i(6, 6),
		"step_time": 0.8, "coolants": 1, "hint": "BREAK COOLANT TO WIN SOME FUSE BACK"},
	{"name": "COFFEE MACHINE", "seed": 10059, "steps": 38, "max_visits": 3, "size": Vector2i(7, 6),
		"step_time": 0.78, "coolants": 2},
	{"name": "HOT POTATO", "seed": 11043, "steps": 42, "max_visits": 3, "size": Vector2i(7, 7),
		"step_time": 0.76, "portals": true},
	{"name": "DISCO BALL", "seed": 12280, "steps": 46, "max_visits": 4, "size": Vector2i(7, 7),
		"step_time": 0.71, "base_time": 3.0},
	{"name": "UNLUCKY 13", "seed": 13010, "steps": 50, "max_visits": 3, "size": Vector2i(9, 7),
		"step_time": 0.65, "base_time": 3.0, "portals": true, "split": true, "coolants": 1},
	{"name": "MONDAY MORNING", "seed": 14060, "steps": 55, "max_visits": 4, "size": Vector2i(8, 8),
		"step_time": 0.62, "base_time": 3.0, "coolants": 2},
	{"name": "BIG BERTHA", "seed": 15388, "steps": 60, "max_visits": 4, "size": Vector2i(10, 10),
		"step_time": 0.58, "base_time": 3.0, "portals": true, "coolants": 2},
]

const ENDLESS_ADJECTIVES: Array[String] = [
	"RUSTY", "ANGRY", "SMELLY", "SHY", "CHEAP", "HAUNTED", "SPICY", "NERVOUS", "FANCY", "SOGGY",
]
const ENDLESS_NOUNS: Array[String] = [
	"TOASTER", "TEAPOT", "PINATA", "GNOME", "KETTLE", "RADIO", "MELON", "TROMBONE", "SUITCASE", "TURNIP",
]


## `index` is 0-based.
static func get_level(index: int) -> Dictionary:
	return CAMPAIGN[clampi(index, 0, COUNT - 1)].merged(DEFAULTS)


## `bomb_number` is 1-based. Every `run_seed` is a different night.
static func get_endless(bomb_number: int, run_seed: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, bomb_number])

	var adjective := ENDLESS_ADJECTIVES[rng.randi_range(0, ENDLESS_ADJECTIVES.size() - 1)]
	var noun := ENDLESS_NOUNS[rng.randi_range(0, ENDLESS_NOUNS.size() - 1)]

	var step := bomb_number - 1
	var side := mini(4 + floori(step / 3.0), PlayPlate.GRID_SIZE)
	var level := {
		"name": "%s %s" % [adjective, noun],
		"seed": rng.randi(),
		"steps": mini(10 + step * 3, 64),
		"max_visits": clampi(2 + floori(step / 4.0), 2, 4),
		"size": Vector2i(side, side),
		"step_time": maxf(0.55, 1.2 - step * 0.025),
	}
	if bomb_number >= 4 and rng.randf() < 0.4:
		level["portals"] = true
		level["split"] = side >= 7 and rng.randf() < 0.5
	if bomb_number >= 3 and rng.randf() < 0.5:
		level["coolants"] = rng.randi_range(1, 2)
	return level.merged(DEFAULTS)


## Fuse length for a board that takes `steps` moves.
static func get_fuse_time(level: Dictionary, steps: int) -> float:
	return float(level["base_time"]) + steps * float(level["step_time"])
